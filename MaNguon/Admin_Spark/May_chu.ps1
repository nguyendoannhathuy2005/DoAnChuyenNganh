#Requires -Version 7.2
param([string]$Khoa = "$env:USERPROFILE\.health-admin\firebase.json")
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Khoa -PathType Leaf)) {throw "Khong tim thay tep tai khoan dich vu: $Khoa"}
if (-not (Test-Path -LiteralPath "$PSScriptRoot\backend\functions\node_modules\firebase-admin")) {throw 'Chua cai npm. Xem HUONG_DAN.txt.'}
$env:OWNER_UID = (Read-Host 'Nhap UID cua CHU QUAN TRI (khong phai email)').Trim()
if ($env:OWNER_UID -notmatch '^[A-Za-z0-9_-]{1,128}$') {throw 'UID khong hop le'}
$env:GOOGLE_APPLICATION_CREDENTIALS=(Get-Item -LiteralPath $Khoa).FullName
. "$PSScriptRoot\Chung_chi.ps1"
try {
    node "$PSScriptRoot\backend\functions\server.js"
    if ($LASTEXITCODE -ne 0) {throw 'May chu da dung.'}
} finally {
    Remove-Item Env:TLS_PFX,Env:TLS_PASSWORD,Env:GOOGLE_APPLICATION_CREDENTIALS,Env:OWNER_UID -ErrorAction SilentlyContinue
}
