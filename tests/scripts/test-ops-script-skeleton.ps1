# ops-script PowerShell 骨架的回歸規格（只在 Windows 跑）。
# 執行：pwsh -NoProfile -File tests/scripts/test-ops-script-skeleton.ps1
# 三個接縫：STATIC（檔案本身的 byte／標記／解析／metadata）、CLI（skeleton.ps1 的結束碼／輸出／副作用）、
# LIB（SKELETON_LIB=1 dot-source 後呼叫共用函式）。
# Windows PowerShell 5.1（powershell.exe）與 PowerShell 7（pwsh）各以子行程跑一遍；缺任一個就點名並以結束碼 1 結束。
# 結束碼：0 全過、1 有斷言失敗或缺版本、2 不是 Windows（不跑任何斷言）。
#
# 測試專用環境變數（只會讓結果往失敗方向走，用來驗證測試自己的分支；不屬於 skeleton.ps1）：
#   SKELETON_TEST_HIDE=powershell.exe,pwsh  讓探測把列出的 PowerShell 當作找不到（驗缺版本的結束碼 1）
#   SKELETON_TEST_FAKE_OS=linux             讓平台檢查當作非 Windows（驗結束碼 2）；值為 windows 才視為 Windows
#
# 輔助函式（後續各組沿用，介面要穩）：
#   Write-Verdict -Ok <bool> -Name <str> [-FailName <str>]   印 ✓／✗ 並計數（對應舊 verdict）
#   Assert-Equal -Name -Want -Got                            字串全等（對應舊 expect）
#   Assert-Contains / Assert-NotContains -Name -Haystack -Needle [-FailName]（對應舊 contains／case）
#   Invoke-SkeletonCli     -Shell -Arguments [-StdIn] [-Env] [-Redirect]  子行程跑 skeleton.ps1
#   Invoke-SkeletonLib     -Shell -Snippet   [-StdIn] [-Env] [-HostFile]  SKELETON_LIB=1 dot-source 後跑片段
#   Invoke-SkeletonCommand -Shell -Command   [-StdIn] [-Env]              子行程跑任意 -EncodedCommand
#   回傳 { ExitCode; Output（stdout+stderr、去 \r 與尾端空白、去 CLIXML）; Stdout; Stderr; Host }
#   stdin 一律由檔外字串餵入（只放 ASCII）；空字串＝空 stdin（不是終端機）。
#   Host：-HostFile 時，片段內 Write-Host 被覆寫成 UTF-8 寫檔，這裡拿到畫面（中文不經管線）。
#   -Command 系列在子行程先把輸出編碼設成 UTF-8，父行程也以 UTF-8 解碼。
#   $script:Tmp 是本次執行的暫存目錄（Windows 路徑），結束時清除。
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch { }

$script:Repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$script:Dir = Join-Path $script:Repo 'skills\draft\ops-script'
$script:Sk = Join-Path $script:Dir 'skeleton.ps1'
$script:Pass = 0
$script:Fail = 0
$script:Tmp = $null

# ---------- 斷言 ----------
function Write-Verdict {
  param([bool]$Ok, [string]$Name, [string]$FailName = '')
  if ($Ok) { $script:Pass++; Write-Host "  ✓ $Name" }
  else {
    $script:Fail++
    $shown = if ($FailName) { $FailName } else { $Name }
    Write-Host "  ✗ $shown"
  }
}
function Assert-Equal {
  param([string]$Name, $Want, $Got)
  $w = "$Want"; $g = "$Got"
  Write-Verdict -Ok ($w -ceq $g) -Name $Name -FailName "$Name（想要「$w」，實得「$g」）"
}
function Assert-Contains {
  param([string]$Name, [string]$Haystack, [string]$Needle, [string]$FailName = '')
  $fail = if ($FailName) { $FailName } else { "$Name（找不到「$Needle」）" }
  Write-Verdict -Ok ($Haystack.Contains($Needle)) -Name $Name -FailName $fail
}
function Assert-NotContains {
  param([string]$Name, [string]$Haystack, [string]$Needle, [string]$FailName = '')
  $fail = if ($FailName) { $FailName } else { "$Name（不該出現「$Needle」）" }
  Write-Verdict -Ok (-not $Haystack.Contains($Needle)) -Name $Name -FailName $fail
}

# ---------- 子行程 ----------
# Windows 命令列引數引號規則：空字串與含空白、雙引號的值要包起來
function ConvertTo-WinArg {
  param([string]$Value)
  if ($Value -ne '' -and $Value -notmatch '[\s"]') { return $Value }
  $s = $Value -replace '(\\*)"', '$1$1\"'
  $s = $s -replace '(\\+)$', '$1$1'
  '"' + $s + '"'
}

# 這些變數會改變 skeleton 或測試的行為，子行程一律先清掉，要用的由呼叫端明給
$script:ScrubbedEnv = 'SKELETON_LIB', 'HELLO_DIR', 'SK', 'SNIP', 'SKP', 'HF', 'SKELETON_TEST_HIDE', 'SKELETON_TEST_FAKE_OS'

function Invoke-Child {
  param([string]$Shell, [string[]]$ArgList, [string]$StdIn = '', [hashtable]$Env = @{})
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $Shell
  $psi.Arguments = ($ArgList | ForEach-Object { ConvertTo-WinArg $_ }) -join ' '
  $psi.UseShellExecute = $false
  $psi.CreateNoWindow = $true
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.StandardOutputEncoding = [System.Text.UTF8Encoding]::new($false)
  $psi.StandardErrorEncoding = [System.Text.UTF8Encoding]::new($false)
  foreach ($k in $script:ScrubbedEnv) { [void]$psi.EnvironmentVariables.Remove($k) }
  foreach ($k in $Env.Keys) { $psi.EnvironmentVariables[$k] = [string]$Env[$k] }
  $p = [System.Diagnostics.Process]::Start($psi)
  $outTask = $p.StandardOutput.ReadToEndAsync()
  $errTask = $p.StandardError.ReadToEndAsync()
  # 子行程可能不讀 stdin 就結束：寫入失敗不算錯
  try { $p.StandardInput.Write($StdIn); $p.StandardInput.Close() } catch { }
  if (-not $p.WaitForExit(30000)) {
    $p.Kill()
    throw "子行程 30 秒內沒結束：$Shell $($psi.Arguments)"
  }
  $p.WaitForExit()
  $stdout = $outTask.Result -replace "`r", ''
  $stderr = $errTask.Result -replace "`r", ''
  # 5.1 會把進度以 CLIXML 寫到 stderr，不是腳本的輸出
  $stderr = $stderr -replace '#< CLIXML\n', '' -replace '(?s)<Objs .*?</Objs>', ''
  [pscustomobject]@{
    ExitCode = $p.ExitCode
    Stdout   = $stdout
    Stderr   = $stderr
    Output   = ($stdout + $stderr).TrimEnd()
    Host     = ''
  }
}

function Invoke-SkeletonCommand {
  param([string]$Shell, [string]$Command, [string]$StdIn = '', [hashtable]$Env = @{})
  $body = "[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new(`$false); $Command"
  $encoded = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($body))
  Invoke-Child -Shell $Shell -StdIn $StdIn -Env $Env `
    -ArgList @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $encoded)
}

# 覆寫 Write-Host：畫面以 UTF-8 追加進 $env:HF，中文不經管線
$script:HostOverride = 'function Write-Host { param($Object, [switch]$NoNewline) $t = if ($NoNewline) { "$Object" } else { "$Object`n" }; [IO.File]::AppendAllText($env:HF, $t, [Text.UTF8Encoding]::new($false)) }; '

function Invoke-SkeletonLib {
  param([string]$Shell, [string]$Snippet, [string]$StdIn = '', [hashtable]$Env = @{}, [switch]$HostFile)
  $e = @{} + $Env
  $e['SKELETON_LIB'] = '1'
  $e['SK'] = $script:Sk
  $e['SNIP'] = if ($HostFile) { $script:HostOverride + $Snippet } else { $Snippet }
  $hf = $null
  if ($HostFile) {
    $hf = Join-Path $script:Tmp ('host-' + [guid]::NewGuid().ToString('N') + '.txt')
    $e['HF'] = $hf
  }
  $r = Invoke-SkeletonCommand -Shell $Shell -Command '. $env:SK; Invoke-Expression $env:SNIP' -StdIn $StdIn -Env $e
  if ($hf -and (Test-Path -LiteralPath $hf)) {
    $r.Host = [IO.File]::ReadAllText($hf, [System.Text.Encoding]::UTF8).Replace("`r", '').TrimEnd()
    Remove-Item -LiteralPath $hf -Force
  }
  $r
}

# -Redirect 有值時改走 -Command（才能重導 PowerShell 的 host 串流，例如 '6>&1'）
function Invoke-SkeletonCli {
  param([string]$Shell, [string[]]$Arguments = @(), [string]$StdIn = '', [hashtable]$Env = @{}, [string]$Redirect = '')
  if ($Redirect) {
    $e = @{} + $Env
    $e['SK'] = $script:Sk
    return Invoke-SkeletonCommand -Shell $Shell -StdIn $StdIn -Env $e -Command ('& $env:SK ' + ($Arguments -join ' ') + ' ' + $Redirect)
  }
  Invoke-Child -Shell $Shell -StdIn $StdIn -Env $Env `
    -ArgList (@('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $script:Sk) + $Arguments)
}

# ---------- 平台與版本探測 ----------
function Test-WindowsHost {
  if ($env:SKELETON_TEST_FAKE_OS) { return ($env:SKELETON_TEST_FAKE_OS -eq 'windows') }
  [System.Environment]::OSVersion.Platform -eq [System.PlatformID]::Win32NT
}

function Find-Shell {
  param([string]$Name)
  $hidden = @("$env:SKELETON_TEST_HIDE" -split ',' | ForEach-Object { $_.Trim() })
  if ($hidden -contains $Name) { return $null }
  $c = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($c) { $c.Source } else { $null }
}

# ---------- 小工具 ----------
# 回傳第一個符合行的行號（1 起算），沒有就 0
function Find-LineNumber {
  param([string[]]$Lines, [string]$Pattern)
  for ($i = 0; $i -lt $Lines.Count; $i++) { if ($Lines[$i] -match $Pattern) { return $i + 1 } }
  0
}

function New-TestPath {
  param([string]$Name)
  Join-Path $script:Tmp $Name
}

# ---------- 與 shell 無關的組 ----------
function Test-StaticFile {
  Write-Host '[STATIC] 檔案本身（與 shell 無關）'
  if (-not (Test-Path -LiteralPath $script:Sk)) {
    Write-Verdict -Ok $false -Name 'skeleton.ps1 存在' -FailName 'skeleton.ps1 不存在'
    return $false
  }
  Write-Verdict -Ok $true -Name 'skeleton.ps1 存在'
  $bytes = [IO.File]::ReadAllBytes($script:Sk)
  Assert-Equal '前 3 byte 為 EF BB BF' 'efbbbf' (($bytes[0..2] | ForEach-Object { $_.ToString('x2') }) -join '')
  $sk = [IO.File]::ReadAllText($script:Sk, [System.Text.Encoding]::UTF8)
  $lines = [IO.File]::ReadAllLines($script:Sk, [System.Text.Encoding]::UTF8)
  $b = Find-LineNumber $lines '^# ---- BEGIN ops-lib v9 ----'
  $e = Find-LineNumber $lines '^# ---- END ops-lib ----'
  Write-Verdict -Ok ($b -gt 0 -and $e -gt 0 -and $b -lt $e) -Name 'BEGIN v9 在 END 之前' -FailName 'ops-lib 標記缺漏或順序錯'
  $fns = 'Test-OpsTty Test-OpsColor Stop-OpsScript Confirm-Ops Confirm-OpsTags Assert-OpsTty Write-OpsStep',
    'Write-OpsPass Write-OpsFail Write-OpsWarn Write-OpsSkip Write-OpsSummary Complete-OpsRun',
    'Select-OpsMulti Resolve-OpsPick Select-OpsOne Resolve-OpsPickOne Invoke-OpsRun',
    'Set-OpsRunCommand Add-OpsResumeArg Write-OpsResume' -join ' ' -split ' '
  foreach ($fn in $fns) {
    $l = Find-LineNumber $lines ('^function ' + [regex]::Escape($fn) + ' ')
    Write-Verdict -Ok ($l -gt 0 -and $b -gt 0 -and $e -gt 0 -and $l -gt $b -and $l -lt $e) `
      -Name "$fn 定義在標記之間" -FailName "$fn 沒定義在 ops-lib 標記之間"
  }
  $libtxt = if ($b -gt 0 -and $e -ge $b) { $lines[($b - 1)..($e - 1)] -join "`n" } else { '' }
  # 逐步模式的停點由 ops-lib 自寫：區段內不得出現 Set-PSDebug、Read-Host、-Confirm（Invoke-OpsRun 的 ShouldProcess 屬 -WhatIf）
  foreach ($w in 'Set-PSDebug', 'Read-Host', '-Confirm') {
    Assert-NotContains "ops-lib 區段沒有 $w" $libtxt $w "ops-lib 區段不得出現 $w"
  }
  # 詞彙表屬各腳本自己的部分（翻譯時與子命令列一起改）：逐字複製的區段內不得出現任何標籤詞
  foreach ($w in '停機', '重啟', '覆寫', '刪資料', '斷線', '計費', '對外', '提權', '連網', '跨機') {
    Assert-NotContains "ops-lib 區段沒有標籤詞 $w" $libtxt $w "ops-lib 區段不得出現標籤詞 $w"
  }
  Assert-Contains 'ErrorActionPreference 設為 Stop' $sk '$ErrorActionPreference = ''Stop'''
  Assert-Contains '外部程式檢查 LASTEXITCODE' $sk 'LASTEXITCODE'
  Assert-Contains 'CmdletBinding 帶 SupportsShouldProcess' $sk '[CmdletBinding(SupportsShouldProcess)]'
  Assert-Contains '用 IsInputRedirected 偵測無終端機' $sk '[Console]::IsInputRedirected'
  Assert-NotContains '未用 Read-Host' $sk 'Read-Host' '不得用 Read-Host'
  $true
}

function Test-Doc {
  Write-Host '[DOC] 規則寫進文件'
  $skillMd = [IO.File]::ReadAllText((Join-Path $script:Dir 'SKILL.md'), [System.Text.Encoding]::UTF8)
  $doc = (Get-ChildItem -LiteralPath $script:Dir -Filter '*.md' | ForEach-Object {
      [IO.File]::ReadAllText($_.FullName, [System.Text.Encoding]::UTF8)
    }) -join "`n"
  Assert-Contains 'BOM 必要' $doc 'BOM'
  Assert-Contains '同時支援 5.1 與 7' $doc '5.1'
  Assert-Contains '確認自寫、預設 No' $doc '[y/N]'
  Assert-Contains '-WhatIf 走 SupportsShouldProcess' $doc 'SupportsShouldProcess'
  Assert-Contains 'Write-Host 允許與抑制理由' $doc 'SuppressMessage'
  Assert-Contains 'PSScriptAnalyzer' $doc 'PSAvoidUsingWriteHost'
  Assert-Contains 'LASTEXITCODE 檢查' $doc 'LASTEXITCODE'
  Assert-Contains 'IsInputRedirected' $doc 'IsInputRedirected'
  Assert-Contains '預設 No 的理由' $doc 'default No'
  Assert-Contains '內建確認按 Enter 即執行' $doc 'Enter'
  Assert-Contains '同時支援 PowerShell 7' $doc 'PowerShell 7'
  Assert-Contains 'SKILL.md 指向 POWERSHELL.md' $skillMd '(POWERSHELL.md)'
  Assert-Contains '單選走 Select-OpsOne' $doc 'Select-OpsOne'
  Assert-Contains '單選的無人值守走 Resolve-OpsPickOne' $doc 'Resolve-OpsPickOne'
  # 繼續指令（PR-OPS-14）：POWERSHELL.md 單獨斷言，英文詞
  $psdocPath = Join-Path $script:Dir 'POWERSHELL.md'
  $psdoc = [IO.File]::ReadAllText($psdocPath, [System.Text.Encoding]::UTF8)
  Assert-Contains 'POWERSHELL.md：每個步驟都必須可重跑' $psdoc 're-runnable'
  Assert-Contains 'POWERSHELL.md：步驟說明 1-3 行' $psdoc '1-3 lines'
  Assert-Contains 'POWERSHELL.md：寫明 Add-OpsResumeArg' $psdoc 'Add-OpsResumeArg'
  $skipline = @([IO.File]::ReadAllLines($psdocPath, [System.Text.Encoding]::UTF8) | Where-Object { $_.Contains('already done') }) | Select-Object -First 1
  Assert-Contains 'POWERSHELL.md：已完成就 Write-OpsSkip' ([string]$skipline) 'Write-OpsSkip'
  $n = @([IO.File]::ReadAllLines((Join-Path $script:Dir 'SKILL.md'), [System.Text.Encoding]::UTF8)).Count
  Write-Verdict -Ok ($n -le 150) -Name 'SKILL.md 不超過 150 行' -FailName 'SKILL.md 超過 150 行'
}

# ---------- 每個版本各跑一遍的組 ----------
function Test-ShellStatic {
  param([string]$Shell)
  Write-Host '[STATIC] 解析與 metadata'
  $env1 = @{ SKP = $script:Sk }
  $r = Invoke-SkeletonCommand -Shell $Shell -Env $env1 -Command '$t=$null;$e=$null;[void][System.Management.Automation.Language.Parser]::ParseFile($env:SKP,[ref]$t,[ref]$e); "errors=$($e.Count)"'
  Assert-Equal '語法解析器零錯誤' 'errors=0' $r.Output
  $r = Invoke-SkeletonCommand -Shell $Shell -Env $env1 -Command '$h=Get-Help $env:SKP; "syn=[$($h.Synopsis)]"; "ex=$(@($h.examples.example).Count)"; "desc=$(@($h.description).Count)"'
  $out = $r.Output
  if ($out.Contains('syn=[]')) { Write-Verdict $false 'Get-Help 讀得到 Synopsis' 'Get-Help 讀不到 Synopsis' }
  elseif ($out.Contains('syn=')) { Write-Verdict $true 'Get-Help 讀得到 Synopsis' }
  else { Write-Verdict $false 'Get-Help 讀得到 Synopsis' 'Get-Help 失敗' }
  Assert-NotContains 'Get-Help 有 Example' $out 'ex=0' 'Get-Help 沒有 Example'
  Assert-NotContains 'Get-Help 有 Description' $out 'desc=0' 'Get-Help 沒有 Description'
  $r = Invoke-SkeletonCommand -Shell $Shell -Env $env1 -Command '$c=Get-Command $env:SKP; ($c.Parameters["Command"].Attributes.Where({$_.TypeId.Name -eq "ValidateSetAttribute"}).ValidValues -join ","); "sp=$($c.ScriptBlock.Attributes.SupportsShouldProcess)"; "wi=$($c.Parameters.ContainsKey("WhatIf"))"'
  Assert-Contains 'ValidateSet 限定子命令為 hello' $r.Output 'hello'
  Assert-Contains '有 -WhatIf 參數' $r.Output 'wi=True'
}

function Test-Cli {
  param([string]$Shell)
  Write-Host '[CLI] 用法與結束碼'
  $ver = (Invoke-SkeletonCommand -Shell $Shell -Command '$PSVersionTable.PSVersion.Major').Output
  $r = Invoke-SkeletonCli -Shell $Shell
  Assert-Equal '無子命令且 stdin 重導回 2' 2 $r.ExitCode
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments '-Help'
  Assert-Equal '-Help 回 0' 0 $r.ExitCode
  Assert-Contains '-Help 印出說明' $r.Output 'hello'
  $help = $r.Output
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'bogus'
  Write-Verdict -Ok ($r.ExitCode -ne 0) -Name "未知子命令非 0（binder 擋下，退出碼 $($r.ExitCode)）" -FailName '未知子命令不該回 0'
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello'
  Assert-Equal 'hello 無 -Pick 且無終端機回 2' 2 $r.ExitCode
  Assert-Contains 'hello 無終端機時點名 -Pick' $r.Output '-Pick alpha,gamma'
  # -Step 沒有終端機：結束碼 2、點名拿掉 -Step、什麼都不做
  $nostep = New-TestPath "nostep-$ver"
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello', '-Pick', 'alpha', '-Step' -Env @{ HELLO_DIR = $nostep }
  Assert-Equal '-Step 無終端機回 2' 2 $r.ExitCode
  Assert-Contains '-Step 無終端機時點名 -Step' $r.Output '-Step'
  Write-Verdict -Ok (-not (Test-Path -LiteralPath $nostep)) -Name '-Step 無終端機什麼都不做' -FailName '-Step 無終端機不該建立目錄'
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments '-Step'
  Assert-Equal '只有 -Step 且無終端機回 2' 2 $r.ExitCode
  # -Help 只給操作者：維護者筆記（ops-lib 同步、測試接縫、BOM）留在 # 註解
  foreach ($w in 'ops-lib', '_LIB', 'BOM') {
    Assert-NotContains "-Help 沒有維護者筆記「$w」" $help $w "-Help 不該出現維護者筆記「$w」"
  }
  foreach ($v in ',', '', '1', 'Alpha', 'alph', 'alpha beta', 'alpha,x', 'alpha,,beta', 'alpha,', '*') {
    $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello', '-Pick', $v
    Assert-Equal "-Pick「$v」回 2" 2 $r.ExitCode
  }

  Write-Host '[CLI] hello、-WhatIf 與結果總表'
  $d = New-TestPath "p-$ver"
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello', '-Pick', 'alpha,gamma' -Env @{ HELLO_DIR = $d }
  Assert-Equal 'hello -Pick alpha,gamma 回 0' 0 $r.ExitCode
  Write-Verdict -Ok ((Test-Path -LiteralPath "$d\alpha") -and (Test-Path -LiteralPath "$d\gamma") -and -not (Test-Path -LiteralPath "$d\beta")) `
    -Name '恰建立 alpha、gamma' -FailName '建立的目錄不符'
  Assert-Contains '總表 pass 2' $r.Output 'pass 2'
  Assert-Contains '有 [PASS] 行' $r.Output '[PASS]'
  $dw = New-TestPath "w-$ver"
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello', '-Pick', 'beta', '-WhatIf' -Env @{ HELLO_DIR = $dw }
  Assert-Equal '-WhatIf 回 0' 0 $r.ExitCode
  Write-Verdict -Ok (-not (Test-Path -LiteralPath $dw)) -Name '-WhatIf 不做事' -FailName '-WhatIf 不該建立目錄'
  Assert-Contains '-WhatIf 仍印出將執行的指令' $r.Output '+ '
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello', '-Pick', 'beta' -Env @{ HELLO_DIR = $dw }
  Write-Verdict -Ok (Test-Path -LiteralPath "$dw\beta") -Name '成對對照：同一個 -Pick beta 真跑會建立 beta' -FailName '成對對照：真跑沒建立 beta'
  $afile = New-TestPath 'afile'
  [IO.File]::WriteAllText($afile, '')
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello', '-Pick', 'alpha' -Env @{ HELLO_DIR = "$afile\x" }
  Assert-Equal '建立失敗回 1' 1 $r.ExitCode
  Assert-Contains '失敗行 [FAIL]' $r.Output '[FAIL]'

  Write-Host '[CLI] 測試接縫 SKELETON_LIB 嚴格比對 "1"'
  $r = Invoke-SkeletonCli -Shell $Shell -Env @{ SKELETON_LIB = '1' }
  Assert-Equal 'LIB=1 直接執行回 0' 0 $r.ExitCode
  Assert-Equal 'LIB=1 直接執行不跑 main（無輸出）' '' $r.Output
  foreach ($v in '0', 'true', '1x') {
    $r = Invoke-SkeletonCli -Shell $Shell -Env @{ SKELETON_LIB = $v }
    Assert-Equal "LIB=「$v」照常跑 main（無子命令回 2）" 2 $r.ExitCode
  }
}

# ---------- 主流程 ----------
function Invoke-Main {
  # 平台檢查先於一切：非 Windows 不跑任何斷言、不起任何子行程
  if (-not (Test-WindowsHost)) {
    Write-Host '這支測試只在 Windows 跑（PowerShell 測試不跨系統）；非 Windows 不執行任何斷言。'
    return 2
  }
  $shells = [ordered]@{}
  $missing = @()
  foreach ($name in 'powershell.exe', 'pwsh') {
    $path = Find-Shell $name
    if ($path) { $shells[$name] = $path } else { $missing += $name }
  }
  if ($missing.Count -gt 0) {
    foreach ($m in $missing) { Write-Host "!! 找不到 $m：該版本沒有驗證，不算通過" }
    return 1
  }
  $script:Tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('skeleton-test-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $script:Tmp | Out-Null
  try {
    if (Test-StaticFile) {
      Test-Doc
      foreach ($name in $shells.Keys) {
        $shell = $shells[$name]
        Write-Host ''
        Write-Host "===== $name ====="
        $ver = (Invoke-SkeletonCommand -Shell $shell -Command '$PSVersionTable.PSVersion.Major').Output
        Write-Host "  （主版本 $ver）"
        Test-ShellStatic -Shell $shell
        Test-Cli -Shell $shell
      }
    }
  }
  finally {
    Remove-Item -LiteralPath $script:Tmp -Recurse -Force -ErrorAction SilentlyContinue
  }
  Write-Host ''
  Write-Host "總計：✓ $script:Pass  ✗ $script:Fail"
  if ($script:Fail -gt 0) { return 1 }
  0
}

exit (Invoke-Main)
