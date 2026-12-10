# ops-script PowerShell 骨架的回歸規格（只在 Windows 跑）。
# 執行：pwsh -NoProfile -File tests/scripts/test-ops-script-skeleton.ps1
# 三個接縫：STATIC（檔案本身的 byte／標記／解析／metadata）、CLI（skeleton.ps1 的結束碼／輸出／副作用）、
# LIB（SKELETON_LIB=1 dot-source 後呼叫共用函式）。
# Windows PowerShell 5.1（powershell.exe）與 PowerShell 7（pwsh）各以子行程跑一遍（SKELETON_TEST_SHELL 可只選一個）；缺要驗的版本就點名並以結束碼 1 結束。
# 結束碼：0 全過、1 有斷言失敗或缺版本、2 不是 Windows（不跑任何斷言）。
#
# 測試專用環境變數（只會讓結果往失敗方向走，用來驗證測試自己的分支；不屬於 skeleton.ps1）：
#   SKELETON_TEST_HIDE=powershell.exe,pwsh  讓探測把列出的 PowerShell 當作找不到（驗缺版本的結束碼 1）
#   SKELETON_TEST_FAKE_OS=linux             讓平台檢查當作非 Windows（驗結束碼 2）；值為 windows 才視為 Windows
# 版本選擇（CI 用來把兩版拆成平行 job）：
#   SKELETON_TEST_SHELL=pwsh|powershell.exe 只驗這一個版本；不設就兩版都驗；其他值以結束碼 1 結束
#
# 輔助函式（後續各組沿用，介面要穩）：
#   Write-Verdict -Ok <bool> -Name <str> [-FailName <str>]   印 ✓／✗ 並計數（對應舊 verdict）
#   Assert-Equal -Name -Want -Got                            字串全等（對應舊 expect）
#   Assert-Contains / Assert-NotContains -Name -Haystack -Needle [-FailName]（對應舊 contains／case）
#   Invoke-SkeletonCli     -Shell -Arguments [-StdIn] [-Env] [-Redirect]  子行程跑 skeleton.ps1
#   Invoke-SkeletonLib     -Shell -Snippet   [-StdIn] [-Env] [-HostFile] [-Cwd]  SKELETON_LIB=1 dot-source 後跑片段
#   Invoke-SkeletonCommand -Shell -Command   [-StdIn] [-Env] [-Cwd]       子行程跑任意 -EncodedCommand
#   回傳 { ExitCode; Output（stdout+stderr、去 \r 與尾端空白、去 CLIXML）; Stdout; Stderr; Host; HostRaw }
#   stdin 一律由檔外字串餵入（只放 ASCII）；空字串＝空 stdin（不是終端機）。
#   Host：-HostFile 時，片段內 Write-Host 被覆寫成 UTF-8 寫檔，這裡拿到畫面（中文不經管線）；HostRaw 不去尾端空白（提示尾巴的空白要比對時用）。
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
$script:ScrubbedEnv = 'SKELETON_LIB', 'HELLO_DIR', 'SK', 'SNIP', 'SKP', 'HF', 'SKELETON_TEST_HIDE', 'SKELETON_TEST_FAKE_OS', 'SKELETON_TEST_SHELL'

function Invoke-Child {
  param([string]$Shell, [string[]]$ArgList, [string]$StdIn = '', [hashtable]$Env = @{}, [string]$Cwd = '')
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $Shell
  $psi.Arguments = ($ArgList | ForEach-Object { ConvertTo-WinArg $_ }) -join ' '
  $psi.UseShellExecute = $false
  if ($Cwd) { $psi.WorkingDirectory = $Cwd }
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
    HostRaw  = ''
  }
}

function Invoke-SkeletonCommand {
  param([string]$Shell, [string]$Command, [string]$StdIn = '', [hashtable]$Env = @{}, [string]$Cwd = '')
  $body = "[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new(`$false); $Command"
  $encoded = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($body))
  Invoke-Child -Shell $Shell -StdIn $StdIn -Env $Env -Cwd $Cwd `
    -ArgList @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $encoded)
}

# 覆寫 Write-Host：畫面以 UTF-8 追加進 $env:HF，中文不經管線
# 有 -ForegroundColor 時把那段記成 <色名>文字</>，測試才看得到哪段拿到哪個顏色。
$script:HostOverride = 'function Write-Host { param($Object, [switch]$NoNewline, $ForegroundColor) $o = if ($ForegroundColor) { "<$ForegroundColor>$Object</>" } else { "$Object" }; $t = if ($NoNewline) { $o } else { "$o`n" }; [IO.File]::AppendAllText($env:HF, $t, [Text.UTF8Encoding]::new($false)) }; '

function Invoke-SkeletonLib {
  param([string]$Shell, [string]$Snippet, [string]$StdIn = '', [hashtable]$Env = @{}, [switch]$HostFile, [string]$Cwd = '')
  $e = @{} + $Env
  $e['SKELETON_LIB'] = '1'
  $e['SK'] = $script:Sk
  $e['SNIP'] = if ($HostFile) { $script:HostOverride + $Snippet } else { $Snippet }
  $hf = $null
  if ($HostFile) {
    $hf = Join-Path $script:Tmp ('host-' + [guid]::NewGuid().ToString('N') + '.txt')
    $e['HF'] = $hf
  }
  $r = Invoke-SkeletonCommand -Shell $Shell -Command '. $env:SK; Invoke-Expression $env:SNIP' -StdIn $StdIn -Env $e -Cwd $Cwd
  if ($hf -and (Test-Path -LiteralPath $hf)) {
    $raw = [IO.File]::ReadAllText($hf, [System.Text.Encoding]::UTF8).Replace("`r", '')
    $r.HostRaw = $raw
    $r.Host = $raw.TrimEnd()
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
  $b = Find-LineNumber $lines '^# ---- BEGIN ops-lib v16 ----'
  $e = Find-LineNumber $lines '^# ---- END ops-lib ----'
  Write-Verdict -Ok ($b -gt 0 -and $e -gt 0 -and $b -lt $e) -Name 'BEGIN v16 在 END 之前' -FailName 'ops-lib 標記缺漏或順序錯'
  $fns = 'Test-OpsTty Test-OpsColor Stop-OpsScript Confirm-Ops Confirm-OpsChange Assert-OpsTty Write-OpsStep',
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
  # 標籤屬各腳本自己的子命令表：逐字複製的區段內不得出現任何常見標籤詞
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
  # 繼續指令與提問（PR-OPS-14、95）：共用規則只在 SKILL.md 寫一次，POWERSHELL.md 指過去並以函式對照表翻譯
  $psdocPath = Join-Path $script:Dir 'POWERSHELL.md'
  $psdoc = [IO.File]::ReadAllText($psdocPath, [System.Text.Encoding]::UTF8)
  Assert-Contains 'POWERSHELL.md 指向 SKILL.md' $psdoc '(SKILL.md)'
  Assert-Contains 'SKILL.md：每個步驟都必須可重跑' $skillMd 'Every step must be rerunnable'
  Assert-Contains 'SKILL.md：步驟說明 1–3 行' $skillMd '1–3 lines'
  Assert-Contains 'SKILL.md：已完成就 skip' $skillMd 'calls `skip` when the work is already done'
  Assert-Contains 'SKILL.md：提問先講原因' $skillMd 'Reason first, then the ask'
  Assert-Contains 'POWERSHELL.md：寫明 Add-OpsResumeArg' $psdoc 'Add-OpsResumeArg'
  Assert-Contains 'POWERSHELL.md：對照表 skip 對應 Write-OpsSkip' $psdoc '`Write-OpsSkip`'
  Assert-Contains 'POWERSHELL.md：自由值走 Read-OpsValue' $psdoc 'Read-OpsValue'
  Assert-Contains 'POWERSHELL.md：檢查區塊收 $args[0]' $psdoc '`$args[0]`'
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
  $pv = @{ HELLO_DIR = (New-TestPath "pv-$ver") }
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello' -Env $pv
  Assert-Equal 'hello 無 -Pick 且無終端機回 2' 2 $r.ExitCode
  Assert-Contains 'hello 無終端機時點名 -Pick' $r.Output '-Pick alpha,gamma'
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello', '-Pick', 'alpha'
  Assert-Equal '沒 -Dir 沒 HELLO_DIR 沒終端機：結束碼 2' 2 $r.ExitCode
  # CLI 輸出經主控台編碼，CI 上中文會變亂碼：只比對 ASCII 的旗標名
  Assert-Contains '沒 -Dir 時點名 -Dir' $r.Output '-Dir'
  $df = New-TestPath "dir-flag-$ver"
  $de = New-TestPath "dir-env-$ver"
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello', '-Dir', $df, '-Pick', 'alpha' -Env @{ HELLO_DIR = $de }
  Assert-Equal 'hello -Dir 回 0' 0 $r.ExitCode
  Write-Verdict -Ok ((Test-Path -LiteralPath "$df\alpha") -and -not (Test-Path -LiteralPath $de)) -Name '-Dir 優先於 HELLO_DIR' -FailName '-Dir 沒被採用'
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
    $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello', '-Pick', $v -Env $pv
    Assert-Equal "-Pick「$v」回 2" 2 $r.ExitCode
    Assert-NotContains "-Pick「$v」不是因為缺 -Dir 才回 2" $r.Output '改用 -Dir' "-Pick「$v」被 -Dir 檢查先擋下"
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

# ---------- LIB 組的輔助 ----------
# 子字串出現次數
function Get-Count {
  param([string]$Text, [string]$Needle)
  [regex]::Matches($Text, [regex]::Escape($Needle)).Count
}
# 含子字串的行（以換行串接）
function Get-LinesWith {
  param([string]$Text, [string]$Needle)
  (@($Text -split "`n" | Where-Object { $_.Contains($Needle) })) -join "`n"
}
# 含子字串的行數
function Get-LineCount {
  param([string]$Text, [string]$Needle)
  @($Text -split "`n" | Where-Object { $_.Contains($Needle) }).Count
}

# 逐步模式：StepMode 開、終端機為真、無色；畫面走 .Host（對應舊 step_run）
# -NoStepMode 只開終端機、不開逐步（對應舊 host_rc）
function Invoke-StepLib {
  param([string]$Shell, [string]$Snippet, [string]$StdIn = '', [hashtable]$Env = @{}, [switch]$NoStepMode)
  $e = @{} + $Env
  $e['NO_COLOR'] = '1'
  $pre = 'function Test-OpsTty { $true }; '
  if (-not $NoStepMode) { $pre += '$script:StepMode = $true; ' }
  Invoke-SkeletonLib -Shell $Shell -Snippet ($pre + $Snippet) -StdIn $StdIn -Env $e -HostFile
}

# 取片段輸出裡最後一個 RESULT=… 之後的文字（挑選器的結果走管線）
function Get-PickResult {
  param($Run)
  $m = [regex]::Matches($Run.Output, 'RESULT=([^\n]*)')
  if ($m.Count -gt 0) { $m[$m.Count - 1].Groups[1].Value.Trim() } else { '' }
}
function Invoke-PickMulti {
  param([string]$Shell, [string]$StdIn, [int]$N = 7, [string]$Cwd = '')
  $items = (1..$N | ForEach-Object { "'item$_'" }) -join ','
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn $StdIn -Cwd $Cwd -HostFile `
    -Snippet ('"RESULT=" + ((@(Select-OpsMulti -Title T -Items ' + $items + ')) -join ",")')
  Get-PickResult $r
}
function Invoke-PickOne {
  param([string]$Shell, [string]$StdIn)
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn $StdIn -HostFile `
    -Snippet '"RESULT=" + ((@(Select-OpsOne -Title T -Items "item1","item2","item3")) -join ",")'
  Get-PickResult $r
}

# ---------- LIB 組：基礎函式、逐步模式、繼續指令 ----------
function Test-LibCore {
  param([string]$Shell, [string]$Ver)
  $afile = New-TestPath 'afile'
  if (-not (Test-Path -LiteralPath $afile)) { [IO.File]::WriteAllText($afile, '') }

  Write-Host '[LIB] dot-source 護欄'
  $r = Invoke-SkeletonCommand -Shell $Shell -Env @{ SK = $script:Sk } `
    -Command '. $env:SK; "after=$(Get-Command Confirm-Ops -ErrorAction SilentlyContinue | Measure-Object | % Count)"'
  Assert-Contains '未設接縫的 dot-source 被擋（函式沒載入）' $r.Output 'after=0'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet '"defined=$((Get-Command Confirm-Ops).Name)"'
  Assert-Equal 'LIB=1 載入函式且不跑 main' 'defined=Confirm-Ops' $r.Output

  Write-Host '[LIB] Stop-OpsScript'
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Snippet 'Stop-OpsScript -Code 1 -Title "TITLE" -Fix "FIX1","FIX2"'
  $out = $r.Host
  Assert-Equal '結束碼 1' 1 (Invoke-SkeletonLib -Shell $Shell -Snippet 'Stop-OpsScript -Code 1 -Title "T"').ExitCode
  Assert-Equal '結束碼 2' 2 (Invoke-SkeletonLib -Shell $Shell -Snippet 'Stop-OpsScript -Code 2 -Title "T"').ExitCode
  Assert-Contains '標題行' $out '✗ TITLE'
  Assert-Contains '修法縮排四格' $out '    FIX1'
  Assert-Contains '第二行修法' $out '    FIX2'

  Write-Host '[LIB] Confirm-Ops'
  $go = 'if (Confirm-Ops "go") { exit 0 } else { exit 1 }'
  foreach ($a in 'y', 'Y', 'yes', 'YES') {
    Assert-Equal "輸入 $a 為真" 0 (Invoke-SkeletonLib -Shell $Shell -Snippet $go -StdIn "$a`n").ExitCode
  }
  foreach ($a in 'n', '', 'maybe') {
    Assert-Equal "輸入「$a」為假（預設 No）" 1 (Invoke-SkeletonLib -Shell $Shell -Snippet $go -StdIn "$a`n").ExitCode
  }
  Assert-Equal 'EOF 為假' 1 (Invoke-SkeletonLib -Shell $Shell -Snippet $go).ExitCode
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet 'Confirm-Ops "go" | Out-Null' -StdIn "n`n"
  Assert-Contains '提示含 [y/N]' $r.Output '[y/N]'

  Write-Host '[LIB] Assert-OpsTty 與 Test-OpsColor'
  Assert-Equal 'stdin 非終端機回 2' 2 (Invoke-SkeletonLib -Shell $Shell -Snippet 'Assert-OpsTty').ExitCode
  $col = {
    param($NoColor, $Term, $Tty)
    $sn = 'function Test-OpsTty { @TTY@ }; "color=$(Test-OpsColor)"'.Replace('@TTY@', $Tty)
    (Invoke-SkeletonLib -Shell $Shell -Snippet $sn -Env @{ NO_COLOR = $NoColor; TERM = $Term }).Output
  }
  Assert-Equal '條件全成立時開色' 'color=True' (& $col '' 'xterm' '$true')
  Assert-Equal 'NO_COLOR 非空關閉' 'color=False' (& $col '1' 'xterm' '$true')
  Assert-Equal 'TERM=dumb 關閉' 'color=False' (& $col '' 'dumb' '$true')
  Assert-Equal 'stdout 非終端機關閉' 'color=False' (& $col '' 'xterm' '$false')

  Write-Host '[LIB v16] 語意色：只給標籤上色（PR-OPS-97）'
  $tint = @{ NO_COLOR = ''; TERM = 'xterm' }
  $on = 'function Test-OpsTty { param($Stream) $true }; '
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Env $tint -Snippet ($on + 'Write-OpsPass 服務已啟動; Write-OpsWarn 磁碟剩一成; Write-OpsFail 連線逾時; Write-OpsSkip 已存在')
  Assert-Contains '[PASS] 只有標籤是綠色' $r.Host '<Green>[PASS]</> 服務已啟動'
  Assert-Contains '[WARN] 只有標籤是黃色' $r.Host '<Yellow>[WARN]</> 磁碟剩一成'
  Assert-Contains '[FAIL] 只有標籤是紅色' $r.Host '<Red>[FAIL]</> 連線逾時'
  Assert-Contains '[SKIP] 不上色' $r.Host "`n[SKIP] 已存在"
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Env $tint -Snippet ($on + 'Write-OpsWarn w; Write-OpsFail f; Write-OpsSummary')
  Assert-Contains '總計行不上色' $r.Host "`n總計：pass 0  fail 1  warn 1  skip 0`n"
  Assert-Contains '總表重列的標籤上色' $r.Host "  <Yellow>[WARN]</> w`n  <Red>[FAIL]</> f"

  Write-Host '[LIB v16] 等待記號：每個讀輸入的行以 ? 開頭（PR-OPS-98）'
  $q = '<Cyan>?</> '
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Env $tint -StdIn "n`n" -Snippet ($on + 'Confirm-Ops "停止 web 服務？" | Out-Null')
  Assert-Equal 'Confirm-Ops 以青色 ? 開頭' "$($q)停止 web 服務？ [y/N] " $r.HostRaw
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Env $tint -StdIn "x`n" -Snippet ($on + 'Read-OpsValue -Flag -Dir -Prompt 要建在哪？ | Out-Null')
  Assert-Contains 'Read-OpsValue 以青色 ? 開頭' $r.HostRaw "$($q)要建在哪？ "
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Env $tint -StdIn "q`n" -Snippet ($on + 'Select-OpsMulti -Title 挑哪些？ -Items a,b | Out-Null')
  Assert-Contains 'Select-OpsMulti 的問句行以青色 ? 開頭' $r.HostRaw "$($q)挑哪些？（例："
  Assert-NotContains '輸入編號行不加 ?' $r.HostRaw "$($q)輸入編號"
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Env $tint -StdIn "q`n" -Snippet ($on + 'Select-OpsOne -Title 挑一個？ -Items a,b | Out-Null')
  Assert-Contains 'Select-OpsOne 的問句行以青色 ? 開頭' $r.HostRaw "$($q)挑一個？（q 取消）"
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Env $tint -StdIn "`n" -Snippet ($on + '$script:StepMode = $true; Write-OpsStep 建立目錄')
  Assert-Contains '逐步模式的停點以青色 ? 開頭' $r.HostRaw "$($q)Enter 執行這一步"
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -StdIn "n`n" -Snippet 'Confirm-Ops "停止？" | Out-Null'
  Assert-Equal '無色時 ? 照樣印' '? 停止？ [y/N] ' $r.HostRaw

  Write-Host '[LIB] step 與結果計數'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet 'Write-OpsStep PREP'
  Assert-Contains 'step 印 == 標題' $r.Output '== PREP'
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Snippet 'Write-OpsPass A; Write-OpsFail B; Write-OpsWarn C; Write-OpsSkip D; Write-OpsSummary'
  $out = $r.Host
  Assert-Contains 'pass 行' $out '[PASS] A'
  Assert-Contains 'fail 行' $out '[FAIL] B'
  Assert-Contains 'warn 行' $out '[WARN] C'
  Assert-Contains 'skip 行' $out '[SKIP] D'
  Assert-Contains '總表計數' $out 'pass 1  fail 1  warn 1  skip 1'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet 'Write-OpsSummary'
  Assert-Contains '起始計數皆為 0' $r.Output 'pass 0  fail 0  warn 0  skip 0'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet 'Write-OpsPass a; Write-OpsFail BROKEN; Write-OpsWarn note; Write-OpsSummary'
  Assert-Equal '總表重列 fail（原行加重列共兩次）' 2 (Get-LineCount $r.Output 'BROKEN')
  Assert-Equal '無 fail 時 Complete 回 0' 0 (Invoke-SkeletonLib -Shell $Shell -Snippet 'Write-OpsPass a; Complete-OpsRun').ExitCode
  Assert-Equal 'warn／skip 不影響 Complete 回 0' 0 (Invoke-SkeletonLib -Shell $Shell -Snippet 'Write-OpsPass a; Write-OpsWarn b; Write-OpsSkip c; Complete-OpsRun').ExitCode
  Assert-Equal '有 fail 時 Complete 回 1' 1 (Invoke-SkeletonLib -Shell $Shell -Snippet 'Write-OpsFail b; Complete-OpsRun').ExitCode
  Assert-Equal '零筆結果 Complete 回 0' 0 (Invoke-SkeletonLib -Shell $Shell -Snippet 'Complete-OpsRun').ExitCode

  Write-Host '[STATIC] 停點不走 ShouldProcess／Confirm（AST 取 Write-OpsStep 本體）'
  $r = Invoke-SkeletonCommand -Shell $Shell -Env @{ SKP = $script:Sk } -Command '$t=$null;$e=$null;$a=[System.Management.Automation.Language.Parser]::ParseFile($env:SKP,[ref]$t,[ref]$e);$f=$a.Find({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq "Write-OpsStep"},$true); if ($f) { "found"; $x=$f.Extent.Text; foreach ($w in "ShouldProcess","Confirm","Read-Host") { "$w=$($x.Contains($w))" } }'
  Assert-Contains '找到 Write-OpsStep' $r.Output 'found'
  foreach ($w in 'ShouldProcess', 'Confirm', 'Read-Host') {
    Assert-Contains "Write-OpsStep 本體不含 $w" $r.Output "$w=False"
  }

  Write-Host '[LIB v8] 逐步模式：Write-OpsStep 的停點'
  $r = Invoke-StepLib -Shell $Shell -StdIn "`n" -Snippet 'Write-OpsStep FIRST "note one" "note two"'
  $h = $r.Host
  Assert-Equal 'Enter 執行這一步、結束碼 0' 0 $r.ExitCode
  Assert-Contains '標題帶流水號' $h '== 步驟 1：FIRST'
  Assert-Contains '印第一行說明' $h 'note one'
  Assert-Contains '印第二行說明' $h 'note two'
  Assert-Equal '開跑前不印總覽：第一行就是第一步的標題' '== 步驟 1：FIRST' (($h -split "`n")[0])
  $r = Invoke-StepLib -Shell $Shell -StdIn "`n`n" -Snippet 'Write-OpsStep FIRST "n1"; Write-OpsStep SECOND "n2"'
  Assert-Equal '兩步各停一次、結束碼 0' 0 $r.ExitCode
  Assert-Contains '第二步流水號 2' $r.Host '== 步驟 2：SECOND'
  $r = Invoke-StepLib -Shell $Shell -StdIn "a`n" -Snippet 'Write-OpsStep A "na"; Write-OpsStep B "nb"; Write-OpsStep C "nc"'
  Assert-Equal 'a 之後不再讀輸入（讀了會遇到 EOF 而結束碼 1）' 0 $r.ExitCode
  Assert-Contains 'a 之後仍印標題' $r.Host '== 步驟 3：C'
  Assert-Contains 'a 之後仍印說明' $r.Host 'nc'
  $r = Invoke-StepLib -Shell $Shell -StdIn "q`n" -Snippet 'Write-OpsStep A "na"; Write-OpsPass RAN-A'
  Assert-Equal 'q 結束碼 1' 1 $r.ExitCode
  Assert-Contains 'q 先印總表' $r.Host '總計：pass 0  fail 0  warn 0  skip 0'
  Assert-Contains 'q 點名停在哪一步之前' $r.Host '停在步驟 1：A 之前'
  Assert-NotContains 'q 之後這一步沒有執行' $r.Host 'RAN-A' 'q 之後不該再執行這一步'
  $r = Invoke-StepLib -Shell $Shell -Snippet 'Write-OpsStep A "na"; Write-OpsPass RAN-A'
  Assert-Equal '輸入結束等同 q：結束碼 1' 1 $r.ExitCode
  Assert-Contains '輸入結束也點名停在哪一步之前' $r.Host '停在步驟 1：A 之前'
  $r = Invoke-StepLib -Shell $Shell -StdIn "y`ns`nx`n`n" -Snippet 'Write-OpsStep A "na"'
  Assert-Equal '無效輸入（含 y、s）重問後 Enter 結束碼 0' 0 $r.ExitCode
  Assert-Equal '共問四次（沒有跳過選項）' 4 (Get-Count $r.Host 'q 離開')
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -StdIn "SENTINEL`n" -Env @{ NO_COLOR = '1' } `
    -Snippet 'Write-OpsStep T "note"; Write-OpsPass x; "left=" + [Console]::In.ReadLine()'
  Assert-Equal '不帶 -Step：結束碼 0' 0 $r.ExitCode
  Assert-Contains '不帶 -Step：照舊印 == 標題' $r.Host '== T'
  Assert-Contains '不帶 -Step：不讀輸入' $r.Output 'left=SENTINEL'
  Assert-NotContains '不帶 -Step 不印說明行' $r.Host 'note' '不帶 -Step 不該印說明行'
  Assert-NotContains '不帶 -Step 標題沒有流水號' $r.Host '步驟' '不帶 -Step 標題不該有流水號'

  Write-Host '[LIB v8] 停點與確認、-WhatIf 互相獨立'
  $sn = 'function Test-OpsTty { $true }; $script:StepMode = $true; Write-OpsStep A; if (Confirm-Ops go) { exit 0 } else { exit 1 }'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet $sn -StdIn "y`n`ny`n" -Env @{ NO_COLOR = '1' }
  Assert-Equal '停點輸入 y 不算確認、Enter 後另一次 y 才確認' 0 $r.ExitCode
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet $sn -StdIn "y`n`n`n" -Env @{ NO_COLOR = '1' }
  Assert-Equal 'Enter 不能代替確認的 y' 1 $r.ExitCode
  $dwi = New-TestPath "whatif-step-$Ver"
  $r = Invoke-StepLib -Shell $Shell -StdIn "a`n" -Env @{ HELLO_DIR = $dwi } `
    -Snippet 'function T { [CmdletBinding(SupportsShouldProcess)] param(); $script:Cmdlet = $PSCmdlet; $script:HasPick = $true; $script:BoundPick = "beta"; Invoke-Hello }; T -WhatIf'
  Assert-Equal '-Step 加 -WhatIf：結束碼 0' 0 $r.ExitCode
  Assert-Contains '-Step 加 -WhatIf：停點照走' $r.Host '== 步驟 1：'
  Assert-Contains '-Step 加 -WhatIf：仍印將執行的指令' $r.Host '+ mkdir'
  Write-Verdict -Ok (-not (Test-Path -LiteralPath $dwi)) -Name '-Step 加 -WhatIf 不建立目錄' -FailName '-Step 加 -WhatIf 不該建立目錄'

  Write-Host '[LIB v8] hello 的步驟帶說明行，用 -Step 跑完'
  $dst = New-TestPath "hello-step-$Ver"
  $r = Invoke-StepLib -Shell $Shell -StdIn "a`n" -Env @{ HELLO_DIR = $dst } `
    -Snippet '$script:HasPick = $true; $script:BoundPick = "alpha,gamma"; Invoke-Hello'
  Assert-Equal 'hello -Step 跑完結束碼 0' 0 $r.ExitCode
  Write-Verdict -Ok ((Test-Path -LiteralPath "$dst\alpha") -and (Test-Path -LiteralPath "$dst\gamma")) -Name 'hello -Step 建立 alpha、gamma' -FailName 'hello -Step 沒建立目錄'
  $l2 = [string](($r.Host -split "`n") | Select-Object -Skip 1 -First 1)
  $bad = $l2.StartsWith('+ ') -or $l2.StartsWith('[') -or $l2 -eq ''
  Write-Verdict -Ok (-not $bad) -Name 'hello 的步驟標題後有說明行' -FailName 'hello 的步驟沒有說明行'

  Write-Host '[LIB v8] 選單的等價指令帶 -Step'
  $r = Invoke-StepLib -Shell $Shell -StdIn "1`n" -Snippet 'function Invoke-OpsCommand { param($Name) }; Invoke-OpsMenu'
  Assert-Contains '-Step 選單的等價指令' $r.Host '-> skeleton.ps1 hello -Step'
  $r = Invoke-StepLib -Shell $Shell -StdIn "1`n" -Snippet '$script:StepMode = $false; function Invoke-OpsCommand { param($Name) }; Invoke-OpsMenu'
  Assert-Contains '不帶 -Step 的等價指令照舊' $r.Host '-> skeleton.ps1 hello'
  Assert-NotContains '不帶 -Step 的等價指令沒有 -Step' $r.Host '-Step' '不帶 -Step 的等價指令不該有 -Step'
  $r = Invoke-StepLib -Shell $Shell -StdIn "q`n" -Snippet 'Invoke-Main'
  Assert-Equal '只有 -Step、有終端機：進選單，q 取消回 1' 1 $r.ExitCode
  Assert-Contains '只有 -Step 進了選單' $r.Host '要做什麼？'

  Write-Host '[LIB v8] 繼續指令：q／EOF、任何模式的 fail 會印，正常做完不印'
  $rcSet = 'Set-OpsRunCommand -Script skeleton.ps1 -Name hello -Bound ([ordered]@{Pick="alpha"; Step=[switch]$true}); '
  $resume = '-> skeleton.ps1 hello -Pick alpha -Step'
  $r = Invoke-StepLib -Shell $Shell -StdIn "q`n" -Snippet ($rcSet + 'Write-OpsStep A "na"')
  Assert-Equal 'q：結束碼 1' 1 $r.ExitCode
  Assert-Contains 'q 印繼續指令' $r.Host $resume
  Assert-Equal 'q 的繼續指令恰好一行' 1 (Get-LineCount $r.Host '-> skeleton.ps1')
  $r = Invoke-StepLib -Shell $Shell -Snippet ($rcSet + 'Write-OpsStep A "na"')
  Assert-Contains '輸入結束也印繼續指令' $r.Host $resume
  $r = Invoke-StepLib -Shell $Shell -StdIn "q`n" -Snippet 'Write-OpsStep A "na"'
  Assert-Equal '沒記過指令的 q 仍結束碼 1' 1 $r.ExitCode
  Assert-NotContains '沒記過指令不印繼續指令' $r.Host '->' '沒記過指令不該印繼續指令'
  $r = Invoke-StepLib -Shell $Shell -NoStepMode -Snippet ($rcSet + 'Write-OpsFail x; Complete-OpsRun')
  Assert-Equal '不帶 -Step 有 fail：結束碼 1' 1 $r.ExitCode
  Assert-Contains '不帶 -Step 有 fail 也印繼續指令' $r.Host $resume
  $r = Invoke-StepLib -Shell $Shell -NoStepMode -Snippet 'Write-OpsFail x; Complete-OpsRun'
  Assert-Equal '沒記過指令有 fail：結束碼 1' 1 $r.ExitCode
  Assert-NotContains '沒記過指令有 fail 不印 ->' $r.Host '->' '沒記過指令有 fail 不該印 ->'
  $r = Invoke-StepLib -Shell $Shell -NoStepMode -Snippet ($rcSet + 'Write-OpsPass a; Complete-OpsRun')
  Assert-Equal '只有 pass：結束碼 0' 0 $r.ExitCode
  Assert-NotContains '正常做完不印繼續指令' $r.Host '->' '正常做完不該印繼續指令'
  $r = Invoke-StepLib -Shell $Shell -NoStepMode -Snippet ($rcSet + 'Write-OpsWarn w; Write-OpsSkip s; Complete-OpsRun')
  Assert-Equal '只有 warn／skip：結束碼 0' 0 $r.ExitCode
  Assert-NotContains 'warn／skip 不印繼續指令' $r.Host '->' 'warn／skip 不該印繼續指令'

  Write-Host '[LIB v8] 繼續指令的寫法'
  $resumeOf = {
    param($Bound, $Extra = '')
    (Invoke-StepLib -Shell $Shell -NoStepMode -Snippet ("Set-OpsRunCommand -Script s.ps1 -Name hello -Bound ([ordered]@{$Bound}); $Extra Write-OpsResume")).Host
  }
  Assert-Equal '陣列以逗號接、switch 只印名稱' '-> s.ps1 hello -Pick alpha,gamma -Step -WhatIf' (& $resumeOf 'Pick=@("alpha","gamma"); Step=[switch]$true; WhatIf=[switch]$true')
  Assert-Equal 'false 的 switch 不印' '-> s.ps1 hello' (& $resumeOf 'Step=[switch]$false')
  Assert-Equal '含空白的值加引號' "-> s.ps1 hello -Pick 'a b'" (& $resumeOf 'Pick="a b"')
  Assert-NotContains '原參數沒有 -Yes 就不加' (& $resumeOf 'Pick="alpha"') '-Yes' '原參數沒有 -Yes 不該自動加'
  Assert-Equal '原參數有 -Yes 就照原樣' '-> s.ps1 hello -Yes -Pick alpha' (& $resumeOf 'Yes=[switch]$true; Pick="alpha"')
  Assert-Equal '補登的參數接在原參數之後' '-> s.ps1 hello -Step -Pick alpha,gamma' (& $resumeOf 'Step=[switch]$true' 'Add-OpsResumeArg -Flag -Pick -Value alpha,gamma;')
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet 'Set-OpsRunCommand -Script s.ps1 -Name hello -Bound ([ordered]@{}); $o = @(Write-OpsResume); "n=$($o.Count)"'
  Assert-Contains '繼續指令不進成功輸出串流' $r.Output 'n=0'

  Write-Host '[LIB v8] hello 互動挑選後補登 -Pick，照繼續指令重跑不再進多選器'
  $dbad = "$afile\x"
  $r = Invoke-StepLib -Shell $Shell -NoStepMode -Env @{ HELLO_DIR = $dbad } `
    -Snippet 'function Select-OpsMulti { param($Checked, $Title, $Items) 1; 3 }; Set-OpsRunCommand -Script skeleton.ps1 -Name hello -Bound ([ordered]@{}); Invoke-Hello'
  Assert-Equal '互動挑選建立失敗回 1' 1 $r.ExitCode
  Assert-Contains '互動挑選補登 -Pick' $r.Host '-> skeleton.ps1 hello -Pick alpha,gamma'
  $drr = New-TestPath "resume-$Ver"
  $r = Invoke-StepLib -Shell $Shell -NoStepMode -Env @{ HELLO_DIR = $drr } `
    -Snippet '$script:HasPick = $true; $script:BoundPick = "alpha,gamma"; function Select-OpsMulti { throw "multi" }; Set-OpsRunCommand -Script skeleton.ps1 -Name hello -Bound ([ordered]@{Pick="alpha,gamma"}); Invoke-Hello'
  Assert-Equal '照繼續指令重跑不進多選器、結束碼 0' 0 $r.ExitCode
  Assert-Contains '重跑建立兩個目錄' $r.Host 'pass 2'
  $r = Invoke-StepLib -Shell $Shell -NoStepMode -Env @{ HELLO_DIR = $dbad } `
    -Snippet '$script:HasPick = $true; $script:BoundPick = "alpha,gamma"; Set-OpsRunCommand -Script skeleton.ps1 -Name hello -Bound ([ordered]@{Pick="alpha,gamma"}); Invoke-Hello'
  Assert-Equal '本來就帶 -Pick：繼續指令只有一個 -Pick' 1 (Get-Count (Get-LinesWith $r.Host '-> ') '-Pick')

  Write-Host '[LIB v13] hello 的多選器預設勾選已存在的目錄'
  $dd = New-TestPath "default-$Ver"
  New-Item -ItemType Directory -Path (Join-Path $dd 'gamma') -Force | Out-Null
  $r = Invoke-StepLib -Shell $Shell -NoStepMode -StdIn "`n" -Env @{ HELLO_DIR = $dd } `
    -Snippet 'Set-OpsRunCommand -Script skeleton.ps1 -Name hello -Bound ([ordered]@{}); Invoke-Hello'
  Assert-Contains '已存在的 gamma 畫成 [x]' $r.Host '3) [x] gamma'
  Assert-Contains '不存在的 alpha 畫成 [ ]' $r.Host '1) [ ] alpha'
  Assert-Contains '直接 Enter 選定預設的 gamma' $r.Host '總計：pass 1'
  $r = Invoke-StepLib -Shell $Shell -NoStepMode -StdIn "`n" -Env @{ HELLO_DIR = $dd } `
    -Snippet 'function Complete-OpsRun { Write-OpsResume; exit 0 }; Set-OpsRunCommand -Script skeleton.ps1 -Name hello -Bound ([ordered]@{WhatIf=[switch]$true}); Invoke-Hello'
  Assert-Contains '直接 Enter 選定預設，照常補登 -Pick' $r.Host '-Pick gamma'

  Write-Host '[LIB v15] 逐步模式先停點後提問：q 時還沒問，不補登'
  $r = Invoke-StepLib -Shell $Shell -StdIn "q`n" -Env @{ HELLO_DIR = $dd } `
    -Snippet 'Set-OpsRunCommand -Script skeleton.ps1 -Name hello -Bound ([ordered]@{Step=[switch]$true}); Invoke-Hello'
  Assert-Equal '停點 q：結束碼 1' 1 $r.ExitCode
  Assert-NotContains '停點 q 的繼續指令沒有 -Pick' $r.Host '-Pick' '停點在提問之前，q 不該帶 -Pick'

  Write-Host '[LIB v15] hello 在步驟裡問目錄（說明用途、顯示預設輸入）'
  $da = New-TestPath "dir-ask-$Ver"
  $r = Invoke-StepLib -Shell $Shell -NoStepMode -StdIn "$da`n1`n`n" `
    -Snippet 'Set-OpsRunCommand -Script skeleton.ps1 -Name hello -Bound ([ordered]@{}); Invoke-Hello'
  Assert-Equal '問目錄再挑項目：結束碼 0' 0 $r.ExitCode
  Write-Verdict -Ok (Test-Path -LiteralPath "$da\alpha") -Name '建在問來的目錄' -FailName '沒建在問來的目錄'
  Assert-Contains '目錄提問說明用途' $r.Host '要建在哪個目錄'
  Assert-Contains '目錄提問顯示預設輸入' $r.Host '[./hello-out]'
  Assert-Contains '目錄提問寫明 clean 要帶同一個 -Dir' $r.Host '之後 clean 要帶同一個 -Dir 才清得到'
  $qi = $r.Host.IndexOf('要建在哪個目錄')
  Write-Verdict -Ok ($qi -gt $r.Host.IndexOf('== 建立目錄') -and $r.Host.IndexOf('== 建立目錄') -ge 0) -Name '提問在步驟標題之後' -FailName '提問不在步驟標題之後'

  Write-Host '[CLI v8] 繼續指令走 host 串流、原參數來自腳本層繫結'
  $hello = @('hello', '-Pick', 'alpha,gamma')
  $cliEnv = @{ HELLO_DIR = "$afile\x" }
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments $hello -Env $cliEnv -Redirect '6>$null'
  Assert-Equal '失敗的 hello 回 1' 1 $r.ExitCode
  Assert-NotContains '成功輸出串流沒有繼續指令' $r.Output '->' '繼續指令漏進成功輸出串流'
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments $hello -Env $cliEnv -Redirect '6>&1'
  Assert-Equal '繼續指令恰為原參數（不含 Command）' '-> skeleton.ps1 hello -Pick alpha,gamma' (Get-LinesWith $r.Output '-> ')
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments ($hello + '-Verbose') -Env $cliEnv -Redirect '6>&1'
  Assert-Contains '腳本層的 switch 流進繼續指令' $r.Output '-> skeleton.ps1 hello -Pick alpha,gamma -Verbose'
}

# ---------- LIB 組：挑選器 ----------
function Test-LibPickers {
  param([string]$Shell, [string]$Ver)

  Write-Host '[LIB] Select-OpsMulti（結果走管線、畫面走 host）'
  $ms = { param($In, $N = 7) Invoke-PickMulti -Shell $Shell -StdIn $In -N $N }
  Assert-Equal '「1 3 5-7」選中 1,3,5,6,7' '1,3,5,6,7' (& $ms "1 3 5-7`n`n")
  Assert-Equal '「A」全選' '1,2,3,4,5,6,7' (& $ms "A`n`n")
  Assert-Equal '「a」全選' '1,2,3,4,5,6,7' (& $ms "a`n`n")
  Assert-Equal 'a 之後 n 全不選、再選 2' '2' (& $ms "a`nn`n2`n`n")
  Assert-Equal '大寫 N 全不選、再選 3' '3' (& $ms "N`n3`n`n")
  Assert-Equal 'a 之後再輸入編號是切換' '1,3,5,6,7' (& $ms "a`n2 4`n`n")
  Assert-Equal '同編號切換兩次回到未選' '2' (& $ms "1`n1`n2`n`n")
  Assert-Equal '越界編號忽略、其餘照算' '2' (& $ms "0 8 99 2`n`n")
  Assert-Equal '範圍中越界的部分忽略' '5,6,7' (& $ms "5-9`n`n")
  Assert-Equal '範圍 1-999999 只切換 1..3' '1,2,3' (& $ms "1-999999`n`n" 3)
  Assert-Equal '倒序範圍 7-5 等同 5-7' '5,6,7' (& $ms "7-5`n`n")
  Assert-Equal '空輸入取消：無輸出' '' (& $ms "`n")
  Assert-Equal '全取消勾選後 Enter 等於取消' '' (& $ms "1`nn`n`n")
  Assert-Equal 'EOF 取消：無輸出' '' (& $ms '')
  # 子行程的 stdin 不經 shell 展開：在含檔案 2、a 的目錄下跑，並以成對對照證明斷言真的能分辨
  $gd = New-TestPath 'globdir'
  New-Item -ItemType Directory -Path $gd -Force | Out-Null
  [IO.File]::WriteAllText("$gd\2", ''); [IO.File]::WriteAllText("$gd\a", '')
  $glob = { param($In) Get-PickResult (Invoke-SkeletonLib -Shell $Shell -StdIn $In -Cwd $gd -HostFile -Snippet '"RESULT=" + ((@(Select-OpsMulti -Title T -Items "a","b","c")) -join ",")') }
  Assert-Equal '輸入 * 不會被展開成檔名' '' (& $glob "*`n`n")
  Assert-Equal '對照：展開後的「2 a」會有選取結果（2 切換後 a 全選），故上一條不是恆真' '1,2,3' (& $glob "2 a`n`n")
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "1`n`n" -HostFile -Snippet '$r = @(Select-OpsMulti -Title TITLEX -Items "a","b"); "n=$($r.Count)"'
  Assert-Contains '畫面（標題）出現在 host' $r.Host 'TITLEX'
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "1`n`n" -HostFile -Snippet '$r = @(Select-OpsMulti -Title TITLEX -Items "a","b"); "COUNT=" + $r.Count'
  Assert-Equal '標題不污染回傳值：選一項時 Count 為 1' '1' ([regex]::Match($r.Output, 'COUNT=(\d+)').Groups[1].Value)

  Write-Host '[LIB v4] 清單格式：編號在前、標記在後、編號依項目數補齊寬度'
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "1`n`n" -HostFile -Snippet '$r = @(Select-OpsMulti -Title T -Items "a","b")'
  Assert-Contains '未選的列是「  1) [ ] a」' $r.Host '  1) [ ] a'
  Assert-Contains '選中的列是「  1) [x] a」' $r.Host '  1) [x] a'
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "`n" -HostFile -Snippet '$r = @(Select-OpsMulti -Title T -Items (1..10 | ForEach-Object { "item$_" }))'
  Assert-Contains '10 項時 9 號補一格空白' $r.Host '   9) [ ] item9'
  Assert-Contains '10 項時 10 號不補' $r.Host '  10) [ ] item10'
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "q`n" -HostFile -Snippet '$Script:SubCommands = [ordered]@{}; 1..10 | ForEach-Object { $Script:SubCommands["n$_"] = @{ Desc = "d"; Fn = "x" } }; Invoke-OpsMenu'
  Assert-Contains '選單 10 列時 9 號補一格空白' $r.Host '   9) n9'
  Assert-Contains '選單 10 列時 10 號不補' $r.Host '  10) n10'
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "q`n" -HostFile -Snippet 'Invoke-OpsMenu'
  Assert-Contains '選單 1 列時編號不補空白' $r.Host '  1) hello'

  Write-Host '[LIB v13] Select-OpsMulti -Checked：預設勾選只是初始畫面，Enter 照目前勾選確定'
  $mc = { param($In, $Checked = '1,3', $Items = '"a","b","c"')
    Invoke-SkeletonLib -Shell $Shell -StdIn $In -HostFile `
      -Snippet ('"RESULT=" + ((@(Select-OpsMulti -Checked ' + $Checked + ' -Title T -Items ' + $Items + ')) -join ",")') }
  $r = & $mc "`n"
  Assert-Equal '預設勾選 1 3 直接 Enter 回 1,3' '1,3' (Get-PickResult $r)
  Assert-Contains '預設勾選的列畫成 [x]' $r.Host '  3) [x] c'
  Assert-Contains '沒預設的列畫成 [ ]' $r.Host '  2) [ ] b'
  Assert-Equal '預設勾選可以切掉' '1' (Get-PickResult (& $mc "3`n`n"))
  $r = & $mc "2`nq`n`n"
  Assert-Equal '有預設時 q 取消：無輸出' '' (Get-PickResult $r)
  Assert-Equal '大寫 Q（含前後空白）也取消' '' (Invoke-PickMulti -Shell $Shell -StdIn "1`n Q `n`n")
  Assert-Equal '有預設時 EOF 仍是取消' '' (Get-PickResult (& $mc ''))
  $r = & $mc "1`n`n" '1,4'
  Assert-Equal '預設編號越界回 1' 1 $r.ExitCode
  Assert-Contains '越界訊息點名編號' $r.Host '編號無效：4'
  Assert-NotContains '預設編號越界時不畫清單' $r.Host '[ ]' '預設編號越界時不該畫清單'
  Assert-Equal '預設編號 0 回 1' 1 (& $mc "1`n`n" '0').ExitCode
  Assert-Contains '提示列出 q 取消' (& $mc "`n").Host 'q 取消'

  Write-Host '[LIB v6] Select-OpsOne（輸入有效編號即選定；Enter、q、EOF 取消；無效輸入說明後重問）'
  $so = { param($In) Invoke-PickOne -Shell $Shell -StdIn $In }
  Assert-Equal '輸入 2 選中 2' '2' (& $so "2`n")
  Assert-Equal '前後空白不影響' '3' (& $so " 3 `n")
  Assert-Equal '前導 0 照十進位算' '2' (& $so "02`n")
  foreach ($a in '', 'q', 'Q') {
    Assert-Equal "輸入「$a」取消：無輸出" '' (& $so "$a`n")
  }
  Assert-Equal 'EOF 取消：無輸出' '' (& $so '')
  Assert-Equal '越界之後重問、再選 2' '2' (& $so "0`n2`n")
  Assert-Equal '超過項目數不選、Enter 取消' '' (& $so "4`n`n")
  Assert-Equal '一次給兩個編號不算選定' '' (& $so "1 2`n`n")
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "1`n" -HostFile -Snippet '$r = @(Select-OpsOne -Title TITLEX -Items "a","b"); "COUNT=" + $r.Count'
  Assert-Equal '標題不污染回傳值：Count 為 1' '1' ([regex]::Match($r.Output, 'COUNT=(\d+)').Groups[1].Value)
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "0`nx`n`n" -HostFile -Snippet '$r = @(Select-OpsOne -Title "標題" -Items "a","b")'
  $out = $r.Host
  Assert-Contains '標題行帶取消說明' $out '標題（q 取消）'
  Assert-Contains '清單列沒有勾選框' $out '  1) a'
  Assert-Contains '輸入行是「輸入編號：」' $out '輸入編號：'
  Assert-Contains '越界時說明' $out '無效的選項：0'
  Assert-Contains '看不懂的輸入說明' $out '無效的選項：x'
  Assert-Equal '重問時重畫標題' 3 (Get-Count $out '標題（q 取消）')
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "`n" -HostFile -Snippet '$r = @(Select-OpsOne -Title T -Items (1..10 | ForEach-Object { "item$_" }))'
  Assert-Contains '10 項時 9 號補一格空白' $r.Host '   9) item9'

  Write-Host '[LIB v12] Select-OpsOne -Help：最後一項畫成 0 號列，0 印說明、重畫清單，永遠不輸出 0'
  $soh = '$r = @(Select-OpsOne -Title "標題" -Items "a","b","c","說明列" -Help { Write-Host HELP-MARK }); "RESULT=" + ($r -join ",")'
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "0`n2`n" -HostFile -Snippet $soh
  Assert-Equal '輸入 0 之後再選 2，只輸出 2' '2' (Get-PickResult $r)
  Assert-Contains '輸入 0 印出說明' $r.Host 'HELP-MARK'
  Assert-Equal '印完說明重畫標題' 2 (Get-Count $r.Host '標題（q 取消）')
  $last = @($r.Host -split "`n" | Where-Object { $_ -match '^ +[0-9]+\) ' })[-1]
  Assert-Equal '最後一項畫成 0 號列' '  0) 說明列' $last
  Assert-Equal '說明列只畫在 0 號列（兩輪畫面各一次）' 2 (Get-Count $r.Host '說明列')
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "4`n`n" -HostFile -Snippet $soh
  Assert-Contains '說明列不佔編號，4 是無效的選項' $r.Host '無效的選項：4'
  foreach ($a in '00', ' 0 ') {
    $r = Invoke-SkeletonLib -Shell $Shell -StdIn "$a`n`n" -HostFile -Snippet $soh
    Assert-Contains "輸入「$a」也算 0" $r.Host 'HELP-MARK'
  }
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "0`n`n" -HostFile -Snippet $soh
  Assert-Equal '0 之後取消：無輸出' '' (Get-PickResult $r)
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "0`n1`n" -HostFile `
    -Snippet '$r = @(Select-OpsOne -Title T -Items "a","b","說明列" -Help { "PIPE-HELP" }); "COUNT=" + $r.Count'
  Assert-Equal '說明區塊寫進管線也不污染回傳值：Count 為 1' '1' ([regex]::Match($r.Output, 'COUNT=(\d+)').Groups[1].Value)
  Assert-Contains '說明區塊寫進管線的內容改印到畫面' $r.Host 'PIPE-HELP'
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "`n" -HostFile -Snippet '$r = @(Select-OpsOne -Title T -Items (@(1..10 | ForEach-Object { "item$_" }) + "說明列") -Help { })'
  Assert-Contains '10 項時 0 號補一格空白' $r.Host '   0) 說明列'
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "`n" -HostFile -Snippet '$r = @(Select-OpsOne -Title T -Items "a","b")'
  Assert-NotContains '沒給 -Help 不畫 0 號列' $r.Host '0) ' '沒給 -Help 不該畫 0 號列'

  Write-Host '[LIB v6] Resolve-OpsPickOne（Resolve-OpsPick 的單選版）'
  $rpSn = '"RESULT=" + ((@(Resolve-OpsPickOne -Flag "-Target" -Raw $env:RAW -Items "alpha","beta","gamma")) -join ",")'
  $rp1 = { param($Raw) Get-PickResult (Invoke-SkeletonLib -Shell $Shell -Env @{ RAW = $Raw } -HostFile -Snippet $rpSn) }
  Assert-Equal 'beta 選中 2' '2' (& $rp1 'beta')
  $rpPlain = 'Resolve-OpsPickOne -Flag "-Target" -Raw $env:RAW -Items "alpha","beta","gamma"'
  Assert-Equal '兩個名稱結束碼 2' 2 (Invoke-SkeletonLib -Shell $Shell -Env @{ RAW = 'alpha,gamma' } -Snippet $rpPlain).ExitCode
  Assert-Equal '兩個名稱時無輸出' '' (& $rp1 'alpha,gamma')
  $r = Invoke-SkeletonLib -Shell $Shell -Env @{ RAW = 'alpha,gamma' } -HostFile -Snippet $rpPlain
  Assert-Contains '兩個名稱時說明只能選一個' $r.Host '-Target 只能選一個'
  Assert-Equal '不認得的名稱結束碼 2' 2 (Invoke-SkeletonLib -Shell $Shell -Env @{ RAW = 'delta' } -Snippet $rpPlain).ExitCode

  Write-Host '[LIB v7] Assert-OpsTty 收呼叫端的修法；不給就沿用通用句'
  Assert-Equal '給修法時仍回 2' 2 (Invoke-SkeletonLib -Shell $Shell -Snippet 'Assert-OpsTty -Fix "FIXX"').ExitCode
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Snippet 'Assert-OpsTty -Fix "改用 -Pick alpha"'
  Assert-Contains '給修法時印出那句修法' $r.Host '    改用 -Pick alpha'
  Assert-NotContains '給了修法就不印通用句' $r.Host '改用選項或參數' '給了修法不該再印通用句'
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Snippet 'Assert-OpsTty'
  Assert-Contains '不給修法時印通用句' $r.Host '改用選項或參數傳入所需的值，或在終端機中執行'
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Snippet 'Write-Usage'
  Assert-Contains '-Help 寫出結束碼' $r.Host '結束碼：0 完成、1 失敗或操作者取消、2 用法錯誤'
  # 排版自己做：Get-Help 原樣輸出的樣板段落、成串空行、行尾空白都不該出現（5.1 的段名還會本地化）
  $helpLines = @($r.Host -split '\r?\n')
  Write-Verdict ($helpLines[0] -like '用法：skeleton.ps1 *') '-Help 第一行是用法' "-Help 第一行不是用法：$($helpLines[0])"
  foreach ($word in 'CommonParameters', 'REMARKS', 'EXAMPLE', 'Get-Help', '-Confirm') {
    Assert-NotContains "-Help 不帶 Get-Help 樣板 $word" $r.Host $word "-Help 仍帶 Get-Help 的 $word"
  }
  Write-Verdict (@($helpLines | Where-Object { $_ -match '\s$' }).Count -eq 0) '-Help 沒有行尾空白' '-Help 有行尾空白'
  Write-Verdict ($r.Host -notmatch '\n\s*\n\s*\n') '-Help 沒有連續空行' '-Help 有連續兩行以上的空行'

  Write-Host '[LIB v6] 子命令選單就是一次 Select-OpsOne'
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "q`n" -HostFile -Snippet 'Invoke-OpsMenu'
  Assert-Contains '選單有標題行「要做什麼？（q 取消）」' $r.Host '要做什麼？（q 取消）'
  Assert-Contains '選單的輸入行是「輸入編號：」' $r.Host '輸入編號：'
  Assert-NotContains '選單不再印「選擇編號」' $r.Host '選擇編號' '選單不該再印「選擇編號」'
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "9`nq`n" -HostFile -Snippet 'Invoke-OpsMenu'
  Assert-Contains '選單輸入越界編號說明後重問' $r.Host '無效的選項：9'

  Write-Host '[LIB v12] 子命令選單的 0 號列與子命令列同一套欄位，選它印 -Help 再回選單'
  $zd = Join-Path $script:Tmp 'menu-zero'
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "0`nq`n" -Env @{ HELLO_DIR = $zd } -HostFile -Snippet 'Invoke-OpsMenu'
  $last = @($r.Host -split "`n" | Where-Object { $_ -match '^ +[0-9]+\) ' })[-1]
  # help 補到名稱欄寬、標籤欄留空白，描述與 hello 列對齊
  Assert-Equal '選單最後一列是 0) help 顯示說明' '  0) help                顯示說明' $last
  Assert-Contains 'hello 列的描述在同一欄' $r.Host '  1) hello               示範'
  Assert-Contains '選 0 印出 -Help 全文' $r.Host '結束碼：0 完成、1 失敗或操作者取消、2 用法錯誤'
  Assert-Equal '選 0 之後重畫選單' 2 (Get-Count $r.Host '要做什麼？（q 取消）')
  Assert-Equal '選 0 再 q 結束碼 1' 1 $r.ExitCode
  Assert-NotContains '選 0 再 q 不執行任何子命令' $r.Host '-> ' '選 0 再 q 不該執行任何子命令'
  Assert-Equal '選 0 再 q 沒有副作用' $false (Test-Path -LiteralPath $zd)
}

# ---------- 選單、子命令標籤、提權檢查與 clean ----------
# 顯示寬度：中日韓與全形字元算 2 欄，其餘算 1 欄（與舊測試以位元組數推算的結果一致）
function Get-DispWidth {
  param([string]$Text)
  $w = 0
  $i = 0
  while ($i -lt $Text.Length) {
    $cp = [char]::ConvertToUtf32($Text, $i)
    $i += if ([char]::IsHighSurrogate($Text[$i])) { 2 } else { 1 }
    $wide = ($cp -ge 0x1100 -and $cp -le 0x115F) -or ($cp -ge 0x2E80 -and $cp -le 0xA4CF) -or
      ($cp -ge 0xAC00 -and $cp -le 0xD7A3) -or ($cp -ge 0xF900 -and $cp -le 0xFAFF) -or
      ($cp -ge 0xFE30 -and $cp -le 0xFE6F) -or ($cp -ge 0xFF00 -and $cp -le 0xFF60) -or
      ($cp -ge 0xFFE0 -and $cp -le 0xFFE6) -or ($cp -ge 0x20000 -and $cp -le 0x3FFFD)
    $w += if ($wide) { 2 } else { 1 }
  }
  $w
}

# 每行不含旗標、不超過 80 欄；空輸出算失敗（對應舊 check_menu_lines）
function Test-MenuLines {
  param([string]$Text)
  if (-not $Text) { Write-Verdict -Ok $false -Name '抓不到選單輸出'; return }
  $flagRe = '(^|\s|（|\(|、|，|；|：|「|/)--?[A-Za-z]'
  $rowRe = '^( *[0-9]+\) [a-z0-9-]+ +)(\[[^\]]*\] *)?(.*)$'
  $brRe = '（|\(|\['
  $flagged = ''; $wide = ''; $bracket = ''
  $starts = @()
  foreach ($line in ($Text -split "`n")) {
    if ($line -match $flagRe) { $flagged += "[$line]" }
    if ((Get-DispWidth $line) -gt 80) { $wide += "[$line]" }
    $m = [regex]::Match($line, $rowRe)
    if (-not $m.Success) { $bracket += "[無法解析：$line]"; continue }
    $prefix = $m.Groups[1].Value + $m.Groups[2].Value
    if ($m.Groups[3].Value -match $brRe) { $bracket += "[$line]" }
    $starts += Get-DispWidth $prefix
  }
  Assert-Equal '選單行不含旗標' '' $flagged
  Assert-Equal '選單行不超過 80 欄' '' $wide
  Assert-Equal '描述欄不含括號' '' $bracket
  Assert-Equal '各列描述起始欄位相同' 1 (@($starts | Select-Object -Unique).Count)
}

# 跑選單（q 取消），回傳抓到的子命令列（編號從 1 起，0 號說明列不算）；前置片段可替換子命令表
function Get-MenuLines {
  param([string]$Shell, [string]$Pre = '')
  $sn = if ($Pre) { "$Pre; Invoke-OpsMenu" } else { 'Invoke-OpsMenu' }
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "q`n" -HostFile -Snippet $sn
  (@($r.Host -split "`n" | Where-Object { $_ -match '^ +[1-9][0-9]*\) ' })) -join "`n"
}

function Test-LibMenu {
  param([string]$Shell, [string]$Ver)
  Write-Host '[LIB] 選單行只答「做什麼、要不要確認」：無旗標、80 欄內；旗標細節留在 -Help'
  # 顯示寬度自證：預期值由舊演算法（字元數 + (位元組數 - 字元數) / 2）手算
  Assert-Equal '顯示寬度：ASCII 每字 1 欄' 3 (Get-DispWidth 'abc')
  Assert-Equal '顯示寬度：中文每字 2 欄' 6 (Get-DispWidth '刪資料')
  Assert-Equal '顯示寬度：全形括號與中文混排' 10 (Get-DispWidth '（q 取消）')
  Assert-Equal '顯示寬度：全形冒號' 6 (Get-DispWidth '示範：')
  Test-MenuLines (Get-MenuLines -Shell $Shell)
  # 標籤欄（PR-OPS-21、23、70）：標籤在名稱之後、描述之前；任一列有標籤時其餘列補空白，全表都沒有就不留欄
  $out = Get-MenuLines -Shell $Shell
  Assert-Contains 'hello 無標籤、補空白對齊（PR-OPS-38）' $out ('  1) hello      ' + (' ' * 9) + '示範：挑選並建立目錄')
  Assert-Contains 'clean 印出 [刪資料]' $out '  2) clean      [刪資料] 示範：刪除 hello 建立的目錄'
  $out = Get-MenuLines -Shell $Shell -Pre '$Script:SubCommands = [ordered]@{ alpha = @{ Desc = "x"; Fn = "f"; Tags = @("慢", "rebuild") }; beta = @{ Desc = "y"; Fn = "f"; Tags = @("停機") }; gamma = @{ Desc = "z"; Fn = "f" } }'
  Assert-Contains '標籤照宣告順序原樣印出、半形空白分隔（PR-OPS-70）' $out '  1) alpha      [慢 rebuild] x'
  Assert-Contains '較短的標籤補空白到最寬的標籤欄（中英混排）' $out ('  2) beta       [停機]' + (' ' * 7) + 'y')
  Assert-Contains '沒標籤的列補空白' $out ('  3) gamma      ' + (' ' * 13) + 'z')
  Test-MenuLines $out
  Assert-Equal '全表沒有標籤時不留欄' '  1) alpha      x' (Get-MenuLines -Shell $Shell -Pre '$Script:SubCommands = [ordered]@{ alpha = @{ Desc = "x"; Fn = "f" } }')
  # 任何詞都是合法標籤（PR-OPS-81）：選單照常畫出
  Assert-Contains '任意詞照常畫進選單' (Get-MenuLines -Shell $Shell -Pre '$Script:SubCommands = [ordered]@{ zap = @{ Desc = "x"; Fn = "f"; Tags = @("危險") } }') '  1) zap        [危險] x'
  # 比對手寫的說明（ASCII 片段）：Get-Help 語法段會自動產生 [-Pick] [-WhatIf]，只找旗標名會恆真
  $h = Invoke-SkeletonCli -Shell $Shell -Arguments '-Help'
  Assert-Contains '-Help 仍說明 -Pick 的用法' $h.Output '-Pick alpha,gamma'
  Assert-Contains '-Help 仍示範 hello 的 -WhatIf' $h.Output 'hello -Pick beta -WhatIf'
}

function Test-LibRun {
  param([string]$Shell, [string]$Ver)
  Write-Host '[LIB v3] Resolve-OpsPick（名稱整串精確比對，輸出與 Select-OpsMulti 同形）'
  $rp = { param($Raw) Get-PickResult (Invoke-SkeletonLib -Shell $Shell -Env @{ RAW = $Raw } -Snippet '"RESULT=" + ((@(Resolve-OpsPick -Flag "-Pick" -Raw $env:RAW -Items "alpha","beta","gamma")) -join ",")') }
  Assert-Equal '輸出遞增，不照輸入順序' '1,3' (& $rp 'gamma,alpha')
  Assert-Equal '重複的名稱只出現一次' '2' (& $rp 'beta,beta')
  $r = Invoke-SkeletonLib -Shell $Shell -Env @{ RAW = 'alph' } -Snippet 'Resolve-OpsPick -Flag "-Pick" -Raw $env:RAW -Items "alpha","beta","gamma"'
  Assert-Contains '錯誤訊息列出可用的名稱（逗號串接）' $r.Output 'alpha,beta,gamma'

  Write-Host '[LIB] Invoke-OpsRun 與 LASTEXITCODE'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet 'Invoke-OpsRun -Display "echo hi" -Action { Write-Host ran }; "done"'
  Assert-Contains '執行 Action' $r.Output 'ran'
  Assert-Contains '先印 + 指令' $r.Output '+ echo hi'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet '$Script:Cmdlet = $null; try { Invoke-OpsRun -Display x -Action { & (Get-Process -Id $PID).Path -NoProfile -Command "exit 3" }; "noerr" } catch { "caught" }'
  Assert-Contains '外部程式非 0 結束碼會丟例外' $r.Output 'caught'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet 'try { Invoke-OpsRun -Display x -Action { & (Get-Process -Id $PID).Path -NoProfile -Command "exit 0" }; "ok" } catch { "caught" }'
  Assert-Contains '外部程式 0 不丟例外' $r.Output 'ok'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet 'try { Invoke-OpsRun -Display x -Action { cmd /c "exit 5" | Out-Null; "ignored" } ; "ok" } catch { "caught" }'
  Assert-Contains '前一個外部程式的舊值不外洩（Action 內自行處理）' $r.Output 'caught'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet 'try { Write-Error "boom"; "after" } catch { "stopped" }'
  Assert-Contains 'ErrorActionPreference=Stop 生效（非終止錯誤被攔成例外）' $r.Output 'stopped'

  Write-Host '[LIB] 一表三用：子命令表、選單、分派'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet '$v=(Get-Command $env:SK).Parameters["Command"].Attributes.Where({$_.TypeId.Name -eq "ValidateSetAttribute"}).ValidValues -join ","; $t=($Script:SubCommands.Keys -join ","); "same=$($v -eq $t)"; foreach($k in $Script:SubCommands.Keys){ "fn=$([bool](Get-Command $Script:SubCommands[$k].Fn -ErrorAction SilentlyContinue))" }'
  Assert-Contains 'ValidateSet 與子命令表一致' $r.Output 'same=True'
  Assert-NotContains '每個子命令都有對應函式' $r.Output 'fn=False' '有子命令沒有對應函式'
  $dm = New-TestPath "menu-$Ver"
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "1`n1`n`n" -Env @{ HELLO_DIR = $dm } -Snippet 'function Test-OpsTty { $true }; Invoke-OpsMenu'
  Assert-Contains '選單執行前印出等價指令' $r.Output '-> skeleton.ps1 hello'
  Write-Verdict -Ok (Test-Path -LiteralPath "$dm\alpha") -Name '選單路徑建立被選的 alpha' -FailName '選單路徑沒建立 alpha'
  foreach ($a in 'q', '') {
    $r = Invoke-SkeletonLib -Shell $Shell -StdIn "$a`n" -Snippet 'function Test-OpsTty { $true }; Invoke-OpsMenu'
    Assert-Equal "選單輸入「$a」取消回 1" 1 $r.ExitCode
  }
  Assert-Equal '選單 EOF 取消回 1' 1 (Invoke-SkeletonLib -Shell $Shell -Snippet 'Invoke-OpsMenu').ExitCode
  $dc = New-TestPath "menu-cancel-$Ver"
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "`n" -Env @{ HELLO_DIR = $dc } -Snippet 'function Test-OpsTty { $true }; Invoke-OpsCommand hello'
  Assert-Equal 'hello 選單取消回 1' 1 $r.ExitCode
  Write-Verdict -Ok (-not (Test-Path -LiteralPath $dc)) -Name '選單取消不建立' -FailName '選單取消卻建立了目錄'
}

function Test-LibTags {
  param([string]$Shell, [string]$Ver)
  $tty = 'function Test-OpsTty { $true }; '
  $notty = 'function Test-OpsTty { $false }; '
  # 畫面（中文不經管線）
  $hostOf = { param($In, $Sn) (Invoke-SkeletonLib -Shell $Shell -StdIn $In -HostFile -Snippet $Sn).Host }

  Write-Host '[LIB v14] Confirm-OpsChange（PR-OPS-72～74）'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet ($notty + '$r = Confirm-OpsChange -Prompt "P" -Yes; "R=$r"')
  Assert-Contains '-Yes 直接通過（沒有終端機也一樣）' $r.Output 'R=True'
  Assert-Equal '-Yes 時不提問' '' (& $hostOf '' ($tty + '[void](Confirm-OpsChange -Prompt "P" -Yes)'))
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet ($notty + 'Confirm-OpsChange -Prompt "P"')
  Assert-Equal '沒有 -Yes 又沒終端機結束碼 2' 2 $r.ExitCode
  Assert-Contains '沒終端機的訊息點名 -Yes' (& $hostOf '' ($notty + 'Confirm-OpsChange -Prompt "P"')) '-Yes'
  Assert-Contains '提示就是作者寫的字' (Invoke-SkeletonLib -Shell $Shell -StdIn "n`n" -HostFile -Snippet ($tty + '[void](Confirm-OpsChange -Prompt "這會停掉服務，確定？")')).HostRaw '這會停掉服務，確定？ [y/N] '
  $ct = { param($In) Get-PickResult (Invoke-SkeletonLib -Shell $Shell -StdIn $In -Snippet ($tty + '$r = Confirm-OpsChange -Prompt "P"; "RESULT=$r"')) }
  Assert-Equal 'Enter 視同 No' 'False' (& $ct "`n")
  Assert-Equal 'n 是 No' 'False' (& $ct "n`n")
  Assert-Equal '輸入結束視同 No' 'False' (& $ct '')
  Assert-Equal '其他輸入視同 No' 'False' (& $ct "maybe`n")
  Assert-Equal 'y 通過' 'True' (& $ct "y`n")
  Assert-Equal 'YES 通過（不分大小寫）' 'True' (& $ct "YES`n")
  $r = Invoke-SkeletonLib -Shell $Shell -StdIn "y`n" -Snippet ($tty + '[void](Confirm-Ops "P")')
  Assert-Equal 'Confirm-Ops 仍可獨立使用' 0 $r.ExitCode

  Write-Host '[LIB v14] 標籤不驅動行為（PR-OPS-75、81）'
  $run = 'Invoke-OpsRun -Display "do-it" -Action { Write-Host ran }'
  $tbl = '$Script:SubCommands = [ordered]@{ wipe = @{ Desc = "x"; Fn = "Invoke-Wipe"; Tags = @("刪資料", "危險") } }; '
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet ($tty + $tbl + "function Invoke-Wipe { $run }; Invoke-OpsCommand wipe")
  Assert-Equal '掛任意標籤、沒確認就執行：結束碼 0' 0 $r.ExitCode
  Assert-Contains '掛任意標籤、沒確認：Invoke-OpsRun 照常執行' $r.Output 'ran'
  $wi = '$script:Cmdlet = [pscustomobject]@{}; Add-Member -InputObject $script:Cmdlet -MemberType ScriptMethod -Name ShouldProcess -Value { param($a, $b) $false }; '
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet ($tty + $wi + $run + '; "survived"')
  Assert-Contains '-WhatIf 照常返回' $r.Output 'survived'
  Assert-NotContains '-WhatIf 只印、不執行' $r.Output 'ran' '-WhatIf 不該執行指令'

  Write-Host '[LIB v14] 提權檢查（PR-OPS-35、36、77）：子命令第一行呼叫 Assert-OpsAdmin'
  # 流程：Set-OpsRunCommand → 子命令 → 第一行 Assert-OpsAdmin；Test-OpsAdmin 在 ops-lib 區段外，測試覆寫它。
  # 開發機非管理員、CI 是管理員，所以凡呼叫 Assert-OpsAdmin 的片段都明確固定 Test-OpsAdmin。
  $flag = New-TestPath "el-flag-$Ver"
  $saps = New-TestPath "el-saps-$Ver"
  $elEnv = @{ FLAG = $flag; SAPS = $saps }
  $adm = 'function Test-OpsAdmin { $true }; '
  $noadm = 'function Test-OpsAdmin { $false }; '
  $elt = '$Script:SubCommands = [ordered]@{ probe = @{ Desc = "x"; Fn = "Invoke-Probe"; Tags = @() }; plain = @{ Desc = "y"; Fn = "Invoke-Plain"; Tags = @("提權") }; both = @{ Desc = "z"; Fn = "Invoke-Both"; Tags = @("刪資料") } }; function Invoke-Probe { Assert-OpsAdmin; [IO.File]::WriteAllText($env:FLAG, "x") }; function Invoke-Plain { [IO.File]::WriteAllText($env:FLAG, "x") }; function Invoke-Both { Assert-OpsAdmin; if (Confirm-OpsChange -Prompt "GO？") { [IO.File]::WriteAllText($env:FLAG, "x") } }; function Start-Process { [IO.File]::WriteAllText($env:SAPS, "x") }; '
  $pick = '$script:BoundArgs["Pick"] = @("a", "b c"); '
  $hr = { param($In, $Sn) Invoke-StepLib -Shell $Shell -NoStepMode -StdIn $In -Env $elEnv -Snippet $Sn }
  $arrows = { param($Text) (@($Text -split "`n" | Where-Object { $_.StartsWith('-> ') })) -join "`n" }
  Remove-Item -LiteralPath $flag, $saps -Force -ErrorAction SilentlyContinue
  $r = & $hr '' ($noadm + $elt + $pick + 'Invoke-OpsCommand probe')
  Assert-Equal '非管理員呼叫 Assert-OpsAdmin：結束碼 2' 2 $r.ExitCode
  Write-Verdict -Ok (-not (Test-Path -LiteralPath $flag)) -Name '非管理員呼叫 Assert-OpsAdmin：不執行任何步驟' -FailName '非管理員呼叫 Assert-OpsAdmin：子命令被執行了'
  Assert-Contains '訊息說明以系統管理員身分開啟 PowerShell' $r.Host '系統管理員'
  Assert-Contains '訊息點名 PowerShell' $r.Host 'PowerShell'
  Assert-Contains '印出具名參數形式的等價指令' $r.Host '-> '
  $rw = & $hr '' ($adm + $elt + $pick + 'Set-OpsRunCommand -Script $ScriptName -Name probe -Bound $script:BoundArgs; Write-OpsResume')
  $want = & $arrows $rw.Host
  Assert-Contains "期望行含 -Pick a,'b c'（引號同繼續指令）" $want "probe -Pick a,'b c'"
  Assert-Equal '等價指令與 Write-OpsResume 同一行' $want (& $arrows $r.Host)
  Write-Verdict -Ok (-not (Test-Path -LiteralPath $saps)) -Name '不以 Start-Process 重新啟動' -FailName 'Start-Process 被呼叫了'
  Assert-NotContains '被擋時沒有提示' $r.Host '[y/N]' '被擋時不該有提示'
  # -WhatIf 不豁免：ShouldProcess 回 false 也一樣擋，且 -> 行保留 -WhatIf
  Remove-Item -LiteralPath $flag -Force -ErrorAction SilentlyContinue
  $r = & $hr '' ($noadm + $elt + $wi + $pick + '$script:BoundArgs["WhatIf"] = [switch]$true; Invoke-OpsCommand probe')
  Assert-Equal '-WhatIf 也被擋：結束碼 2' 2 $r.ExitCode
  Write-Verdict -Ok (-not (Test-Path -LiteralPath $flag)) -Name '-WhatIf 被擋：無副作用' -FailName '-WhatIf 繞過了提權檢查'
  Assert-Contains '-> 行保留 -WhatIf' $r.Host '-WhatIf'
  # 提權早於確認
  $r = & $hr "y`n" ($noadm + $elt + 'Invoke-OpsCommand both')
  Assert-Equal '提權先於確認：結束碼 2' 2 $r.ExitCode
  Assert-NotContains '提權先於確認，不提問' $r.Host '[y/N]' '提權不足時不該先問確認'
  Write-Verdict -Ok (-not (Test-Path -LiteralPath $flag)) -Name '提權先於確認：無副作用' -FailName '提權先於確認：子命令被執行了'
  # 選單進入
  $r = & $hr "1`n" ($noadm + $elt + '$Script:SubCommands = [ordered]@{ probe = $Script:SubCommands["probe"] }; $script:StepMode = $true; $script:BoundArgs["Step"] = [switch]$true; Invoke-OpsMenu')
  Assert-Equal '選單進入也被擋：結束碼 2' 2 $r.ExitCode
  Write-Verdict -Ok (-not (Test-Path -LiteralPath $flag)) -Name '選單進入：無副作用' -FailName '選單繞過了提權檢查'
  Assert-Contains '選單進入：有 -> 行且帶 -Step' $r.Host 'probe -Step'
  # 管理員，或掛了提權標籤卻沒呼叫 Assert-OpsAdmin：照常執行（標籤不驅動提權）
  $r = & $hr '' ($adm + $elt + 'Invoke-OpsCommand probe')
  Assert-Equal '管理員呼叫 Assert-OpsAdmin：結束碼 0' 0 $r.ExitCode
  Write-Verdict -Ok (Test-Path -LiteralPath $flag) -Name '管理員呼叫 Assert-OpsAdmin：照常執行' -FailName '管理員被擋了'
  Remove-Item -LiteralPath $flag -Force -ErrorAction SilentlyContinue
  $r = & $hr '' ($noadm + $elt + 'Invoke-OpsCommand plain')
  Assert-Equal '非管理員、掛提權標籤但沒呼叫：結束碼 0' 0 $r.ExitCode
  Write-Verdict -Ok (Test-Path -LiteralPath $flag) -Name '提權標籤不觸發檢查' -FailName '提權標籤觸發了檢查'
  # 真實（未覆寫）的身分函式：可呼叫、回 bool
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet '$r = Test-OpsAdmin; "T=" + $r.GetType().Name'
  Assert-Contains 'Test-OpsAdmin 未覆寫時回 bool' $r.Output 'T=Boolean'
  # 靜態：預設實作讀 WindowsPrincipal；骨架沒有任何重新啟動或提權啟動的呼叫（AST）
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet '$b = (Get-Command Test-OpsAdmin).ScriptBlock.ToString(); "W=" + ($b -match "WindowsPrincipal" -and $b -match "IsInRole")'
  Assert-Contains '預設 Test-OpsAdmin 用 WindowsPrincipal／IsInRole' $r.Output 'W=True'
  $r = Invoke-SkeletonCommand -Shell $Shell -Env @{ SKP = $script:Sk } -Command '$t=$null;$e=$null;$ast=[System.Management.Automation.Language.Parser]::ParseFile($env:SKP,[ref]$t,[ref]$e); $bad=@("start-process","saps","start","invoke-command","icm"); $n=@($ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $bad -contains $x.GetCommandName().ToLower() },$true)).Count; $v=@($ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandParameterAst] -and $x.ParameterName -eq "Verb" },$true)).Count; "relaunch=$n verb=$v"'
  Assert-Equal '骨架沒有重新啟動或 -Verb（PR-OPS-36）' 'relaunch=0 verb=0' $r.Output
  # CLI：不論身分，內建子命令照舊
  $helloEnv = @{ HELLO_DIR = (New-TestPath "el-hello-$Ver") }
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello', '-Pick', 'alpha', '-WhatIf' -Env $helloEnv
  Assert-Equal 'CLI：hello -WhatIf 不論身分結束碼 0' 0 $r.ExitCode
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'clean', '-WhatIf' -Env $helloEnv
  Assert-Equal 'CLI：clean -WhatIf 不論身分結束碼 0' 0 $r.ExitCode
}

function Test-LibAsk {
  param([string]$Shell, [string]$Ver)
  Write-Host '[LIB v15] Read-OpsValue：旗標有值只檢查、沒值就在終端機提問'
  $chk = '$c = { if (-not (Test-Path -LiteralPath $args[0] -PathType Container)) { "目錄不存在：$($args[0])" } }; '
  $rc = 'Set-OpsRunCommand -Script s.ps1 -Name probe -Bound ([ordered]@{}); '
  $show = '; "RESULT=$v|" + ((@($script:ResumeCmd) + $script:ResumeExtra) -join " ")'
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Snippet ($rc + '$v = Read-OpsValue -Flag "-Dir" -Value /srv/a -Prompt "要寫到哪個目錄？"' + $show)
  Assert-Equal '旗標有值：採用、不補登' '/srv/a|s.ps1 probe' (Get-PickResult $r)
  Assert-Equal '旗標有值：不提問' '' "$($r.Host)".Trim()
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet ($chk + 'Read-OpsValue -Flag "-Dir" -Value C:\nope\x -Check $c -Prompt "要寫到哪個目錄？"')
  Assert-Equal '旗標值不合格：結束碼 2' 2 $r.ExitCode
  Assert-Contains '旗標值不合格：點名旗標' $r.Output '-Dir 的值無效'
  Assert-Contains '旗標值不合格：附上理由' $r.Output '目錄不存在'
  $r = Invoke-SkeletonLib -Shell $Shell -Snippet 'function Test-OpsTty { $false }; Read-OpsValue -Flag "-Dir" -Default /srv -Prompt "要寫到哪個目錄？"'
  Assert-Equal '沒值沒終端機：結束碼 2（預設輸入不採用）' 2 $r.ExitCode
  Assert-Contains '沒值沒終端機：修法點名旗標' $r.Output '改用 -Dir 指定'
  $ask = {
    param($StdIn, $Extra = '')
    Invoke-StepLib -Shell $Shell -NoStepMode -StdIn $StdIn -Snippet ($chk + $rc + '$v = Read-OpsValue -Flag "-Dir" ' + $Extra + ' -Prompt "要寫到哪個目錄？"' + $show)
  }
  $r = & $ask "/srv/b`n"
  Assert-Equal '終端機輸入：值與補登' '/srv/b|s.ps1 probe -Dir /srv/b' (Get-PickResult $r)
  Assert-Contains '終端機輸入：問句走 host' $r.Host '要寫到哪個目錄？'
  $r = & $ask "`n" '-Default /srv/d'
  Assert-Equal 'Enter 採用預設輸入，也照樣補登' '/srv/d|s.ps1 probe -Dir /srv/d' (Get-PickResult $r)
  Assert-Contains '畫面顯示預設輸入' $r.Host '[/srv/d]'
  $r = & $ask "`n/srv/c`n"
  Assert-Equal '沒預設時 Enter 重問' '/srv/c|s.ps1 probe -Dir /srv/c' (Get-PickResult $r)
  $r = & $ask "C:\nope\x`n$($script:Tmp)`n" '-Check $c'
  # Windows 暫存路徑含反斜線，繼續指令會用單引號包住它
  Assert-Equal '檢查不合格重問，合格才採用' "$($script:Tmp)|s.ps1 probe -Dir '$($script:Tmp)'" (Get-PickResult $r)
  Assert-Contains '重問前印理由' $r.Host '目錄不存在：C:\nope\x'
  $r = & $ask "q`n"
  Assert-Equal 'q 是普通值，不是取消' 'q|s.ps1 probe -Dir q' (Get-PickResult $r)
  $r = Invoke-StepLib -Shell $Shell -NoStepMode -Snippet ($rc + 'Add-OpsResumeArg -Flag "-Pick" -Value alpha; Read-OpsValue -Flag "-Dir" -Prompt "要寫到哪個目錄？"; "AFTER"')
  Assert-Equal 'EOF：結束碼 1' 1 $r.ExitCode
  Assert-Contains 'EOF：說已取消' $r.Host '已取消'
  Assert-Contains 'EOF：印繼續指令（含已補登的值）' $r.Host '-> s.ps1 probe -Pick alpha'
  Assert-NotContains 'EOF 之後不往下跑' $r.Output 'AFTER' 'EOF 之後還往下跑'

  Write-Host '[LIB v15] clean 的確認先講原因再問'
  $cd = New-TestPath "clean-ask-$Ver"
  New-Item -ItemType Directory -Path "$cd\alpha" -Force | Out-Null
  $r = Invoke-StepLib -Shell $Shell -NoStepMode -StdIn "n`n" -Env @{ HELLO_DIR = $cd } -Snippet 'Invoke-Clean'
  Assert-Equal '答 n：結束碼 1' 1 $r.ExitCode
  Assert-Contains '提示先講原因再問' $r.Host '以上是 hello 建立的示範目錄，刪了無法復原。刪除？ [y/N]'
  Write-Verdict -Ok (Test-Path -LiteralPath "$cd\alpha") -Name '答 n 什麼都沒刪' -FailName '答 n 卻刪了'
}

function Test-CliClean {
  param([string]$Shell, [string]$Ver)
  Write-Host '[STATIC] 子命令標籤集合（PR-OPS-38）與 ValidateSet'
  $r = Invoke-SkeletonLib -Shell $Shell -HostFile -Snippet 'Write-Host ("hello=" + @($Script:SubCommands["hello"]["Tags"]).Count); Write-Host ("clean=" + ((@($Script:SubCommands["clean"]["Tags"]) -join ",") -ceq "刪資料")); Write-Host ("noconfirm=" + (-not (@($Script:SubCommands.Values | Where-Object { $_.ContainsKey("Confirm") }).Count)))'
  Assert-Contains 'hello 的標籤集合為空' $r.Host 'hello=0'
  Assert-Contains 'clean 的標籤集合恰為刪資料' $r.Host 'clean=True'
  Assert-Contains '子命令表不再有 Confirm 欄' $r.Host 'noconfirm=True'

  Write-Host '[CLI v14] clean 端到端（PR-OPS-78、72、73）'
  $cd = New-TestPath "clean-$Ver"
  $env1 = @{ HELLO_DIR = $cd }
  $mk = {
    Remove-Item -LiteralPath $cd -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Path "$cd\alpha", "$cd\beta" -Force | Out-Null
  }
  $both = { (Test-Path -LiteralPath "$cd\alpha") -and (Test-Path -LiteralPath "$cd\beta") }
  & $mk
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'clean', '-WhatIf' -Env $env1
  Assert-Equal '-WhatIf 沒有終端機也結束碼 0（不經 Confirm-OpsChange）' 0 $r.ExitCode
  Write-Verdict -Ok (& $both) -Name '-WhatIf 不刪除' -FailName '-WhatIf 卻刪了目錄'
  Assert-Contains '-WhatIf 印出將執行的指令' $r.Output '+ rm -rf'
  & $mk
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'clean' -Env $env1
  Assert-Equal '沒有 -Yes 又沒終端機結束碼 2' 2 $r.ExitCode
  Assert-Contains '訊息點名 -Yes' $r.Output '-Yes'
  Write-Verdict -Ok (& $both) -Name '被拒絕時什麼都沒刪' -FailName '被拒絕卻刪了目錄'
  $before = $r.Output.Substring(0, [Math]::Max(0, $r.Output.IndexOf('-Yes')))
  Assert-Contains '目錄清單先於錯誤訊息輸出（alpha）' $before "$cd\alpha"
  Assert-Contains '目錄清單先於錯誤訊息輸出（beta）' $before "$cd\beta"
  Assert-NotContains '只列出實際存在的目錄' $r.Output 'gamma' '只列出實際存在的目錄'
  & $mk
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'clean', '-Yes' -Env $env1
  Assert-Equal '-Yes 結束碼 0' 0 $r.ExitCode
  Write-Verdict -Ok ((-not (Test-Path -LiteralPath "$cd\alpha")) -and (-not (Test-Path -LiteralPath "$cd\beta"))) -Name '-Yes 刪除 hello 建的目錄' -FailName '-Yes 沒有刪掉目錄'
  New-Item -ItemType Directory -Path "$cd\keep" -Force | Out-Null
  [void](Invoke-SkeletonCli -Shell $Shell -Arguments 'clean', '-Yes' -Env $env1)
  Write-Verdict -Ok (Test-Path -LiteralPath "$cd\keep") -Name '不碰 hello 之外的目錄' -FailName '刪到了 hello 之外的目錄'
  Remove-Item -LiteralPath $cd -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Path $cd -Force | Out-Null
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'hello', '-Pick', 'alpha' -Env $env1
  Assert-Equal 'hello 不要求確認' 0 $r.ExitCode

  Write-Host '[CLI v15] clean -Dir 優先於 HELLO_DIR（PR-OPS-96）'
  $cdd = New-TestPath "clean-dir-$Ver"
  New-Item -ItemType Directory -Path "$cdd\beta", "$cd\beta" -Force | Out-Null
  $r = Invoke-SkeletonCli -Shell $Shell -Arguments 'clean', '-Dir', $cdd, '-Yes' -Env $env1
  Assert-Equal 'clean -Dir -Yes 結束碼 0' 0 $r.ExitCode
  Write-Verdict -Ok ((-not (Test-Path -LiteralPath "$cdd\beta")) -and (Test-Path -LiteralPath "$cd\beta")) -Name '只清 -Dir 指的目錄' -FailName 'clean 沒照 -Dir 清'
}

# ---------- 主流程 ----------
function Invoke-Main {
  # 平台檢查先於一切：非 Windows 不跑任何斷言、不起任何子行程
  if (-not (Test-WindowsHost)) {
    Write-Host '這支測試只在 Windows 跑（PowerShell 測試不跨系統）；非 Windows 不執行任何斷言。'
    return 2
  }
  # SKELETON_TEST_SHELL 只驗一個版本（CI 把兩版拆成平行 job）；不設就兩版都驗
  $all = 'powershell.exe', 'pwsh'
  $wanted = @(if ($env:SKELETON_TEST_SHELL) { $env:SKELETON_TEST_SHELL } else { $all })
  if ($all -notcontains $wanted[0]) {
    Write-Host "!! SKELETON_TEST_SHELL=$env:SKELETON_TEST_SHELL 不是 powershell.exe 或 pwsh：沒有驗證任何版本，不算通過"
    return 1
  }
  $shells = [ordered]@{}
  $missing = @()
  foreach ($name in $wanted) {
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
        Test-LibCore -Shell $shell -Ver $ver
        Test-LibPickers -Shell $shell -Ver $ver
        Test-LibMenu -Shell $shell -Ver $ver
        Test-LibRun -Shell $shell -Ver $ver
        Test-LibTags -Shell $shell -Ver $ver
        Test-LibAsk -Shell $shell -Ver $ver
        Test-CliClean -Shell $shell -Ver $ver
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
