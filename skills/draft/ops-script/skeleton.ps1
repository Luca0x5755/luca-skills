<#
.SYNOPSIS
運維腳本骨架（PowerShell）：不帶參數且有終端機時進入選單；帶子命令時直接執行。

.DESCRIPTION
帶子命令時可供排程與其他腳本呼叫；缺值又沒有終端機時，以結束碼 2 結束並說明要補哪個參數。

結束碼：0 完成、1 失敗或操作者取消、2 用法錯誤。未知的子命令由參數繫結器擋下（-File 下結束碼為 1）。

.PARAMETER Command
子命令。不給且有終端機時進入選單；不給且沒有終端機時印用法並結束碼 2。
  hello：支援 -WhatIf，只印將執行的指令，什麼都不改。
  clean：刪除 hello 建立的目錄；先列出將刪的目錄再確認，沒有終端機時要 -Yes；支援 -WhatIf。

.PARAMETER Pick
hello 的挑選：-Pick alpha,gamma 依名稱免互動。

.PARAMETER Dir
hello 的輸出目錄：-Dir ./hello-out 免互動；不給時讀環境變數 HELLO_DIR，兩者都沒有就在終端機提問。
clean 從同一個目錄清除：不給時讀 HELLO_DIR，再沒有就用 ./hello-out，不提問。

.PARAMETER Step
逐步模式：每個步驟前印標題與說明並停下，Enter 執行、a 之後不再停、q 離開。需要終端機。可與 -WhatIf 並用。

.PARAMETER Yes
略過確認：要先確認的子命令（如 clean）不再詢問；沒有終端機時必須帶它。

.PARAMETER Help
顯示這份說明。

.EXAMPLE
./skeleton.ps1 hello -Pick alpha,gamma
建立 alpha、gamma 兩個目錄，免互動。

.EXAMPLE
./skeleton.ps1 hello -Pick beta -WhatIf
只印將執行的指令，什麼都不改。

.EXAMPLE
./skeleton.ps1 hello -Step
逐步執行：每個步驟前停下，讀完說明再按 Enter。

.EXAMPLE
./skeleton.ps1 clean -Yes
刪除 hello 建立的目錄，不詢問（排程與 CI 用）。
#>

# 運維腳本骨架。上方說明區塊給操作者（-Help 印它），維護者筆記寫在這裡的註解。
# 與 #> 之間要空一行：緊接的註解會被 Get-Help 併進最後一個 .EXAMPLE。
# 複製後改名，替換 hello 示範，其餘照結構擴充。
#   - 子命令表是下方的 $SubCommands；ValidateSet 必須是字面值，所以要與它同步（測試會比對）。
#   - 子命令標籤（Tags）是給操作者看的顯示文字，不驅動任何行為。
#     改動系統前要確認的子命令，先列出對象再呼叫 Confirm-OpsChange；需要管理員的子命令在第一行呼叫 Assert-OpsAdmin
#     （Test-OpsAdmin 在區段外、測試可覆寫）：不是管理員就結束碼 2 並印等價指令，不觸發 UAC、不重新啟動。
#   - ops-lib 區段逐字複製、不准手改；要改就改本骨架並升版號，再同步回各腳本。
#   - 測試接縫：環境變數 SKELETON_LIB=1，只定義函式、不跑主流程。複製後把變數名改成 <腳本名>_LIB，三處一起改。
#   - 本檔必須存成 UTF-8 with BOM：沒有 BOM 的非 ASCII 腳本在 Windows PowerShell 5.1 的 ANSI 碼頁上會解析失敗。

# Write-Host 是操作者介面：資料走管線（函式回傳值），畫面走 host。PSAvoidUsingWriteHost 針對的是
# 「該回傳資料卻印出去」，這裡不是，故抑制並註明理由。
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
    Justification = '操作者介面；資料走管線，畫面走 host')]
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Position = 0)]
    [ValidateSet('hello', 'clean')]
    [string]$Command,

    [string[]]$Pick,

    [string]$Dir,

    [switch]$Step,

    [switch]$Yes,

    [switch]$Help
)

# 拒絕被 dot-source：exit 會關掉操作者的 shell。要載入函式請用測試接縫。
if ($MyInvocation.InvocationName -eq '.' -and $env:SKELETON_LIB -ne '1') {
    Write-Host '✗ 不可 dot-source 這支腳本'
    Write-Host '    請直接執行；要在測試中載入函式，設定 SKELETON_LIB=1'
    return
}

# 嚴格模式只是安全網：重要的失敗一律自己攔下、用 Stop-OpsScript 回報。
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

# ---- BEGIN ops-lib v16 ----
# Write-Host 是操作者介面（選單、提示、步驟、結果）：資料走管線，畫面走 host，兩條路不混。
# 本檔頂端的 SuppressMessage 抑制 PSAvoidUsingWriteHost，理由寫在那裡。

# 終端機探針：全區段唯一碰 IsInputRedirected／IsOutputRedirected 的地方，測試取代它來模擬終端機。
function Test-OpsTty {
    param([ValidateSet('In', 'Out')][string]$Stream = 'In')
    if ($Stream -eq 'In') { return -not [Console]::IsInputRedirected }
    return -not [Console]::IsOutputRedirected
}

# 顏色：stdout 非終端機、NO_COLOR 非空、TERM=dumb 任一成立即關閉。可重複呼叫。
function Test-OpsColor {
    if (-not (Test-OpsTty -Stream Out)) { return $false }
    if ($env:NO_COLOR) { return $false }
    if ($env:TERM -eq 'dumb') { return $false }
    return $true
}

# 一行畫面輸出：有色時用 -ForegroundColor，不依賴 ANSI 跳脫碼（5.1 的 conhost 不一定支援）。
# 顏色只有三種意思：紅黃綠是結果、青色 ? 是在等操作者、粗體是段落（host 沒有粗體，標題不上色）。
# 用亮色（Red、Yellow、Green、Cyan）：5.1 視窗預設是深藍底 #012456，DarkRed、DarkBlue 在上面幾乎看不見。
function Write-OpsLine {
    param([string]$Text, [string]$Color = '', [switch]$NoNewline)
    if ($Color -and (Test-OpsColor)) {
        Write-Host $Text -ForegroundColor $Color -NoNewline:$NoNewline
    } else {
        Write-Host $Text -NoNewline:$NoNewline
    }
}

# Write-OpsTagged "[標籤] 內容" [-Indent]：只給標籤上色，內容維持預設色；[SKIP] 不上色。
function Write-OpsTagged {
    param([string]$Line, [string]$Indent = '')
    $tag, $rest = $Line -split ' ', 2
    $color = @{ '[PASS]' = 'Green'; '[WARN]' = 'Yellow'; '[FAIL]' = 'Red' }[$tag]
    if ($Indent) { Write-Host $Indent -NoNewline }
    Write-OpsLine $tag -Color "$color" -NoNewline
    Write-Host " $rest"
}

# Write-OpsAsk 問句 [-NoNewline]：讀輸入的行一律以 ? 開頭；無色時照樣印 ?，意思不只靠顏色。
function Write-OpsAsk {
    param([string]$Text, [switch]$NoNewline)
    Write-OpsLine '?' -Color Cyan -NoNewline
    Write-Host " $Text" -NoNewline:$NoNewline
}

# Stop-OpsScript：先寫錯什麼、再寫怎麼修，然後以 Code 結束（die_with）。
function Stop-OpsScript {
    param([int]$Code = 1, [string]$Title = '發生錯誤', [string[]]$Fix = @())
    Write-OpsLine "✗ $Title" -Color Red
    foreach ($line in $Fix) { Write-Host "    $line" }
    exit $Code
}

# Confirm-Ops 提示：預設 No；只有 y／yes（不分大小寫）回 $true，EOF 也是 No。
# 自寫而不用內建確認：內建的按 Enter 即執行，破壞性動作的預設必須是 No。
function Confirm-Ops {
    param([Parameter(Mandatory)][string]$Prompt)
    Write-OpsAsk "$Prompt [y/N] " -NoNewline
    $ans = [Console]::In.ReadLine()
    return ($null -ne $ans) -and ($ans -match '^(y|yes)$')
}

# Confirm-OpsChange -Prompt [-Yes]：改動系統前的確認，提示由呼叫端寫明會改什麼；呼叫前先列出受影響的對象。
# -Yes 不問就過；沒有 -Yes 又沒終端機就結束碼 2；預設 No（沿用 Confirm-Ops）。
function Confirm-OpsChange {
    param([Parameter(Mandatory)][string]$Prompt, [switch]$Yes)
    if ($Yes) { return $true }
    if (-not (Test-OpsTty -Stream In)) {
        Stop-OpsScript -Code 2 -Title '需要終端機' -Fix '加上 -Yes 表示已確認，或在終端機中執行'
    }
    Confirm-Ops $Prompt
}

# Assert-OpsTty [-Fix]：只看 stdin。缺值要詢問的路徑先過這關，沒有終端機就結束碼 2。
# 修法由呼叫端給（點名該補的參數）；不給才用通用句。
function Assert-OpsTty {
    param([string[]]$Fix = @('改用選項或參數傳入所需的值，或在終端機中執行'))
    if (-not (Test-OpsTty -Stream In)) {
        Stop-OpsScript -Code 2 -Title '需要終端機' -Fix $Fix
    }
}

# ---- 結果回報 ----
# 計數與訊息：每個行程從 0 開始。
$script:NPass = 0; $script:NFail = 0; $script:NWarn = 0; $script:NSkip = 0
$script:Issues = New-Object System.Collections.Generic.List[string]
$script:Cmdlet = $null

# 逐步模式：主流程在 -Step 時把 StepMode 設為真；流水號與 a（之後不再停）的狀態都記在這裡。
$script:StepMode = $false; $script:StepNo = 0; $script:StepAuto = $false

# 繼續指令：Set-OpsRunCommand 記下「腳本名 子命令 原參數」，子命令在互動中問來的值用 Add-OpsResumeArg 補登。
# 什麼都沒記時 Write-OpsResume 不印。$script:BoundArgs 是主流程填入的腳本層繫結參數（已排除 Command、Help）。
$script:ResumeCmd = ''; $script:ResumeExtra = @(); $script:BoundArgs = [ordered]@{}

# Format-OpsArg：值只含安全字元就原樣，否則用單引號包起來，貼回命令列才不會走樣。
function Format-OpsArg {
    param([string]$Value)
    if ($Value -match '^[A-Za-z0-9_.,:/\=+@%-]+$') { return $Value }
    return "'" + $Value.Replace("'", "''") + "'"
}

# Set-OpsRunCommand -Script -Name -Bound：Bound 是原參數（參數名到值）；switch 只印名稱（為 false 則略過），陣列以逗號接起。
# 原參數沒有 -Yes 就絕不加：互動中按過的確認，重跑時要再確認一次。
function Set-OpsRunCommand {
    param([string]$Script, [string]$Name, [System.Collections.IDictionary]$Bound = @{})
    $parts = @($Script, $Name)
    foreach ($key in $Bound.Keys) {
        $val = $Bound[$key]
        if ($val -is [switch]) { if ($val.IsPresent) { $parts += "-$key" }; continue }
        $parts += "-$key"
        $parts += (@($val) | ForEach-Object { Format-OpsArg "$_" }) -join ','
    }
    $script:ResumeCmd = $parts -join ' '
}

# Add-OpsResumeArg -Flag -Value：補登互動問來的值，轉成等價參數（例：-Flag -Pick -Value alpha,gamma）。
function Add-OpsResumeArg {
    param([Parameter(Mandatory)][string]$Flag, [string[]]$Value = @())
    $script:ResumeExtra += $Flag
    if ($Value.Count) { $script:ResumeExtra += (@($Value) | ForEach-Object { Format-OpsArg "$_" }) -join ',' }
}

# Write-OpsResume：印繼續指令，與 [PASS] 及總表同走 Write-OpsLine（host），不進成功輸出串流。沒記過指令就不印。
function Write-OpsResume {
    if (-not $script:ResumeCmd) { return }
    Write-OpsLine ("-> " + ((@($script:ResumeCmd) + $script:ResumeExtra) -join ' '))
}

# Write-OpsStep Title [說明行...]：說明行選填，只在逐步模式印；逐步模式下標題帶流水號，並在印完後停一次。
# 停點由本函式自寫：Enter 執行這一步、a 執行並不再停（仍照印標題與說明）、q 或輸入結束離開；其他輸入重問，沒有跳過。
# q 先印總表、點名停在哪一步之前，結束碼 1。
function Write-OpsStep {
    param([string]$Title, [Parameter(ValueFromRemainingArguments)][string[]]$Note = @())
    if (-not $script:StepMode) { Write-OpsLine "== $Title"; return }
    $script:StepNo++
    Write-OpsLine "== 步驟 $($script:StepNo)：$Title"
    foreach ($line in $Note) { Write-OpsLine "   $line" }
    if ($script:StepAuto) { return }
    while ($true) {
        Write-OpsAsk 'Enter 執行這一步、a 之後不再停、q 離開：' -NoNewline
        $ans = [Console]::In.ReadLine()
        if ($null -eq $ans -or $ans.Trim() -eq 'q') {
            Write-OpsSummary
            Write-OpsLine "停在步驟 $($script:StepNo)：$Title 之前，這一步沒有執行"
            Write-OpsResume
            exit 1
        }
        $ans = $ans.Trim()
        if ($ans -eq '') { return }
        if ($ans -eq 'a') { $script:StepAuto = $true; return }
    }
}

function Write-OpsPass { param([string]$Text) $script:NPass++; Write-OpsTagged "[PASS] $Text" }
function Write-OpsSkip { param([string]$Text) $script:NSkip++; Write-OpsTagged "[SKIP] $Text" }
function Write-OpsWarn {
    param([string]$Text)
    $script:NWarn++; $script:Issues.Add("[WARN] $Text"); Write-OpsTagged "[WARN] $Text"
}
function Write-OpsFail {
    param([string]$Text)
    $script:NFail++; $script:Issues.Add("[FAIL] $Text"); Write-OpsTagged "[FAIL] $Text"
}

# Write-OpsSummary：總表並重列所有 fail 與 warn。
function Write-OpsSummary {
    Write-OpsLine ('總計：pass {0}  fail {1}  warn {2}  skip {3}' -f $script:NPass, $script:NFail, $script:NWarn, $script:NSkip)
    foreach ($line in $script:Issues) { Write-OpsTagged $line -Indent '  ' }
}

# Complete-OpsRun：印總表後結束；有任何 fail 結束碼為 1（並印繼續指令），否則 0。
function Complete-OpsRun {
    Write-OpsSummary
    if ($script:NFail -gt 0) { Write-OpsResume; exit 1 }
    exit 0
}

# Invoke-OpsRun：先印將執行的指令；-WhatIf 時到此為止。會改系統的動作都走它。
# 失敗一律丟例外（呼叫端用 try/catch 記帳）：外部程式的 $LASTEXITCODE 非 0 也算失敗，
# 因為 $ErrorActionPreference = 'Stop' 管不到外部程式。
function Invoke-OpsRun {
    param([Parameter(Mandatory)][string]$Display, [Parameter(Mandatory)][scriptblock]$Action)
    Write-OpsLine "+ $Display"
    if ($script:Cmdlet -and -not $script:Cmdlet.ShouldProcess($Display, 'Run')) { return }
    $global:LASTEXITCODE = 0
    & $Action | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "指令結束碼 ${LASTEXITCODE}：$Display" }
}

# ---- 多選器 ----
# Switch-OpsSelection Sel Lo Hi：切換第 Lo～Hi 項（1 起算）；越界的部分夾掉。陣列是參考型別，原地修改。
function Switch-OpsSelection {
    param([int[]]$Sel, [long]$Lo, [long]$Hi)
    if ($Lo -gt $Hi) { $Lo, $Hi = $Hi, $Lo }
    if ($Lo -lt 1) { $Lo = 1 }
    if ($Hi -gt $Sel.Count) { $Hi = $Sel.Count }
    for ($i = $Lo; $i -le $Hi; $i++) { $Sel[$i - 1] = 1 - $Sel[$i - 1] }
}

# Update-OpsSelection Sel Line：a 全選、n 全不選、「3」「5-7」切換；不認得的記號忽略。
function Update-OpsSelection {
    param([int[]]$Sel, [string]$Line)
    foreach ($tok in ($Line -split '\s+' | Where-Object { $_ })) {
        if ($tok -match '^[aA]$') { for ($i = 0; $i -lt $Sel.Count; $i++) { $Sel[$i] = 1 } }
        elseif ($tok -match '^[nN]$') { for ($i = 0; $i -lt $Sel.Count; $i++) { $Sel[$i] = 0 } }
        elseif ($tok -match '^([0-9]{1,6})-([0-9]{1,6})$') { Switch-OpsSelection $Sel ([long]$Matches[1]) ([long]$Matches[2]) }
        elseif ($tok -match '^[0-9]{1,6}$') { Switch-OpsSelection $Sel ([long]$tok) ([long]$tok) }
    }
}

# Select-OpsMulti [-Checked 編號...] -Title -Items：畫面與提示走 host；確定後管線輸出每個選中的編號（1 起算、遞增）。
# -Checked：預設勾選，與本函式的輸出同形；只是畫面的初始狀態，Enter 照目前勾選確定。編號越界是呼叫端的 bug，以結束碼 1 點名它。
# 取消（q、什麼都沒選就 Enter，或讀到 EOF）什麼都不輸出，由呼叫端用 @(...).Count 決定怎麼收尾。
function Select-OpsMulti {
    param([long[]]$Checked = @(), [Parameter(Mandatory)][string]$Title, [Parameter(Mandatory)][string[]]$Items)
    $sel = New-Object 'int[]' $Items.Count
    foreach ($c in $Checked) {
        if ($c -lt 1 -or $c -gt $Items.Count) {
            Stop-OpsScript -Title "Select-OpsMulti -Checked 的編號無效：$c" -Fix "只能給 1～$($Items.Count) 的編號"
        }
        $sel[$c - 1] = 1
    }
    $w = "$($Items.Count)".Length
    while ($true) {
        Write-OpsAsk "$Title（例：1 3 5-7；a 全選、n 全不選、Enter 確定、q 取消）"
        # 編號在前、標記在後，編號欄寬依項目數；與選單的 `N) 名稱` 對齊。
        for ($i = 0; $i -lt $Items.Count; $i++) {
            $mark = if ($sel[$i]) { 'x' } else { ' ' }
            Write-Host ('  {0}) [{1}] {2}' -f "$($i + 1)".PadLeft($w), $mark, $Items[$i])
        }
        Write-Host '輸入編號：' -NoNewline
        $line = [Console]::In.ReadLine()
        if ($null -eq $line) { return }
        if (-not $line.Trim()) { break }
        if ($line.Trim() -match '^[qQ]$') { return }
        Update-OpsSelection $sel $line
    }
    for ($i = 0; $i -lt $Items.Count; $i++) { if ($sel[$i]) { $i + 1 } }
}

# ---- 單選器 ----
# Select-OpsOne -Title -Items [-Help]：畫面與提示走 host；輸入有效編號即選定，管線輸出該編號（1 起算）。
# Enter、q 或讀到 EOF 什麼都不輸出；越界或看不懂的輸入說明後重問（只讀一個值，忽略它等於沒反應）。
# -Help：Items 的最後一項改畫成 0 號列（列文字由呼叫端與其他項目用同一套欄位排好），選 0 就執行該區塊
# （它寫進管線的也改印到 host）再重畫；0 在迴圈內消化，永遠不輸出。
function Select-OpsOne {
    param([Parameter(Mandatory)][string]$Title, [Parameter(Mandatory)][string[]]$Items, [scriptblock]$Help)
    $helpRow = ''
    if ($Help) { $helpRow = $Items[-1]; $Items = @($Items | Select-Object -SkipLast 1) }
    $w = "$($Items.Count)".Length
    while ($true) {
        Write-OpsAsk "$Title（q 取消）"
        for ($i = 0; $i -lt $Items.Count; $i++) {
            Write-Host ('  {0}) {1}' -f "$($i + 1)".PadLeft($w), $Items[$i])
        }
        if ($Help) { Write-Host ('  {0}) {1}' -f '0'.PadLeft($w), $helpRow) }
        Write-Host '輸入編號：' -NoNewline
        $line = [Console]::In.ReadLine()
        if ($null -eq $line) { return }
        $line = $line.Trim()
        if ($line -eq '' -or $line -eq 'q') { return }  # -eq 不分大小寫，Q 也算
        if ($Help -and $line -match '^[0-9]{1,6}$' -and [int]$line -eq 0) {
            & $Help | ForEach-Object { Write-Host $_ }
            continue
        }
        if ($line -match '^[0-9]{1,6}$' -and [int]$line -ge 1 -and [int]$line -le $Items.Count) { return [int]$line }
        Write-Host "無效的選項：$line"
    }
}

# Resolve-OpsPick -Flag -Raw -Items：無人值守時的挑選。Raw 是逗號分隔的項目名稱，逐一與項目整串精確比對（分大小寫）；
# 輸出與 Select-OpsMulti 相同（管線輸出每個編號、1 起算、遞增、不重複），呼叫端兩條路共用同一段收尾。
# 收名稱不收編號：編號跟著清單順序走，清單一改，排程裡的編號就指到別的項目。
# 空值或任何一個不認得的名稱都以結束碼 2 結束，訊息列出可用的名稱。
function Resolve-OpsPick {
    param([Parameter(Mandatory)][string]$Flag, [string[]]$Raw, [Parameter(Mandatory)][string[]]$Items)
    $hint = "可用的名稱（逗號分隔）：$($Items -join ',')"
    $vals = @($Raw | ForEach-Object { $_ -split ',' })
    if ($vals.Count -eq 0) { Stop-OpsScript -Code 2 -Title "$Flag 沒有值" -Fix $hint }
    $sel = New-Object 'bool[]' $Items.Count
    foreach ($v in $vals) {
        # IndexOf 用字串的 Equals：序數比對、分大小寫；-eq／-contains 不分大小寫，不能用。
        $i = [Array]::IndexOf($Items, $v)
        if ($i -lt 0) {
            $shown = if ($v) { $v } else { '（空）' }
            Stop-OpsScript -Code 2 -Title "$Flag 的值無效：$shown" -Fix $hint
        }
        $sel[$i] = $true
    }
    for ($i = 0; $i -lt $Items.Count; $i++) { if ($sel[$i]) { $i + 1 } }
}

# Resolve-OpsPickOne -Flag -Raw -Items：Resolve-OpsPick 的單選版，Select-OpsOne 的無人值守路徑；給了不只一個名稱就以結束碼 2 結束。
function Resolve-OpsPickOne {
    param([Parameter(Mandatory)][string]$Flag, [string[]]$Raw, [Parameter(Mandatory)][string[]]$Items)
    $picks = @(Resolve-OpsPick -Flag $Flag -Raw $Raw -Items $Items)
    if ($picks.Count -gt 1) {
        Stop-OpsScript -Code 2 -Title "$Flag 只能選一個：$($Raw -join ',')" -Fix '只給一個名稱，不要用逗號列出多個'
    }
    $picks
}

# ---- 輸入 ----
# Read-OpsValue -Flag -Value [-Default] [-Check] -Prompt：自由值（如路徑）的唯一入口，管線輸出採用的值。
# -Value 有值：只跑檢查，不合格結束碼 2、合格就採用，不提問也不補登（原參數已記下）。
# -Value 沒值：沒有終端機結束碼 2、點名旗標（預設輸入不在無人值守時採用）；有終端機就提問——
#   Enter 有預設輸入就採用、沒有就重問；檢查不合格印理由後重問；輸入結束印繼續指令、結束碼 1；沒有取消字，q 是普通值。
#   成功就 Add-OpsResumeArg，繼續指令重跑時不再問。值會印進繼續指令，所以不可問機密。
# -Check 區塊收一個值（$args[0]）；不合格時輸出理由字串，合格什麼都不輸出。
function Read-OpsValue {
    param(
        [Parameter(Mandatory)][string]$Flag, [string]$Value = '', [string]$Default = '',
        [scriptblock]$Check, [Parameter(Mandatory)][string]$Prompt
    )
    if ($Value) {
        $why = Get-OpsValueProblem $Check $Value
        if ($why) { Stop-OpsScript -Code 2 -Title "$Flag 的值無效：$Value" -Fix $why }
        return $Value
    }
    Assert-OpsTty -Fix "改用 $Flag 指定，或在終端機中執行"
    $shown = if ($Default) { " [$Default] " } else { ' ' }
    while ($true) {
        Write-OpsAsk "$Prompt$shown" -NoNewline
        $line = [Console]::In.ReadLine()
        if ($null -eq $line) { Stop-OpsAsk $Flag }
        if (-not $line) { $line = $Default }
        if (-not $line) { continue }
        $why = Get-OpsValueProblem $Check $line
        if (-not $why) { break }
        Write-Host $why
    }
    Add-OpsResumeArg -Flag $Flag -Value $line
    $line
}

# Get-OpsValueProblem 區塊 值：沒給檢查區塊就沒有問題；給了就回傳它的理由（空字串表示合格）。
function Get-OpsValueProblem {
    param([scriptblock]$Check, [string]$Value)
    if ($Check) { "$(& $Check $Value)" }
}

# Stop-OpsAsk 旗標：讀到輸入結束就是放棄，印繼續指令讓操作者補上旗標重跑。
function Stop-OpsAsk {
    param([string]$Flag)
    Write-Host ''
    Write-OpsLine "✗ 已取消：沒有讀到 $Flag 的值" -Color Red
    Write-OpsResume
    exit 1
}
# ---- END ops-lib ----

$SelfPath = $PSCommandPath
$ScriptName = Split-Path -Leaf $SelfPath

# 子命令表：選單與分派都讀它。Fn 是處理函式；新增子命令 = 加一列 + 一個函式 + ValidateSet 補一個值。
# Tags 是給操作者看的顯示文字，作者自由命名（建議見 TAGS.md，每行最多三個）；沒有標籤也要寫 Tags = @()，讓測試鎖住空集合。
$SubCommands = [ordered]@{
    hello = @{ Desc = '示範：挑選並建立目錄'; Fn = 'Invoke-Hello'; Tags = @() }
    clean = @{ Desc = '示範：刪除 hello 建立的目錄'; Fn = 'Invoke-Clean'; Tags = @('刪資料') }
}

# 目前執行的子命令名稱：分派器進子命令前填入，Assert-OpsAdmin 的訊息用它。
$script:OpsCurrentCommand = ''

# Get-OpsRowTags：照宣告順序回傳子命令的標籤，不檢查詞、不重排。
function Get-OpsRowTags {
    param([string]$Name)
    @($SubCommands[$Name]['Tags'] | Where-Object { $_ })
}

# Get-OpsHelpField 物件 欄位：Get-Help 物件缺欄位是常態（沒寫說明的 -WhatIf 就沒有 description），StrictMode 下直接取會丟例外。
function Get-OpsHelpField {
    param([object]$Object, [string]$Name)
    if ($null -eq $Object) { return }
    $prop = $Object.PSObject.Properties[$Name]
    if ($prop) { $prop.Value }
}

# Get-OpsHelpLine 段落...：把 Get-Help 的段落物件（帶 .Text）攤成行，去掉行尾空白與頭尾空行；段落之間的空行保留。
function Get-OpsHelpLine {
    param([object[]]$Block = @())
    $lines = @($Block | Where-Object { $_ } | ForEach-Object { "$(Get-OpsHelpField $_ 'Text')" -split '\r?\n' } | ForEach-Object { $_.TrimEnd() })
    $first = 0; $last = $lines.Count - 1
    while ($first -le $last -and -not $lines[$first]) { $first++ }
    while ($last -ge $first -and -not $lines[$last]) { $last-- }
    if ($first -gt $last) { return }
    $lines[$first..$last]
}

# Format-OpsUsageParam 參數 [-Bare]：語法段的一格，例 [[-Command] <String>]、[-Yes]；-Bare 只印 -Command <String>。
function Format-OpsUsageParam {
    param([object]$Param, [switch]$Bare)
    $isSwitch = $Param.type.name -eq 'SwitchParameter'
    $name = if ($isSwitch -or $Bare) { "-$($Param.name)" } elseif ($Param.position -ne 'named') { "[-$($Param.name)]" } else { "-$($Param.name)" }
    $cell = if ($isSwitch) { $name } else { "$name <$($Param.type.name)>" }
    if ($Bare -or $Param.required -eq 'true') { return $cell }
    "[$cell]"
}

# Write-Usage：-Help 的內容只來自檔頭說明區塊，排版自己做。Get-Help -Detailed 原樣輸出會帶 CommonParameters 樣板、
# REMARKS、沒寫說明的 -Confirm、範例後成串的空行與行尾空白。範例的說明在 7 併進 code、在 5.1 放進 remarks，攤平後同形。
function Write-Usage {
    $h = Get-Help $SelfPath -Full
    $params = @($h.parameters.parameter | Where-Object { $_.name -ne 'Confirm' })
    $syntax = @($params | ForEach-Object { Format-OpsUsageParam $_ }) -join ' '
    $out = @("用法：$ScriptName $syntax", '', "$($h.Synopsis)".Trim(), '')
    $out += @(Get-OpsHelpLine (Get-OpsHelpField $h 'description'))
    $out += '', '參數：'
    foreach ($p in $params) {
        $desc = @(Get-OpsHelpLine (Get-OpsHelpField $p 'description'))
        if ($desc.Count -eq 0) { continue }
        $out += '  ' + (Format-OpsUsageParam $p -Bare)
        $out += @($desc | ForEach-Object { if ($_) { "      $_" } else { '' } })
    }
    $out += '', '範例：'
    foreach ($e in @(Get-OpsHelpField (Get-OpsHelpField $h 'examples') 'example')) {
        $lines = @(Get-OpsHelpLine (@([pscustomobject]@{ Text = $e.code }) + @(Get-OpsHelpField $e 'remarks')))
        $out += '  ' + $lines[0]
        $out += @($lines | Select-Object -Skip 1 | ForEach-Object { "      $_" })
    }
    Write-Host ($out -join [Environment]::NewLine)
}

# 用法錯誤：先印用法，再以結束碼 2 收尾。
function Stop-OpsUsage {
    param([string]$Title, [string[]]$Fix = @())
    Write-Usage
    Stop-OpsScript -Code 2 -Title $Title -Fix $Fix
}

# 身分探針：目前是不是 Windows 系統管理員。包成函式讓測試覆寫（比照 Test-OpsTty）；只支援 Windows。
function Test-OpsAdmin {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Assert-OpsAdmin：需要管理員的子命令在第一行呼叫；不是管理員就結束碼 2，什麼都還沒做。
# 不觸發 UAC、不重新啟動：只印等價指令，由操作者自己開系統管理員的 PowerShell。-WhatIf 不豁免。
function Assert-OpsAdmin {
    if (Test-OpsAdmin) { return }
    Write-OpsLine "✗ 子命令 $($script:OpsCurrentCommand) 需要系統管理員權限" -Color Red
    Write-Host '    請以系統管理員身分開啟 PowerShell，再執行：'
    Write-OpsResume
    exit 2
}

function Invoke-OpsCommand {
    param([string]$Name)
    if (-not $SubCommands.Contains($Name)) { Stop-OpsUsage "未知子命令：$Name" '用 -Help 查看可用的子命令' }
    $script:OpsCurrentCommand = $Name
    Set-OpsRunCommand -Script $ScriptName -Name $Name -Bound $script:BoundArgs
    & $SubCommands[$Name].Fn
}

# 標籤欄：[標籤 標籤]；任一列有標籤時其餘列補空白到最寬的標籤欄，全表都沒有就不留欄。
# 顯示寬度：中日韓字元算 2 欄，其餘算 1 欄（近似值，夠用於補空白）。
function Get-OpsDisplayWidth {
    param([string]$Text)
    $w = 0
    foreach ($c in $Text.ToCharArray()) { $w += if ([int]$c -ge 0x1100) { 2 } else { 1 } }
    $w
}

function Format-OpsTagCol {
    param([string[]]$Tags = @())
    if ($Tags.Count -eq 0) { return '' }
    '[' + ($Tags -join ' ') + ']'
}

function Format-OpsMenuDesc {
    param([string]$Col, [int]$Width, [string]$Desc)
    if ($Width -eq 0) { return $Desc }
    $Col + (' ' * ($Width - (Get-OpsDisplayWidth $Col))) + ' ' + $Desc
}

# 選單：子命令選單就是一次 Select-OpsOne；選了就先印等價指令再執行，取消結束碼 1。
function Invoke-OpsMenu {
    $names = @($SubCommands.Keys)
    $cols = @{}
    foreach ($n in $names) { $cols[$n] = Format-OpsTagCol -Tags @(Get-OpsRowTags $n) }
    $width = 0
    foreach ($n in $names) { $width = [Math]::Max($width, (Get-OpsDisplayWidth $cols[$n])) }
    $items = @($names | ForEach-Object { '{0,-10} {1}' -f $_, (Format-OpsMenuDesc -Col $cols[$_] -Width $width -Desc $SubCommands[$_].Desc) })
    $items += '{0,-10} {1}' -f 'help', (Format-OpsMenuDesc -Col '' -Width $width -Desc '顯示說明')  # 0 號列，與子命令列同一套欄位
    $idx = @(Select-OpsOne -Title '要做什麼？' -Items $items -Help { Write-Usage })
    if ($idx.Count -eq 0) { exit 1 }
    $name = $names[$idx[0] - 1]
    $stepArg = if ($script:StepMode) { ' -Step' } else { '' }
    Write-Host "-> $ScriptName $name$stepArg"
    Invoke-OpsCommand $name
}
# hello 的項目：示範多選器與結果總表，換成腳本真正的選項。
$HelloItems = @('alpha', 'beta', 'gamma')

# -Pick、-Dir 的繫結結果：函式讀不到腳本的 $PSBoundParameters，主流程啟動時再填。
$script:HasPick = $false
$script:BoundPick = @()
$script:BoundDir = ''

function Invoke-Hello {
    Write-OpsStep '建立目錄' `
        '在 -Dir（或 HELLO_DIR）下建立所選的目錄' `
        '目錄已存在不會出錯，重跑只是再建一次；停在這裡，已建好的目錄會留著'
    # 提問放在用到它的步驟裡，問句先講用途。HELLO_DIR 是操作者明確設的值，視同 -Dir。
    $given = if ($script:BoundDir) { $script:BoundDir } else { "$env:HELLO_DIR" }
    $dir = Read-OpsValue -Flag '-Dir' -Value $given -Default './hello-out' `
        -Prompt '要建在哪個目錄？之後 clean 要帶同一個 -Dir 才清得到：'
    if ($script:HasPick) {
        $picks = @(Resolve-OpsPick -Flag '-Pick' -Raw $script:BoundPick -Items $HelloItems)
    } else {
        Assert-OpsTty -Fix '改用 -Pick 指定名稱（例：-Pick alpha,gamma），或在終端機中執行'
        # 已存在的目錄預設勾選：預設勾選只是畫面初始狀態，操作者按 Enter 才算選定
        $existing = @(for ($i = 0; $i -lt $HelloItems.Count; $i++) {
                if (Test-Path -LiteralPath (Join-Path $dir $HelloItems[$i]) -PathType Container) { $i + 1 }
            })
        $picks = @(Select-OpsMulti -Checked $existing -Title '要建立哪些目錄？' -Items $HelloItems)
        if ($picks.Count -eq 0) { Stop-OpsScript -Title '已取消' -Fix '沒有選任何項目，什麼都沒做' }
        # 互動挑的名稱補登成 -Pick：照繼續指令重跑就不會再進多選器
        Add-OpsResumeArg -Flag '-Pick' -Value @($picks | ForEach-Object { $HelloItems[$_ - 1] })
    }
    foreach ($idx in $picks) {
        $name = $HelloItems[$idx - 1]
        $target = Join-Path $dir $name
        # 失敗要記帳而不是中止：try/catch 接住，結果交給 Complete-OpsRun 決定結束碼。
        try {
            Invoke-OpsRun -Display "mkdir -p $target" -Action {
                New-Item -ItemType Directory -Force -Path $target | Out-Null
                # New-Item -Force 在父路徑是檔案時靜默不做事、不丟錯，所以事後驗證結果。
                if (-not (Test-Path -LiteralPath $target -PathType Container)) { throw "目錄沒有建立：$target" }
            }
            Write-OpsPass "建立 $name"
        } catch {
            Write-OpsFail "建立 ${name}：$($_.Exception.Message)"
        }
    }
    Complete-OpsRun
}

# clean：刪除 hello 建立的目錄。先列出將刪的目錄，再確認，通過後經 Invoke-OpsRun 刪除。
# -WhatIf 只印指令、不問（與 Invoke-OpsRun 的 -WhatIf 一致）。
function Invoke-Clean {
    $dir = if ($script:BoundDir) { $script:BoundDir } elseif ($env:HELLO_DIR) { $env:HELLO_DIR } else { './hello-out' }
    $targets = @($HelloItems | ForEach-Object { Join-Path $dir $_ } | Where-Object { Test-Path -LiteralPath $_ -PathType Container })
    Write-OpsStep '刪除目錄' '刪除 hello 建立的目錄（-Dir 或 HELLO_DIR 下的 alpha、beta、gamma）' '刪除後無法復原；沒有可刪的目錄就什麼都不做'
    if ($targets.Count -eq 0) { Write-OpsSkip '沒有 hello 建立的目錄'; Complete-OpsRun }
    Write-OpsLine '將刪除：'
    foreach ($t in $targets) { Write-OpsLine "  $t" }
    if (-not $WhatIfPreference) {
        # 提問先講原因（這些是什麼、為什麼不能回頭），再問要不要做。
        if (-not (Confirm-OpsChange -Prompt '以上是 hello 建立的示範目錄，刪了無法復原。刪除？' -Yes:$Yes)) {
            Stop-OpsScript -Title '已取消' -Fix '沒有刪除任何東西'
        }
    }
    foreach ($t in $targets) {
        try {
            Invoke-OpsRun -Display "rm -rf $t" -Action { Remove-Item -LiteralPath $t -Recurse -Force }
            Write-OpsPass "刪除 $t"
        } catch {
            Write-OpsFail "刪除 ${t}：$($_.Exception.Message)"
        }
    }
    Complete-OpsRun
}

function Invoke-Main {
    if ($Help) { Write-Usage; exit 0 }
    # -Step 需要終端機：沒有就在動手前結束碼 2，點名拿掉 -Step
    if ($script:StepMode) { Assert-OpsTty -Fix '拿掉 -Step，或在終端機中執行' }
    if ($Command) { Invoke-OpsCommand $Command; return }
    if (Test-OpsTty -Stream In) { Invoke-OpsMenu; return }
    Stop-OpsUsage '未指定子命令' '帶上子命令，或在終端機中執行以進入選單'
}

if ($env:SKELETON_LIB -ne '1') {
    $script:Cmdlet = $PSCmdlet
    $script:BoundPick = $Pick
    $script:BoundDir = $Dir
    $script:HasPick = $PSBoundParameters.ContainsKey('Pick')
    $script:StepMode = [bool]$Step
    foreach ($key in $PSBoundParameters.Keys) {
        if ($key -ne 'Command' -and $key -ne 'Help') { $script:BoundArgs[$key] = $PSBoundParameters[$key] }
    }
    Invoke-Main
}
