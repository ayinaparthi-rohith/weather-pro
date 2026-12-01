param([string]$Destination = (Join-Path $PSScriptRoot 'weather_pro_app'))
$ErrorActionPreference = 'Stop'
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { throw 'Flutter is not on PATH. Install Flutter and run flutter doctor.' }
if (Test-Path $Destination) { throw "Destination already exists: $Destination. Choose a new folder to avoid overwriting files." }
& flutter create --no-pub --project-name weather_pro --platforms=android,web,windows $Destination
if ($LASTEXITCODE -ne 0) { throw 'flutter create failed.' }
Copy-Item (Join-Path $PSScriptRoot 'pubspec.yaml') $Destination -Force
Copy-Item (Join-Path $PSScriptRoot 'lib\*') (Join-Path $Destination 'lib') -Recurse -Force
Remove-Item (Join-Path $Destination 'test\widget_test.dart') -ErrorAction SilentlyContinue
Copy-Item (Join-Path $PSScriptRoot 'test\*') (Join-Path $Destination 'test') -Recurse -Force
$manifest = Join-Path $Destination 'android\app\src\main\AndroidManifest.xml'
$m = Get-Content $manifest -Raw
if ($m -notmatch 'android.permission.INTERNET') {
    $m = $m -replace '<application', "<uses-permission android:name=`"android.permission.INTERNET`" />`n    <application"
}
$m = $m -replace 'android:label="weather_pro"', 'android:label="Weather Pro"'
Set-Content -Path $manifest -Value $m -Encoding UTF8
$index = Join-Path $Destination 'web\index.html'
if (Test-Path $index) {
    $html = Get-Content $index -Raw
    $html = $html -replace '<title>weather_pro</title>', '<title>Weather Pro</title>'
    Set-Content -Path $index -Value $html -Encoding UTF8
}
Copy-Item (Join-Path $PSScriptRoot 'README.md') $Destination -Force
Push-Location $Destination
try {
    & flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'Dependency installation failed.' }
    & dart format lib test
    if ($LASTEXITCODE -ne 0) { throw 'Dart formatting failed.' }
} finally { Pop-Location }
Write-Host "Created project at $Destination. Run flutter analyze, flutter test, then flutter run -d chrome inside that folder."
