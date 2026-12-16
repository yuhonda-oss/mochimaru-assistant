# もちまるアシスタント本体（Windows PowerShell 5.1 / PowerShell 7 + WPF）
# このファイルは BOM 付き UTF-8 で保存してください（BOM が無いと日本語が壊れます）。

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing

$AppRoot = $PSScriptRoot
$ConfigPath = Join-Path $AppRoot 'config.json'
$ProfileRunnerPath = Join-Path $AppRoot 'Invoke-ProfileCommand.ps1'
$PositionPath = Join-Path $env:LOCALAPPDATA 'MochimaruAssistant\position.txt'
$CharacterPath = Join-Path $env:LOCALAPPDATA 'MochimaruAssistant\character.txt'
$RunKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$RunName = 'MochimaruAssistant'
$PowerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'     # 7 から起動されても 5.1 を指す
$AutoStartCommand = '"{0}" -NoProfile -STA -ExecutionPolicy RemoteSigned -WindowStyle Hidden -File "{1}"' -f $PowerShellExe, (Join-Path $AppRoot 'Mochimaru.ps1')

# 共通のセリフ。キャラクターの XAML に Say.名前 があれば、そちらを使う
$DefaultPhrases = @{
    Greeting  = 'お問い合わせ番号をおしえてね！'
    Working   = '{0} を処理しているよ…'
    Done      = '{0} の処理、できたよ！'
    Empty     = '番号が空っぽだよ。入力してね。'
    Invalid   = '番号の形がちがうみたい。もういちど見てみてね。'
    Failed    = 'うまくいかなかったみたい…（終了コード {0}）'
    Cancelled = '処理を中止したよ。'
    TimedOut  = '{0}秒たっても終わらないから、中止したよ。'
    CannotRun = '実行できなかったよ。設定をたしかめてほしいな…'
}
$MaxOutputLength = 50000

$CharacterParts = 'EyesNormal', 'EyesHappy', 'EyesSad', 'MouthNormal', 'MouthHappy', 'MouthSad', 'EyeScale'

$script:job = $null      # 実行中だけ値が入る
$script:character = $null
$script:tray = $null

# ---- 設定 ----

# 実行のたびに読み直すので、config.json を編集しても再起動は不要
function Get-AppConfig {
    $config = @{
        command         = ''
        scriptPath      = ''
        parameterName   = ''
        extraArguments  = @()
        inputPattern    = '^[0-9A-Za-z][0-9A-Za-z-]{0,31}$'
        inputHint       = '例: 12345678'
        powershellPath  = 'powershell.exe'
        executionPolicy = 'RemoteSigned'
        timeoutSeconds  = 120
        outputEncoding  = ''
    }
    if (-not (Test-Path -LiteralPath $ConfigPath)) { throw "config.json が見つからないよ。`n$ConfigPath" }
    try { $json = [IO.File]::ReadAllText($ConfigPath) | ConvertFrom-Json }
    catch { throw "config.json の書き方がおかしいみたい。パスの \ は \\ と2つ書いてね。`n$($_.Exception.Message)" }
    foreach ($property in $json.PSObject.Properties) {
        if ($null -ne $property.Value) { $config[$property.Name] = $property.Value }
    }
    if (-not [string]::IsNullOrWhiteSpace($config.command)) { return $config }      # command があれば scriptPath は使わない
    if ([string]::IsNullOrWhiteSpace($config.scriptPath)) { throw 'config.json の command と scriptPath が、どちらも空っぽだよ。' }
    $path = [Environment]::ExpandEnvironmentVariables($config.scriptPath)
    $config.scriptPath = [IO.Path]::GetFullPath([IO.Path]::Combine($AppRoot, $path))
    $config
}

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

# 実行するファイルの場所を決める。command は PATH から探し、無ければプロファイルの関数やエイリアスとみなす
function Resolve-Target([hashtable]$Config) {
    if ([string]::IsNullOrWhiteSpace($Config.command)) {
        if (-not (Test-Path -LiteralPath $Config.scriptPath -PathType Leaf)) {
            throw "スクリプトが見つからないよ。`n$($Config.scriptPath)"
        }
        return $Config.scriptPath
    }
    $name = $Config.command.Trim()
    $found = Get-Command -Name $name -CommandType ExternalScript, Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { $found.Path } else { $ProfileRunnerPath }
}

# 起動するプログラムと引数を、ファイルの種類に合わせて組み立てる
function Get-LaunchCommand([hashtable]$Config, [string]$Target, [string]$Number) {
    $values = @()
    if ($Target -eq $ProfileRunnerPath) { $values += $Config.command.Trim() }
    if (-not [string]::IsNullOrWhiteSpace($Config.parameterName)) {
        $values += '-' + $Config.parameterName.Trim().TrimStart('-')
    }
    $values += $Number
    $values += @($Config.extraArguments)
    $line = ($values | ForEach-Object { ConvertTo-QuotedArgument $_ }) -join ' '

    $extension = [IO.Path]::GetExtension($Target)
    if ($extension -in '.exe', '.com') { return @{ FileName = $Target; Arguments = $line } }
    if ($extension -in '.cmd', '.bat') {
        # cmd.exe では記号が命令として働くことがあるので、含まれていたら実行しない
        if ("$values" -match '[&|<>^%!"\r\n]') { throw 'この種類のコマンド（.cmd / .bat）には、& | < > ^ % ! " を渡せないよ。' }
        return @{
            FileName  = Join-Path $env:SystemRoot 'System32\cmd.exe'
            Arguments = '/d /s /c ""{0}" {1}"' -f $Target, $line
        }
    }
    if ($extension -eq '.ps1') {
        # -File 渡しなので、番号はコードとしては評価されず、ただの文字列として届く
        $options = '-NoProfile', '-NonInteractive', '-ExecutionPolicy', $Config.executionPolicy, '-File', $Target
        return @{
            FileName  = [Environment]::ExpandEnvironmentVariables($Config.powershellPath)
            Arguments = (($options | ForEach-Object { ConvertTo-QuotedArgument $_ }) -join ' ') + ' ' + $line
        }
    }
    throw "この種類のファイルは実行できないよ（.ps1 / .cmd / .bat / .exe だけ）。`n$Target"
}

function Start-InquiryScript([hashtable]$Config, [string]$Number) {
    $target = Resolve-Target $Config
    $launch = Get-LaunchCommand $Config $target $Number

    if ([string]::IsNullOrWhiteSpace($Config.outputEncoding)) {
        $codePage = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\CodePage').OEMCP
        $encoding = [Text.Encoding]::GetEncoding([int]$codePage)
    }
    else { $encoding = [Text.Encoding]::GetEncoding($Config.outputEncoding) }

    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $launch.FileName
    $info.Arguments = $launch.Arguments
    # コマンドは、ターミナルを開いた直後と同じくユーザーフォルダーで動かす
    if ([string]::IsNullOrWhiteSpace($Config.command)) { $info.WorkingDirectory = Split-Path -Parent $target }
    else { $info.WorkingDirectory = $env:USERPROFILE }
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardInput = $true
    # 7 用のモジュールの場所を 5.1 に引き継ぐと標準コマンドが壊れるので、起動先に決め直させる
    if ($PSVersionTable.PSEdition -eq 'Core') { $info.EnvironmentVariables.Remove('PSModulePath') }
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = $encoding
    $info.StandardErrorEncoding = $encoding

    $process = [Diagnostics.Process]::Start($info)
    $process.StandardInput.Close()      # 入力待ちで止まらないようにする
    $streams = foreach ($reader in $process.StandardOutput, $process.StandardError) {
        $buffer = New-Object char[] 4096
        @{ Reader = $reader; Buffer = $buffer; Task = $reader.ReadAsync($buffer, 0, $buffer.Length); Closed = $false }
    }
    @{
        Process = $process
        Streams = $streams
        Output  = New-Object Text.StringBuilder
        Number  = $Number
        Timeout = [int]$Config.timeoutSeconds
        Clock   = [Diagnostics.Stopwatch]::StartNew()
        EndedAt = $null
        Reason  = ''
    }
}

function Read-JobOutput([hashtable]$Job) {
    foreach ($stream in $Job.Streams) {
        while (-not $stream.Closed -and $stream.Task.IsCompleted) {
            if ($stream.Task.IsFaulted -or $stream.Task.Result -eq 0) { $stream.Closed = $true; break }
            if ($Job.Output.Length -lt $MaxOutputLength) {
                [void]$Job.Output.Append($stream.Buffer, 0, $stream.Task.Result)
                if ($Job.Output.Length -ge $MaxOutputLength) { [void]$Job.Output.Append("`r`n…(長いので省略したよ)") }
            }
            $stream.Task = $stream.Reader.ReadAsync($stream.Buffer, 0, $stream.Buffer.Length)
        }
    }
}

function Stop-InquiryScript([hashtable]$Job, [string]$Reason) {
    if ($Job.Reason -or $Job.Process.HasExited) { return }
    $Job.Reason = $Reason
    $killer = New-Object Diagnostics.ProcessStartInfo 'taskkill.exe', "/T /F /PID $($Job.Process.Id)"
    $killer.UseShellExecute = $false
    $killer.CreateNoWindow = $true
    [void][Diagnostics.Process]::Start($killer).WaitForExit(5000)
}

# タイマーから 0.1 秒ごとに呼ばれる
function Update-Job {
    $job = $script:job
    if ($null -eq $job) { $timer.Stop(); return }
    Read-JobOutput $job
    if (-not $job.Process.HasExited) {
        if ($job.Timeout -gt 0 -and $job.Clock.Elapsed.TotalSeconds -ge $job.Timeout) { Stop-InquiryScript $job 'timeout' }
        return
    }
    if ($null -eq $job.EndedAt) { $job.EndedAt = $job.Clock.Elapsed.TotalSeconds }
    # スクリプトが起動した別アプリが出力を握ったままでも、2 秒以上は待たない
    $open = @($job.Streams | Where-Object { -not $_.Closed }).Count
    if ($open -gt 0 -and $job.Clock.Elapsed.TotalSeconds - $job.EndedAt -lt 2) { return }

    $timer.Stop()
    $script:job = $null
    $window.Resources['Work'].Remove($window)
    Switch-WorkMotion $false
    $ui.Input.IsReadOnly = $false
    $ui.RunButton.Content = 'おねがい'
    $output = $job.Output.ToString().Trim()
    $exitCode = $job.Process.ExitCode

    if ($job.Reason -eq 'cancel') { Show-Message (Get-Phrase 'Cancelled') 'Normal' $output }
    elseif ($job.Reason -eq 'timeout') {
        Show-Message (Get-Phrase 'TimedOut' $job.Timeout) 'Sad' $output
        Start-Motion 'Shake'
    }
    elseif ($exitCode -eq 0) {
        Show-Message (Get-Phrase 'Done' $job.Number) 'Happy' $output
        Start-Motion 'Hop'
    }
    else {
        Show-Message (Get-Phrase 'Failed' $exitCode) 'Sad' $output
        Start-Motion 'Shake'
    }
    # ほかのアプリで作業中かもしれないので、前面やフォーカスは奪わない
    $ui.Bubble.Visibility = 'Visible'
    $ui.Input.SelectAll()
}

function Invoke-RunButton {
    if ($script:job) { Stop-InquiryScript $script:job 'cancel'; return }
    try {
        $config = Get-AppConfig
        $number = ConvertTo-InquiryNumber $ui.Input.Text
        if (-not (Test-InquiryNumber $config $number)) {
            if ($number) { $text = Get-Phrase 'Invalid' }
            else { $text = Get-Phrase 'Empty' }
            Show-Message $text 'Sad' ''
            Start-Motion 'Shake'
            Set-InputFocus
            return
        }
        $script:job = Start-InquiryScript $config $number
    }
    catch {
        Show-Message (Get-Phrase 'CannotRun') 'Sad' $_.Exception.Message
        Start-Motion 'Shake'
        return
    }
    $ui.Input.Text = $number
    $ui.Input.IsReadOnly = $true
    $ui.RunButton.Content = 'やめる'
    Show-Message (Get-Phrase 'Working' $number) 'Normal' ''
    Start-Motion 'Work'
    Switch-WorkMotion $true
    $timer.Start()
}

# ---- 見た目 ----

function Show-Message([string]$Text, [string]$Face, [string]$Detail) {
    $ui.Message.Text = $Text
    $ui.Result.Text = $Detail
    $ui.Result.ScrollToHome()
    $ui.CopyButton.Content = '結果をコピー'
    if ($Detail) { $ui.ResultPanel.Visibility = 'Visible' } else { $ui.ResultPanel.Visibility = 'Collapsed' }
    foreach ($name in 'Normal', 'Happy', 'Sad') {
        if ($name -eq $Face) { $visibility = 'Visible' } else { $visibility = 'Collapsed' }
        $window.FindName("Eyes$name").Visibility = $visibility
        $window.FindName("Mouth$name").Visibility = $visibility
    }
}

function Get-Phrase([string]$Name, $Value) {
    $phrase = $script:character.Art.Resources["Say.$Name"]
    if (-not $phrase) { $phrase = $DefaultPhrases[$Name] }
    [string]::Format($phrase, [string]$Value)
}

# キャラクターが WorkMotion を持っていれば、処理中だけ動かす
function Switch-WorkMotion([bool]$On) {
    $art = $script:character.Art
    $motion = $art.Resources['WorkMotion']
    if (-not $motion) { return }
    if ($On) { $motion.Begin($art, $true) } else { $motion.Remove($art) }
}

function Start-Motion([string]$Name) { $window.Resources[$Name].Begin($window, $true) }

function Set-InputFocus {
    [void]$window.Activate()
    [void]$window.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Input,
        [Action] { [void]$ui.Input.Focus(); $ui.Input.SelectAll() })
}

function Show-Bubble {
    try { $ui.Hint.Text = (Get-AppConfig).inputHint } catch { $ui.Hint.Text = '' }   # 詳細は実行時に伝える
    $window.Show()
    $ui.Bubble.Visibility = 'Visible'
    Move-InsideScreen $true
    Set-InputFocus
}

function Hide-Bubble {
    $ui.Bubble.Visibility = 'Collapsed'
    if ($script:job) { return }
    Show-Message (Get-Phrase 'Greeting') 'Normal' ''
    $ui.Input.Clear()
}

# characters フォルダーの *.xaml を 1 体ずつ読み込む。Tag が表示名
function Get-Character {
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $AppRoot 'characters') -Filter *.xaml | Sort-Object Name) {
        try { $art = [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText($file.FullName)) }
        catch { throw "キャラクターを読み込めないよ: $($file.Name)`n$($_.Exception.Message)" }
        foreach ($part in $CharacterParts) {
            if ($null -eq $art.FindName($part)) { throw "キャラクターに $part が足りないよ: $($file.Name)" }
        }
        $art.CacheMode = New-Object Windows.Media.BitmapCache 2     # 描き直しを減らして待機中の負荷を下げる
        # Palette.番号.表示名 を番号順に並べる（無ければ空）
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
    foreach ($item in $colorMenu.DropDownItems) { $item.Checked = $item.Text -eq $script:character.Color }
    if ($window.IsLoaded) { $window.UpdateLayout() }
    if ($script:tray) { Update-TrayIcon }
}

function Set-Character([string]$Id, [string]$Color) {
    $next = $characters | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
    if (-not $next) { $next = $characters[0] }
    $window.Resources['Idle'].Remove($window)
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
    $window.Title = $next.Name
    foreach ($item in $characterMenu.DropDownItems) { $item.Checked = $item.Tag -eq $next.Id }
    $colorMenu.DropDownItems.Clear()
    foreach ($palette in $next.Palettes) {
        $colorMenu.DropDownItems.Add($palette.Name).add_Click({ Set-Color $this.Text; Save-Character })
    }
    $colorMenu.Visible = $next.Palettes.Count -gt 0
    if (-not $Color) { $Color = $next.Color }
    if ($greeted) { $ui.Message.Text = Get-Phrase 'Greeting' }
    if ($window.IsLoaded) {
        $window.UpdateLayout()
        Start-Motion 'Idle'
    }
    if ($script:job) { Switch-WorkMotion $true }
    Set-Color $Color
}

function Save-Character {
    try {
        [void](New-Item -ItemType Directory -Force (Split-Path -Parent $CharacterPath))
        [IO.File]::WriteAllLines($CharacterPath, [string[]]@($script:character.Id, $script:character.Color))
    }
    catch { }       # 覚えられなくても困らない
}

function Restore-Character {
    $saved = @()
    try { if (Test-Path -LiteralPath $CharacterPath) { $saved = [IO.File]::ReadAllLines($CharacterPath) } } catch { }
    Set-Character $saved[0] $saved[1]
}

function Update-TrayIcon {
    $tray.Text = "$($script:character.Name)アシスタント"
    $tray.Icon = New-CharacterIcon
}

# 吹き出し表示中はウィンドウ全体、非表示中はキャラクターだけを画面内に収める
function Move-InsideScreen([bool]$WholeWindow) {
    $source = [Windows.PresentationSource]::FromVisual($window)
    if ($null -eq $source) { return }
    $center = $source.CompositionTarget.TransformToDevice.Transform(
        (New-Object Windows.Point ($window.Left + $window.Width - 95), ($window.Top + $window.Height - 88)))
    $area = [Windows.Forms.Screen]::FromPoint((New-Object Drawing.Point ([int]$center.X), ([int]$center.Y))).WorkingArea
    $fromDevice = $source.CompositionTarget.TransformFromDevice
    $min = $fromDevice.Transform((New-Object Windows.Point $area.Left, $area.Top))
    $max = $fromDevice.Transform((New-Object Windows.Point $area.Right, $area.Bottom))
    if (-not $WholeWindow) {
        $min.X -= $window.Width - 180
        $min.Y -= $window.Height - 180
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

# ---- 常駐 ----

function Test-AutoStart {
    $key = Get-ItemProperty -Path $RunKey -ErrorAction SilentlyContinue
    $null -ne $key -and $key.$RunName -eq $AutoStartCommand
}

function Switch-AutoStart {
    if (Test-AutoStart) { Remove-ItemProperty -Path $RunKey -Name $RunName }
    else { Set-ItemProperty -Path $RunKey -Name $RunName -Value $AutoStartCommand }
}

function New-CharacterIcon {
    $brush = New-Object Windows.Media.VisualBrush $ui.Character
    $brush.Stretch = 'Uniform'
    $visual = New-Object Windows.Media.DrawingVisual
    $context = $visual.RenderOpen()
    $context.DrawRectangle($brush, $null, (New-Object Windows.Rect 0, 0, 32, 32))
    $context.Close()
    $bitmap = New-Object Windows.Media.Imaging.RenderTargetBitmap 32, 32, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bitmap.Render($visual)
    $encoder = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    $stream = New-Object IO.MemoryStream
    $encoder.Save($stream)
    [Drawing.Icon]::FromHandle((New-Object Drawing.Bitmap $stream).GetHicon())
}

function Exit-Assistant {
    if ($script:job) {
        $answer = [Windows.MessageBox]::Show('まだ処理中だよ。中止しておわる？', $script:character.Name, 'YesNo', 'Question', 'No')
        if ($answer -ne 'Yes') { return }
        if ($script:job) { Stop-InquiryScript $script:job 'cancel' }
    }
    [Windows.Application]::Current.Shutdown()
}

# ---- 組み立て ----

$window = [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText((Join-Path $AppRoot 'MainWindow.xaml')))
$ui = @{}
foreach ($name in 'Bubble', 'Character', 'ResultPanel', 'Message', 'Hint', 'Input', 'Result', 'RunButton', 'CopyButton', 'CloseButton') {
    $ui[$name] = $window.FindName($name)
}

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [timespan]::FromMilliseconds(100)
$timer.add_Tick({ Update-Job })

$menu = New-Object Windows.Forms.ContextMenuStrip
$toggleItem = $menu.Items.Add('かくす')
$toggleItem.add_Click({ if ($window.IsVisible) { $window.Hide() } else { Show-Bubble } })
$characterMenu = $menu.Items.Add('キャラクター')
$colorMenu = $menu.Items.Add('いろ')
$characters = @(Get-Character)
if ($characters.Count -eq 0) { throw 'characters フォルダーにキャラクターがいないよ。' }
foreach ($entry in $characters) {
    $item = $characterMenu.DropDownItems.Add($entry.Name)
    $item.Tag = $entry.Id
    $item.add_Click({ Set-Character $this.Tag; Save-Character })
}
$menu.Items.Add('設定ファイルをひらく').add_Click({ Start-Process notepad.exe -ArgumentList "`"$ConfigPath`"" })
$autoStartItem = $menu.Items.Add('Windows と一緒に起動する')
$autoStartItem.add_Click({ Switch-AutoStart })
[void]$menu.Items.Add('-')
$menu.Items.Add('おわる').add_Click({ Exit-Assistant })
$menu.add_Opening({
    if ($window.IsVisible) { $toggleItem.Text = 'かくす' } else { $toggleItem.Text = 'よぶ' }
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
$ui.CopyButton.add_Click({
    try {
        [Windows.Clipboard]::SetDataObject($ui.Result.Text, $true)
        $ui.CopyButton.Content = 'コピーしたよ！'
    }
    catch { $ui.CopyButton.Content = 'もういちど押してね' }
})
$ui.Input.add_TextChanged({
    if ($ui.Input.Text) { $ui.Hint.Visibility = 'Collapsed' } else { $ui.Hint.Visibility = 'Visible' }
})
$ui.Input.add_KeyDown({
    if ($_.Key -ne 'Return') { return }
    $_.Handled = $true
    if (-not $script:job) { Invoke-RunButton }      # Enter 連打で中止にならないようにする
})
$window.add_PreviewKeyDown({ if ($_.Key -eq 'Escape') { Hide-Bubble } })
$window.add_Closing({ $_.Cancel = $true; $window.Hide() })     # Alt+F4 では終了せず、しまうだけ
$window.add_Loaded({ Start-Motion 'Idle'; Show-Bubble })

Set-Character ''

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

    Restore-Position
    Restore-Character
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
    [void][Windows.MessageBox]::Show("エラーで止まっちゃった…`n`n$($_.Exception.Message)", 'もちまる', 'OK', 'Error')
    exit 1
}
finally {
    if ($tray) { $tray.Dispose() }
    $mutex.ReleaseMutex()
}
