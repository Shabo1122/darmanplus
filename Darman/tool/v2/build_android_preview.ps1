param([string] $PreviewRoot = (Join-Path ([IO.Path]::GetTempPath()) 'darman-v2-preview'), [switch] $OfflineGradle)

$ErrorActionPreference = 'Stop'
$source = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$identity = 'com.user.darman.v2preview'
$preview = [IO.Path]::GetFullPath($PreviewRoot)
$gradle = Join-Path $preview 'android/app/build.gradle.kts'
if (!(Test-Path -LiteralPath $preview)) {
    flutter create --platforms=android --org com.user.darman --project-name v2preview --empty --no-pub $preview
    if ($LASTEXITCODE -ne 0) { throw 'Flutter could not create the preview host.' }
}
if (!(Test-Path -LiteralPath $gradle) -or
    !(Select-String -LiteralPath $gradle -Quiet -SimpleMatch ('applicationId = "' + $identity + '"'))) {
    throw 'The destination is not the dedicated Stage B preview host.'
}

Copy-Item -LiteralPath (Join-Path $source 'lib/design_v2') -Destination (Join-Path $preview 'lib') -Recurse -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'preview_main.dart') -Destination (Join-Path $preview 'lib/main.dart') -Force
New-Item -ItemType Directory -Path (Join-Path $preview 'assets') -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $source 'assets/v2') -Destination (Join-Path $preview 'assets') -Recurse -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures') -Destination (Join-Path $preview 'assets/v2') -Recurse -Force

$pubspec = @'
name: darmaan
description: Isolated Darman V2 preview with synthetic data
publish_to: none
version: 0.1.0+1
environment:
  sdk: ^3.11.4
dependencies:
  flutter:
    sdk: flutter
  flutter_localizations:
    sdk: flutter
  flutter_svg: 2.3.0
  shared_preferences: 2.5.5
flutter:
  uses-material-design: true
  assets:
    - assets/v2/icons/
    - assets/v2/wallpaper/
    - assets/v2/store/
    - assets/v2/fixtures/
    - assets/v2/l10n/
    - assets/v2/licenses/
  fonts:
    - family: V2 Outfit
      fonts:
        - asset: assets/v2/fonts/Outfit.ttf
    - family: V2 Vazirmatn
      fonts:
        - asset: assets/v2/fonts/Vazirmatn.ttf
'@
[IO.File]::WriteAllText((Join-Path $preview 'pubspec.yaml'), $pubspec)
$activity = @'
package com.user.darman.v2preview

import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun getInitialRoute(): String? =
        intent.getStringExtra("previewRoute") ?: super.getInitialRoute()
}
'@
[IO.File]::WriteAllText(
    (Join-Path $preview 'android/app/src/main/kotlin/com/user/darman/v2preview/MainActivity.kt'), $activity)
$mainManifest = Join-Path $preview 'android/app/src/main/AndroidManifest.xml'
$manifest = [IO.File]::ReadAllText($mainManifest)
$manifest = $manifest.Replace('android:label="v2preview"', 'android:label="Darman V2 Preview"')
[IO.File]::WriteAllText($mainManifest, $manifest)
$noNetwork = '<manifest xmlns:android="http://schemas.android.com/apk/res/android" />'
foreach ($variant in @('debug', 'profile')) {
    [IO.File]::WriteAllText((Join-Path $preview "android/app/src/$variant/AndroidManifest.xml"), $noNetwork)
}

$gradleProperties = Join-Path $preview 'android/gradle.properties'
$properties = @(
    [IO.File]::ReadAllLines($gradleProperties) |
        Where-Object { $_ -notmatch '^(org\.gradle\.(jvmargs|workers\.max|daemon)|kotlin\.compiler\.execution\.strategy)=' }
)
$properties += @(
    'org.gradle.jvmargs=-Xmx1280m -XX:MaxMetaspaceSize=384m -XX:ReservedCodeCacheSize=128m -XX:+UseSerialGC',
    'org.gradle.workers.max=2',
    'org.gradle.daemon=false',
    'kotlin.compiler.execution.strategy=in-process'
)
[IO.File]::WriteAllLines($gradleProperties, [string[]] $properties)

Push-Location -LiteralPath $preview
try {
    flutter pub get --offline
    if ($LASTEXITCODE -ne 0) { throw 'Preview dependency resolution failed.' }
    if ($OfflineGradle) {
        Push-Location ./android
        try {
            & ./gradlew.bat :app:assembleDebug --offline --console=plain '-Ptarget=lib/main.dart' '-Ptarget-platform=android-arm64'
        } finally {
            Pop-Location
        }
    } else {
        flutter build apk --debug --no-pub --target-platform android-arm64
    }
    if ($LASTEXITCODE -ne 0) { throw 'Preview APK build failed.' }
} finally {
    Pop-Location
}

$apk = Join-Path $preview 'build/app/outputs/flutter-apk/app-debug.apk'
$sdk = $env:ANDROID_HOME
if (!$sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android/Sdk' }
$aapt = Get-ChildItem -Path (Join-Path $sdk 'build-tools/*/aapt.exe') -File |
    Sort-Object -Property FullName -Descending | Select-Object -First 1
if (!$aapt) { throw 'Android SDK aapt is required to verify the preview APK.' }
$permissions = & $aapt.FullName dump permissions $apk
if ($LASTEXITCODE -ne 0 -or
    !($permissions -contains "package: $identity") -or
    $permissions -match 'android\.permission\.(INTERNET|READ_EXTERNAL_STORAGE|WRITE_EXTERNAL_STORAGE|READ_MEDIA|POST_NOTIFICATIONS)') {
    throw "Preview manifest failed identity or permissions checks: $permissions"
}
$permissions
Write-Output "Verified isolated APK: $apk"
