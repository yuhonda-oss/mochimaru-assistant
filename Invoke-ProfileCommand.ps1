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

$mochimaruName, $mochimaruArguments = $mochimaruCall
if (-not (Get-Command -Name $mochimaruName -ErrorAction SilentlyContinue)) {
    "コマンド「$mochimaruName」が、PATH にもプロファイルにも見つからないよ。"
    "PowerShell $($PSVersionTable.PSVersion.Major) の次のプロファイルを探したよ。"
    foreach ($mochimaruProfile in $PROFILE.CurrentUserAllHosts, $PROFILE.CurrentUserCurrentHost) {
        if (Test-Path -LiteralPath $mochimaruProfile) { "  あり: $mochimaruProfile" } else { "  なし: $mochimaruProfile" }
    }
    'PowerShell 7 のプロファイルに登録したなら、config.json の powershellPath を "pwsh.exe" にしてね。'
    'PATH に登録したばかりなら、アシスタントを起動し直してみてね。'
    exit 1
}

$global:LASTEXITCODE = 0
& $mochimaruName @mochimaruArguments
exit $global:LASTEXITCODE