$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot 'app')
$ApiUrl = (Read-Host 'Paste the hosted HTTPS URL ending in /api/index.php').Trim()
if ($ApiUrl -notmatch '^https://[^/]+/.+index\.php$') { throw 'Check the HTTPS URL.' }
$health = Invoke-RestMethod -Uri $ApiUrl -TimeoutSec 15
if ($health.data.service -ne 'LabLink' -or $health.data.database -ne $true) { throw 'Check the API and SQL import.' }
flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency installation failed.' }
flutter devices
$Phone = Read-Host 'Enter your physical Android device ID'
flutter run -d $Phone "--dart-define=API_URL=$ApiUrl"
