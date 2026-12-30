#Requires -Version 5.1
param([string]$May = 'emulator-5554',[string]$DuAn='D:\health_tracker')
$ErrorActionPreference = 'Stop'
$pin = (Get-Content -LiteralPath "$PSScriptRoot\public-cert.txt" -Raw).Trim()
if ($pin.Length -lt 200 -or $pin -notmatch '^[a-zA-Z0-9+/=]+$') {throw 'Hay chay lai May_chu.ps1'}
if (-not (Test-Path -LiteralPath "$DuAn\lib\admin_plus.dart")) {throw 'Chua cap nhat Admin Spark.'}
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
if (-not (Test-Path -LiteralPath $adb)) { $adb=(Get-Command adb.exe).Source }
& $adb -s $May reverse tcp:18743 tcp:18743
if ($LASTEXITCODE -ne 0) {throw 'Kiem tra may ao va ADB'}
Push-Location -LiteralPath $DuAn
try {
    flutter run --debug -d $May -t lib/main.dart "--dart-define=ADMIN_CERT=$pin"
} finally {
    Pop-Location
    & $adb -s $May reverse --remove tcp:18743
}
