# もちまるアシスタント本体（Windows PowerShell 5.1 / PowerShell 7 + WPF）
# このファイルは BOM 付き UTF-8 で保存してください（BOM が無いと日本語が壊れます）。

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing

$AppRoot = $PSScriptRoot
$DefaultConfigPath = Join-Path $AppRoot 'config.json'
$ProfileRunnerPath = Join-Path $AppRoot 'Invoke-ProfileCommand.ps1'
$DataFolder = Join-Path $env:USERPROFILE '.mochimaru'
$UserConfigPath = Join-Path $DataFolder 'config.json'
$PositionPath = Join-Path $DataFolder 'position.txt'
$CharacterPath = Join-Path $DataFolder 'character.txt'
$LayoutPath = Join-Path $DataFolder 'layout.txt'      # 進捗ウィンドウの表示（chat / log）
$TemplatesPath = Join-Path $DataFolder 'prompts.json'
$LanguagePath = Join-Path $DataFolder 'language.txt'      # 表示する言語（ja / en など）
$LanguageFolder = Join-Path $AppRoot 'lang'      # 日本語の文と、その訳。<言語>.json
$RunKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$RunName = 'MochimaruAssistant'
$PowerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'     # 7 から起動されても 5.1 を指す
$AutoStartCommand = '"{0}" -NoProfile -STA -ExecutionPolicy RemoteSigned -WindowStyle Hidden -File "{1}"' -f $PowerShellExe, (Join-Path $AppRoot 'Mochimaru.ps1')

# 画面に出す文言。左がキャラクター用の共通のセリフ、右が work モード用。
# キャラクターの XAML に Say.名前 があれば、そちらを使う。ほかの言語では、lang フォルダーの訳を使う
$Phrases = @{
    # {0} は番号。Failed は {0} が終了コード、TimedOut は {0} が秒数で、{1} が番号
    Greeting  = 'お問い合わせ番号をおしえてね！', 'お問い合わせ番号を入力してください。'
    Working   = '{0} を処理しているよ…', '{0} を処理しています。'
    Done      = '{0} の処理、できたよ！', '{0} の処理が完了しました。'
    Empty     = '番号が空っぽだよ。入力してね。', '番号が入力されていません。'
    Invalid   = '番号の形がちがうみたい。もういちど見てみてね。', '番号の形式が正しくありません。'
    Queued    = '{0} は順番待ちだよ。空いたら始めるね。', '{0} は順番待ちです。空き次第、開始します。'
    Failed    = '{1} は、うまくいかなかったみたい…（終了コード {0}）', '{1} の処理に失敗しました（終了コード {0}）。'
    Cancelled = '{1} の処理を中止したよ。', '{1} の処理を中止しました。'
    TimedOut  = '{1} は{0}秒たっても終わらないから、中止したよ。', '{1} は {0} 秒以内に終わらなかったため、中止しました。'
    Saved     = '定型文に追加したよ。', '定型文に追加しました。'
    CannotRun = '実行できなかったよ。設定をたしかめてほしいな…', '実行できませんでした。設定を確認してください。'

    # エラーと確認。{0} と {1} はファイルの場所や詳細
    OpenConfigFailed   = '設定ファイルをひらけなかったよ…', '設定ファイルを開けませんでした。'
    NoConfig           = "config.json が見つからないよ。`n{0}", "config.json が見つかりません。`n{0}"
    BadConfig          = "config.json の書き方がおかしいみたい。パスの \ は \\ と2つ書いてね。`n{0}`n{1}", "config.json の書式に誤りがあります。パスの \ は \\ と書いてください。`n{0}`n{1}"
    NoTarget           = 'config.json の command と scriptPath が、どちらも空っぽだよ。', 'config.json の command と scriptPath が、どちらも空です。'
    NoScript           = "スクリプトが見つからないよ。`n{0}", "スクリプトが見つかりません。`n{0}"
    NoShell            = "{0} が見つからないよ。`nPowerShell 7 を入れるか、config.json の powershellPath を `"powershell.exe`" にしてね。", "{0} が見つかりません。`nPowerShell 7 をインストールするか、config.json の powershellPath を `"powershell.exe`" にしてください。"
    BadCharacters      = 'この種類のコマンド（.cmd / .bat）には、& | < > ^ % ! " を渡せないよ。', 'この種類のコマンド（.cmd / .bat）には、& | < > ^ % ! " を渡せません。'
    BadFileType        = "この種類のファイルは実行できないよ（.ps1 / .cmd / .bat / .exe だけ）。`n{0}", "この種類のファイルは実行できません（.ps1 / .cmd / .bat / .exe のみ）。`n{0}"
    NoFolder           = "会話をしていたフォルダーが見つからないよ。`n{0}", "会話をしていたフォルダーが見つかりません。`n{0}"
    NoFollowUp         = 'config.json の followUpCommand が空っぽだよ。', 'config.json の followUpCommand が空です。'
    BadNumber          = '「{0}」には、0 以上の整数を入れてね。', '「{0}」には、0 以上の整数を入力してください。'
    BadPattern         = "「番号の形」の正規表現がおかしいみたい。`n{0}", "「番号の形」の正規表現に誤りがあります。`n{0}"
    BadEncoding        = '「結果の文字コード」の {0} は使えないよ。', '「結果の文字コード」の {0} は使用できません。'
    NeedCommand        = '「コマンド・関数」に名前を入れてね。', '「コマンド・関数」を入力してください。'
    NeedScript         = '「スクリプト」の場所を入れてね。', '「スクリプト」の場所を入力してください。'
    SettingsSaved      = '保存したよ。次の実行から使うね。', '保存しました。次の実行から反映されます。'
    SettingsUnsaved    = "保存できなかったよ…`n{0}", "保存できませんでした。`n{0}"
    SettingsLocked     = "{0}`n「ファイルを直接ひらく」で直してから、この画面を開き直してね。", "{0}`n「ファイルを直接ひらく」で修正してから、この画面を開き直してください。"
    WarnSession        = '注意: 会話を続ける引数に {{session}} がないので、どの会話の続きかが伝わらないよ。', '注意: 会話を続ける引数に {{session}} がないため、どの会話の続きかが伝わりません。'
    WarnPrompt         = '注意: 追加のプロンプトの引数に {{prompt}} がないので、入力した文章が渡らないよ。', '注意: 追加のプロンプトの引数に {{prompt}} がないため、入力した文章が渡りません。'
    AskDiscard         = '設定の変更を、保存せずに捨てる？', '設定の変更を保存せずに破棄しますか？'
    ToolFailed         = 'ツールが失敗したよ', 'ツールが失敗しました'
    NoToolOutput       = '（出力なし）', '（出力なし）'
    FinalAnswer        = '最終回答', '最終回答'
    TaskNotDone        = '完了できなかったよ', '完了できませんでした'
    Launching          = '{0} を起動しています…', '{0} を起動しています…'
    CodeBlock          = '出力 {0} 行', '出力 {0} 行'
    OutputCut          = '…（前のほうは省略したよ。全部ほしいときは「結果をコピー」を使ってね）', '…（前の部分は省略しています。全文は「結果をコピー」で取得できます）'
    Truncated          = '…(長いので、前のほうを省略したよ)', '…(長いため、前の部分を省略しました)'
    TemplateUnreadable = '定型文を読み込めなかったよ…', '定型文を読み込めませんでした。'
    TemplateKept       = "元のファイルはここに残したよ。`n{0}", "元のファイルは次の場所に残してあります。`n{0}"
    TemplateUnsaved    = '定型文を保存できなかったよ…', '定型文を保存できませんでした。'
    AskDelete          = '「{0}」を削除する？', '「{0}」を削除しますか？'
    AskStop            = '{0} 件がまだ終わっていないよ。中止しておわる？', '{0} 件が終わっていません。中止して終了しますか？'
    AskExit            = '進捗ウィンドウの結果は消えるけど、おわる？', '進捗ウィンドウの結果は消えます。終了しますか？'
    Crashed            = "エラーで止まっちゃった…`n`n{0}", "エラーが発生したため、終了します。`n`n{0}"

    # ボタンや見出し
    Tip           = 'クリック: 吹き出し / ドラッグ: 移動 / 右クリック: メニュー', 'クリック: 入力欄 / ドラッグ: 移動 / 右クリック: メニュー'
    RunLabel      = 'おねがい', '実行'
    PromptHint    = 'プロンプト（なくてもOK）', 'プロンプト（任意）'
    FolderLabel   = 'フォルダーをひらく', 'フォルダーを開く'
    CodeLabel     = 'VS Code でひらく', 'VS Code で開く'
    TerminalLabel = 'ターミナルでひらく', 'ターミナルで開く'
    ClearHistoryLabel = '履歴をクリア', '履歴をクリア'
    AskClearHistory = 'この番号の出力を消す？Copilot との会話は残るから、追加のプロンプトで続けられるよ。', 'この番号の出力を消去しますか？Copilot との会話は残るため、追加のプロンプトで続けられます。'
    SendLabel     = '送る', '送信'
    ClearLabel    = '終わったものを片づける', '終了した処理を消去'
    NoJob         = '番号を渡すと、ここに進捗が出るよ。', '番号を実行すると、ここに進捗が表示されます。'
    DoneLabel     = 'できた', '完了'
    EmptyTemplate = '（からっぽ）', '（空）'
    Copied        = 'コピーしたよ！', 'コピーしました'
    CopyFailed    = 'もういちど押してね', 'もう一度押してください'
    HideLabel     = 'かくす', '隠す'
    ShowLabel     = 'よぶ', '表示'
    ExitLabel     = 'おわる', '終了'
}
$CodeOpenLines = 0            # 回答の外のコードブロックは、この行数までは開いたまま、超えたらたたむ（0 なら 1 行でもたたむ。見出しに 1 行目が出る）
$MaxOutputLength = 2000000     # 1 件あたりの文字数。超えたら、前のほうを捨てて $KeepOutputLength まで減らす（最後の回答は必ず残す）
$KeepOutputLength = 1500000
$MaxShownLength = 60000        # 番号を切り替えたときに表示する文字数（色分けに時間がかかるため）

$MascotScale = 0.36      # キャラクターを表示する倍率。絵は 170×164 で描いてあり、work モードのアイコン（52）と同じくらいにする
$CharacterParts = 'EyesNormal', 'EyesHappy', 'EyesSad', 'MouthNormal', 'MouthHappy', 'MouthSad', 'EyeScale'

$script:jobs = New-Object Collections.Generic.List[hashtable]      # 受け付けた順
$script:maxParallel = 0
$script:calls = @{}       # 番号ごとの、受け付けた回数
$script:working = $false
$script:jobsOpened = $false
$script:imeBefore = $null
$script:chatLayout = $true      # 進捗ウィンドウの出力をチャットのように並べる
$script:outputView = $null      # 進捗ウィンドウの出力欄の、色分けの途中経過
$script:templates = New-Object Collections.Generic.List[hashtable]      # 定型文。Name と Text
$script:loadingTemplate = $false
$script:templateTarget = $null      # 定型文を入れる欄
$script:focusAfterMenu = $null      # 定型文のメニューが閉じたら、フォーカスを移す欄
$script:settingsLoaded = $null      # 設定画面を開いたときの、各欄の文字。$null なら編集できない
$script:character = $null     # いま出ているもの。work モードではアイコン（$workLook）
$script:mascot = $null       # work モードをやめたときに戻すキャラクター
$script:tray = $null
$script:languages = [ordered]@{}      # 選べる言語。コードごとに Name・Culture・Font・Texts
$script:language = 'ja'
$script:texts = @{}       # 日本語の文 → いまの言語の訳
$script:textTargets = New-Object Collections.Generic.List[hashtable]      # 訳して置いた文字。言語を切り替えたら訳し直す
$script:loadingLanguage = $false

# ---- 設定 ----

# 自分用の設定があれば、付属の config.json の代わりに使う
function Get-ConfigPath {
    if (Test-Path -LiteralPath $UserConfigPath -PathType Leaf) { $UserConfigPath } else { $DefaultConfigPath }
}

# 自分用の設定がなければ、いまの設定を写してから開く
function Open-Config {
    try {
        if (-not (Test-Path -LiteralPath $UserConfigPath)) {
            [void](New-Item -ItemType Directory -Force $DataFolder)
            Copy-Item -LiteralPath $DefaultConfigPath -Destination $UserConfigPath
        }
        Start-Process notepad.exe -ArgumentList "`"$UserConfigPath`""
    }
    catch {
        Show-Message (Get-Phrase 'OpenConfigFailed') 'Sad' $_.Exception.Message
        $ui.Bubble.Visibility = 'Visible'
    }
}

# config.json を、書かれたままの値で読む。書かれていない項目は初期値になる
function Read-Config {
    $configPath = Get-ConfigPath
    $config = @{
        command         = ''
        scriptPath      = ''
        parameterName   = ''
        promptParameterName = ''
        extraArguments  = @()
        inputPattern    = '^[0-9A-Za-z][0-9A-Za-z-]{0,31}$'
        inputHint       = '例: 12345678'
        powershellPath  = 'pwsh.exe'
        executionPolicy = 'RemoteSigned'
        timeoutSeconds  = 3600
        maxParallel     = 5
        followUpCommand   = ''
        followUpArguments = @('--resume={session}', '--prompt={prompt}')
        terminalArguments = @('--resume={session}')
        outputEncoding  = ''
        folderOpener    = 'explorer'      # 「フォルダーをひらく」で使うアプリ。explorer / vscode
    }
    if (-not (Test-Path -LiteralPath $configPath)) { throw (Get-Phrase 'NoConfig' $configPath) }
    try { $json = [IO.File]::ReadAllText($configPath) | ConvertFrom-Json }
    catch { throw (Get-Phrase 'BadConfig' $configPath $_.Exception.Message) }
    foreach ($property in $json.PSObject.Properties) {
        if ($null -ne $property.Value) { $config[$property.Name] = $property.Value }
    }
    $config
}

# 実行のたびに読み直すので、config.json を編集しても再起動は不要
function Get-AppConfig {
    $config = Read-Config
    if (-not [string]::IsNullOrWhiteSpace($config.command)) { return $config }      # command があれば scriptPath は使わない
    if ([string]::IsNullOrWhiteSpace($config.scriptPath)) { throw (Get-Phrase 'NoTarget') }
    $path = [Environment]::ExpandEnvironmentVariables($config.scriptPath)
    $config.scriptPath = [IO.Path]::GetFullPath([IO.Path]::Combine($AppRoot, $path))
    $config
}

# ---- 設定画面 ----

# 画面で編集する項目。この順に書き出す。欄の名前も同じ
$SettingKinds = [ordered]@{
    command = 'text'; scriptPath = 'text'; parameterName = 'text'; promptParameterName = 'text'; extraArguments = 'list'
    inputPattern = 'text'; inputHint = 'text'; powershellPath = 'text'; executionPolicy = 'choice'
    timeoutSeconds = 'number'; maxParallel = 'number'; outputEncoding = 'text'; folderOpener = 'option'
    followUpCommand = 'text'; followUpArguments = 'list'; terminalArguments = 'list'
}

function Get-SettingText([string]$Name) {
    switch ($SettingKinds[$Name]) {
        'choice' { [string]$settingsUi[$Name].SelectedItem }
        'option' { [string]$settingsUi[$Name].SelectedItem.Tag }      # 表示は訳した名前、値は Tag
        default { $settingsUi[$Name].Text }
    }
}

# 1 行に 1 つずつ書かれた引数。空の行は数えない
function Get-SettingList([string]$Name) {
    @((Get-SettingText $Name) -split '\r?\n' | Where-Object { $_.Trim() })
}

function Get-SettingsState {
    $state = @{ UseCommand = [string]$settingsUi.UseCommand.IsChecked }
    foreach ($name in $SettingKinds.Keys) { $state[$name] = Get-SettingText $name }
    $state
}

function Test-SettingsChanged {
    if ($null -eq $script:settingsLoaded -or -not $settingsWindow.IsVisible) { return $false }
    $now = Get-SettingsState
    @($now.Keys | Where-Object { $now[$_] -cne $script:settingsLoaded[$_] }).Count -gt 0
}

function Import-Settings {
    $script:settingsLoaded = $null
    try { $config = Read-Config }
    catch {
        $settingsUi.Fields.IsEnabled = $false
        $settingsUi.SaveButton.IsEnabled = $false
        $settingsUi.Preview.Text = ''
        $settingsUi.Status.Text = Get-Phrase 'SettingsLocked' $_.Exception.Message
        return
    }
    foreach ($name in $SettingKinds.Keys) {
        $box = $settingsUi[$name]
        switch ($SettingKinds[$name]) {
            'choice' {
                if (-not $box.Items.Contains([string]$config[$name])) { [void]$box.Items.Add([string]$config[$name]) }
                $box.SelectedItem = [string]$config[$name]
            }
            'list' { $box.Text = @($config[$name]) -join "`r`n" }
            'option' {
                # VS Code が入っていなければ選べないようにし、エクスプローラーを選んでおく
                $codeItem = @($box.Items | Where-Object { $_.Tag -eq 'vscode' })[0]
                $codeItem.IsEnabled = [bool](Find-VSCode)
                if ($codeItem.IsEnabled) { $settingsUi.FolderOpenerHelp.Text = Get-Text '「フォルダーをひらく」で使うアプリです。' }
                else { $settingsUi.FolderOpenerHelp.Text = Get-Text 'VS Code が見つからないため、選べません。' }
                $item = @($box.Items | Where-Object { $_.Tag -eq [string]$config[$name] -and $_.IsEnabled })[0]
                if (-not $item) { $item = $box.Items[0] }
                $box.SelectedItem = $item
            }
            default { $box.Text = [string]$config[$name] }
        }
    }
    $useCommand = -not [string]::IsNullOrWhiteSpace($config.command)
    $settingsUi.UseCommand.IsChecked = $useCommand
    $settingsUi.UseScript.IsChecked = -not $useCommand
    $settingsUi.Fields.IsEnabled = $true
    $settingsUi.Status.Text = ''
    $script:settingsLoaded = Get-SettingsState
    Update-SettingsView
}

# どう実行されるかの見本と、保存ボタンの状態
function Update-SettingsView {
    if ($null -eq $script:settingsLoaded) { return }
    $show = { param($Words) ($Words | ForEach-Object { ConvertTo-QuotedArgument $_ }) -join ' ' }
    if ($settingsUi.UseCommand.IsChecked) { $target = Get-SettingText 'command' } else { $target = Get-SettingText 'scriptPath' }
    $words = @($target.Trim())
    $name = (Get-SettingText 'parameterName').Trim().TrimStart('-')
    if ($name) { $words += "-$name" }
    $words += '12345678'
    $name = (Get-SettingText 'promptParameterName').Trim().TrimStart('-')
    if ($name) { $words += "-$name", (Get-Text '<プロンプト>') }
    $lines = @((Get-Text '最初の実行　　: ') + (& $show ($words + @(Get-SettingList 'extraArguments'))))
    $command = (Get-SettingText 'followUpCommand').Trim()
    if ($command) {
        foreach ($entry in @('追加プロンプト', 'followUpArguments'), @('ターミナル　　', 'terminalArguments')) {
            $words = @($command) + @(Get-SettingList $entry[1] | ForEach-Object { $_.Replace('{session}', (Get-Text '<会話ID>')).Replace('{prompt}', (Get-Text '<プロンプト>')) })
            $lines += "$(Get-Text $entry[0]): " + (& $show $words)
        }
    }
    $settingsUi.Preview.Text = $lines -join "`n"
    $settingsUi.SaveButton.IsEnabled = Test-SettingsChanged
}

# 入力の誤りがあれば throw する。戻り値は、保存できるが知らせたいこと
function Test-Settings {
    $useCommand = $settingsUi.UseCommand.IsChecked
    if ($useCommand -and -not (Get-SettingText 'command').Trim()) { throw (Get-Phrase 'NeedCommand') }
    if (-not $useCommand -and -not (Get-SettingText 'scriptPath').Trim()) { throw (Get-Phrase 'NeedScript') }
    foreach ($entry in @('maxParallel', '同時に動かす数'), @('timeoutSeconds', '打ち切るまでの秒数')) {
        $number = 0
        if (-not [int]::TryParse((ConvertTo-InquiryNumber (Get-SettingText $entry[0])), [ref]$number) -or $number -lt 0) { throw (Get-Phrase 'BadNumber' (Get-Text $entry[1])) }
    }
    try { [void](New-Object regex (Get-SettingText 'inputPattern')) }
    catch { throw (Get-Phrase 'BadPattern' $_.Exception.GetBaseException().Message) }
    $encoding = (Get-SettingText 'outputEncoding').Trim()
    if ($encoding) { try { [void][Text.Encoding]::GetEncoding($encoding) } catch { throw (Get-Phrase 'BadEncoding' $encoding) } }

    try { [void](Get-PowerShellPath @{ powershellPath = (Get-SettingText 'powershellPath').Trim() }) } catch { $_.Exception.Message }
    if (-not $useCommand) {
        $path = [IO.Path]::Combine($AppRoot, [Environment]::ExpandEnvironmentVariables((Get-SettingText 'scriptPath').Trim()))
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { Get-Phrase 'NoScript' $path }
    }
    if ((Get-SettingText 'followUpCommand').Trim()) {
        $followUp = Get-SettingText 'followUpArguments'
        if (-not $followUp.Contains('{session}') -or -not (Get-SettingText 'terminalArguments').Contains('{session}')) { Get-Phrase 'WarnSession' }
        if (-not $followUp.Contains('{prompt}')) { Get-Phrase 'WarnPrompt' }
    }
}

# ConvertTo-Json は 5.1 だと ' や < を \u0027 のように書き、字下げも深いので、手でも直しやすい形に自分で組み立てる
function ConvertTo-SettingJson($Value) {
    if ($Value -is [string]) {
        $text = [regex]::Replace($Value.Replace('\', '\\').Replace('"', '\"'), '[\x00-\x1f]', { param($Match) '\u{0:x4}' -f [int][char]$Match.Value })
        return '"' + $text + '"'
    }
    if ($Value -is [array]) { return '[' + (($Value | ForEach-Object { ConvertTo-SettingJson $_ }) -join ', ') + ']' }
    ConvertTo-Json -InputObject $Value -Compress -Depth 20
}

function Save-Settings {
    try {
        $warnings = @(Test-Settings)
        # 変えていない項目と、この画面にない項目は、ファイルの値をそのまま残す
        $config = Read-Config
        $now = Get-SettingsState
        foreach ($name in $SettingKinds.Keys) {
            if ($now[$name] -ceq $script:settingsLoaded[$name]) { continue }
            switch ($SettingKinds[$name]) {
                'list' { $config[$name] = @(Get-SettingList $name) }
                'number' { $config[$name] = [int](ConvertTo-InquiryNumber $now[$name]) }
                'choice' { $config[$name] = $now[$name] }
                'option' { $config[$name] = $now[$name] }
                default { $config[$name] = $now[$name].Trim() }
            }
        }
        if (-not $settingsUi.UseCommand.IsChecked) { $config.command = '' }
        $names = @($SettingKinds.Keys) + @($config.Keys | Where-Object { -not $SettingKinds.Contains($_) } | Sort-Object)
        $lines = foreach ($name in $names) {
            $value = $config[$name]
            if ($SettingKinds[$name] -eq 'list') { $value = @($value) }
            '  {0}: {1}' -f (ConvertTo-SettingJson $name), (ConvertTo-SettingJson $value)
        }
        [void](New-Item -ItemType Directory -Force $DataFolder)
        # 書いている途中で止まっても元のファイルが残るよう、別名で書いてから入れ替える
        [IO.File]::WriteAllText("$UserConfigPath.new", "{`r`n" + ($lines -join ",`r`n") + "`r`n}`r`n")
        Move-Item -LiteralPath "$UserConfigPath.new" -Destination $UserConfigPath -Force
    }
    catch {
        $settingsUi.Status.Text = Get-Phrase 'SettingsUnsaved' $_.Exception.Message
        return
    }
    Import-Settings
    $settingsUi.Status.Text = (@(Get-Phrase 'SettingsSaved') + $warnings) -join "`n"
    $script:maxParallel = [int]$config.maxParallel
    Update-PromptPanel
    Update-FollowUpPanel $config
    Update-FolderButton
}

# 保存していない変更を捨ててよければ $true
function Confirm-DiscardSettings {
    if (-not (Test-SettingsChanged)) { return $true }
    [Windows.MessageBox]::Show($settingsWindow, (Get-Phrase 'AskDiscard'), (Get-Text '設定'), 'YesNo', 'Question', 'No') -eq 'Yes'
}

function Show-SettingsWindow {
    # 開いている間は、書きかけを消さないように読み直さない
    if (-not $settingsWindow.IsVisible) { Import-Settings; $settingsWindow.Icon = New-CharacterImage }
    $settingsWindow.Show()
    Update-SettingsView
    if ($settingsWindow.WindowState -eq 'Minimized') { $settingsWindow.WindowState = 'Normal' }
    [void]$settingsWindow.Activate()
}

function Select-Script {
    $dialog = New-Object Microsoft.Win32.OpenFileDialog
    $dialog.Filter = Get-Text 'スクリプトとプログラム|*.ps1;*.cmd;*.bat;*.exe|すべてのファイル|*.*'
    if ($dialog.ShowDialog($settingsWindow)) { $settingsUi.scriptPath.Text = $dialog.FileName }
}

# ---- 番号 ----

# 全角で入力されても受け付けられるよう半角へそろえる
function ConvertTo-InquiryNumber([string]$Text) {
    [regex]::Replace($Text.Normalize([Text.NormalizationForm]::FormKC), '[ー−―‐–—]', '-').Trim()
}

# 先頭が "-" の値は PowerShell に別のパラメーター名と解釈されるため、inputPattern に関係なく拒否する
function Test-InquiryNumber([hashtable]$Config, [string]$Number) {
    $Number.Length -gt 0 -and $Number[0] -ne '-' -and [regex]::IsMatch($Number, $Config.inputPattern)
}

# ---- スクリプトの実行 ----

# Windows のコマンドライン規則に沿った引用
function ConvertTo-QuotedArgument([string]$Value) {
    if ($Value -and $Value -notmatch '[\s"]') { return $Value }
    $escaped = [regex]::Replace($Value, '(\\*)"', '$1$1\"')
    $escaped = [regex]::Replace($escaped, '(\\+)$', '$1$1')
    '"' + $escaped + '"'
}

# 「起動しています」に出す名前。コマンドならその名前、スクリプトならファイル名
function Get-CommandLabel([string]$Command, [string]$ScriptPath) {
    if (-not [string]::IsNullOrWhiteSpace($Command)) { return $Command.Trim() }
    if ($ScriptPath) { return [IO.Path]::GetFileName($ScriptPath) }
    ''
}

# 実行するファイルの場所を決める。command は PATH から探し、無ければプロファイルの関数やエイリアスとみなす
function Resolve-Target([hashtable]$Config) {
    if ([string]::IsNullOrWhiteSpace($Config.command)) {
        if (-not (Test-Path -LiteralPath $Config.scriptPath -PathType Leaf)) {
            throw (Get-Phrase 'NoScript' $Config.scriptPath)
        }
        return $Config.scriptPath
    }
    $name = $Config.command.Trim()
    $found = Get-Command -Name $name -CommandType ExternalScript, Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { $found.Path } else { $ProfileRunnerPath }
}

function Get-PowerShellPath([hashtable]$Config) {
    $path = [Environment]::ExpandEnvironmentVariables($Config.powershellPath)
    if (-not (Get-Command -Name $path -CommandType Application -ErrorAction SilentlyContinue)) {
        throw (Get-Phrase 'NoShell' $path)
    }
    $path
}

# 起動するプログラムと引数を、ファイルの種類に合わせて組み立てる
function Get-LaunchCommand([hashtable]$Config, [string]$Target, [string]$Number, [string]$Prompt) {
    $values = @()
    if ($Target -eq $ProfileRunnerPath) { $values += $Config.command.Trim() }
    if (-not [string]::IsNullOrWhiteSpace($Config.parameterName)) {
        $values += '-' + $Config.parameterName.Trim().TrimStart('-')
    }
    $values += $Number
    if ($Prompt) {
        $values += '-' + $Config.promptParameterName.Trim().TrimStart('-')
        # 呼び出し役には環境変数で渡し、{prompt} と置き換えてもらう（Set-FollowUp と同じ）
        if ($Target -eq $ProfileRunnerPath) { $values += '{prompt}' } else { $values += $Prompt }
    }
    $values += @($Config.extraArguments)
    $line = ($values | ForEach-Object { ConvertTo-QuotedArgument $_ }) -join ' '

    $extension = [IO.Path]::GetExtension($Target)
    if ($extension -in '.exe', '.com') { return @{ FileName = $Target; Arguments = $line } }
    if ($extension -in '.cmd', '.bat') {
        # cmd.exe では記号が命令として働くことがあるので、含まれていたら実行しない
        if ("$values" -match '[&|<>^%!"\r\n]') { throw (Get-Phrase 'BadCharacters') }
        return @{
            FileName  = Join-Path $env:SystemRoot 'System32\cmd.exe'
            Arguments = '/d /s /c ""{0}" {1}"' -f $Target, $line
        }
    }
    if ($extension -eq '.ps1') {
        # -File 渡しなので、番号はコードとしては評価されず、ただの文字列として届く
        $options = '-NoProfile', '-NonInteractive', '-ExecutionPolicy', $Config.executionPolicy, '-File', $Target
        return @{
            FileName  = Get-PowerShellPath $Config
            Arguments = (($options | ForEach-Object { ConvertTo-QuotedArgument $_ }) -join ' ') + ' ' + $line
        }
    }
    throw (Get-Phrase 'BadFileType' $Target)
}

# このコマンドが呼ばれたときのフォルダーを覚える。最初の実行にも使う関数は、cd する前に呼ばれるので見張らない
function Get-WatchName([hashtable]$Config) {
    $names = @('copilot')
    if ("$($Config.followUpCommand)".Trim() -ne "$($Config.command)".Trim()) { $names += [IO.Path]::GetFileNameWithoutExtension("$($Config.followUpCommand)".Trim()) }
    ($names | Where-Object { $_ } | Select-Object -Unique) -join '|'
}

# 1 件分の処理。State は wait → run → done / fail / cancel / timeout と進む
function New-InquiryJob([hashtable]$Config, [string]$Number, [string]$Prompt) {
    $target = Resolve-Target $Config
    $launch = Get-LaunchCommand $Config $target $Number $Prompt
    # コマンドは、ターミナルを開いた直後と同じくユーザーフォルダーで動かす
    if ([string]::IsNullOrWhiteSpace($Config.command)) { $folder = Split-Path -Parent $target } else { $folder = $env:USERPROFILE }

    if ($target -eq $ProfileRunnerPath) { $encoding = New-Object Text.UTF8Encoding $false }      # 呼び出し役が UTF-8 にそろえる
    elseif ([string]::IsNullOrWhiteSpace($Config.outputEncoding)) {
        $codePage = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\CodePage').OEMCP
        $encoding = [Text.Encoding]::GetEncoding([int]$codePage)
    }
    else { $encoding = [Text.Encoding]::GetEncoding($Config.outputEncoding) }

    @{
        Number   = $Number
        Label    = $Number      # 一覧での名前。同じ番号の 2 回目からは回数を付ける
        Session  = [guid]::NewGuid().ToString()     # Copilot CLI の会話を、あとで指定して再開するための ID
        Prompt   = $Prompt      # 次に送るプロンプト
        First    = $Prompt      # 最初のプロンプト（もう一度、で使う）
        Draft    = ''       # 入力しかけの追加プロンプト
        Home     = ''       # copilot を呼んだときのフォルダー。会話の続きもここで動かす
        HomeFile = Join-Path ([IO.Path]::GetTempPath()) "mochimaru-$([guid]::NewGuid()).txt"     # 呼び出し役が Home を書き込む
        Watch    = Get-WatchName $Config
        Started  = $false
        State    = 'wait'
        Launch   = $launch
        Folder   = $folder
        Encoding = $encoding
        Timeout  = [int]$Config.timeoutSeconds
        Process  = $null
        Streams  = @()
        Output   = New-Object Text.StringBuilder
        JsonRest = ''       # Copilot CLI の JSON の、行の途中まで届いた分
        Streamed = @{}      # 少しずつ表示した回答の messageId
        Tools    = @{}      # 実行中のツール。toolCallId → 表示名
        LastTool = ''       # 最後に実行を始めたツールの toolCallId
        TaskSummary = ''    # 作業完了のツールに渡された最終回答
        LastFinal = ''      # 最後に表示した最終回答（同じものを 2 回出さない）
        Launcher = $false  # Write-Host の行をまとめている途中
        LastChar = ''       # 最後に受け取った文字（Write-Host の行を新しい行から始めるため）
        Model    = @{}      # 使っているモデルの情報（Id・Name・Auto・Reason・Effort・Tier）
        Usage    = $null    # 最後の実行の使用量（Copilot CLI の --usage-output-file から読む）
        UsageFile = Join-Path ([IO.Path]::GetTempPath()) "mochimaru-usage-$([guid]::NewGuid()).json"
        Command  = (Get-CommandLabel $Config.command $Config.scriptPath)       # 「起動しています」に出す名前
        Tail     = ''       # 途中で切れた色指定（次の出力とつなげる）
        Clock    = New-Object Diagnostics.Stopwatch
        Quiet    = New-Object Diagnostics.Stopwatch     # 終了してから出力が途絶えている時間
        EndedAt  = $null
        Row      = $null    # 進捗ウィンドウの 1 行
    }
}

# 会話を続けるフォルダー。わからなければユーザーフォルダー
function Get-SessionFolder([hashtable]$Job) {
    if (-not $Job.Home) { return $env:USERPROFILE }
    if (-not (Test-Path -LiteralPath $Job.Home -PathType Container)) { throw (Get-Phrase 'NoFolder' $Job.Home) }
    $Job.Home
}

# 終わった処理の会話に、追加のプロンプトを送る準備をする。始めるのは Start-WaitingJob
function Set-FollowUp([hashtable]$Job, [hashtable]$Config, [string]$Prompt) {
    $folder = Get-SessionFolder $Job
    # プロンプトは記号や改行を含むので、引数ではなく環境変数で渡し、呼び出し役が {prompt} と置き換える
    $options = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', $Config.executionPolicy, '-File', $ProfileRunnerPath, $Config.followUpCommand.Trim())
    $options += @($Config.followUpArguments | ForEach-Object { "$_".Replace('{session}', $Job.Session) })
    $Job.Launch = @{
        FileName  = Get-PowerShellPath $Config
        Arguments = ($options | ForEach-Object { ConvertTo-QuotedArgument $_ }) -join ' '
    }
    $Job.Folder = $folder
    $Job.Encoding = New-Object Text.UTF8Encoding $false
    $Job.Command = Get-CommandLabel $Config.followUpCommand ''
    $Job.Launcher = $false
    $Job.Timeout = [int]$Config.timeoutSeconds
    $Job.Prompt = $Prompt
    $Job.Process = $null
    $Job.Streams = @()
    $Job.Tail = ''
    $Job.JsonRest = ''
    $Job.EndedAt = $null
    $Job.Clock.Reset()
    $Job.Quiet.Reset()
    $Job.State = 'wait'
    $text = "▶ $Prompt`r`n`r`n"
    if ($Job.Output.Length) { $text = "`r`n`r`n" + $text }
    Add-JobText $Job $text
}

function Start-InquiryJob([hashtable]$Job) {
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $Job.Launch.FileName
    $info.Arguments = $Job.Launch.Arguments
    $info.WorkingDirectory = $Job.Folder
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardInput = $true
    # 7 用のモジュールの場所を 5.1 に引き継ぐと標準コマンドが壊れるので、起動先に決め直させる
    if ($PSVersionTable.PSEdition -eq 'Core') { $info.EnvironmentVariables.Remove('PSModulePath') }
    $info.EnvironmentVariables['MOCHIMARU_SESSION_ID'] = $Job.Session
    $info.EnvironmentVariables['MOCHIMARU_PROMPT'] = $Job.Prompt
    $info.EnvironmentVariables['MOCHIMARU_WATCH'] = $Job.Watch
    $info.EnvironmentVariables['MOCHIMARU_FOLDER_FILE'] = $Job.HomeFile
    $info.EnvironmentVariables['MOCHIMARU_USAGE_FILE'] = $Job.UsageFile        # Copilot CLI の --usage-output-file に渡してもらう
    $info.EnvironmentVariables['MOCHIMARU_LANGUAGE'] = $script:language       # Invoke-ProfileCommand.ps1 の案内を、同じ言語で出す
    try { [IO.File]::Delete($Job.UsageFile) } catch { }      # 前の実行の分を読まないように
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = $Job.Encoding
    $info.StandardErrorEncoding = $Job.Encoding

    $Job.Process = [Diagnostics.Process]::Start($info)
    $Job.Process.StandardInput.Close()      # 入力待ちで止まらないようにする
    $Job.Streams = @(foreach ($reader in $Job.Process.StandardOutput, $Job.Process.StandardError) {
        $buffer = New-Object char[] 4096
        @{ Reader = $reader; Buffer = $buffer; Task = $reader.ReadAsync($buffer, 0, $buffer.Length); Closed = $false }
    })
    $Job.Started = $true
    Add-JobText $Job "● $(Get-Phrase 'Launching' $Job.Command)`n"      # 処理が始まったことを、すぐに出す
    $Job.Clock.Start()
    $Job.State = 'run'
}

# 届いた出力を取り込む。カーソル移動などの制御（ANSI エスケープ）は、画面に出すとじゃまなので取り除く
function Read-JobOutput([hashtable]$Job) {
    $added = New-Object Text.StringBuilder
    $clock = [Diagnostics.Stopwatch]::StartNew()
    foreach ($stream in $Job.Streams) {
        $wait = 0
        while (-not $stream.Closed -and [Threading.Tasks.Task]::WaitAny([Threading.Tasks.Task[]]@($stream.Task), $wait) -eq 0) {
            if ($stream.Task.IsFaulted -or $stream.Task.Result -eq 0) { $stream.Closed = $true; break }
            [void]$added.Append($stream.Buffer, 0, $stream.Task.Result)
            $stream.Task = $stream.Reader.ReadAsync($stream.Buffer, 0, $stream.Buffer.Length)
            if ($clock.ElapsedMilliseconds -ge 30) { break }     # 大量に届いても画面を固めない。残りは次の回に読む
            $wait = 3       # 続きがすぐ届くなら、まとめて読む
        }
    }
    if ($added.Length -gt 0) { $Job.Quiet.Reset() }
    if ($added.Length -eq 0) { return }
    # 色の指定（SGR: ESC[...m）だけは、色分けの表示に使うので残す
    $text = [regex]::Replace($Job.Tail + $added.ToString(), '\x1b(\[(?![0-9;:]*m)[0-?]*[ -/]*[@-~]|\][^\x07\x1b]*(\x07|\x1b\\)|[^\[\]])', '')
    # 末尾で途中までしか届いていない制御（ESC だけ、ESC[ の数字だけ、終わりのない ESC]）は、次に届く分とつなげる
    $cut = [regex]::Match($text, '\x1b(\[[0-?]*[ -/]*|\][^\x07\x1b]{0,200})?$')
    $Job.Tail = $cut.Value
    if ($cut.Success) { $text = $text.Substring(0, $cut.Index) }
    $text = ConvertFrom-CopilotOutput $Job $text $false
    if ($Job.Output.Length -eq 0) { $text = $text.TrimStart() }
    Add-JobText $Job $text
    Limit-JobOutput $Job
}

# ---- Copilot CLI の JSON 出力 ----
# --output-format=json で動かすと、画面なしでは省略されるツールの結果も全文が届く。
# 1 行 1 イベントの JSON を、読みやすい文章に組み立て直す。JSON でない行はそのまま出す

# 回答の始まりと終わりの目印。色の指定と同じ形なので、「結果をコピー」では取り除かれる
$AnswerStart = "$([char]27)[2001m"
$AnswerEnd = "$([char]27)[2002m"
$LauncherFence = '`````'      # Write-Host の行を囲む印。案内の中に ``` があっても途中で閉じないよう、長めにする
$LauncherMark = "$([char]27)[2004m"     # Write-Host の行の先頭（Invoke-ProfileCommand.ps1 が付ける）
$FinalStart = "$([char]27)[2003m"       # 最終回答（Autopilot の作業完了）の始まり。終わりは $AnswerEnd
$CopilotEventTypes = 'assistant.message_delta', 'assistant.message', 'user.message', 'tool.execution_start', 'tool.execution_complete',
    'session.info', 'session.warning', 'session.error', 'session.task_complete', 'session.model_change', 'session.auto_mode_resolved', 'result'

function ConvertFrom-CopilotOutput([hashtable]$Job, [string]$Text, [bool]$Final) {
    $all = $Job.JsonRest + $Text
    $Job.JsonRest = ''
    # Write-Host の行は、前の出力が改行で終わっていなくても、新しい行から始まったものとして扱う
    if ($all) {
        $all = [regex]::Replace($all, "(?<=[^\n])$([regex]::Escape($LauncherMark))", "`n$LauncherMark")
        if ($all.StartsWith($LauncherMark) -and $Job.LastChar -and $Job.LastChar -ne "`n") { $all = "`n" + $all }
    }
    $out = New-Object Text.StringBuilder
    $start = 0
    while (($end = $all.IndexOf("`n", $start)) -ge 0) {
        [void]$out.Append((Format-CopilotLine $Job $all.Substring($start, $end - $start + 1)))
        $start = $end + 1
    }
    $rest = $all.Substring($start)
    # JSON の行と Write-Host の行は、行がそろってから読む（途中で分かれて届くと、別の行と見なしてしまう）。
    # Write-Host のまとめの途中も同じ。それ以外は、途中まででも出す
    if (-not $Final -and $rest -and ($rest.TrimStart().StartsWith('{') -or $rest.StartsWith($LauncherMark) -or $Job.Launcher)) { $Job.JsonRest = $rest }
    else { [void]$out.Append((Format-CopilotLine $Job $rest)) }
    # 最後に処理し終えた文字を覚える。待たせている途中の行は、まだ処理していないので数えない
    $done = $all.Length - $Job.JsonRest.Length
    if ($done -gt 0) { $Job.LastChar = $all[$done - 1] }
    if ($Final -and $Job.Launcher) {        # 最後まで Write-Host の行だったら、まとめを閉じる
        $Job.Launcher = $false
        if ($out.Length -and $out[$out.Length - 1] -ne "`n") { [void]$out.Append("`n") }
        [void]$out.Append($LauncherFence + "`n")
    }
    $out.ToString()
}

function Format-CopilotLine([hashtable]$Job, [string]$Line) {
    # Write-Host の行（コマンド自身の案内）は、続いているあいだ 1 つのコードブロックにまとめる（回答の外なので、たたまれる）
    $fence = $LauncherFence
    if ($Line.StartsWith($LauncherMark)) {
        $text = $Line.Substring($LauncherMark.Length)
        if ($Job.Launcher) { return $text }
        $Job.Launcher = $true
        return "$fence`n$text"
    }
    if ($Job.Launcher -and $Line) { $Job.Launcher = $false; return "$fence`n" + (Format-CopilotLine $Job $Line) }
    $match = [regex]::Match($Line, '^\s*\{"type":"([^"]+)"')
    if (-not $match.Success) { return $Line }
    if ($match.Groups[1].Value -notin $CopilotEventTypes) { return '' }     # 内部の細かいイベントは出さない
    try { $record = $Line | ConvertFrom-Json } catch { return $Line }
    Format-CopilotEvent $Job $record
}

# ツールの引数のうち、何をしたかがわかるものを 1 つ選ぶ。なければ全部
function Format-ToolArgument($Arguments) {
    if ($null -eq $Arguments) { return '' }
    foreach ($name in 'command', 'path', 'pattern', 'query', 'url', 'description') {
        $value = $Arguments.$name
        if ($value -is [string] -and $value.Trim()) { return ': ' + $value.Trim() }
    }
    ': ' + (ConvertTo-Json -InputObject $Arguments -Compress -Depth 8)
}

$TaskCompleteTool = '<task_complete>'      # $Job.Tools で、作業完了のツールを見分ける印

# 最終回答。作業完了のイベントとツールの両方から届くことがあるので、同じ内容は 1 回だけ出す
function Format-FinalAnswer([hashtable]$Job, [string]$Summary, [bool]$Success, [string]$Reason) {
    if (-not $Summary.Trim() -or $Summary -eq $Job.LastFinal) { return '' }
    $Job.LastFinal = $Summary
    if ($Success) { return "`n$FinalStart`n$($Summary.Trim())`n$AnswerEnd`n" }
    $note = "! $(Get-Phrase 'TaskNotDone')"
    if ($Reason.Trim()) { $note += ": $($Reason.Trim())" }
    "`n$note`n`n$AnswerStart`n$($Summary.Trim())`n$AnswerEnd`n"
}

function Format-CopilotEvent([hashtable]$Job, $Record) {
    $data = $Record.data
    switch ($Record.type) {
        'assistant.message_delta' {
            $id = [string]$data.messageId
            if ($Job.Streamed.ContainsKey($id)) { return [string]$data.deltaContent }
            $Job.Streamed[$id] = $true
            return "`n$AnswerStart`n" + [string]$data.deltaContent
        }
        'assistant.message' {
            if ($Job.Streamed.ContainsKey([string]$data.messageId)) { return "`n$AnswerEnd`n" }      # 少しずつ表示し終えた
            if ([string]$data.content) { return "`n$AnswerStart`n" + [string]$data.content + "`n$AnswerEnd`n" }
            return ''
        }
        'user.message' { if ($Job.Prompt) { return '' } else { return "▶ $($data.content)`n`n" } }      # もちまるが ▶ の行を出していなければ出す
        'tool.execution_start' {
            # Autopilot の作業完了。引数の summary が最終回答なので、ツールの行としては出さない
            if ([string]$data.toolName -eq 'task_complete') {
                $Job.Tools[[string]$data.toolCallId] = $TaskCompleteTool
                $Job.TaskSummary = [string]$data.arguments.summary
                return ''
            }
            $title = [string]$data.toolTitle
            if (-not $title) { $title = [string]$data.toolName }
            $label = "$title$(Format-ToolArgument $data.arguments)"
            $Job.Tools[[string]$data.toolCallId] = $label
            $Job.LastTool = [string]$data.toolCallId
            return "● $label`n"
        }
        'tool.execution_complete' {
            # 複数のツールが同時に動いたときは、どのツールの結果かを添える
            $id = [string]$data.toolCallId
            if ($Job.Tools[$id] -eq $TaskCompleteTool) {
                $Job.Tools.Remove($id)
                # 差し戻されたときは、理由の付いた session.task_complete を待つ
                if ($data.success -eq $false) { return '' }
                return Format-FinalAnswer $Job $Job.TaskSummary $true ''
            }
            $head = ''
            if ($id -and $id -ne $Job.LastTool -and $Job.Tools.ContainsKey($id)) { $head = "  └ $($Job.Tools[$id])`n" }
            $Job.Tools.Remove($id)
            $Job.LastTool = ''
            if ($data.success -eq $false) {
                $message = [string]$data.error.message
                if (-not $message) { $message = [string]$data.result.content }
                return "$head✗ $(Get-Phrase 'ToolFailed'): $($message.Trim())`n`n"
            }
            $content = [string]$data.result.content
            if (-not $content.Trim()) { return "$head  └ $(Get-Phrase 'NoToolOutput')`n`n" }
            $fence = Get-Fence $content      # コードと同じ枠で表示する。中身の ``` で途中で閉じないよう、それより長い印にする
            return "$head$fence`n$($content.TrimEnd())`n$fence`n`n"
        }
        'session.model_change' {
            if ([string]$data.newModel -eq 'auto') { $Job.Model.Auto = $true }
            elseif ($data.newModel) { $Job.Model.Id = [string]$data.newModel; $Job.Model.Auto = $false; $Job.Model.Name = '' }
            if ($data.reasoningEffort) { $Job.Model.Effort = [string]$data.reasoningEffort }
            if ($data.contextTier) { $Job.Model.Tier = [string]$data.contextTier }
            return ''
        }
        'session.auto_mode_resolved' {
            if ($data.chosenModel -and [string]$data.chosenModel -ne $Job.Model.Id) { $Job.Model.Id = [string]$data.chosenModel; $Job.Model.Name = '' }
            if ($data.selectionReason) { $Job.Model.Reason = [string]$data.selectionReason }
            return ''
        }
        'session.task_complete' { return Format-FinalAnswer $Job ([string]$data.summary) ($data.success -ne $false) ([string]$data.reason) }
        'session.info' { return "● $($data.message)`n`n" }
        'session.warning' { return "! $($data.message)`n`n" }
        'session.error' { return "Error: $($data.message)`n`n" }
        'result' {
            $usage = $Record.usage
            if (-not $usage) { return '' }
            $changes = $usage.codeChanges
            $seconds = [Math]::Round([double]$usage.sessionDurationMs / 1000)
            return "Changes    +$([int]$changes.linesAdded) -$([int]$changes.linesRemoved)`nRequests   $($usage.premiumRequests) (${seconds}s)`n"
        }
    }
    ''
}

# 出力が長くなりすぎたら、前のほうを捨てる。最後の回答が大事なので、新しいほうを残す。
# コードの囲みの途中で切らないよう、ツールの実行・プロンプト・回答の始まりの行の手前で区切る
# $From 以降で、出力を区切ってよい位置。コードの囲みの外にしか出ない、ツールの実行・プロンプト・回答の始まりの行の頭。
# なければ行の切れ目
function Find-OutputBoundary([string]$Text, [int]$From) {
    $match = [regex]::new("(?m)^(● |▶ |$([regex]::Escape($AnswerStart))|$([regex]::Escape($FinalStart)))").Match($Text, $From)
    if ($match.Success) { return $match.Index }
    $line = $Text.IndexOf("`n", $From) + 1
    if ($line -gt 0) { $line } else { $From }
}

function Limit-JobOutput([hashtable]$Job) {
    if ($Job.Output.Length -le $MaxOutputLength) { return }
    $text = $Job.Output.ToString()
    $cut = Find-OutputBoundary $text ($text.Length - $KeepOutputLength)
    [void]$Job.Output.Remove(0, $cut)
    [void]$Job.Output.Insert(0, (Get-Phrase 'Truncated') + "`r`n`r`n")
}

# 子プロセスごと止める。あと片づけは Update-Job が行う
function Stop-InquiryJob([hashtable]$Job, [string]$Reason) {
    if ($Job.State -eq 'wait') { $Job.State = $Reason; Complete-Job $Job; return }
    if ($Job.State -ne 'run' -or $Job.Process.HasExited) { return }
    $Job.State = $Reason
    $killer = New-Object Diagnostics.ProcessStartInfo 'taskkill.exe', "/T /F /PID $($Job.Process.Id)"
    $killer.UseShellExecute = $false
    $killer.CreateNoWindow = $true
    [void][Diagnostics.Process]::Start($killer).WaitForExit(5000)
}

function Test-ActiveJob([hashtable]$Job) { $Job.State -eq 'wait' -or $null -eq $Job.EndedAt }

# 同時に動かす数の上限まで、待っている処理を順に始める。
# 同じ番号は同じフォルダーで作業するので、重ならないよう 1 件ずつ動かす
function Start-WaitingJob {
    foreach ($job in @($script:jobs | Where-Object { $_.State -eq 'wait' })) {
        $running = @($script:jobs | Where-Object { $_.State -ne 'wait' -and (Test-ActiveJob $_) })
        if ($script:maxParallel -gt 0 -and $running.Count -ge $script:maxParallel) { return }
        if (@($running | Where-Object { $_.Number -eq $job.Number }).Count) { continue }
        try { Start-InquiryJob $job }
        catch {
            $job.State = 'fail'
            Add-JobText $job $_.Exception.GetBaseException().Message
            Complete-Job $job
        }
    }
}

# 終わった処理の結果を、一覧とキャラクターで知らせる
function Complete-Job([hashtable]$Job) {
    $Job.Clock.Stop()
    # 最後まで完成しなかった制御は捨てて文字は出し、途中まで届いた JSON の行も読む
    $rest = [regex]::Replace($Job.Tail, '\x1b\S?', '')
    $Job.Tail = ''
    if ($rest -or $Job.JsonRest -or $Job.Launcher) { Add-JobText $Job (ConvertFrom-CopilotOutput $Job $rest $true) }      # Write-Host の行で終わっていたら、まとめを閉じる
    $Job.EndedAt = $Job.Clock.Elapsed
    try {
        if ([IO.File]::Exists($Job.HomeFile)) {
            $Job.Home = [IO.File]::ReadAllText($Job.HomeFile)
            [IO.File]::Delete($Job.HomeFile)
        }
    }
    catch { }       # 読めなければ、前にわかっていた場所のまま
    Read-JobUsage $Job
    $exitCode = ''
    if ($Job.Process) { $exitCode = $Job.Process.ExitCode }
    if ($Job.State -eq 'run') { if ($exitCode -eq 0) { $Job.State = 'done' } else { $Job.State = 'fail' } }
    switch ($Job.State) {
        'done' { Show-Message (Get-Phrase 'Done' $job.Label) 'Happy' ''; Start-Motion 'Hop' }
        'cancel' { Show-Message (Get-Phrase 'Cancelled' '' $Job.Label) 'Normal' '' }
        'timeout' { Show-Message (Get-Phrase 'TimedOut' $Job.Timeout $Job.Label) 'Sad' ''; Start-Motion 'Shake' }
        'fail' {
            if ($Job.Process) { $text = Get-Phrase 'Failed' $exitCode $Job.Label } else { $text = Get-Phrase 'CannotRun' }
            Show-Message $text 'Sad' ''
            Start-Motion 'Shake'
        }
    }
    # 次の番号を入力中かもしれないので、入力欄やフォーカスには触らない
    $ui.Bubble.Visibility = 'Visible'
}

# タイマーから 0.3 秒ごとに呼ばれる
function Update-Job {
    foreach ($job in @($script:jobs | Where-Object { $_.Process -and $null -eq $_.EndedAt })) {
        Read-JobOutput $job
        if (-not $job.Process.HasExited) {
            if ($job.Timeout -gt 0 -and $job.Clock.Elapsed.TotalSeconds -ge $job.Timeout) { Stop-InquiryJob $job 'timeout' }
            continue
        }
        # 出力を読み切るまで待つ。ただし、起動された別アプリが出力を握ったままなら 2 秒であきらめる
        # （Process.ExitTime は終了直後にでたらめな値を返すことがあるので使わない）
        if (-not $job.Quiet.IsRunning) { $job.Quiet.Start() }
        $open = @($job.Streams | Where-Object { -not $_.Closed }).Count
        if ($open -gt 0 -and $job.Quiet.Elapsed.TotalSeconds -lt 2) { continue }
        Complete-Job $job
    }
    Start-WaitingJob
    Update-JobView
    if (-not @($script:jobs | Where-Object { Test-ActiveJob $_ }).Count) { $timer.Stop() }
}

# 番号を 1 件受け付ける。受け付けたら $true
function Submit-Number([string]$Text, [string]$Prompt) {
    try {
        $config = Get-AppConfig
        $number = ConvertTo-InquiryNumber $Text
        $refusal = ''
        if (-not $number) { $refusal = 'Empty' }
        elseif (-not (Test-InquiryNumber $config $number)) { $refusal = 'Invalid' }
        if ($refusal) {
            Show-Message (Get-Phrase $refusal $number) 'Sad' ''
            Start-Motion 'Shake'
            return $false
        }
        $Prompt = $Prompt.Trim()
        if ([string]::IsNullOrWhiteSpace($config.promptParameterName)) { $Prompt = '' }
        $job = New-InquiryJob $config $number $Prompt
        $script:maxParallel = [int]$config.maxParallel
    }
    catch {
        Show-Message (Get-Phrase 'CannotRun') 'Sad' $_.Exception.Message
        Start-Motion 'Shake'
        return $false
    }
    $script:calls[$number] = 1 + $script:calls[$number]
    if ($script:calls[$number] -gt 1) { $job.Label = (Get-Text '{0}（{1} 回目）') -f $number, $script:calls[$number] }
    $script:jobs.Add($job)
    Update-FollowUpPanel $config
    Add-JobRow $job
    if ($Prompt) { Add-JobText $job "▶ $Prompt`r`n`r`n" }
    Show-Message (Get-Phrase 'Working' $job.Label) 'Normal' ''
    Start-WaitingJob
    if ($job.State -eq 'wait') { Show-Message (Get-Phrase 'Queued' $job.Label) 'Normal' '' }
    Update-JobView
    $timer.Start()
    return $true
}

function Invoke-RunButton {
    if (Submit-Number $ui.Input.Text $ui.PromptInput.Text) {
        $ui.Input.Clear()
        $ui.PromptInput.Clear()        # 前の番号のプロンプトを、次の番号へ送らないように
        if (-not $script:jobsOpened) { Show-JobWindow $false }      # 2 回目からは、閉じたままにしたい人のために勝手に開かない
    }
    Set-InputFocus
}

function Send-FollowUp {
    $job = Get-SelectedJob
    $prompt = $jobsUi.FollowInput.Text.Trim()
    if (-not $prompt -or -not $job -or -not $job.Started -or (Test-ActiveJob $job)) { return }
    try {
        $config = Get-AppConfig
        if ([string]::IsNullOrWhiteSpace($config.followUpCommand)) { throw (Get-Phrase 'NoFollowUp') }
        $script:maxParallel = [int]$config.maxParallel
        Set-FollowUp $job $config $prompt
    }
    catch { Show-JobError $_; return }
    $jobsUi.FollowInput.Clear()
    $jobsUi.Output.ScrollToEnd()
    Show-Message (Get-Phrase 'Working' $job.Label) 'Normal' ''
    Start-WaitingJob
    if ($job.State -eq 'wait') { Show-Message (Get-Phrase 'Queued' $job.Label) 'Normal' '' }
    Update-JobView
    $timer.Start()
}

# 会話をターミナルで引き継ぐ
function Open-Terminal {
    $job = Get-SelectedJob
    if (-not $job -or -not $job.Started -or (Test-ActiveJob $job)) { return }
    $modulePath = $env:PSModulePath
    try {
        $config = Get-AppConfig
        $words = @($config.followUpCommand.Trim()) + @($config.terminalArguments | ForEach-Object { "$_".Replace('{session}', $job.Session) })
        # -Resume のような引数名は、引用符で囲むとただの文字列になってしまうので囲まない
        $command = '& ' + (($words | ForEach-Object {
            if ($_ -match '^-[A-Za-z]\w*$') { $_ } else { "'" + [Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($_) + "'" }
        }) -join ' ')
        $arguments = '-NoExit -ExecutionPolicy {0} -Command {1}' -f $config.executionPolicy, (ConvertTo-QuotedArgument $command)
        if ($PSVersionTable.PSEdition -eq 'Core') { $env:PSModulePath = $null }     # Start-InquiryJob と同じ理由
        # Start-Process は [ ] を含むフォルダーを扱えないことがあるので使わない
        $shell = Get-PowerShellPath $config
        $folder = Get-SessionFolder $job
        if (Get-Command -Name wt.exe -CommandType Application -ErrorAction SilentlyContinue) {
            # Windows Terminal があれば使う。1 つのウィンドウにまとめ、番号を名前にしたタブで開く
            $words = @('-w', 'mochimaru', 'new-tab', '--title', $job.Label, '--suppressApplicationTitle', '-d', $folder, $shell)
            $arguments = (($words | ForEach-Object { ConvertTo-QuotedArgument $_ }) -join ' ') + ' ' + $arguments
            $arguments = $arguments.Replace(';', '\;')      # wt では ; が命令の区切りになる
            $shell = 'wt.exe'
        }
        $info = New-Object Diagnostics.ProcessStartInfo $shell, $arguments
        $info.WorkingDirectory = $folder
        $info.UseShellExecute = $true
        [void][Diagnostics.Process]::Start($info)
    }
    catch { Show-JobError $_ }
    finally { $env:PSModulePath = $modulePath }
}

# その番号の作業フォルダー。Copilot を呼んだときのフォルダーがわかればそれ（処理中は、呼び出し役が書いたファイルから読む）。
# わからなければ、コマンドを動かしたフォルダー
function Get-JobFolder([hashtable]$Job) {
    if ($Job.Home) { return $Job.Home }
    try { if ([IO.File]::Exists($Job.HomeFile)) { $folder = [IO.File]::ReadAllText($Job.HomeFile); if ($folder) { return $folder } } } catch { }
    $Job.Folder
}

# 選んでいる番号の出力欄を空にする。Copilot との会話は残るので、追加のプロンプトで続けられる
function Clear-JobHistory {
    $job = Get-SelectedJob
    if (-not $job -or (Test-ActiveJob $job) -or -not $job.Output.Length) { return }
    $answer = [Windows.MessageBox]::Show($jobsWindow, (Get-Phrase 'AskClearHistory'), $job.Label, 'YesNo', 'Question', 'No')
    if ($answer -ne 'Yes') { return }
    [void]$job.Output.Clear()
    $job.Tail = ''
    $job.JsonRest = ''
    $job.Launcher = $false
    $job.LastChar = ''
    Show-SelectedJob
}

# VS Code の本体（Code.exe）の場所。入っていなければ空
function Find-VSCode {
    foreach ($path in (Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\Code.exe'), (Join-Path $env:ProgramFiles 'Microsoft VS Code\Code.exe')) {
        if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
    }
    # 別の場所に入れた人は、PATH の code（bin\code.cmd）の 1 つ上にある
    $command = Get-Command code.cmd -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) {
        $path = Join-Path (Split-Path -Parent (Split-Path -Parent $command.Source)) 'Code.exe'
        if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
    }
    ''
}

# 「フォルダーをひらく」で使うアプリ。VS Code を選んでいても、見つからなければエクスプローラー
function Get-FolderApp {
    $choice = 'explorer'
    try { $choice = [string](Read-Config).folderOpener } catch { }
    if ($choice -eq 'vscode' -and (Find-VSCode)) { 'vscode' } else { 'explorer' }
}

function Update-FolderButton {
    if ((Get-FolderApp) -eq 'vscode') { $jobsUi.FolderButton.Content = Get-Phrase 'CodeLabel' } else { $jobsUi.FolderButton.Content = Get-Phrase 'FolderLabel' }
}

function Open-JobFolder {
    $job = Get-SelectedJob
    if (-not $job -or -not $job.Started) { return }
    try {
        $folder = Get-JobFolder $job
        if (-not (Test-Path -LiteralPath $folder -PathType Container)) { throw (Get-Phrase 'NoFolder' $folder) }
        # Start-Process は [ ] を含むフォルダーを扱えないことがあるので、アプリに直接渡す
        $app = Join-Path $env:SystemRoot 'explorer.exe'
        if ((Get-FolderApp) -eq 'vscode') { $app = Find-VSCode }
        $info = New-Object Diagnostics.ProcessStartInfo $app, (ConvertTo-QuotedArgument $folder)
        $info.UseShellExecute = $true
        [void][Diagnostics.Process]::Start($info)
    }
    catch { Show-JobError $_ }
}

function Show-JobError($ErrorRecord) {
    Show-Message (Get-Phrase 'CannotRun') 'Sad' $ErrorRecord.Exception.GetBaseException().Message
    $ui.Bubble.Visibility = 'Visible'
    Start-Motion 'Shake'
}

# ---- 定型文 ----

function Read-Template {
    $script:templates.Clear()
    if (-not (Test-Path -LiteralPath $TemplatesPath)) {
        # はじめての人向けの例。消したあとは、ファイルが残るので復活しない
        $script:templates.Add(@{ Name = (Get-Text '状況をまとめて'); Text = (Get-Text 'この番号の状況を調べて、短くまとめてください。') })
        $script:templates.Add(@{ Name = (Get-Text '原因を調べて'); Text = (Get-Text "この番号で起きていることの原因を調べてください。`n根拠になったログやファイルも教えてください。") })
        return
    }
    try {
        foreach ($entry in ([IO.File]::ReadAllText($TemplatesPath) | ConvertFrom-Json).prompts) {
            $script:templates.Add(@{ Name = [string]$entry.name; Text = [string]$entry.text })
        }
    }
    catch {
        # 壊れたファイルを上書きで失わないよう、別名で残す
        $script:templates.Clear()
        try { Copy-Item -LiteralPath $TemplatesPath -Destination "$TemplatesPath.broken" -Force } catch { }
        Show-Message (Get-Phrase 'TemplateUnreadable') 'Sad' (Get-Phrase 'TemplateKept' "$TemplatesPath.broken")
    }
}

function Save-Template {
    try {
        [void](New-Item -ItemType Directory -Force (Split-Path -Parent $TemplatesPath))
        $entries = @($script:templates | ForEach-Object { [ordered]@{ name = $_.Name; text = $_.Text } })
        $json = ConvertTo-Json -InputObject @{ prompts = $entries } -Depth 3
        # 書いている途中で止まっても元のファイルが残るよう、別名で書いてから入れ替える
        [IO.File]::WriteAllText("$TemplatesPath.new", $json)
        Move-Item -LiteralPath "$TemplatesPath.new" -Destination $TemplatesPath -Force
    }
    catch {
        Show-Message (Get-Phrase 'TemplateUnsaved') 'Sad' $_.Exception.Message
        $ui.Bubble.Visibility = 'Visible'
    }
}

function Get-TemplateTitle([hashtable]$Template) {
    $title = $Template.Name.Trim()
    if (-not $title) { $title = $Template.Text.Trim().Split([char[]]"`r`n")[0] }
    if (-not $title) { $title = Get-Phrase 'EmptyTemplate' }
    if ($title.Length -gt 30) { $title = $title.Substring(0, 30) + '…' }
    $title
}

# TextBlock に入れるのは、文字の _ がショートカットの指定とみなされて消えるのを防ぐため
function New-TitleText([string]$Text) {
    $block = New-Object Windows.Controls.TextBlock
    $block.Text = $Text
    $block.TextTrimming = 'CharacterEllipsis'
    $block
}

function Add-MenuEntry($Menu, [string]$Text, $Tag, [scriptblock]$Action) {
    $item = New-Object Windows.Controls.MenuItem
    $item.Header = New-TitleText $Text
    $item.Tag = $Tag
    $item.add_Click($Action)
    [void]$Menu.Items.Add($item)
    $item
}

# 定型文のメニュー。$Box は選んだ文章を入れる欄（吹き出しのプロンプト欄か、進捗ウィンドウの追加プロンプト欄）
function Show-TemplateMenu([Windows.Controls.TextBox]$Box, [Windows.Controls.Button]$Button) {
    $script:templateTarget = $Box
    $templateMenu.Items.Clear()
    foreach ($template in $script:templates) {
        if (-not $template.Text.Trim()) { continue }
        $item = Add-MenuEntry $templateMenu (Get-TemplateTitle $template) $template { Use-Template $this.Tag }
        $item.ToolTip = $template.Text
    }
    if ($templateMenu.Items.Count) { [void]$templateMenu.Items.Add((New-Object Windows.Controls.Separator)) }
    $item = Add-MenuEntry $templateMenu (Get-Text 'いまの文章を定型文に追加') $null { Add-CurrentPrompt }
    $item.IsEnabled = [bool]$Box.Text.Trim()
    [void](Add-MenuEntry $templateMenu (Get-Text '定型文を編集…') $null {
        # メニューが閉じるときに元の窓へフォーカスを戻すので、閉じきってから開く
        [void]$window.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action] { Show-TemplateWindow })
    })
    $templateMenu.PlacementTarget = $Button
    $templateMenu.Placement = 'Bottom'
    $templateMenu.IsOpen = $true
}

# 選んだ定型文を欄に入れる。書き足せるよう、すぐには送らない
function Use-Template([hashtable]$Template) {
    $box = $script:templateTarget
    $box.Text = $Template.Text
    $box.CaretIndex = $box.Text.Length
    # メニューは閉じるときにフォーカスをボタンへ戻すので、閉じきってから移す（Complete-TemplateMenu）
    # 吹き出しで番号がまだなら、先に番号を入れてもらう
    if ($box -eq $ui.PromptInput -and -not $ui.Input.Text.Trim()) { $script:focusAfterMenu = $ui.Input } else { $script:focusAfterMenu = $box }
}

# 遅らせて動く [Action] の中からは関数の変数が見えないので、$script: の変数で渡す
function Complete-TemplateMenu {
    if (-not $script:focusAfterMenu) { return }
    [void]$window.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Input, [Action] {
        $target = $script:focusAfterMenu
        $script:focusAfterMenu = $null
        if ($target) { [void]$target.Focus() }
    })
}

function Add-CurrentPrompt {
    $script:templates.Add(@{ Name = ''; Text = $script:templateTarget.Text.Trim() })
    Save-Template
    Update-TemplateList ($script:templates.Count - 1)
    Show-Message (Get-Phrase 'Saved') 'Happy' ''
}

function Update-TemplateList([int]$Index) {
    $templatesUi.List.Items.Clear()
    foreach ($template in $script:templates) {
        $item = New-Object Windows.Controls.ListBoxItem
        $item.Content = New-TitleText (Get-TemplateTitle $template)
        $item.Padding = '6'
        $item.Tag = $template
        [void]$templatesUi.List.Items.Add($item)
    }
    $templatesUi.List.SelectedIndex = [Math]::Min($Index, $script:templates.Count - 1)
    Show-SelectedTemplate
}

function Show-SelectedTemplate {
    $item = $templatesUi.List.SelectedItem
    $script:loadingTemplate = $true
    if ($item) {
        $templatesUi.NameBox.Text = $item.Tag.Name
        $templatesUi.TextBox.Text = $item.Tag.Text
    }
    else {
        $templatesUi.NameBox.Clear()
        $templatesUi.TextBox.Clear()
    }
    $script:loadingTemplate = $false
    $templatesUi.Editor.IsEnabled = $null -ne $item
    $templatesUi.DeleteButton.IsEnabled = $null -ne $item
}

# 入力のたびに手元へ反映し、手が止まったら保存する
function Update-EditedTemplate {
    $item = $templatesUi.List.SelectedItem
    if ($script:loadingTemplate -or -not $item) { return }
    $item.Tag.Name = $templatesUi.NameBox.Text
    $item.Tag.Text = $templatesUi.TextBox.Text
    $item.Content.Text = Get-TemplateTitle $item.Tag
    $templateTimer.Stop()
    $templateTimer.Start()
}

function Complete-TemplateEdit {
    if (-not $templateTimer.IsEnabled) { return }
    $templateTimer.Stop()
    Save-Template
}

function Show-TemplateWindow {
    Update-TemplateList ([Math]::Max(0, $templatesUi.List.SelectedIndex))
    $templatesWindow.Icon = New-CharacterImage
    $templatesWindow.Show()
    if ($templatesWindow.WindowState -eq 'Minimized') { $templatesWindow.WindowState = 'Normal' }
    [void]$templatesWindow.Activate()
}

function New-Template {
    $script:templates.Add(@{ Name = ''; Text = '' })
    Save-Template
    Update-TemplateList ($script:templates.Count - 1)
    [void]$templatesUi.NameBox.Focus()
}

function Remove-Template {
    $item = $templatesUi.List.SelectedItem
    if (-not $item) { return }
    if ($item.Tag.Text.Trim()) {
        $answer = [Windows.MessageBox]::Show($templatesWindow, (Get-Phrase 'AskDelete' (Get-TemplateTitle $item.Tag)), (Get-Text '定型文'), 'YesNo', 'Question', 'No')
        if ($answer -ne 'Yes') { return }
    }
    $index = $templatesUi.List.SelectedIndex
    [void]$script:templates.Remove($item.Tag)
    Save-Template
    Update-TemplateList $index
}

# ---- 進捗ウィンドウ ----

# followUpCommand が設定されているときだけ、追加プロンプトの欄を出す
function Update-FollowUpPanel([hashtable]$Config) {
    if ([string]::IsNullOrWhiteSpace($Config.followUpCommand)) { $visibility = 'Collapsed' } else { $visibility = 'Visible' }
    $jobsUi.FollowPanel.Visibility = $visibility
    $jobsUi.TerminalButton.Visibility = $visibility
}

# done の表示は Get-Phrase で決める。Text は日本語で書き、表示するときに訳す（「中止」はボタンと訳し分けるので state を付けて引く）
$StateLooks = @{
    wait    = @{ Text = '順番待ち'; Color = '#C9B8AA' }
    run     = @{ Text = '実行中'; Color = '#F0A63A' }
    done    = @{ Text = ''; Color = '#5FA85B' }
    fail    = @{ Text = '失敗'; Color = '#D9534F' }
    cancel  = @{ Text = '中止'; Color = '#8A7568' }
    timeout = @{ Text = '時間切れ'; Color = '#D9534F' }
}

function Add-JobRow([hashtable]$Job) {
    $dot = New-Object Windows.Shapes.Ellipse
    $dot.Width = 10; $dot.Height = 10
    $dot.Margin = '2,0,10,0'
    $title = New-Object Windows.Controls.TextBlock
    $title.Text = $Job.Label
    $title.FontWeight = 'Bold'
    $title.TextTrimming = 'CharacterEllipsis'
    $state = New-Object Windows.Controls.TextBlock
    $state.FontSize = 12
    $state.Margin = '0,2,0,0'
    $texts = New-Object Windows.Controls.StackPanel
    [void]$texts.Children.Add($title)
    [void]$texts.Children.Add($state)
    $panel = New-Object Windows.Controls.DockPanel
    [void]$panel.Children.Add($dot)
    [void]$panel.Children.Add($texts)
    $item = New-Object Windows.Controls.ListBoxItem
    $item.Content = $panel
    $item.Tag = $Job
    $item.ToolTip = (Get-Text '{0}  {1} に受付') -f $Job.Label, [datetime]::Now.ToString('HH:mm')
    $Job.Row = @{ Item = $item; Dot = $dot; State = $state; Look = '' }
    # 見ている途中の結果から勝手に移らないよう、選ぶのは最初の 1 件だけ
    $jobsUi.List.Items.Insert(0, $item)
    if ($null -eq $jobsUi.List.SelectedItem) { $jobsUi.List.SelectedItem = $item }
}

function Get-SelectedJob {
    $item = $jobsUi.List.SelectedItem
    if ($item) { $item.Tag }
}

# 出力をためる。一覧で選ばれている処理なら、その場で画面にも足す
function Add-JobText([hashtable]$Job, [string]$Text) {
    if (-not $Text) { return }
    [void]$Job.Output.Append($Text)
    if ($Job -ne (Get-SelectedJob)) { return }
    # 途中を読み返しているときは、勝手にスクロールしない
    $box = $jobsUi.Output
    $following = $box.VerticalOffset + $box.ViewportHeight -ge $box.ExtentHeight - 4
    Add-OutputText $Text
    if ($following) { $box.ScrollToEnd() }
}

# ---- 出力の色分け ----
# Copilot CLI は画面に出さないとき色を付けないので、行の形から種類を見分けて色を付ける。
# スクリプトが色の指定（SGR）を出していれば、その部分はそちらの色にする

$ColorCodePattern = '\x1b\[([0-9;:]*)m'
$SummaryPattern = '^(Changes|AI Credits|Tokens|Resume|Requests) +\S'      # Copilot CLI が最後に出すまとめ
$AnsiColors = '#3B3B3B', '#C62828', '#2E7D32', '#9A6700', '#1F5FAD', '#8E3FA8', '#0B7A86', '#6E6E6E',
    '#5C5C5C', '#E0443E', '#3E9B4F', '#B8860B', '#3B7DD8', '#B058C8', '#16A0B0', '#9A9A9A'     # 明るい背景で読める色に寄せている

function Remove-ColorCode([string]$Text) { [regex]::Replace($Text, $ColorCodePattern, '') }

# 1 行の種類。$State は表示中の出力全体で引き継ぐ（コードの囲み・差分・字下げの続き）
# コードの囲みの終わりの行か（開いたときと同じ長さ以上の、バッククォートだけの行）
function Test-FenceEnd([string]$Line, [int]$Length) {
    $text = $Line.Trim()
    $text.Length -ge $Length -and $text -match '^`+$'
}

# 中身を囲むのに使う印。中身の行頭に出てくるバッククォートの並びより 1 つ長くする（最低 3 つ）
function Get-Fence([string]$Content) {
    $longest = 2
    foreach ($match in [regex]::Matches($Content, '(?m)^\s*(`{3,})')) { $longest = [Math]::Max($longest, $match.Groups[1].Length) }
    '`' * ($longest + 1)
}

function Get-LineKind([string]$Line, [hashtable]$State) {
    $plain = Remove-ColorCode $Line
    $text = $plain.TrimStart()
    # コードの囲み。Markdown と同じく、開いたときと同じ長さ以上のバッククォートだけの行で閉じる。
    # Edge は、その行が囲みの始まりか終わり（表示しない行）なら $true
    $State.Edge = $false
    $fence = [regex]::Match($text, '^(`{3,})')
    if ($State.Fence) {
        if ($fence.Success -and $fence.Groups[1].Length -ge $State.FenceLen -and $text.TrimEnd() -match '^`+$') {
            $State.Fence = $false; $State.Edge = $true; $State.Block = ''
        }
        return 'Code'
    }
    if ($fence.Success) { $State.Fence = $true; $State.FenceLen = $fence.Groups[1].Length; $State.Edge = $true; $State.Block = ''; return 'Code' }
    if (-not $text) { $State.Block = ''; $State.Diff = $false; return '' }
    if ($plain.StartsWith('▶ ')) { $State.Block = 'Prompt'; return 'Prompt' }
    if ($State.Block -eq 'Prompt') { return 'Prompt' }       # 複数行のプロンプトは、空行まで続く
    if ($plain -match '^(@@ |diff --git )') { $State.Diff = $true; return 'Info' }
    if ($State.Diff) {
        if ($plain -match '^\+') { return 'Ok' }
        if ($plain -match '^-') { return 'Bad' }
        if ($plain -notmatch '^ ') { $State.Diff = $false }
    }
    if ($plain -match $SummaryPattern) { return 'Summary' }
    $kind = ''
    if ($text -match '^[●•]') { $kind = 'Info' }
    elseif ($text -match '^[✓✔]') { $kind = 'Ok' }
    elseif ($text -match '^[✗✘×]') { $kind = 'Bad' }
    elseif ($text -match '^!\s') { $kind = 'Warn' }
    elseif ($text -match '^(Error|ERROR|Fatal|FATAL)\b|^エラー|^\S*Exception\b|^(At|発生場所) .+:\d+ ') { $kind = 'Bad' }
    elseif ($text -match '^(Warning|WARNING|警告)\b') { $kind = 'Warn' }
    if ($kind) { $State.Block = $kind; return $kind }
    if ($plain -match '^#{1,6} ') { $State.Block = ''; return 'Heading' }
    if ($plain -match '^\s+[└├│]') { return 'Muted' }
    if ($State.Block -and $plain -match '^\s') { return $State.Block }      # 字下げされた続きの行
    $State.Block = ''
    ''
}

# SGR の数字から、色と太字の状態を更新する
function Update-ColorState([string]$Codes, [hashtable]$State) {
    $numbers = @(($Codes -split '[;:]') | ForEach-Object { if ($_ -eq '') { 0 } else { [int]$_ } })
    for ($i = 0; $i -lt $numbers.Count; $i++) {
        $n = $numbers[$i]
        if ($n -eq 0) { $State.Color = $null; $State.Bold = $false }
        elseif ($n -eq 1) { $State.Bold = $true }
        elseif ($n -eq 22) { $State.Bold = $false }
        elseif ($n -eq 39) { $State.Color = $null }
        elseif ($n -ge 30 -and $n -le 37) { $State.Color = $AnsiColors[$n - 30] }
        elseif ($n -ge 90 -and $n -le 97) { $State.Color = $AnsiColors[$n - 90 + 8] }
        elseif ($n -eq 38 -and $numbers[$i + 1] -eq 5 -and $i + 2 -lt $numbers.Count) {
            $c = $numbers[$i + 2]; $i += 2
            if ($c -lt 16) { $State.Color = $AnsiColors[$c] }
            elseif ($c -lt 232) { $c -= 16; $steps = 0, 95, 135, 175, 215, 255; $State.Color = '#{0:X2}{1:X2}{2:X2}' -f $steps[[int][Math]::Floor($c / 36)], $steps[[int][Math]::Floor($c / 6) % 6], $steps[$c % 6] }
            else { $g = 8 + ($c - 232) * 10; $State.Color = '#{0:X2}{0:X2}{0:X2}' -f $g }
        }
        elseif ($n -eq 38 -and $numbers[$i + 1] -eq 2 -and $i + 4 -lt $numbers.Count) {
            $State.Color = '#{0:X2}{1:X2}{2:X2}' -f ($numbers[$i + 2] -band 255), ($numbers[$i + 3] -band 255), ($numbers[$i + 4] -band 255); $i += 4
        }
        elseif ($n -eq 48 -and $numbers[$i + 1] -eq 5) { $i += 2 }      # 背景色は使わない
        elseif ($n -eq 48 -and $numbers[$i + 1] -eq 2) { $i += 4 }
    }
}

function New-OutputRun([string]$Text, [string]$Kind, [hashtable]$State) {
    $run = New-Object Windows.Documents.Run $Text
    if ($State.Color) { $run.Foreground = New-Object Windows.Media.SolidColorBrush ([Windows.Media.ColorConverter]::ConvertFromString($State.Color)) }
    elseif ($Kind -and $Kind -ne 'Code') { $run.SetResourceReference([Windows.Documents.TextElement]::ForegroundProperty, "Out$Kind") }
    if ($State.Bold -or $Kind -in 'Prompt', 'Heading') { $run.FontWeight = 'Bold' }
    if ($Kind -eq 'Code') {
        $run.FontFamily = 'Consolas, BIZ UDGothic, MS Gothic'
        $run.SetResourceReference([Windows.Documents.TextElement]::BackgroundProperty, 'OutCodeBack')
    }
    $run
}

# 1 行分の Run を返す。まとめの行は、見出しを薄く、+ と - の数を緑と赤にする
function New-OutputLine([string]$Line, [hashtable]$State) {
    $kind = Get-LineKind $Line $State
    $parts = [regex]::Split($Line, $ColorCodePattern)
    for ($i = 0; $i -lt $parts.Count; $i++) {
        if ($i % 2 -eq 1) { Update-ColorState $parts[$i] $State; continue }
        if (-not $parts[$i]) { continue }
        if ($kind -ne 'Summary' -or $State.Color) { New-OutputRun $parts[$i] $kind $State; continue }
        foreach ($piece in [regex]::Split($parts[$i], '(^(?:Changes|AI Credits|Tokens|Resume|Requests) +|\+\d+|(?<=\s)-\d+)')) {
            if (-not $piece) { continue }
            $sub = ''
            if ($piece -match '^[A-Z].* $') { $sub = 'Muted' } elseif ($piece -match '^\+\d') { $sub = 'Ok' } elseif ($piece -match '^-\d') { $sub = 'Bad' }
            New-OutputRun $piece $sub $State
        }
    }
}

# ---- Markdown のプレビュー ----
# Copilot の回答は Markdown なので、記号を消して見た目を整える。「結果をコピー」は元の Markdown のまま

$MarkdownPattern = '^#{1,6} |\*\*|`|\[[^\]]+\]\(|^\s*[-*+] |^\s*\d+\. |^\s*>|(?<![\w*])\*[^*\s]|^\s*([-*_])(\s*\1){2,}\s*$'
$MarkdownInlinePattern = '(\*\*[^*\n]+\*\*|`[^`\n]+`|\[[^\]\n]+\]\([^)\s]+\)|(?<![\w*])\*[^*\s][^*\n]*?\*(?![\w*]))'

function New-MarkdownRun([string]$Text, [hashtable]$Look) {
    $run = New-Object Windows.Documents.Run $Text
    if ($Look.Size) { $run.FontSize = $Look.Size }
    if ($Look.Bold) { $run.FontWeight = 'Bold' }
    if ($Look.Italic) { $run.FontStyle = 'Italic' }
    if ($Look.Color) { $run.SetResourceReference([Windows.Documents.TextElement]::ForegroundProperty, $Look.Color) }
    if ($Look.Code) {
        $run.FontFamily = 'Consolas, BIZ UDGothic, MS Gothic'
        $run.SetResourceReference([Windows.Documents.TextElement]::BackgroundProperty, 'OutCodeBack')
    }
    if ($Look.Link) { $run.TextDecorations = [Windows.TextDecorations]::Underline; $run.ToolTip = $Look.Link }
    $run
}

# 1 行分。見出し・箇条書き・引用・区切り線と、行の中の太字・斜体・コード・リンク
function New-MarkdownLine([string]$Line, [string]$Kind) {
    $base = @{}
    $text = $Line
    if ($Kind -eq 'Heading') {
        $match = [regex]::Match($text, '^(#{1,6})\s+(.*)$')
        $base = @{ Bold = $true; Color = 'OutHeading'; Size = (18, 16, 14.5, 14, 13, 13)[$match.Groups[1].Length - 1] }
        $text = $match.Groups[2].Value
    }
    elseif ($text -match '^\s*([-*_])(\s*\1){2,}\s*$') { return New-MarkdownRun ('─' * 24) @{ Color = 'OutMuted' } }
    elseif ($text -match '^(\s*)[-*+] (.*)$') { $text = $Matches[1] + '• ' + $Matches[2] }
    elseif ($text -match '^\s*> ?(.*)$') { $text = '┃ ' + $Matches[1]; $base = @{ Italic = $true; Color = 'OutMuted' } }
    New-MarkdownInlines $text $base
}

# 行の中の太字・斜体・コード・リンクを、それぞれの見た目の Run にする（表のセルでも使う）
function New-MarkdownInlines([string]$Text, [hashtable]$Base) {
    foreach ($piece in [regex]::Split($Text, $MarkdownInlinePattern)) {
        if (-not $piece) { continue }
        $look = $Base.Clone()
        if ($piece -match '^\*\*(.+)\*\*$') { $look.Bold = $true; $piece = $Matches[1] }
        elseif ($piece -match '^`(.+)`$') { $look.Code = $true; $piece = $Matches[1] }
        elseif ($piece -match '^\[(.+)\]\((\S+)\)$') { $look.Color = 'OutInfo'; $look.Link = $Matches[2]; $piece = $Matches[1] }
        elseif ($piece -match '^\*([^*].*)\*$') { $look.Italic = $true; $piece = $Matches[1] }
        New-MarkdownRun $piece $look
    }
}

# 表を置ける幅。回答の枠の中なら、枠の内側の幅
function Get-TableSpace([bool]$InCard) {
    $width = $jobsUi.Output.ViewportWidth
    if (-not $width -or [double]::IsNaN($width)) { $width = $jobsUi.Output.ActualWidth - 24 }
    if ($InCard -and $script:chatLayout) { $width = (Get-ChatBubbleWidth) - 32 }
    elseif ($InCard) { $width -= 56 }     # 枠の内側の余白（最終回答は左の線が太い）と枠線の分
    else { $width -= 8 }
    [Math]::Max(160, $width)
}

# 表の列の幅を決める。入りきるなら中身に合わせ、入りきらなければ中身の量に合わせて分け、セルの中で折り返す
function Set-TableFit([hashtable]$Entry) {
    $space = Get-TableSpace $Entry.InCard
    $total = ($Entry.Natural | Measure-Object -Sum).Sum
    $columns = $Entry.Grid.ColumnDefinitions
    for ($i = 0; $i -lt $columns.Count; $i++) {
        if ($total -le $space) { $columns[$i].Width = [Windows.GridLength]::Auto }
        else { $columns[$i].Width = New-Object Windows.GridLength ([Math]::Min($Entry.Natural[$i], $space * 0.6)), 'Star' }
    }
    if ($total -le $space) { $Entry.Grid.Width = [double]::NaN } else { $Entry.Grid.Width = $space }
}

# Markdown の表を、行と列のある本物の表にする。見出しの行は太字で背景付き。:--: などの寄せ方に従う
function New-MarkdownTable([Collections.Generic.List[string]]$Rows) {
    $cells = New-Object Collections.Generic.List[object]
    $header = $false
    $aligns = @()
    foreach ($row in $Rows) {
        $parts = @([regex]::Split($row.Trim().Trim('|'), '(?<!\\)\|') | ForEach-Object { $_.Trim().Replace('\|', '|') })
        if (@($parts | Where-Object { $_ -notmatch '^:?-+:?$' }).Count -eq 0) {
            if ($cells.Count -eq 1) { $header = $true }
            $aligns = @($parts | ForEach-Object { if ($_ -match '^:-+:$') { 'Center' } elseif ($_ -match '-:$') { 'Right' } else { 'Left' } })
            continue
        }
        $cells.Add($parts)
    }
    if (-not $cells.Count) { return }
    $columns = ($cells | ForEach-Object { $_.Count } | Measure-Object -Maximum).Maximum
    $grid = New-Object Windows.Controls.Grid
    $grid.HorizontalAlignment = 'Left'
    foreach ($c in 1..$columns) { $grid.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition)) }
    $natural = New-Object double[] $columns
    for ($r = 0; $r -lt $cells.Count; $r++) {
        $grid.RowDefinitions.Add((New-Object Windows.Controls.RowDefinition -Property @{ Height = [Windows.GridLength]::Auto }))
        $isHead = $header -and $r -eq 0
        for ($c = 0; $c -lt $columns; $c++) {
            $value = if ($c -lt $cells[$r].Count) { $cells[$r][$c] } else { '' }
            $block = New-Object Windows.Controls.TextBlock
            $block.TextWrapping = 'Wrap'
            $block.FontSize = 13
            $block.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'Ink')
            if ($c -lt $aligns.Count) { $block.TextAlignment = $aligns[$c] }
            foreach ($run in @(New-MarkdownInlines $value @{ Bold = $isHead })) { $block.Inlines.Add($run) }
            $block.Measure((New-Object Windows.Size ([double]::PositiveInfinity), ([double]::PositiveInfinity)))
            $natural[$c] = [Math]::Max($natural[$c], $block.DesiredSize.Width + 15)
            $cell = New-Object Windows.Controls.Border
            $cell.BorderThickness = '0,0,1,1'
            $cell.Padding = '7,3'
            $cell.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'Line')
            if ($isHead) { $cell.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'Sub') }
            $cell.Child = $block
            [Windows.Controls.Grid]::SetRow($cell, $r)
            [Windows.Controls.Grid]::SetColumn($cell, $c)
            [void]$grid.Children.Add($cell)
        }
    }
    $frame = New-Object Windows.Controls.Border
    $frame.BorderThickness = '1,1,0,0'
    $frame.Margin = '0,3,0,3'
    $frame.HorizontalAlignment = 'Left'
    $frame.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'Line')
    $frame.Child = $grid
    $entry = @{ Grid = $grid; Natural = $natural; InCard = [bool]$script:outputView.InCard }
    Set-TableFit $entry
    $script:outputView.Tables.Add($entry)
    $holder = New-Object Windows.Documents.InlineUIContainer $frame
    $holder.Tag = $entry        # 仮に置いた表を取り除くとき、幅の合わせ直しの対象からも外す
    $holder
    New-Object Windows.Documents.LineBreak
}

# 出力欄に新しい段落を足して、以後の出力をそこに入れる。$Style が Card なら回答の白い枠、Final なら最終回答の枠
# いまの段落を閉じる。終わりの空行は、段落の間隔と重なるので消し、空になった段落は取り除く
function Close-OutputParagraph {
    $view = $script:outputView
    $inlines = $view.Paragraph.Inlines
    while ($inlines.LastInline) {
        $last = $inlines.LastInline
        if ($last -is [Windows.Documents.LineBreak]) { [void]$inlines.Remove($last); continue }
        if ($last -is [Windows.Documents.Run] -and $last.Text -match '\n$') { $last.Text = $last.Text.TrimEnd("`n"); if (-not $last.Text) { [void]$inlines.Remove($last) }; continue }
        break
    }
    if (-not $inlines.FirstInline -and $view.Paragraph.Parent -is [Windows.Documents.FlowDocument]) { [void]$view.Document.Blocks.Remove($view.Paragraph) }      # 呼んだ側が、すぐ次の段落を足す
}

# 出力欄に新しい段落を足して、以後の出力をそこに入れる。$Style が Card なら回答の白い枠、Final なら最終回答の枠。
# チャット表示では、枠の左にキャラクターのアイコンを並べる
function Switch-OutputParagraph([string]$Style) {
    $view = $script:outputView
    Close-OutputParagraph
    $paragraph = New-Object Windows.Documents.Paragraph
    if ($Style -eq 'Card') {
        $paragraph.Margin = '0,6,0,10'
        $paragraph.Padding = '12,8'
        $paragraph.BorderThickness = '1'
        $paragraph.SetResourceReference([Windows.Documents.Block]::BorderBrushProperty, 'OutCardLine')
        $paragraph.SetResourceReference([Windows.Documents.TextElement]::BackgroundProperty, 'OutCard')
    }
    elseif ($Style -eq 'Final') {
        # 左だけ太い強調色の線で、ふつうの回答と見分けられるようにする
        $paragraph.Margin = '0,8,0,10'
        $paragraph.Padding = '14,10,12,10'
        $paragraph.BorderThickness = '5,1,1,1'
        $paragraph.SetResourceReference([Windows.Documents.Block]::BorderBrushProperty, 'OutFinalLine')
        $paragraph.SetResourceReference([Windows.Documents.TextElement]::BackgroundProperty, 'OutFinal')
        # 最終回答の印は、チャット表示のアイコンの右上に重ねる（New-ChatRow）。枠の中には置かない
    }
    else { $paragraph.Margin = '0' }
    if ($Style -and $script:chatLayout) { $paragraph.Margin = '0'; $view.Document.Blocks.Add((New-ChatRow $paragraph ($Style -eq 'Final'))) }
    else { $view.Document.Blocks.Add($paragraph) }
    $view.Paragraph = $paragraph
    $view.InCard = [bool]$Style
}

# ---- チャット表示 ----

$ChatAvatarWidth = 42       # チャット表示のアイコンの列
$ChatRightSpace = 56        # 回答の右に空ける幅（吹き出しらしく見せる）

# 回答の列の幅。出力欄の幅から、アイコンの列と右の余白を引く
function Get-ChatBubbleWidth {
    $width = $jobsUi.Output.ViewportWidth
    if (-not $width -or [double]::IsNaN($width)) { $width = $jobsUi.Output.ActualWidth - 24 }
    [Math]::Max(160, $width - $ChatAvatarWidth - $ChatRightSpace - 12)
}

# 出力欄の大きさが変わったら、回答の列の幅を合わせ直す
function Update-ChatWidth {
    if (-not $script:outputView) { return }
    $width = New-Object Windows.GridLength (Get-ChatBubbleWidth)
    foreach ($table in $script:outputView.ChatRows) { $table.Columns[1].Width = $width }
    foreach ($entry in $script:outputView.Tables) { Set-TableFit $entry }      # Markdown の表も合わせる
}

# 最終回答の印（強調色の丸に白いチェック）。チャット表示で、アイコンの右上に重ねる。$Size はピクセル。$Ring なら白いふちを付ける
function New-FinalBadge([double]$Size, [bool]$Ring) {
    # チェックは 20×20 の台紙に描き、台紙ごとバッジの大きさに縮める（絵だけを縮めると、枠に切り取られて形が崩れる）
    $check = New-Object Windows.Shapes.Path
    $check.Data = [Windows.Media.Geometry]::Parse('M 5.5,10.3 L 8.7,13.5 L 14.5,7')
    $check.Stroke = [Windows.Media.Brushes]::White
    $check.StrokeThickness = 2.4
    $check.StrokeStartLineCap = 'Round'
    $check.StrokeEndLineCap = 'Round'
    $check.StrokeLineJoin = 'Round'
    $badge = New-Object Windows.Controls.Border
    $badge.Width = $Size
    $badge.Height = $Size
    $badge.CornerRadius = New-Object Windows.CornerRadius ($Size / 2)
    $badge.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'OutFinalLine')
    if ($Ring) { $badge.BorderThickness = '1.5'; $badge.BorderBrush = [Windows.Media.Brushes]::White }
    $badge.ToolTip = Get-Phrase 'FinalAnswer'
    $board = New-Object Windows.Controls.Canvas
    $board.Width = 20
    $board.Height = 20
    [void]$board.Children.Add($check)
    $fit = New-Object Windows.Controls.Viewbox
    $fit.Stretch = 'Uniform'
    $fit.Child = $board
    $badge.Child = $fit
    $badge
}

# Copilot の回答の行。左にキャラクターの丸いアイコン、右に回答の枠。右側は少し空けて、吹き出しらしくする
function New-ChatRow([Windows.Documents.Paragraph]$Bubble, [bool]$Final) {
    $table = New-Object Windows.Documents.Table
    $table.CellSpacing = 0
    $table.Margin = '0,6,0,10'
    # 出力欄の表は、ピクセルの列と「残り全部」の列を組み合わせると幅が崩れるので、両方ピクセルで決める（Update-ChatWidth）
    $table.Columns.Add((New-Object Windows.Documents.TableColumn -Property @{ Width = New-Object Windows.GridLength $ChatAvatarWidth }))
    $table.Columns.Add((New-Object Windows.Documents.TableColumn -Property @{ Width = New-Object Windows.GridLength (Get-ChatBubbleWidth) }))
    $script:outputView.ChatRows.Add($table)
    $group = New-Object Windows.Documents.TableRowGroup
    $row = New-Object Windows.Documents.TableRow
    $image = New-Object Windows.Controls.Image
    $image.Width = 28
    $image.Height = 28
    $image.SetResourceReference([Windows.Controls.Image]::SourceProperty, 'Avatar')      # キャラクターを変えると、すぐ変わる
    $circle = New-Object Windows.Controls.Border
    $circle.Width = 34
    $circle.Height = 34
    $circle.CornerRadius = '17'
    $circle.BorderThickness = '1'
    $circle.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'OutCardLine')
    $circle.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'OutCard')
    $circle.HorizontalAlignment = 'Left'
    $circle.VerticalAlignment = 'Top'
    $circle.Child = $image
    # 最終回答のときは、アイコンの右上に小さなチェックを重ねる
    $holder = New-Object Windows.Controls.Grid
    $holder.Width = 38
    $holder.Height = 36
    $holder.HorizontalAlignment = 'Left'
    $holder.VerticalAlignment = 'Top'
    [void]$holder.Children.Add($circle)
    if ($Final) {
        $badge = New-FinalBadge 16 $true
        $badge.HorizontalAlignment = 'Right'
        $badge.VerticalAlignment = 'Top'
        $badge.Margin = '0,-2,0,0'
        [void]$holder.Children.Add($badge)
    }
    $avatar = New-Object Windows.Documents.TableCell (New-Object Windows.Documents.BlockUIContainer $holder)
    $row.Cells.Add($avatar)
    $row.Cells.Add((New-Object Windows.Documents.TableCell $Bubble))
    $group.Rows.Add($row)
    $table.RowGroups.Add($group)
    $table
}

# 送ったプロンプトの吹き出し。右寄せで、長ければ折り返す
function Add-PromptBubble([string]$Text) {
    $view = $script:outputView
    $block = New-Object Windows.Controls.TextBlock
    $block.Text = $Text.TrimEnd()
    $block.TextWrapping = 'Wrap'
    $block.FontSize = 13
    $block.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'Ink')
    $bubble = New-Object Windows.Controls.Border
    $bubble.CornerRadius = '14,14,4,14'      # 右下だけ小さく、送った側の吹き出しにする
    $bubble.Padding = '12,7'
    $bubble.HorizontalAlignment = 'Right'
    $bubble.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'Accent')
    $bubble.Child = $block
    $container = New-Object Windows.Documents.BlockUIContainer $bubble
    $container.Margin = '80,6,0,10'
    Close-OutputParagraph
    $view.Document.Blocks.Add($container)
    $paragraph = New-Object Windows.Documents.Paragraph
    $paragraph.Margin = '0'
    $view.Document.Blocks.Add($paragraph)
    $view.Paragraph = $paragraph
    $view.InCard = $false
    $view.SkipBlank = $true      # 吹き出しの直後の空行は出さない
}

# チャット表示のアイコン。PowerShell が包んだままだと画像として使えないので、型を指定して取り出す
function Update-Avatar { $jobsWindow.Resources['Avatar'] = [Windows.Media.ImageSource](New-CharacterImage 64) }

function Save-Layout {
    try {
        [void](New-Item -ItemType Directory -Force $DataFolder)
        if ($script:chatLayout) { $value = 'chat' } else { $value = 'log' }
        [IO.File]::WriteAllText($LayoutPath, $value)
    }
    catch { }       # 覚えられなくても困らない
}

function Restore-Layout {
    try { if (Test-Path -LiteralPath $LayoutPath) { $script:chatLayout = [IO.File]::ReadAllText($LayoutPath).Trim() -ne 'log' } } catch { }
    $jobsUi.ChatToggle.IsChecked = $script:chatLayout
}

function Switch-Layout {
    $script:chatLayout = [bool]$jobsUi.ChatToggle.IsChecked
    Save-Layout
    Show-SelectedJob        # いまの出力を、新しい並べ方で描き直す
}

# ---- コードブロックの折りたたみ ----
# 回答の外のコードブロックは、見出し（クリックで開閉）と中身に分け、中身は開いているときだけ出力欄に入れる

function Open-CodeBlock {
    $inlines = $script:outputView.Paragraph.Inlines
    $link = New-Object Windows.Documents.Hyperlink
    $link.TextDecorations = $null
    $link.Cursor = 'Hand'
    $link.SetResourceReference([Windows.Documents.TextElement]::ForegroundProperty, 'OutMuted')
    $head = New-Object Windows.Documents.Run
    $link.Inlines.Add($head)
    $run = New-OutputRun '' 'Code' @{}
    $span = New-Object Windows.Documents.Span
    $span.Inlines.Add($run)
    $break = New-Object Windows.Documents.LineBreak
    $block = @{ Link = $link; Head = $head; Span = $span; Run = $run; Break = $break; Inlines = $inlines; Text = (New-Object Text.StringBuilder); Lines = 0; First = ''; Shown = $false; Touched = $false }
    $link.Tag = $block
    $link.add_Click({ Switch-CodeBlock $this.Tag })
    $inlines.Add($link)
    $inlines.Add($break)
    $script:outputView.Code = $block
    if ($CodeOpenLines -gt 0) { Show-CodeBlock $block $true } else { Update-CodeBlock $block }      # たたむ決まりなら、最初からたたんでおく
}

function Add-CodeLine([string]$Line) {
    $block = $script:outputView.Code
    if ($block.Lines -eq 0) { $block.First = $Line.Trim() }
    $block.Lines++
    [void]$block.Text.Append($Line).Append("`n")
    # 長くなったらたたむ。開け閉めした後は、その人の操作に任せる
    if ($block.Lines -gt $CodeOpenLines -and $block.Shown -and -not $block.Touched) { Show-CodeBlock $block $false }
}

function Close-CodeBlock {
    Update-CodeBlock $script:outputView.Code
    $script:outputView.Code = $null
}

# ためた中身と見出しを画面に反映する（行ごとに Run を作り直すと遅いので、まとめて）
function Update-CodeBlock([hashtable]$Block) {
    if ($Block.Run.Text.Length -ne $Block.Text.Length) { $Block.Run.Text = $Block.Text.ToString() }
    $label = Get-Phrase 'CodeBlock' $Block.Lines
    if ($Block.Shown) { $Block.Head.Text = "▼ $label" }
    else {
        $preview = $Block.First
        if ($preview.Length -gt 60) { $preview = $preview.Substring(0, 60) + '…' }
        $Block.Head.Text = "▶ $label  $preview"
    }
}

function Show-CodeBlock([hashtable]$Block, [bool]$Shown) {
    if ($Block.Shown -eq $Shown) { return }
    if ($Shown) { $Block.Inlines.InsertAfter($Block.Break, $Block.Span) } else { [void]$Block.Inlines.Remove($Block.Span) }
    $Block.Shown = $Shown
    Update-CodeBlock $Block
}

function Switch-CodeBlock([hashtable]$Block) {
    $Block.Touched = $true
    Show-CodeBlock $Block (-not $Block.Shown)
}

function Copy-OutputState([hashtable]$State) { $copy = @{}; foreach ($key in $State.Keys) { $copy[$key] = $State[$key] }; $copy }

function Clear-OutputView {
    $document = New-Object Windows.Documents.FlowDocument
    $document.PagePadding = '0'
    $paragraph = New-Object Windows.Documents.Paragraph
    $paragraph.Margin = '0'
    $document.Blocks.Add($paragraph)
    $jobsUi.Output.Document = $document
    $script:outputView = @{ Document = $document; Paragraph = $paragraph; Rest = ''; Pending = @(); Table = (New-Object Collections.Generic.List[string]); TableInlines = @(); Code = $null; InCard = $false; Prompt = (New-Object Text.StringBuilder); SkipBlank = $false; ChatRows = (New-Object Collections.Generic.List[object]); Tables = (New-Object Collections.Generic.List[object]); State = @{ Fence = $false; FenceLen = 3; Edge = $false; Diff = $false; Block = ''; Color = $null; Bold = $false } }
}

# ---- モデルと使用量 ----

# 実行が終わったら、Copilot CLI が書き出した使用量を読む（書き出していなければ何もしない）
function Read-JobUsage([hashtable]$Job) {
    try {
        if (-not [IO.File]::Exists($Job.UsageFile)) { return }
        $data = [IO.File]::ReadAllText($Job.UsageFile) | ConvertFrom-Json
        [IO.File]::Delete($Job.UsageFile)
    }
    catch { return }
    $details = $data.tokenDetails
    $Job.Usage = @{
        Credits   = [double]$data.totalNanoAiu / 1e9
        Input     = [double]$details.input.tokenCount + [double]$details.cache_read.tokenCount + [double]$details.cache_write.tokenCount
        Cached    = [double]$details.cache_read.tokenCount
        Output    = [double]$details.output.tokenCount
        LastInput = [double]$data.lastCallInputTokens
        Requests  = $data.totalPremiumRequestCost
    }
    if ($data.currentModel) { $Job.Model.Id = [string]$data.currentModel }
    $named = @($data.providerModelMetrics | Where-Object { $_.modelId -eq $Job.Model.Id -and $_.modelDisplayName }) | Select-Object -First 1
    if ($named) { $Job.Model.Name = [string]$named.modelDisplayName }
}

# トークン数を短く（18146 → 18.1k）
function Format-TokenCount([double]$Count) {
    if ($Count -ge 1000000) { return '{0:0.0}M' -f ($Count / 1000000) }
    if ($Count -ge 1000) { return '{0:0.0}k' -f ($Count / 1000) }
    '{0:0}' -f $Count
}

# 進捗ウィンドウのタイトルの下に出す 1 行と、マウスを重ねたときの説明
function Get-JobInfo([hashtable]$Job) {
    $parts = @()
    $model = $Job.Model
    if ($model.Name) { $name = $model.Name } else { $name = $model.Id }
    if ($name) { if ($model.Auto) { $parts += (Get-Text '{0}（Auto）') -f $name } else { $parts += $name } }
    if ($model.Effort) { $parts += (Get-Text '推論 {0}') -f $model.Effort }
    if ($model.Tier) { $parts += $model.Tier }
    $usage = $Job.Usage
    if ($usage) {
        $parts += (Get-Text 'AI クレジット {0:0.00}') -f $usage.Credits
        $parts += (Get-Text '入力 {0} / 出力 {1}') -f (Format-TokenCount $usage.Input), (Format-TokenCount $usage.Output)
        if ($usage.LastInput) { $parts += (Get-Text '直近の入力 {0} トークン') -f (Format-TokenCount $usage.LastInput) }
    }
    $tip = @()
    if ($model.Reason) { $tip += $model.Reason }
    if ($usage) {
        $tip += (Get-Text '入力 {0:N0} トークン（うちキャッシュ {1:N0}）/ 出力 {2:N0} トークン') -f $usage.Input, $usage.Cached, $usage.Output
        if ($usage.LastInput) { $tip += (Get-Text '最後の呼び出しの入力: {0:N0} トークン（いまのコンテキストの大きさの目安）') -f $usage.LastInput }
        $tip += Get-Text '使用量は、最後の実行の分です。'
    }
    @{ Text = ($parts -join (Get-Text ' ・ ')); Tip = ($tip -join "`n") }
}

# 進捗ウィンドウに出力を足す。行の種類は行が届ききってから決まるので、途中までの行は仮に置いて、次に届いたら置き直す
function Add-OutputText([string]$Text) {
    $view = $script:outputView
    $inlines = $view.Paragraph.Inlines
    foreach ($inline in @($view.Pending) + @($view.TableInlines)) {
        [void]$inlines.Remove($inline)
        if ($inline.Tag -is [hashtable]) { [void]$view.Tables.Remove($inline.Tag) }
    }
    $view.TableInlines = @()
    $lines = ($view.Rest + $Text).Replace("`r`n", "`n").Replace("`r", "`n").Split("`n")
    # 色の指定がなく、種類が同じ行は、まとめて 1 つの Run にする（行ごとに作ると、長い出力の表示に何秒もかかる）
    $group = New-Object Text.StringBuilder
    $groupKind = $null
    for ($i = 0; $i -lt $lines.Count - 1; $i++) {
        $line = $lines[$i]
        # 回答の始まりと終わりで、白い枠の段落に切り替える
        if ($line -eq $AnswerStart -or $line -eq $AnswerEnd -or $line -eq $FinalStart) {
            if ($group.Length) { $inlines.Add((New-OutputRun $group.ToString() $groupKind $view.State)); [void]$group.Clear(); $groupKind = $null }
            if ($view.Table.Count) { foreach ($inline in @(New-MarkdownTable $view.Table)) { $inlines.Add($inline) }; $view.Table.Clear() }
            if ($view.Code) { Close-CodeBlock; $view.State.Fence = $false }
            if ($line -eq $AnswerStart) { $style = 'Card' } elseif ($line -eq $FinalStart) { $style = 'Final' } else { $style = '' }
            Switch-OutputParagraph $style
            $inlines = $view.Paragraph.Inlines
            continue
        }
        # 回答の外のコードブロック（ツールの結果など）は、たためるよう別にためる
        if ($view.Code) {
            if (Test-FenceEnd (Remove-ColorCode $line) $view.State.FenceLen) { $view.State.Fence = $false; Close-CodeBlock }
            else { Add-CodeLine (Remove-ColorCode $line) }
            continue
        }
        $simple = -not $line.Contains([char]27) -and -not $view.State.Color -and -not $view.State.Bold
        if ($simple) {
            $kind = Get-LineKind $line $view.State
            # チャット表示では、送ったプロンプト（▶ の行から空行まで）を右の吹き出しにまとめる
            if ($script:chatLayout -and $kind -eq 'Prompt') {
                if ($group.Length) { $inlines.Add((New-OutputRun $group.ToString() $groupKind $view.State)); [void]$group.Clear(); $groupKind = $null }
                [void]$view.Prompt.Append(($line -replace '^▶ ', '')).Append("`n")
                continue
            }
            if ($view.Prompt.Length) {
                Add-PromptBubble $view.Prompt.ToString()
                [void]$view.Prompt.Clear()
                $inlines = $view.Paragraph.Inlines
            }
            if ($view.SkipBlank) {
                if (-not $line.Trim()) { continue }
                $view.SkipBlank = $false
            }
            # Markdown として整える。表は最後の行がそろうまでためる
            $isTableRow = $kind -eq '' -and $line.TrimStart().StartsWith('|')
            if ($isTableRow -or $view.Table.Count -or ($kind -eq 'Code' -and $view.State.Edge) -or ($kind -in '', 'Heading' -and $line -match $MarkdownPattern)) {
                if ($group.Length) { $inlines.Add((New-OutputRun $group.ToString() $groupKind $view.State)); [void]$group.Clear(); $groupKind = $null }
            }
            if ($isTableRow) { $view.Table.Add($line); continue }
            if ($view.Table.Count) { foreach ($inline in @(New-MarkdownTable $view.Table)) { $inlines.Add($inline) }; $view.Table.Clear() }
            if ($kind -eq 'Code' -and $view.State.Edge) {
                if ($view.State.Fence -and -not $view.InCard) { Open-CodeBlock }       # 始まりの ```（Get-LineKind が Fence を立てた）
                continue        # コードを囲む ``` の行は出さない
            }
            if ($kind -in '', 'Heading' -and $line -match $MarkdownPattern) {
                foreach ($run in @(New-MarkdownLine $line $kind)) { $inlines.Add($run) }
                $inlines.Add((New-Object Windows.Documents.LineBreak))
                continue
            }
            if ($kind -ne 'Summary') {
                if ($null -ne $groupKind -and $kind -ne $groupKind) { $inlines.Add((New-OutputRun $group.ToString() $groupKind $view.State)); [void]$group.Clear() }
                $groupKind = $kind
                [void]$group.Append($line).Append("`n")
                continue
            }
            # まとめの行は、下で見出しと数ごとに色を付ける
        }
        if ($group.Length) { $inlines.Add((New-OutputRun $group.ToString() $groupKind $view.State)); [void]$group.Clear(); $groupKind = $null }
        foreach ($run in @(New-OutputLine $line $view.State)) { $inlines.Add($run) }
        $inlines.Add((New-Object Windows.Documents.LineBreak))
    }
    if ($group.Length) { $inlines.Add((New-OutputRun $group.ToString() $groupKind $view.State)) }
    if ($view.Prompt.Length) {      # プロンプトは空行で終わるが、念のため届いた分で吹き出しにする
        Add-PromptBubble $view.Prompt.ToString()
        [void]$view.Prompt.Clear()
        $inlines = $view.Paragraph.Inlines
    }
    # まだ続くかもしれない表は、仮に並べておき、次に届いたら並べ直す
    if ($view.Table.Count) { $view.TableInlines = @(New-MarkdownTable $view.Table); foreach ($inline in $view.TableInlines) { $inlines.Add($inline) } }
    if ($view.Code) { Update-CodeBlock $view.Code }
    $view.Rest = $lines[-1]
    # 途中までの行は仮に置く。たたむコードブロックの中なら、行がそろってから入れる
    if ($view.Code) { $view.Pending = @() }
    else { $view.Pending = @(New-OutputLine $view.Rest (Copy-OutputState $view.State)) }
    foreach ($run in $view.Pending) { $inlines.Add($run) }
}

# 表示中の出力の文字（テストや確認用）
function Get-OutputViewText {
    $document = $jobsUi.Output.Document
    (New-Object Windows.Documents.TextRange $document.ContentStart, $document.ContentEnd).Text.TrimEnd()
}

function Get-JobStateText([hashtable]$Job) {
    if ($Job.State -eq 'done') { $text = Get-Phrase 'DoneLabel' } else { $text = Get-Text $StateLooks[$Job.State].Text 'state' }
    if ($Job.State -eq 'fail' -and $Job.Process) { $text += (Get-Text '（終了コード {0}）') -f $Job.Process.ExitCode }
    if ($Job.Process) {
        $elapsed = $Job.Clock.Elapsed
        $text += '  {0}:{1:00}' -f [int][Math]::Floor($elapsed.TotalMinutes), $elapsed.Seconds
    }
    $text
}

# 一覧・ボタン・キャラクターの動きを、いまの状態に合わせる
# 処理中の印（出力の左下で点が弾む）。チャット表示ではキャラクターのアイコンも付ける。
# 印が最後の行に重ならないよう、出ている間は本文の下を空ける
$TypingSpace = 40
function Set-Typing([bool]$On) {
    $typing = $jobsUi.Typing
    if ($script:chatLayout) { $avatar = 'Visible' } else { $avatar = 'Collapsed' }
    if ($jobsUi.TypingAvatar.Visibility -ne $avatar) { $jobsUi.TypingAvatar.Visibility = $avatar }
    $space = 0
    if ($On) { $space = $TypingSpace }
    $document = $jobsUi.Output.Document
    if ($document.PagePadding.Bottom -ne $space) { $document.PagePadding = New-Object Windows.Thickness 0, 0, 0, $space }      # 番号を切り替えると出力欄が作り直されるので、毎回たしかめる
    if ($On -eq ($typing.Visibility -eq 'Visible')) { return }
    $motion = $typing.Resources['TypingMotion']
    if ($On) {
        $typing.Visibility = 'Visible'
        $motion.Begin($typing, $true)
        if ($jobsUi.Output.VerticalOffset + $jobsUi.Output.ViewportHeight -ge $jobsUi.Output.ExtentHeight - $space - 4) { $jobsUi.Output.ScrollToEnd() }
    }
    else {
        $motion.Stop($typing)
        $typing.Visibility = 'Collapsed'
    }
}

function Update-JobView {
    foreach ($job in $script:jobs) {
        $text = Get-JobStateText $job
        if ($job.Row.Look -eq $text) { continue }
        $job.Row.Look = $text
        $job.Row.State.Text = $text
        $job.Row.Dot.Fill = $StateLooks[$job.State].Color
    }
    $waiting = @($script:jobs | Where-Object { $_.State -eq 'wait' }).Count
    $running = @($script:jobs | Where-Object { Test-ActiveJob $_ }).Count - $waiting
    $ended = $script:jobs.Count - $waiting - $running
    $summary = (Get-Text '実行中 {0}・待ち {1}・終了 {2}') -f $running, $waiting, $ended
    if ($jobsUi.Summary.Text -ne $summary) {
        $jobsUi.Summary.Text = $summary
        $ui.JobsButton.Content = (Get-Text '進捗を見る（{0}）') -f $summary
    }
    if ($script:jobs.Count) { $ui.JobsButton.Visibility = 'Visible' } else { $ui.JobsButton.Visibility = 'Collapsed' }
    $jobsUi.ClearButton.IsEnabled = $ended -gt 0

    $selected = Get-SelectedJob
    if ($selected) { $title = "$($selected.Label)  $($selected.Row.Look)" } else { $title = Get-Phrase 'NoJob' }
    if ($jobsUi.Title.Text -ne $title) { $jobsUi.Title.Text = $title }
    $info = @{ Text = ''; Tip = '' }
    if ($selected) { $info = Get-JobInfo $selected }
    if ($jobsUi.JobInfo.Text -ne $info.Text) {
        $jobsUi.JobInfo.Text = $info.Text
        $jobsUi.JobInfo.ToolTip = $(if ($info.Tip) { $info.Tip } else { $null })
        if ($info.Text) { $jobsUi.JobInfo.Visibility = 'Visible' } else { $jobsUi.JobInfo.Visibility = 'Collapsed' }
    }
    $active = $null -ne $selected -and (Test-ActiveJob $selected)
    $jobsUi.StopButton.IsEnabled = $active
    $jobsUi.RetryButton.IsEnabled = $null -ne $selected -and -not $active
    $jobsUi.ClearHistoryButton.IsEnabled = $null -ne $selected -and -not $active -and $selected.Output.Length -gt 0
    $jobsUi.CopyButton.IsEnabled = $null -ne $selected
    Set-Typing ($active -and $jobsWindow.IsVisible)
    $jobsUi.FolderButton.IsEnabled = $null -ne $selected -and $selected.Started
    if ($jobsUi.FolderButton.IsEnabled) { $tip = Get-JobFolder $selected } else { $tip = $null }
    if ($jobsUi.FolderButton.ToolTip -ne $tip) { $jobsUi.FolderButton.ToolTip = $tip }
    $canFollow = $null -ne $selected -and $selected.Started -and -not $active
    $jobsUi.SendButton.IsEnabled = $canFollow
    $jobsUi.TerminalButton.IsEnabled = $canFollow

    $busy = $running -gt 0
    if ($busy -ne $script:working) {
        $script:working = $busy
        if ($busy) { Start-Motion 'Work' } else { $window.Resources['Work'].Remove($window) }
        Switch-WorkMotion $busy
    }
}

function Show-SelectedJob {
    $job = Get-SelectedJob
    Clear-OutputView
    if ($job) {
        $text = $job.Output.ToString()
        if ($text.Length -gt $MaxShownLength) {
            # コードの囲みの途中から始めないよう、ツールの実行・プロンプト・回答の始まりの行から表示する
            $start = Find-OutputBoundary $text ($text.Length - $MaxShownLength)
            $text = "`n" + $text.Substring($start)
            $note = New-Object Windows.Documents.Run (Get-Phrase 'OutputCut')
            $note.SetResourceReference([Windows.Documents.TextElement]::ForegroundProperty, 'OutMuted')
            $script:outputView.Paragraph.Inlines.Add($note)
        }
        Add-OutputText $text
    }
    if ($job) { $jobsUi.FollowInput.Text = $job.Draft } else { $jobsUi.FollowInput.Clear() }      # 書きかけを別の番号へ送らないよう、番号ごとに持つ
    if ($job -and (Test-ActiveJob $job)) { $jobsUi.Output.ScrollToEnd() } else { $jobsUi.Output.ScrollToHome() }
    $jobsUi.CopyButton.Content = Get-Text '結果をコピー'
    Update-JobView
}

function Clear-EndedJob {
    foreach ($job in @($script:jobs | Where-Object { -not (Test-ActiveJob $_) })) {
        [void]$script:jobs.Remove($job)
        $jobsUi.List.Items.Remove($job.Row.Item)
    }
    if ($null -eq $jobsUi.List.SelectedItem -and $jobsUi.List.Items.Count) { $jobsUi.List.SelectedIndex = 0 }
    Update-JobView
}

# $Activate が $false なら、入力中のフォーカスを奪わずに出す
function Show-JobWindow([bool]$Activate) {
    try { Update-FollowUpPanel (Get-AppConfig) } catch { }       # 設定の誤りは実行時に伝える
    if (-not $script:jobsOpened) {
        # 初回はキャラクターの左どなり。入らなければ右どなり
        $script:jobsOpened = $true
        $left = $window.Left - $jobsWindow.Width - 8
        if ($left -lt [Windows.SystemParameters]::VirtualScreenLeft) { $left = $window.Left + $window.Width + 8 }
        $jobsWindow.Left = $left
        $jobsWindow.Top = [Math]::Max([Windows.SystemParameters]::VirtualScreenTop, $window.Top + $window.Height - $jobsWindow.Height - 12)
    }
    $jobsWindow.ShowActivated = $Activate
    $jobsWindow.Show()
    if ($Activate) {
        if ($jobsWindow.WindowState -eq 'Minimized') { $jobsWindow.WindowState = 'Normal' }
        [void]$jobsWindow.Activate()
    }
}

# プロンプト欄の Enter は送信、Shift+Enter などは改行。変換を確定する Enter は ImeProcessed になるので当てはまらない
function Test-SendKey([Windows.Input.KeyEventArgs]$KeyEvent) {
    # 文字列の 'None' と比べると変換に失敗して常に不一致になるので、列挙値と比べる
    $KeyEvent.Key -eq [Windows.Input.Key]::Return -and $KeyEvent.KeyboardDevice.Modifiers -eq [Windows.Input.ModifierKeys]::None
}

# Ctrl+Space で日本語入力を切り替える。IME の設定で割り当てていても WPF の入力欄では効かないことがあるため、
# Ctrl を押したときから状態が変わっていなければ、こちらで切り替える
function Update-ImeByKey([Windows.Input.KeyEventArgs]$KeyEvent) {
    if ($KeyEvent.IsRepeat) { return }
    if ($KeyEvent.Key -in [Windows.Input.Key]::LeftCtrl, [Windows.Input.Key]::RightCtrl) {
        $script:imeBefore = [Windows.Input.InputMethod]::Current.ImeState
    }
    elseif ($KeyEvent.Key -eq [Windows.Input.Key]::Space -and $KeyEvent.KeyboardDevice.Modifiers -eq [Windows.Input.ModifierKeys]::Control) {
        $KeyEvent.Handled = $true       # 空白が入力されないようにする
        [void]$window.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action] {
            $ime = [Windows.Input.InputMethod]::Current
            if ($ime.ImeState -eq $script:imeBefore) {
                if ($ime.ImeState -eq [Windows.Input.InputMethodState]::On) { $ime.ImeState = [Windows.Input.InputMethodState]::Off }
                else { $ime.ImeState = [Windows.Input.InputMethodState]::On }
            }
            $script:imeBefore = $ime.ImeState
        })
    }
}

function Copy-ToClipboard([string]$Text, $Button) {
    try {
        [Windows.Clipboard]::SetDataObject($Text, $true)
        $Button.Content = Get-Phrase 'Copied'
    }
    catch { $Button.Content = Get-Phrase 'CopyFailed' }
}

# ---- 見た目 ----

function Show-Message([string]$Text, [string]$Face, [string]$Detail) {
    $ui.Message.Text = $Text
    $ui.Result.Text = $Detail
    $ui.Result.ScrollToHome()
    $ui.CopyButton.Content = Get-Text '結果をコピー'
    if ($Detail) { $ui.ResultPanel.Visibility = 'Visible' } else { $ui.ResultPanel.Visibility = 'Collapsed' }
    foreach ($name in 'Normal', 'Happy', 'Sad') {
        if ($name -eq $Face) { $visibility = 'Visible' } else { $visibility = 'Collapsed' }
        $window.FindName("Eyes$name").Visibility = $visibility
        $window.FindName("Mouth$name").Visibility = $visibility
    }
}

function Test-WorkMode { $null -ne $script:character -and $script:character.Id -eq $workLook.Id }

function Get-Phrase([string]$Name, $Value, [string]$Number) {
    $phrase = $null
    if ($script:character) { $phrase = $script:character.Art.Resources["Say.$Name"] }
    if (-not $phrase) { $phrase = $Phrases[$Name][[int](Test-WorkMode)] }
    [string]::Format((Get-Text $phrase), [string]$Value, $Number)
}

# キャラクターが WorkMotion を持っていれば、処理中だけ動かす
function Switch-WorkMotion([bool]$On) {
    $art = $script:character.Art
    $motion = $art.Resources['WorkMotion']
    if (-not $motion) { return }
    if ($On) { $motion.Begin($art, $true) } else { $motion.Remove($art) }
}

# 体の動き。work モードでは動かさない
function Start-Motion([string]$Name) { if (-not (Test-WorkMode)) { $window.Resources[$Name].Begin($window, $true) } }

function Set-InputFocus {
    [void]$window.Activate()
    [void]$window.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Input,
        [Action] { [void]$ui.Input.Focus(); $ui.Input.SelectAll() })
}

# 番号の例とプロンプト欄の有無を、設定に合わせる
function Update-PromptPanel {
    $ui.PromptPanel.Visibility = 'Collapsed'
    try {
        $config = Get-AppConfig
        $ui.Hint.Text = Get-Text $config.inputHint      # 付属の例のままなら訳す
        if (-not [string]::IsNullOrWhiteSpace($config.promptParameterName)) { $ui.PromptPanel.Visibility = 'Visible' }
    }
    catch { $ui.Hint.Text = '' }   # 詳細は実行時に伝える
}

function Show-Bubble {
    Update-PromptPanel
    $window.Show()
    $ui.Bubble.Visibility = 'Visible'
    Move-InsideScreen $true
    Set-InputFocus
}

function Hide-Bubble {
    $ui.Bubble.Visibility = 'Collapsed'
    Show-Message (Get-Phrase 'Greeting') 'Normal' ''
    $ui.Input.Clear()
    $ui.PromptInput.Clear()
}

# フォルダーの *.xaml を 1 体ずつ読み込む。ファイルの場所を渡せば、その 1 体だけ。Tag が表示名
function Get-Character {
    param([string]$Path)
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $AppRoot $Path) -Filter *.xaml | Sort-Object Name) {
        try { $art = [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText($file.FullName)) }
        catch { throw ((Get-Text "キャラクターを読み込めないよ: {0}`n{1}") -f $file.Name, $_.Exception.Message) }
        foreach ($part in $CharacterParts) {
            if ($null -eq $art.FindName($part)) { throw ((Get-Text 'キャラクターに {0} が足りないよ: {1}') -f $part, $file.Name) }
        }
        $art.CacheMode = New-Object Windows.Media.BitmapCache 2     # 描き直しを減らして待機中の負荷を下げる
        # Palette.番号.表示名 を番号順に並べる（無ければ空）。表示名は日本語のまま覚え、表示するときに訳す
        $palettes = @($art.Resources.Keys | Where-Object { "$_" -like 'Palette.*' } | Sort-Object | ForEach-Object {
            @{ Name = "$_".Split([char[]]'.', 3)[2]; Brushes = $art.Resources[$_] }
        })
        @{ Id = $file.BaseName; Name = [string]$art.Tag; Art = $art; Palettes = $palettes; Color = '' }
    }
}

function Set-Color([string]$Name) {
    $palette = $script:character.Palettes | Where-Object { $_.Name -eq $Name } | Select-Object -First 1
    if (-not $palette) { $palette = $script:character.Palettes | Select-Object -First 1 }
    if ($palette) {
        foreach ($key in @($palette.Brushes.Keys)) { $script:character.Art.Resources[$key] = $palette.Brushes[$key] }
        $script:character.Color = $palette.Name
    }
    foreach ($item in $colorMenu.DropDownItems) { $item.Checked = $item.Tag -eq $script:character.Color }
    if ($window.IsLoaded) {
        $window.UpdateLayout()
        $jobsWindow.Icon = New-CharacterImage
        Update-Avatar
        $templatesWindow.Icon = $jobsWindow.Icon
        $settingsWindow.Icon = $jobsWindow.Icon
    }
    if ($script:tray) { Update-TrayIcon }
}

function Set-Character([string]$Id, [string]$Color) {
    $next = @($characters) + $workLook | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
    if (-not $next) { $next = $characters[0] }
    $wasWork = Test-WorkMode
    foreach ($name in 'Idle', 'Work') { $window.Resources[$name].Remove($window) }
    $greeted = $true
    if ($script:character) {
        $greeted = $ui.Message.Text -eq (Get-Phrase 'Greeting')
        Switch-WorkMotion $false
    }
    foreach ($part in $CharacterParts) {
        $element = $next.Art.FindName($part)
        # 表情は切り替え前のものを引き継ぐ
        if ($script:character) {
            if ($part -ne 'EyeScale') { $element.Visibility = $window.FindName($part).Visibility }
            $window.UnregisterName($part)
        }
        $window.RegisterName($part, $element)
    }
    $script:character = $next
    $ui.Character.Children.Clear()
    [void]$ui.Character.Children.Add($next.Art)
    # 絵はそのままの大きさで描いてあるので、表示するときに縮める（アイコンは縮めない）
    if ($next.Id -eq $workLook.Id) { $scale = 1 } else { $scale = $MascotScale }
    $next.Art.LayoutTransform = New-Object Windows.Media.ScaleTransform $scale, $scale
    $ui.Character.Width = [Math]::Round($next.Art.Width * $scale)
    $ui.Character.Height = [Math]::Round($next.Art.Height * $scale)
    # 吹き出しのしっぽを、キャラクターの真上に向ける（しっぽの幅は 22）
    $ui.BubbleTail.Margin = New-Object Windows.Thickness 0, 0, ([Math]::Max(12, 10 + $ui.Character.Width / 2 - 11)), 0
    $window.Title = Get-Text $next.Name
    if (Test-WorkMode) { Set-Theme 'work' } else { Set-Theme 'mascot'; $script:mascot = $next }
    $workItem.Checked = Test-WorkMode
    foreach ($item in $characterMenu.DropDownItems) { $item.Checked = $item.Tag -eq $next.Id }
    Update-ColorMenu
    if (-not $Color) { $Color = $next.Color }
    # 言葉づかいが変わるときは、前の文を残さない
    if ($wasWork -ne (Test-WorkMode)) { Show-Message (Get-Phrase 'Greeting') 'Normal' '' }
    elseif ($greeted) { $ui.Message.Text = Get-Phrase 'Greeting' }
    if ($window.IsLoaded) {
        $window.UpdateLayout()
        Move-InsideScreen $ui.Bubble.IsVisible
        Start-Motion 'Idle'
    }
    if ($script:working) { Start-Motion 'Work'; Switch-WorkMotion $true }
    Set-Color $Color
}

# すべてのウィンドウの色・形・ラベルをそろえる
function Set-Theme([string]$Name) {
    foreach ($target in $window, $jobsWindow, $templatesWindow, $settingsWindow) {
        $target.Resources.MergedDictionaries.Clear()
        $target.Resources.MergedDictionaries.Add($themes[$Name])
    }
    $ui.Character.ToolTip = Get-Phrase 'Tip'
    # おねがい・送るのボタンは紙飛行機のアイコンなので、文言はツールチップと読み上げ用の名前に入れる
    $ui.RunButton.ToolTip = Get-Phrase 'RunLabel'
    [Windows.Automation.AutomationProperties]::SetName($ui.RunButton, (Get-Phrase 'RunLabel'))
    $ui.PromptHint.Text = Get-Phrase 'PromptHint'
    $jobsUi.SendButton.ToolTip = Get-Phrase 'SendLabel'
    [Windows.Automation.AutomationProperties]::SetName($jobsUi.SendButton, (Get-Phrase 'SendLabel'))
    Update-FolderButton
    $jobsUi.TerminalButton.Content = Get-Phrase 'TerminalLabel'
    $jobsUi.ClearHistoryButton.Content = Get-Phrase 'ClearHistoryLabel'
    $jobsUi.ClearButton.Content = Get-Phrase 'ClearLabel'
    $exitItem.Text = Get-Phrase 'ExitLabel'
    Update-JobView
}

function Update-ColorMenu {
    $colorMenu.DropDownItems.Clear()
    foreach ($palette in $script:character.Palettes) {
        $item = $colorMenu.DropDownItems.Add((Get-Text $palette.Name))
        $item.Tag = $palette.Name
        $item.Checked = $palette.Name -eq $script:character.Color
        $item.add_Click({ Set-Color $this.Tag; Save-Character })
    }
    $colorMenu.Visible = $script:character.Palettes.Count -gt 0
}

function Switch-WorkMode {
    if (Test-WorkMode) { Set-Character $script:mascot.Id $script:mascot.Color } else { Set-Character $workLook.Id }
    Save-Character
}

function Save-Character {
    try {
        [void](New-Item -ItemType Directory -Force (Split-Path -Parent $CharacterPath))
        [IO.File]::WriteAllLines($CharacterPath, [string[]]@($script:mascot.Id, $script:mascot.Color, $(if (Test-WorkMode) { 'work' })))
    }
    catch { }       # 覚えられなくても困らない
}

function Restore-Character {
    $saved = @()
    try { if (Test-Path -LiteralPath $CharacterPath) { $saved = [IO.File]::ReadAllLines($CharacterPath) } } catch { }
    if ($saved.Count -and $saved[0] -eq '2-zenmaimai') { $saved = @('2-hayate') + @($saved | Select-Object -Skip 1); $saved[1] = '' }      # 引退したキャラクターを選んでいた人は、後を継いだキャラクターにする
    Set-Character $saved[0] $saved[1]
    if ($saved[2] -eq 'work') { Set-Character $workLook.Id }
}

function Update-TrayIcon {
    $tray.Text = (Get-Text '{0}アシスタント') -f (Get-Text $script:character.Name)
    $tray.Icon = New-CharacterIcon (New-CharacterImage)
}

# 吹き出し表示中はウィンドウ全体、非表示中はキャラクターだけを画面内に収める
function Move-InsideScreen([bool]$WholeWindow) {
    $source = [Windows.PresentationSource]::FromVisual($window)
    if ($null -eq $source) { return }
    $center = $source.CompositionTarget.TransformToDevice.Transform(
        (New-Object Windows.Point ($window.Left + $window.Width - 10 - $ui.Character.Width / 2), ($window.Top + $window.Height - 6 - $ui.Character.Height / 2)))
    $area = [Windows.Forms.Screen]::FromPoint((New-Object Drawing.Point ([int]$center.X), ([int]$center.Y))).WorkingArea
    $fromDevice = $source.CompositionTarget.TransformFromDevice
    $min = $fromDevice.Transform((New-Object Windows.Point $area.Left, $area.Top))
    $max = $fromDevice.Transform((New-Object Windows.Point $area.Right, $area.Bottom))
    if (-not $WholeWindow) {
        $min.X -= $window.Width - $ui.Character.Width - 10
        $min.Y -= $window.Height - $ui.Character.Height - 16
    }
    $window.Left = [Math]::Max($min.X, [Math]::Min($window.Left, $max.X - $window.Width))
    $window.Top = [Math]::Max($min.Y, [Math]::Min($window.Top, $max.Y - $window.Height))
}

function Save-Position {
    try {
        [void](New-Item -ItemType Directory -Force (Split-Path -Parent $PositionPath))
        [IO.File]::WriteAllText($PositionPath, [string]::Format([cultureinfo]::InvariantCulture, '{0} {1}', $window.Left, $window.Top))
    }
    catch { }       # 位置を覚えられなくても困らない
}

function Restore-Position {
    $area = [Windows.SystemParameters]::WorkArea
    $left = $area.Right - $window.Width - 12
    $top = $area.Bottom - $window.Height
    if (Test-Path -LiteralPath $PositionPath) {
        try {
            $parts = [IO.File]::ReadAllText($PositionPath).Split(' ')
            $savedLeft = [double]::Parse($parts[0], [cultureinfo]::InvariantCulture)
            $savedTop = [double]::Parse($parts[1], [cultureinfo]::InvariantCulture)
            $left = $savedLeft
            $top = $savedTop
        }
        catch { }   # 壊れていたら右下のまま
    }
    $window.Left = $left
    $window.Top = $top
}

# ---- 言語 ----

# 選べる言語。日本語は書いてある文字のまま。ほかは lang フォルダーの <コード>.json に、日本語の文 → 訳 を書く。
# _name は一覧に出す名前、_culture は文字の形を選ぶための言語、_font は先に使うフォント
function Get-Languages {
    $list = [ordered]@{ ja = @{ Name = '日本語'; Culture = 'ja-JP'; Font = ''; Texts = @{} } }
    foreach ($file in Get-ChildItem -LiteralPath $LanguageFolder -Filter *.json -ErrorAction SilentlyContinue | Sort-Object Name) {
        try { $json = [IO.File]::ReadAllText($file.FullName) | ConvertFrom-Json } catch { continue }      # 壊れた訳は一覧に出さない
        $texts = New-Object Collections.Hashtable ([StringComparer]::Ordinal)
        foreach ($property in $json.PSObject.Properties) {
            if ($property.Name -notlike '_*' -and $property.Value) { $texts[$property.Name] = [string]$property.Value }
        }
        $name = [string]$json._name
        if (-not $name) { $name = $file.BaseName }
        $list[$file.BaseName] = @{ Name = $name; Culture = [string]$json._culture; Font = [string]$json._font; Texts = $texts }
    }
    $list
}

# 日本語の文を、いまの言語に訳す。訳が無ければそのまま。同じ文を場面で訳し分けるときは、訳の側に「文@場面」で書く
function Get-Text([string]$Text, [string]$Context) {
    if ($Context) { $found = $script:texts["$Text@$Context"]; if ($found) { return $found } }
    $found = $script:texts[$Text]
    if ($found) { $found } else { $Text }
}

# Windows の表示言語に近いもの。選んだことがなければ、これで始める。
# Windows PowerShell 5.1 の CurrentUICulture は、5.1 に日本語の案内が入っていないと en-US になるので、ユーザーの言語設定を先に見る
function Get-DefaultLanguage {
    $name = ''
    try { $name = @((Get-ItemProperty -LiteralPath 'HKCU:\Control Panel\International\User Profile' -Name Languages -ErrorAction Stop).Languages)[0] } catch { }
    if (-not $name) { $name = [Globalization.CultureInfo]::InstalledUICulture.Name }
    if (-not $name) { $name = [Globalization.CultureInfo]::CurrentUICulture.Name }
    if ($name -like 'ja*') { $code = 'ja' }
    elseif ($name -match '^zh-(TW|HK|MO|Hant)') { $code = 'zh-Hant' }
    elseif ($name -like 'zh*') { $code = 'zh-Hans' }
    elseif ($name -like 'ko*') { $code = 'ko' }
    else { $code = 'en' }
    if ($script:languages.Contains($code)) { $code } else { 'ja' }
}

# 文字を置いて、言語を切り替えたときに訳し直せるよう覚えておく。Property は依存関係プロパティか、プロパティの名前
function Set-UiText($Target, $Property, [string]$Source) {
    $entry = @{ Target = $Target; Property = $Property; Source = $Source; Shown = $null }
    $script:textTargets.Add($entry)
    Update-UiText $entry
}

function Update-UiText([hashtable]$Entry) {
    if ($Entry.Property -is [Windows.DependencyProperty]) { $now = $Entry.Target.GetValue($Entry.Property) } else { $now = $Entry.Target.($Entry.Property) }
    if ($null -ne $Entry.Shown -and -not ([string]$now -ceq $Entry.Shown)) { return }      # あとから別の文字に変えたものは、変えた側が訳す
    $text = Get-Text $Entry.Source
    if ($Entry.Property -is [Windows.DependencyProperty]) { $Entry.Target.SetValue($Entry.Property, $text) } else { $Entry.Target.($Entry.Property) = $text }
    $Entry.Shown = $text
}

# XAML に日本語で書いた文字（ラベル・ボタン・ツールチップ・読み上げ用の名前・タイトル）を、すべて覚える
$TextProperties = @([Windows.Controls.TextBlock]::TextProperty, [Windows.Controls.ContentControl]::ContentProperty, [Windows.Controls.HeaderedContentControl]::HeaderProperty,
    [Windows.FrameworkElement]::ToolTipProperty, [Windows.Automation.AutomationProperties]::NameProperty, [Windows.Window]::TitleProperty)
function Register-WindowText([Windows.DependencyObject]$Root) {
    $stack = New-Object Collections.Stack
    $stack.Push($Root)
    while ($stack.Count) {
        $node = $stack.Pop()
        foreach ($property in $TextProperties) {
            $value = $node.ReadLocalValue($property)
            if ($value -is [string] -and $value -match '[^\x00-\x7f]') { Set-UiText $node $property $value }
        }
        foreach ($child in [Windows.LogicalTreeHelper]::GetChildren($node)) { if ($child -is [Windows.DependencyObject]) { $stack.Push($child) } }
    }
}

# 言語に合うフォントを先頭に足す。等幅の欄は、等幅のフォントを先頭のままにする
function Join-Font([string]$Base) {
    $font = $script:languages[$script:language].Font
    if (-not $font) { return $Base }
    if ($Base -like 'Consolas,*') { return 'Consolas, ' + $font + ',' + $Base.Substring(9) }
    "$font, $Base"
}

function Update-LanguageLook {
    $culture = $script:languages[$script:language].Culture
    if (-not $culture) { $culture = $script:language }
    $language = [Windows.Markup.XmlLanguage]::GetLanguage($culture)
    foreach ($target in $window, $jobsWindow, $templatesWindow, $settingsWindow, $templateMenu) { $target.Language = $language }
    foreach ($name in @($themes.Keys)) { $themes[$name]['UiFont'] = [Windows.Media.FontFamily](New-Object Windows.Media.FontFamily (Join-Font $baseFonts[$name])) }      # 型を付けないと PowerShell の包みのまま入り、使えない
    foreach ($entry in $fontTargets) { $entry.Target.FontFamily = New-Object Windows.Media.FontFamily (Join-Font $entry.Base) }
    $templateMenu.FontFamily = $themes['mascot']['UiFont']
}

function Set-Language([string]$Code) {
    if (-not $script:languages.Contains($Code)) { $Code = 'ja' }
    $greeted = $ui.Message.Text -eq (Get-Phrase 'Greeting')
    $script:language = $Code
    $script:texts = $script:languages[$Code].Texts
    Update-LanguageLook
    foreach ($entry in $script:textTargets) { Update-UiText $entry }
    $window.Title = Get-Text $script:character.Name
    Update-ColorMenu
    # 状態の文字と件数は、変わったときだけ書きかえるので、いったん空にして作り直させる
    foreach ($job in $script:jobs) { $job.Row.Look = '' }
    $jobsUi.Summary.Text = ''
    if (Test-WorkMode) { Set-Theme 'work' } else { Set-Theme 'mascot' }
    if ($greeted) { $ui.Message.Text = Get-Phrase 'Greeting' }
    Update-PromptPanel
    if ($script:tray) { Update-TrayIcon }
    if ($settingsWindow.IsVisible) { Update-SettingsView }
    if ($jobsWindow.IsVisible) { Show-SelectedJob }      # たたんだ見出しなども、新しい言語で描き直す
    $script:loadingLanguage = $true
    $settingsUi.LanguageBox.SelectedItem = @($settingsUi.LanguageBox.Items | Where-Object { $_.Tag -eq $Code })[0]
    $script:loadingLanguage = $false
}

function Save-Language {
    try {
        [void](New-Item -ItemType Directory -Force $DataFolder)
        [IO.File]::WriteAllText($LanguagePath, $script:language)
    }
    catch { }       # 覚えられなくても、次は Windows の言語で始まるだけ
}

function Restore-Language {
    $code = ''
    try { if (Test-Path -LiteralPath $LanguagePath) { $code = [IO.File]::ReadAllText($LanguagePath).Trim() } } catch { }
    if (-not $script:languages.Contains($code)) { $code = Get-DefaultLanguage }
    Set-Language $code
}

# ---- 常駐 ----

# 以前の保存場所（%LOCALAPPDATA%\MochimaruAssistant）に残っている記録を引っ越す
function Move-OldData {
    $old = Join-Path $env:LOCALAPPDATA 'MochimaruAssistant'
    if (-not (Test-Path -LiteralPath $old)) { return }
    try {
        [void](New-Item -ItemType Directory -Force $DataFolder)
        foreach ($name in 'position.txt', 'character.txt') {
            $from = Join-Path $old $name
            $to = Join-Path $DataFolder $name
            if ((Test-Path -LiteralPath $from) -and -not (Test-Path -LiteralPath $to)) { Move-Item -LiteralPath $from -Destination $to }
        }
        if (-not (Get-ChildItem -LiteralPath $old -Force)) { Remove-Item -LiteralPath $old }
    }
    catch { }       # 引っ越せなくても、初期の位置とキャラクターで始められる
}

function Test-AutoStart {
    $key = Get-ItemProperty -Path $RunKey -ErrorAction SilentlyContinue
    $null -ne $key -and $key.$RunName -eq $AutoStartCommand
}

function Switch-AutoStart {
    if (Test-AutoStart) { Remove-ItemProperty -Path $RunKey -Name $RunName }
    else { Set-ItemProperty -Path $RunKey -Name $RunName -Value $AutoStartCommand }
}

function New-CharacterImage([int]$Size = 32) {
    $brush = New-Object Windows.Media.VisualBrush $ui.Character
    $brush.Stretch = 'Uniform'
    $visual = New-Object Windows.Media.DrawingVisual
    $context = $visual.RenderOpen()
    $context.DrawRectangle($brush, $null, (New-Object Windows.Rect 0, 0, $Size, $Size))
    $context.Close()
    $bitmap = New-Object Windows.Media.Imaging.RenderTargetBitmap $Size, $Size, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bitmap.Render($visual)
    $bitmap
}

function New-CharacterIcon([Windows.Media.Imaging.BitmapSource]$Bitmap) {
    $encoder = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    $stream = New-Object IO.MemoryStream
    $encoder.Save($stream)
    [Drawing.Icon]::FromHandle((New-Object Drawing.Bitmap $stream).GetHicon())
}

function Exit-Assistant {
    if (-not (Confirm-DiscardSettings)) { return }
    $active = @($script:jobs | Where-Object { Test-ActiveJob $_ }).Count
    if ($script:jobs.Count) {
        if ($active) { $question = Get-Phrase 'AskStop' $active } else { $question = Get-Phrase 'AskExit' }
        $answer = [Windows.MessageBox]::Show($question, (Get-Text $script:character.Name), 'YesNo', 'Question', 'No')
        if ($answer -ne 'Yes') { return }
        $timer.Stop()
        # 待っている分を先に取り消し、止めたすきに始まらないようにする
        foreach ($state in 'wait', 'run') {
            foreach ($job in @($script:jobs | Where-Object { $_.State -eq $state })) { Stop-InquiryJob $job 'cancel' }
        }
        foreach ($job in $script:jobs) { foreach ($path in $job.HomeFile, $job.UsageFile) { try { [IO.File]::Delete($path) } catch { } } }
    }
    Complete-TemplateEdit
    [Windows.Application]::Current.Shutdown()
}

# ---- 組み立て ----

$window = [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText((Join-Path $AppRoot 'MainWindow.xaml')))
$ui = @{}
foreach ($name in 'Bubble', 'Character', 'ResultPanel', 'Message', 'Hint', 'Input', 'Result', 'RunButton', 'CopyButton', 'CloseButton', 'JobsButton',
    'PromptPanel', 'PromptInput', 'PromptHint', 'TemplateButton', 'BubbleTail') {
    $ui[$name] = $window.FindName($name)
}
$jobsWindow = [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText((Join-Path $AppRoot 'JobsWindow.xaml')))
$jobsWindow.Resources['PillButton'] = $window.Resources['PillButton']
$jobsUi = @{}
foreach ($name in 'List', 'Summary', 'Title', 'Output', 'StopButton', 'RetryButton', 'CopyButton', 'ClearButton',
    'TerminalButton', 'FolderButton', 'FollowTemplateButton', 'ChatToggle', 'ClearHistoryButton', 'JobInfo', 'Typing', 'TypingAvatar', 'FollowPanel', 'FollowInput', 'FollowHint', 'SendButton') {
    $jobsUi[$name] = $jobsWindow.FindName($name)
}

$templatesWindow = [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText((Join-Path $AppRoot 'TemplatesWindow.xaml')))
$templatesWindow.Resources['PillButton'] = $window.Resources['PillButton']
$templatesUi = @{}
foreach ($name in 'List', 'AddButton', 'DeleteButton', 'Editor', 'NameBox', 'TextBox') { $templatesUi[$name] = $templatesWindow.FindName($name) }
$templateMenu = New-Object Windows.Controls.ContextMenu
$templateMenu.MaxWidth = 340
$templateMenu.add_Closed({ Complete-TemplateMenu })
$templateTimer = New-Object Windows.Threading.DispatcherTimer
$templateTimer.Interval = [timespan]::FromMilliseconds(600)
$templateTimer.add_Tick({ Complete-TemplateEdit })

$settingsWindow = [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText((Join-Path $AppRoot 'SettingsWindow.xaml')))
$settingsWindow.Resources['PillButton'] = $window.Resources['PillButton']
$settingsUi = @{}
foreach ($name in @($SettingKinds.Keys) + 'Fields', 'UseCommand', 'UseScript', 'BrowseButton', 'Preview', 'Status', 'SaveButton', 'FileButton', 'LanguageBox', 'FolderOpenerHelp') {
    $settingsUi[$name] = $settingsWindow.FindName($name)
}
Clear-OutputView
foreach ($name in 'pwsh.exe', 'powershell.exe') { [void]$settingsUi.powershellPath.Items.Add($name) }
foreach ($name in 'RemoteSigned', 'AllSigned', 'Unrestricted', 'Bypass') { [void]$settingsUi.executionPolicy.Items.Add($name) }
foreach ($entry in @('explorer', 'エクスプローラー'), @('vscode', 'VS Code')) {
    $item = New-Object Windows.Controls.ComboBoxItem
    $item.Content = $entry[1]
    $item.Tag = $entry[0]
    [void]$settingsUi.folderOpener.Items.Add($item)
}

$themes = @{}
foreach ($name in 'mascot', 'work') { $themes[$name] = [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText((Join-Path $AppRoot "themes\$name.xaml"))) }

# 言語。日本語で組み立ててから、選んだ言語に切り替える（Restore-Language）
$script:languages = Get-Languages
$baseFonts = @{}
foreach ($name in $themes.Keys) { $baseFonts[$name] = $themes[$name]['UiFont'].Source }
$fontTargets = foreach ($target in $jobsUi.Output, $ui.Result, $settingsUi.Preview) { @{ Target = $target; Base = $target.FontFamily.Source } }
foreach ($target in $window, $jobsWindow, $templatesWindow, $settingsWindow) { Register-WindowText $target }
foreach ($code in $script:languages.Keys) {
    $item = New-Object Windows.Controls.ComboBoxItem
    $item.Content = $script:languages[$code].Name
    $item.Tag = $code
    [void]$settingsUi.LanguageBox.Items.Add($item)
}
$settingsUi.LanguageBox.SelectedIndex = 0
$settingsUi.LanguageBox.add_SelectionChanged({
    if ($script:loadingLanguage -or -not $settingsUi.LanguageBox.SelectedItem) { return }
    Set-Language $settingsUi.LanguageBox.SelectedItem.Tag
    Save-Language
})

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [timespan]::FromMilliseconds(300)
$timer.add_Tick({ Update-Job })

$menu = New-Object Windows.Forms.ContextMenuStrip
# 右クリックのメニュー。文字は言語を切り替えたときに訳し直す
function Add-TrayMenuItem($Items, [string]$Text) {
    $item = $Items.Add($Text)
    Set-UiText $item 'Text' $Text
    $item
}
$toggleItem = $menu.Items.Add('かくす')      # 開くたびに決める
$toggleItem.add_Click({ if ($window.IsVisible) { $window.Hide() } else { Show-Bubble } })
(Add-TrayMenuItem $menu.Items '進捗を見る').add_Click({ Show-JobWindow $true })
(Add-TrayMenuItem $menu.Items '定型文を編集').add_Click({ Show-TemplateWindow })
$characterMenu = Add-TrayMenuItem $menu.Items 'キャラクター'
$colorMenu = Add-TrayMenuItem $menu.Items 'いろ'
$characters = @(Get-Character 'characters')
if ($characters.Count -eq 0) { throw (Get-Text 'characters フォルダーにキャラクターがいないよ。') }
$workLook = Get-Character 'themes\work-icon.xaml'
foreach ($entry in $characters) {
    $item = Add-TrayMenuItem $characterMenu.DropDownItems $entry.Name
    $item.Tag = $entry.Id
    $item.add_Click({ Set-Character $this.Tag; Save-Character })
}
$workItem = Add-TrayMenuItem $menu.Items 'work モード'
$workItem.add_Click({ Switch-WorkMode })
(Add-TrayMenuItem $menu.Items '設定').add_Click({ Show-SettingsWindow })
$autoStartItem = Add-TrayMenuItem $menu.Items 'Windows と一緒に起動する'
$autoStartItem.add_Click({ Switch-AutoStart })
[void]$menu.Items.Add('-')
$exitItem = $menu.Items.Add('おわる')      # Set-Theme で決める
$exitItem.add_Click({ Exit-Assistant })
$menu.add_Opening({
    if ($window.IsVisible) { $toggleItem.Text = Get-Phrase 'HideLabel' } else { $toggleItem.Text = Get-Phrase 'ShowLabel' }
    $autoStartItem.Checked = Test-AutoStart
})

$ui.Character.add_MouseLeftButtonDown({
    $left = $window.Left
    $top = $window.Top
    $window.DragMove()      # マウスを離すまで戻らない
    if ([Math]::Abs($window.Left - $left) + [Math]::Abs($window.Top - $top) -ge 4) {
        Move-InsideScreen $ui.Bubble.IsVisible
        Save-Position
    }
    elseif ($ui.Bubble.IsVisible) { Hide-Bubble }
    else { Show-Bubble }
})
$ui.Character.add_MouseRightButtonUp({
    [void]$window.Activate()
    $menu.Show([Windows.Forms.Cursor]::Position)
})
$ui.CloseButton.add_Click({ Hide-Bubble })
$ui.RunButton.add_Click({ Invoke-RunButton })
$ui.CopyButton.add_Click({ Copy-ToClipboard $ui.Result.Text $ui.CopyButton })
$ui.JobsButton.add_Click({ Show-JobWindow $true })
$jobsUi.List.add_SelectionChanged({ Show-SelectedJob })
$jobsUi.StopButton.add_Click({ Stop-InquiryJob (Get-SelectedJob) 'cancel'; Update-JobView })
$jobsUi.RetryButton.add_Click({
    if (Submit-Number (Get-SelectedJob).Number (Get-SelectedJob).First) { $jobsUi.List.SelectedIndex = 0 } else { $ui.Bubble.Visibility = 'Visible' }
})
$jobsUi.CopyButton.add_Click({ Copy-ToClipboard (Remove-ColorCode (Get-SelectedJob).Output.ToString()).Trim() $jobsUi.CopyButton })
$jobsUi.ClearButton.add_Click({ Clear-EndedJob })
$jobsUi.TerminalButton.add_Click({ Open-Terminal })
$jobsUi.FolderButton.add_Click({ Open-JobFolder })
$jobsUi.ClearHistoryButton.add_Click({ Clear-JobHistory })
$jobsUi.ChatToggle.IsChecked = $script:chatLayout
$jobsUi.ChatToggle.add_Click({ Switch-Layout })
# 大きさが変わった直後は ViewportWidth がまだ古いので、描き直しの後に合わせる
$jobsUi.Output.add_SizeChanged({ [void]$jobsWindow.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Loaded, [Action] { Update-ChatWidth }) })
$jobsUi.SendButton.add_Click({ Send-FollowUp })
$jobsUi.FollowInput.add_TextChanged({
    $job = Get-SelectedJob
    if ($job) { $job.Draft = $jobsUi.FollowInput.Text }
    if ($jobsUi.FollowInput.Text) { $jobsUi.FollowHint.Visibility = 'Collapsed' } else { $jobsUi.FollowHint.Visibility = 'Visible' }
})
$jobsUi.FollowInput.add_PreviewKeyDown({
    Update-ImeByKey $_
    if (Test-SendKey $_) { $_.Handled = $true; if (-not $_.IsRepeat) { Send-FollowUp } }
})
$jobsWindow.add_Closing({ $_.Cancel = $true; $jobsWindow.Hide() })      # 閉じても処理は続く
$ui.Input.add_TextChanged({
    if ($ui.Input.Text) { $ui.Hint.Visibility = 'Collapsed' } else { $ui.Hint.Visibility = 'Visible' }
})
$ui.Input.add_KeyDown({
    if ($_.Key -ne 'Return') { return }
    $_.Handled = $true
    if (-not $_.IsRepeat) { Invoke-RunButton }      # 押しっぱなしで何度も送らない
})
$ui.TemplateButton.add_Click({ Show-TemplateMenu $ui.PromptInput $ui.TemplateButton })
$jobsUi.FollowTemplateButton.add_Click({ Show-TemplateMenu $jobsUi.FollowInput $jobsUi.FollowTemplateButton })
$templatesUi.List.add_SelectionChanged({ Show-SelectedTemplate })
$templatesUi.AddButton.add_Click({ New-Template })
$templatesUi.DeleteButton.add_Click({ Remove-Template })
foreach ($box in $templatesUi.NameBox, $templatesUi.TextBox) {
    $box.add_TextChanged({ Update-EditedTemplate })
    $box.add_PreviewKeyDown({ Update-ImeByKey $_ })
}
$templatesWindow.add_Closing({ $_.Cancel = $true; Complete-TemplateEdit; $templatesWindow.Hide() })
# 欄のどれかが変わったら見本を作り直す。選択欄の Text が決まったあとになるよう、少し遅らせる
$settingsChanged = { [void]$settingsWindow.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action] { Update-SettingsView }) }
$settingsWindow.AddHandler([Windows.Controls.Primitives.TextBoxBase]::TextChangedEvent, [Windows.Controls.TextChangedEventHandler]$settingsChanged)
$settingsWindow.AddHandler([Windows.Controls.Primitives.Selector]::SelectionChangedEvent, [Windows.Controls.SelectionChangedEventHandler]$settingsChanged)
$settingsUi.UseCommand.add_Click($settingsChanged)
$settingsUi.UseScript.add_Click($settingsChanged)
$settingsUi.BrowseButton.add_Click({ Select-Script })
$settingsUi.SaveButton.add_Click({ Save-Settings })
$settingsUi.FileButton.add_Click({ if (Confirm-DiscardSettings) { $settingsWindow.Hide(); Open-Config } })
$settingsWindow.add_PreviewKeyDown({ Update-ImeByKey $_ })
$settingsWindow.add_Closing({ $_.Cancel = $true; if (Confirm-DiscardSettings) { $settingsWindow.Hide() } })
$ui.PromptInput.add_TextChanged({
    if ($ui.PromptInput.Text) { $ui.PromptHint.Visibility = 'Collapsed' } else { $ui.PromptHint.Visibility = 'Visible' }
})
$ui.PromptInput.add_PreviewKeyDown({
    Update-ImeByKey $_
    if (Test-SendKey $_) { $_.Handled = $true; if (-not $_.IsRepeat) { Invoke-RunButton } }
})
$window.add_PreviewKeyDown({ if ($_.Key -eq 'Escape') { Hide-Bubble } })
$window.add_Closing({ $_.Cancel = $true; $window.Hide() })     # Alt+F4 では終了せず、しまうだけ
$window.add_Loaded({ Start-Motion 'Idle'; Show-Bubble; $jobsWindow.Icon = New-CharacterImage; Update-Avatar })

Set-Character ''
Read-Template

# テストからドットソースされたときは、組み立てだけして起動しない
if ($MyInvocation.InvocationName -eq '.') { return }

$isFirst = $false
$mutex = New-Object Threading.Mutex $true, 'Local\MochimaruAssistant', ([ref]$isFirst)
if (-not $isFirst) { return }

try {
    $app = New-Object Windows.Application
    $app.ShutdownMode = 'OnExplicitShutdown'

    # 非表示のツールウィンドウを親にすると Alt+Tab に並ばない
    $owner = New-Object Windows.Window
    $owner.WindowStyle = 'ToolWindow'
    $owner.ShowInTaskbar = $false
    $owner.ShowActivated = $false
    $owner.Width = 0; $owner.Height = 0
    $owner.Left = -32000; $owner.Top = -32000
    $owner.Show()
    $owner.Hide()
    $window.Owner = $owner

    Move-OldData
    Restore-Position
    Restore-Language
    Restore-Character
    Restore-Layout
    $window.Show()

    $tray = New-Object Windows.Forms.NotifyIcon
    Update-TrayIcon
    $tray.ContextMenuStrip = $menu
    $tray.add_MouseClick({ if ($_.Button -eq 'Left') { Show-Bubble } })
    $tray.Visible = $true

    [void]$app.Run()
}
catch {
    # コンソールを隠して動かすので、起動時の失敗はダイアログで知らせる
    [void][Windows.MessageBox]::Show((Get-Phrase 'Crashed' $_.Exception.Message), (Get-Text 'もちまる'), 'OK', 'Error')
    exit 1
}
finally {
    if ($tray) { $tray.Dispose() }
    $mutex.ReleaseMutex()
}
