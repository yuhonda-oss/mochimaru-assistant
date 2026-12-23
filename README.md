# もちまるアシスタント

デスクトップに常駐するゆるキャラ「もちまる」に番号を伝えると、決められた PowerShell スクリプトやコマンドへ渡して実行します。
番号は続けて渡せます。それぞれ並列で動き、進捗は別ウィンドウでまとめて見られるので、Copilot CLI のような時間のかかる処理のランチャーとして使えます。
アシスタント本体は Windows 標準の機能（Windows PowerShell 5.1 + WPF）だけで動きます。スクリプトやコマンドは、初期設定では [PowerShell 7](https://learn.microsoft.com/ja-jp/powershell/scripting/install/installing-powershell-on-windows) で実行します。入れていない場合は、`config.json` の `powershellPath` を `"powershell.exe"` にしてください。

## 使い方

GitHub から ZIP でダウンロードした場合は、展開する前に ZIP を右クリック →「プロパティ」→「許可する」にチェックを入れてください。
入れないと、Windows がスクリプトをブロックして起動できないことがあります。中身を確認したうえで行ってください。

1. `Start-Mochimaru.cmd` をダブルクリックすると、画面右下にもちまるが出てきます。
2. 吹き出しにお問い合わせ番号を入れて Enter（または「おねがい」）。全角で入力しても半角に直します。
3. プロンプトも一緒に渡したいときは、下の欄に書きます（改行は Shift+Enter）。空なら番号だけを渡します。
4. 入力欄はすぐ空くので、続けて次の番号を渡せます。進捗と結果は「進捗」ウィンドウに出ます。

| 操作 | 動き |
| --- | --- |
| クリック | 吹き出しを開く / 閉じる（Esc でも閉じる） |
| ドラッグ | 移動（位置は次回も覚えています） |
| 右クリック、または通知領域アイコンの右クリック | メニュー（かくす・進捗を見る・キャラクター・いろ・work モード・設定・自動起動・おわる） |

### 定型文

吹き出しのプロンプト欄と、進捗ウィンドウの追加プロンプト欄の「定型文」を押すと、よく使う文章を選べます。選ぶと欄に入るので、必要なら書き足してから送ってください。どちらの欄でも、同じ定型文を使います。

- **追加**: 欄に書いた文章を「いまの文章を定型文に追加」で登録できます。
- **編集・削除**: 「定型文を編集…」か、右クリックメニューの「定型文を編集」から行います。
- 定型文は `%USERPROFILE%\.mochimaru\prompts.json` に保存します。アシスタントのフォルダーを入れ替えても残ります。別の PC で使うときは、このファイルをコピーしてください。表示位置とキャラクターの記録も同じフォルダーにあります。

### 進捗ウィンドウ

最初の番号を渡すと開きます。閉じても処理は続き、吹き出しの「進捗を見る」でまた開けます。

- 左の一覧で番号を選ぶと、右に出力が出ます。実行中でも、届いた分から順に表示します。
- 「中止」「もう一度」「結果をコピー」は、選んでいる番号が対象です。
- 同時に動かすのは `maxParallel` 件までで、超えた分は順番待ちになります。同じ番号を続けて渡した場合は、作業フォルダーが重ならないよう、前の分が終わってから動きます。一覧には「（2 回目）」のように出ます。
- 結果はファイルに保存しません。「終わったものを片づける」か「おわる」で消えるので、必要なものはコピーしてください。

## キャラクター

右クリックメニューの「キャラクター」で切り替えます。選んだキャラクターは次回も覚えています。

- **もちまる**: 葉っぱの生えた、ヘッドセット姿のおもち。処理中はもちもち伸び縮みする。「いろ」は 4 色
- **ハヤテ**: 低く構えたワイドな車。屋根に無地の行灯、後ろに大きなウイング。タクシー運転手のような丁寧な口調。処理中は車体が振動して、行灯が点滅する。「いろ」は 4 色
- **わんすけ**: スカーフを巻いた配達犬。語尾は「ワン」。処理中はしっぽを振る。「いろ」は 4 色

`characters` フォルダーに XAML を足すと、自作のキャラクターも増やせます（次の起動から反映）。
既存のファイルをコピーし、`Tag`（表示名）と絵を変えてください。`x:Name` の付いた部品は、表情とまばたきに使うので残します。

次の 3 つは、書いたキャラクターだけに効きます（`2-hayate.xaml` が見本です）。

- `Say.Greeting` などの文字列: セリフ。書かなかったものは共通のセリフになります
- `WorkMotion` という Storyboard: 処理中だけ動くギミック
- `Palette.番号.表示名` という ResourceDictionary: メニューの「いろ」に並ぶ配色

### work モード

キャラクターを出したくないときは、右クリックメニューの「work モード」を選びます。小さなアイコンと落ち着いた配色に変わり、文言も「です・ます」になります。使える機能は同じです。

- アイコンの右上の丸が状態を示します。黄色の点滅は処理中、緑は成功、赤は失敗です。
- もう一度「work モード」を選ぶと、元のキャラクターに戻ります。どちらのモードだったかは次回も覚えています。

## 自分のスクリプトにつなぐ（config.json）

右クリックメニューの「設定」で編集します。下の枠に、その設定で実行されるコマンドの見本が出ます。「保存」を押すと次の実行から反映されます。

保存先は `%USERPROFILE%\.mochimaru\config.json` です。このファイルができると、付属の `config.json` は読まなくなります。アシスタントのフォルダーを新しい版に入れ替えても、設定は残ります。自分用のファイルを消すと、付属の設定に戻ります。

`scriptPath` を相対パスで書いたときは、どちらの場合もアシスタントのフォルダーが基準です。

設定画面の「ファイルを直接ひらく」から、JSON のまま編集することもできます。以下では JSON で説明しますが、どの項目も設定画面にあります。`scriptPath` と `parameterName` を書き換えた例です。

```json
"scriptPath": "C:\\Tools\\Get-Inquiry.ps1",
"parameterName": "CaseNumber",
```

この例では、次のように実行されます。

```
pwsh.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File C:\Tools\Get-Inquiry.ps1 -CaseNumber 11111111111111
```

### コマンドにつなぐ（PATH・プロファイルの関数）

ターミナルで `sample -CaseNumber 11111` のように実行できるコマンドなら、`command` に名前を書きます。

```json
"command": "sample",
"parameterName": "CaseNumber",
```

- `command` を書くと `scriptPath` は使いません。スクリプトを直接指定するときは `""` に戻してください。
- PATH にある `.ps1`・`.cmd`・`.bat`・`.exe` と、PowerShell のプロファイル（`profile.ps1` など）に登録した関数・エイリアスに対応します。同じ名前があれば PATH を優先します。
- プロファイルは PowerShell 5.1 と 7 で別のファイルです。初期設定では 7 のプロファイルを読みます。5.1 のプロファイルに登録したなら、`powershellPath` を `"powershell.exe"` にしてください。
- 関数は、プロファイルを読み込んでから実行します。読み込み中の表示は結果に出しません。
- PATH を変えたときは、アシスタントを「おわる」で閉じて起動し直してください。
- コマンドはユーザーフォルダー（`%USERPROFILE%`）で実行します。
- `.cmd`・`.bat` には `& | < > ^ % ! "` を含む値を渡せません（別の命令として動くのを防ぐため）。

### Copilot CLI との会話を続ける

終わった番号に追加のプロンプトを送ったり、ターミナルで会話を引き継いだりできます。

`copilot` を呼ぶ関数をプロファイルに作っておくと、最初の実行と再開で、同じオプションを使い回せます。

```powershell
function ask {
    param([string]$CaseNumber, [string]$Prompt, [string]$Resume, [Parameter(ValueFromRemainingArguments)]$Rest)
    $options = @('--mode', 'autopilot')
    if ($Resume) { $options += "--resume=$Resume" }
    else {
        if (-not $Prompt) { $Prompt = 'Hello' }
        $Prompt = "$CaseNumber $Prompt"
        # 会話の ID。もちまるから呼ばれたときだけ、実行ごとに違う値が入る
        if ($env:MOCHIMARU_SESSION_ID) { $options += "--session-id=$env:MOCHIMARU_SESSION_ID" }
    }
    if ($Prompt) { $options += '--interactive', $Prompt }       # 再開だけのときは付けない
    if ($env:MOCHIMARU_SESSION_ID) { $options += '--output-format=json' }      # もちまるが全文を読みやすく表示する
    if ($env:MOCHIMARU_USAGE_FILE) { $options += "--usage-output-file=$env:MOCHIMARU_USAGE_FILE" }     # 使用量を、もちまるの進捗ウィンドウに出す
    copilot @options @Rest
}
```

```json
"command": "ask",
"parameterName": "CaseNumber",
"promptParameterName": "Prompt",
"followUpCommand": "ask",
"followUpArguments": ["-Resume", "{session}", "-Prompt", "{prompt}"],
"terminalArguments": ["-Resume", "{session}"],
```

関数を作らず `copilot` を直接呼ぶなら、`followUpCommand` を `"copilot"`、`followUpArguments` を `["--resume={session}", "--prompt={prompt}"]`、`terminalArguments` を `["--resume={session}"]` にします。
設定すると、進捗ウィンドウに追加プロンプトの欄と「ターミナルでひらく」が出ます。どちらも、その番号の処理が終わってから使えます。

- `{session}` は会話の ID、`{prompt}` は入力した文章に置き換わります。
- **出力の全文を見るには**: Copilot CLI は、画面なしで動くとファイルの中身やコマンドの結果を「`2 lines …`」のように省略します。上の例のように、もちまるから呼ばれたとき（環境変数 `MOCHIMARU_SESSION_ID` があるとき）だけ `--output-format=json` を付けると、省略されない全文が届きます。もちまるは、それを回答・ツールの実行・結果に分けて色付きで表示します。「ターミナルでひらく」では付かないので、ターミナルの表示は変わりません。
- **モデルと使用量を見るには**: JSON モードのとき、進捗ウィンドウのタイトルの下に、使っているモデル（Auto のときは選ばれたモデル）を出します。上の例のように、環境変数 `MOCHIMARU_USAGE_FILE` があるときに `--usage-output-file` を付けると、実行が終わったあとに AI クレジットとトークン数も出します。コンテキストの上限に対する割合は、画面なしの出力には含まれないため出せません。目安として、最後の呼び出しの入力トークン数を出します。
- 実行する場所は、最初に `copilot` を呼んだときのフォルダーです。スクリプトの中で `cd` していても、番号ごとに覚えて同じ場所で続けます。覚えられるのは、`command` でプロファイルの関数を呼ぶ場合だけです。それ以外や、スクリプトが別の PowerShell を起動してから `cd` する場合は、ユーザーフォルダーなど別の場所になることがあります。
- Windows Terminal が入っていれば、番号を名前にしたタブで開きます。入っていなければ、`powershellPath` の PowerShell を新しいウィンドウで開きます。
- 追加のプロンプトを送る前に、その会話を開いているターミナルを閉じてください。開いたままだと、Copilot CLI が `SessionInUseError` で止めます。

### 設定の一覧

| 項目 | 説明 |
| --- | --- |
| `command` | 実行するコマンドの名前。空なら `scriptPath` を使う |
| `scriptPath` | 実行するスクリプト。`\` は `\\` と書く。相対パスはこのフォルダーが基準 |
| `parameterName` | 番号を渡すパラメーター名。空にすると 1 番目の引数として渡す |
| `promptParameterName` | プロンプトを渡すパラメーター名。例: `"Prompt"`。空なら、プロンプトの欄を出さない |
| `extraArguments` | 番号の後ろに付ける固定の引数。例: `["-Mode", "Detail"]` |
| `inputPattern` | 受け付ける番号の形（正規表現）。例: 数字 8 桁なら `"^[0-9]{8}$"` |
| `inputHint` | 入力欄に薄く出る例 |
| `powershellPath` | `.ps1` やプロファイルの関数を動かす PowerShell。初期値は `"pwsh.exe"`（7）。5.1 で動かすなら `"powershell.exe"` |
| `executionPolicy` | スクリプト実行時の実行ポリシー |
| `timeoutSeconds` | 1 件ごとに、この秒数で打ち切る。`0` で無制限 |
| `maxParallel` | 同時に動かす数。`0` で無制限 |
| `outputEncoding` | 結果が文字化けするときに指定。例: `"utf-8"`。プロファイルの関数は自動で UTF-8 にそろえるので不要 |
| `followUpCommand` | 会話を続けるコマンド。例: `"copilot"`。空なら、この機能を使わない |
| `followUpArguments` | 追加のプロンプトを送るときの引数 |
| `terminalArguments` | ターミナルで開くときの引数 |

## スクリプト側の注意

- 成功か失敗かは終了コードで判断します。`throw` か `exit 1` で「うまくいかなかった」になります。`Write-Error` だけでは成功扱いです。
- 画面を出さずに実行するので、`Read-Host` などの入力待ちは使えません。Copilot CLI は、質問せずに終わる形（`copilot -p "…"` と、必要なツールの許可）で呼び出してください。
- 番号が違えば並列で動くので、ファイルに書き込む処理は、番号ごとにファイルやフォルダーを分けてください。
- 日本語を含む `.ps1` は「UTF-8 (BOM 付き)」で保存してください。`Mochimaru.ps1` を編集するときも同じです。
- フォルダーを移動したら、メニューの「Windows と一緒に起動する」を入れ直してください。

## ライセンス

[MIT License](LICENSE) です。プログラムもキャラクターの絵も、著作権表示とライセンス文を残せば、自由に利用・改変・再配布できます。
