# プロファイル（profile.ps1 など）に登録した関数やエイリアスを実行する。Mochimaru.ps1 から呼ばれる。
# 使い方: Invoke-ProfileCommand.ps1 <コマンド名> <そのコマンドへの引数...>
# param を書くと引数の名前がここで解釈されてしまうので、$args のまま受け取って渡す。

$mochimaruCall = $args
$mochimaruEncoding = New-Object Text.UTF8Encoding $false
[Console]::OutputEncoding = $mochimaruEncoding

# プロファイルのあいさつ文やエラーが結果に混ざらないよう、出力を捨てて読み込む
foreach ($mochimaruProfile in $PROFILE.AllUsersAllHosts, $PROFILE.AllUsersCurrentHost, $PROFILE.CurrentUserAllHosts, $PROFILE.CurrentUserCurrentHost) {
    if (Test-Path -LiteralPath $mochimaruProfile) { . $mochimaruProfile *> $null }
}

# Copilot CLI など UTF-8 で出力するコマンドが文字化けしないよう、プロファイルが変えていても UTF-8 に戻す
[Console]::OutputEncoding = $mochimaruEncoding

# 案内は、アシスタントで選んだ言語で出す（MOCHIMARU_LANGUAGE。訳は lang フォルダーの <言語>.json）
$mochimaruTexts = $null
if ($env:MOCHIMARU_LANGUAGE -match '^[A-Za-z]+(-[A-Za-z]+)?$') {
    try { $mochimaruTexts = [IO.File]::ReadAllText((Join-Path $PSScriptRoot "lang\$env:MOCHIMARU_LANGUAGE.json")) | ConvertFrom-Json } catch { }
}
function Get-MochimaruText([string]$Text) {
    if ($mochimaruTexts -and $mochimaruTexts.$Text) { $mochimaruTexts.$Text } else { $Text }
}

$mochimaruName, $mochimaruArguments = $mochimaruCall
$mochimaruCommand = Get-Command -Name $mochimaruName -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $mochimaruCommand) {
    (Get-MochimaruText 'コマンド「{0}」が、PATH にもプロファイルにも見つかりません。') -f $mochimaruName
    (Get-MochimaruText 'PowerShell {0} の次のプロファイルを探しました。') -f $PSVersionTable.PSVersion.Major
    foreach ($mochimaruProfile in $PROFILE.CurrentUserAllHosts, $PROFILE.CurrentUserCurrentHost) {
        if (Test-Path -LiteralPath $mochimaruProfile) { (Get-MochimaruText '  あり: {0}') -f $mochimaruProfile } else { (Get-MochimaruText '  なし: {0}') -f $mochimaruProfile }
    }
    if ($PSVersionTable.PSVersion.Major -ge 6) { Get-MochimaruText 'Windows PowerShell 5.1 のプロファイルに登録したなら、config.json の powershellPath を "powershell.exe" にしてください。' }
    else { Get-MochimaruText 'PowerShell 7 のプロファイルに登録したなら、config.json の powershellPath を "pwsh.exe" にしてください。' }
    Get-MochimaruText 'PATH に登録したばかりなら、アシスタントを起動し直してください。'
    exit 1
}

# 追加のプロンプト。引数の {prompt} を、環境変数で受け取った文章に置き換える
$mochimaruPrompt = $env:MOCHIMARU_PROMPT
if ($mochimaruPrompt) {
    if ([IO.Path]::GetExtension($mochimaruCommand.Source) -in '.cmd', '.bat' -and $mochimaruPrompt -match '[&|<>^%!"\r\n]') {
        Get-MochimaruText '.cmd / .bat のコマンドには、改行と & | < > ^ % ! " を含むプロンプトを渡せません。'
        exit 1
    }
    # 7.3 より前の PowerShell は、外部コマンドへ渡す " をそのままでは壊してしまう
    if ($PSVersionTable.PSVersion -lt [version]'7.3') { $mochimaruPrompt = [regex]::Replace($mochimaruPrompt, '(\\*)"', '$1$1\"') }
    $mochimaruArguments = @($mochimaruArguments | ForEach-Object { if ("$_".Contains('{prompt}')) { "$_".Replace('{prompt}', $mochimaruPrompt) } else { $_ } })
}

# 会話の続きを同じ場所で動かせるよう、copilot など（MOCHIMARU_WATCH の名前。| 区切り）が呼ばれたときのフォルダーを書き残す。
# 途中で中止されたり、スクリプトが元のフォルダーへ戻ったりしても正しい場所が残るよう、呼ばれた瞬間に書く
if ($env:MOCHIMARU_WATCH -and $env:MOCHIMARU_FOLDER_FILE) {
    $ExecutionContext.InvokeCommand.PostCommandLookupAction = {
        param($mochimaruCalled)
        if ([IO.Path]::GetFileNameWithoutExtension($mochimaruCalled) -in $env:MOCHIMARU_WATCH.Split([char]'|')) {
            [IO.File]::WriteAllText($env:MOCHIMARU_FOLDER_FILE, $ExecutionContext.SessionState.Path.CurrentFileSystemLocation.ProviderPath)
        }
    }
}

# Write-Host の行に目印を付けて出す。もちまるは、コマンド自身の案内（ランチャーの出力）として、たたんで表示する。
# 目印は色の指定と同じ形なので、「結果をコピー」では取り除かれる
# 呼ぶ側が Set-StrictMode を有効にしていても、値を入れる前の変数を読まないよう、先に入れておく
$global:mochimaruHostContinues = $false
function global:Write-Host {
    param(
        [Parameter(Position = 0, ValueFromPipeline = $true, ValueFromRemainingArguments = $true)] $Object,
        [switch] $NoNewline,
        $Separator = ' ',
        $ForegroundColor,
        $BackgroundColor
    )
    begin { $mochimaruParts = New-Object Collections.Generic.List[string] }
    process { foreach ($mochimaruItem in @($Object)) { $mochimaruParts.Add("$mochimaruItem") } }
    end {
        $mochimaruText = ($mochimaruParts -join "$Separator").Replace("`r`n", "`n")
        $mochimaruLines = @($mochimaruText.Split("`n") | ForEach-Object { "$([char]27)[2004m$_" })
        # -NoNewline の続きは同じ行なので、行の先頭の目印は付けない
        if ($global:mochimaruHostContinues) { $mochimaruLines[0] = $mochimaruLines[0].Substring(7) }
        [Console]::Out.Write($mochimaruLines -join "`n")
        if (-not $NoNewline) { [Console]::Out.WriteLine() }
        [Console]::Out.Flush()
        $global:mochimaruHostContinues = [bool]$NoNewline
    }
}

$global:LASTEXITCODE = 0
try { & $mochimaruName @mochimaruArguments }
finally {
    # 別の名前で呼ばれていて気づけなかったときは、最後にいたフォルダーを使う
    if ($env:MOCHIMARU_WATCH -and $env:MOCHIMARU_FOLDER_FILE -and -not [IO.File]::Exists($env:MOCHIMARU_FOLDER_FILE)) {
        [IO.File]::WriteAllText($env:MOCHIMARU_FOLDER_FILE, $ExecutionContext.SessionState.Path.CurrentFileSystemLocation.ProviderPath)
    }
}
exit $global:LASTEXITCODE