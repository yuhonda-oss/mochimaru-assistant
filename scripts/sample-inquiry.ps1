# 動作確認用のサンプルです。config.json の scriptPath を本番のスクリプトに変えてください。
param(
    [Parameter(Mandatory = $true)]
    [string]$CaseNumber
)

Start-Sleep -Seconds 1
Write-Output "お問い合わせ番号: $CaseNumber"
Write-Output "受付時刻: $(Get-Date -Format 'yyyy/MM/dd HH:mm:ss')"
Write-Output "（これはサンプルスクリプトの出力です）"
