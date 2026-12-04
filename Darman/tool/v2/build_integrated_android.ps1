param(
    [string] $HostRoot = (Join-Path ([IO.Path]::GetTempPath()) 'darman-v2-development'),
    [switch] $OfflineGradle,
    [switch] $PublicDirectory,
    [switch] $ConsultationFixture,
    [switch] $Run,
    [string] $Device
)

$ErrorActionPreference = 'Stop'
if ($PublicDirectory -and $ConsultationFixture) {
    throw 'Choose either the public directory or the isolated consultation fixture.'
}
$interactiveHost = $PublicDirectory -or $ConsultationFixture
$source = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$identity = 'com.user.darman.v2development'
$stage = [IO.Path]::GetFullPath($HostRoot)
if ($stage.TrimEnd('\','/') -eq $source -or
    $stage.StartsWith($source + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase) -or
    $source.StartsWith($stage.TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'The development host must be separate from the source checkout.'
}
if (!(Test-Path -LiteralPath $stage)) {
    flutter create --platforms=android --org com.user.darman --project-name v2development --empty --no-pub $stage
    if ($LASTEXITCODE -ne 0) { throw 'Could not create the development host.' }
}
if ((Get-Item -LiteralPath $stage).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'The development host root must be a physical directory.'
}
$build = Join-Path $stage 'android/app/build.gradle.kts'
if (!(Test-Path -LiteralPath $build) -or
    !(Select-String -LiteralPath $build -Quiet -SimpleMatch ('applicationId = "' + $identity + '"'))) {
    throw 'The destination is not the dedicated Darman development host.'
}
if (Test-Path -LiteralPath (Join-Path $stage 'android/app/google-services.json')) {
    throw 'The development host must have no Firebase project configuration.'
}
$gradle = [IO.File]::ReadAllText($build)
if (!$gradle.Contains('isCoreLibraryDesugaringEnabled = true')) {
    $gradle = $gradle.Replace('    compileOptions {', "    compileOptions {`n        isCoreLibraryDesugaringEnabled = true")
    $gradle += @'

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
'@
    [IO.File]::WriteAllText($build, $gradle)
}

$files = @('assets','lib')
foreach ($directory in $files) {
    $hostPath = Join-Path $stage $directory
    $sourcePath = Join-Path $source $directory
    $entry = Get-Item -LiteralPath $hostPath -ErrorAction SilentlyContinue
    if ($entry -and ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        if (!$interactiveHost -or $entry.LinkType -ne 'Junction' -or
            [IO.Path]::GetFullPath($entry.LinkTarget) -ne $sourcePath) {
            throw "Unexpected link at $hostPath. Use the public-directory or consultation-fixture mode for this host."
        }
        continue
    }
    if ($interactiveHost) {
        if ($entry) {
            $archive = [IO.Path]::GetFullPath((Join-Path $stage ("synthetic-$directory-" + [Guid]::NewGuid())))
            if ([IO.Path]::GetDirectoryName($archive) -ne $stage.TrimEnd('\','/') -or
                [IO.Path]::GetDirectoryName($entry.FullName) -ne $stage.TrimEnd('\','/')) {
                throw 'Cannot archive a directory outside the development host.'
            }
            Move-Item -LiteralPath $entry.FullName -Destination $archive
        }
        New-Item -ItemType Junction -Path $hostPath -Target $sourcePath | Out-Null
    } else {
        Copy-Item -LiteralPath $sourcePath -Destination $stage -Recurse -Force
    }
}
if (!$interactiveHost) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'stage_c_main.dart') -Destination (Join-Path $stage 'lib/main.dart') -Force
    [IO.File]::WriteAllText((Join-Path $stage 'lib/firebase_options.dart'), @'
import 'package:firebase_core/firebase_core.dart';
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform =>
      throw UnsupportedError('Firebase is disabled in the Darman development host');
}
'@)
}
$pubspec = [IO.File]::ReadAllText((Join-Path $source 'pubspec.yaml'))
$pubspec = $pubspec.Replace('    - assets/v2/licenses/', "    - assets/v2/licenses/`n    - offline_legacy_fonts/")
[IO.File]::WriteAllText((Join-Path $stage 'pubspec.yaml'), $pubspec)
Copy-Item -LiteralPath (Join-Path $source 'pubspec.lock') -Destination $stage -Force

$fontDir = Join-Path $stage 'offline_legacy_fonts'
New-Item -ItemType Directory -Path $fontDir -Force | Out-Null
@'
from pathlib import Path
from sys import argv
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

font, target = Path(argv[1]), Path(argv[2])
for index, name in enumerate(('Thin','ExtraLight','Light','Regular','Medium','SemiBold','Bold','ExtraBold','Black'), 1):
    path = target / f'Outfit-{name}.ttf'
    if not path.exists():
        instantiateVariableFont(TTFont(font), {'wght': 100 * index}).save(path)
'@ | python - (Join-Path $source 'assets/v2/fonts/Outfit.ttf') $fontDir
if ($LASTEXITCODE -ne 0) { throw 'Could not prepare offline font assets for legacy routes.' }

$mainManifest = Join-Path $stage 'android/app/src/main/AndroidManifest.xml'
$manifest = [IO.File]::ReadAllText($mainManifest)
$pickerService = 'com.android.photopicker.core.embedded.EmbeddedService.BIND'
if (!$manifest.Contains($pickerService)) {
    $manifest = $manifest.Replace('<queries>', "<queries>`n        <intent><action android:name=`"$pickerService`" /></intent>")
}
$kotlinRoot = Join-Path $stage 'android/app/src/main/kotlin/com/user/darman'
Copy-Item -LiteralPath (Join-Path $source 'android/app/src/main/kotlin/com/user/darman/ChatPhotoPicker.kt') -Destination $kotlinRoot -Force
[IO.File]::WriteAllText((Join-Path $kotlinRoot 'v2development/MainActivity.kt'), @'
package com.user.darman.v2development

import com.user.darman.ChatPhotoPicker
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ChatPhotoPicker.register(this, flutterEngine)
    }
}
'@)
$manifest = $manifest.Replace('android:label="v2development"', 'android:label="Darman V2 Development"')
$manifest = $manifest.Replace('xmlns:android="http://schemas.android.com/apk/res/android">', 'xmlns:android="http://schemas.android.com/apk/res/android" xmlns:tools="http://schemas.android.com/tools">')
$plainInternet = '    <uses-permission android:name="android.permission.INTERNET" />'
$removeInternet = '    <uses-permission android:name="android.permission.INTERNET" tools:node="remove" />'
if ($interactiveHost) {
    $manifest = $manifest.Replace($removeInternet, $plainInternet)
    if (!$manifest.Contains($plainInternet)) {
        $manifest = $manifest.Replace('    <application', "$plainInternet`n    <application")
    }
} else {
    $manifest = $manifest.Replace($plainInternet, $removeInternet)
}
if (!$manifest.Contains('android:allowBackup="false"')) {
    $manifest = $manifest.Replace('<application', '<application android:allowBackup="false" android:usesCleartextTraffic="false"')
}
$platformPermissions = @(
    'INTERNET','CAMERA','RECORD_AUDIO','READ_EXTERNAL_STORAGE','WRITE_EXTERNAL_STORAGE',
    'READ_MEDIA_IMAGES','READ_MEDIA_VIDEO','READ_MEDIA_AUDIO','READ_MEDIA_VISUAL_USER_SELECTED',
    'POST_NOTIFICATIONS','READ_CONTACTS','READ_PHONE_STATE','BLUETOOTH_CONNECT',
    'ACCESS_FINE_LOCATION','ACCESS_COARSE_LOCATION','USE_FULL_SCREEN_INTENT',
    'WAKE_LOCK','DISABLE_KEYGUARD','ACCESS_NOTIFICATION_POLICY','FOREGROUND_SERVICE',
    'MANAGE_OWN_CALLS','FOREGROUND_SERVICE_PHONE_CALL','FOREGROUND_SERVICE_CAMERA',
    'FOREGROUND_SERVICE_MICROPHONE','TURN_SCREEN_ON','MODIFY_AUDIO_SETTINGS',
    'ACCESS_WIFI_STATE','BLUETOOTH','ACCESS_ADSERVICES_ATTRIBUTION',
    'ACCESS_ADSERVICES_AD_ID','FOREGROUND_SERVICE_MEDIA_PROJECTION'
)
if ($interactiveHost) { $platformPermissions = $platformPermissions | Where-Object { $_ -ne 'INTERNET' } }
$removed = ($platformPermissions | ForEach-Object { "android.permission.$_" }) + @(
    'com.google.android.c2dm.permission.RECEIVE','com.google.android.gms.permission.AD_ID',
    'com.google.android.finsky.permission.BIND_GET_INSTALL_REFERRER_SERVICE',
    "$identity.PERMISSION_CALL"
)
$permissionMarkup = ($removed | ForEach-Object {
    $removal = "    <uses-permission android:name=`"$_`" tools:node=`"remove`" />"
    if (!$manifest.Contains($removal)) { $removal }
}) -join "`n"
if ($permissionMarkup) {
    $manifest = $manifest.Replace('    <application', "$permissionMarkup`n    <application")
}
if (!$manifest.Contains('com.google.firebase.provider.FirebaseInitProvider')) {
    $manifest = $manifest.Replace('</application>', @'
        <provider android:name="com.google.firebase.provider.FirebaseInitProvider" tools:node="remove" />
        <meta-data android:name="firebase_messaging_auto_init_enabled" android:value="false" tools:replace="android:value" />
        <meta-data android:name="firebase_analytics_collection_enabled" android:value="false" tools:replace="android:value" />
    </application>
'@)
}
$networkAttribute = ' android:networkSecurityConfig="@xml/darman_fixture_network"'
$manifest = $manifest.Replace($networkAttribute, '')
if ($ConsultationFixture) {
    $manifest = $manifest.Replace('<application', "<application$networkAttribute")
    $resourceDir = Join-Path $stage 'android/app/src/main/res/xml'
    New-Item -ItemType Directory -Path $resourceDir -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $resourceDir 'darman_fixture_network.xml'), '<network-security-config><base-config cleartextTrafficPermitted="false" /><domain-config cleartextTrafficPermitted="true"><domain>127.0.0.1</domain><domain>localhost</domain></domain-config></network-security-config>')
}
[IO.File]::WriteAllText($mainManifest, $manifest)
foreach ($variant in @('debug','profile')) {
    [IO.File]::WriteAllText(
        (Join-Path $stage "android/app/src/$variant/AndroidManifest.xml"),
        '<manifest xmlns:android="http://schemas.android.com/apk/res/android" />')
}
[IO.File]::WriteAllLines((Join-Path $stage 'android/gradle.properties'), [string[]]@(
    'android.useAndroidX=true',
    'org.gradle.jvmargs=-Xmx1536m -XX:MaxMetaspaceSize=512m -XX:ReservedCodeCacheSize=160m -XX:+UseSerialGC',
    'org.gradle.workers.max=2',
    'org.gradle.daemon=false',
    'kotlin.compiler.execution.strategy=in-process'
))

Push-Location -LiteralPath $stage
$buildDefines = @()
if ($PublicDirectory) { $buildDefines += '--dart-define=DARMAN_PUBLIC_DIRECTORY=true' }
if ($ConsultationFixture) { $buildDefines += '--dart-define=DARMAN_CONSULTATION_FIXTURE=true' }
try {
    flutter pub get --offline
    if ($LASTEXITCODE -ne 0) { throw 'Development dependency resolution failed.' }
    if ($OfflineGradle) {
        $gradleDefines = @()
        if ($buildDefines.Count -gt 0) {
            $define = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($buildDefines[0].Substring('--dart-define='.Length)))
            $gradleDefines += "-Pdart-defines=$define"
        }
        Push-Location android
        try {
            & ./gradlew.bat :app:assembleDebug --offline --console=plain '-Ptarget=lib/main.dart' '-Ptarget-platform=android-arm64' @gradleDefines
        } finally {
            Pop-Location
        }
    } else {
        flutter build apk --debug --no-pub --target-platform android-arm64 @buildDefines
    }
    if ($LASTEXITCODE -ne 0) { throw 'Development APK build failed.' }
} finally {
    Pop-Location
}

$apk = Join-Path $stage 'build/app/outputs/flutter-apk/app-debug.apk'
$sdk = $env:ANDROID_HOME
if (!$sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android/Sdk' }
$aapt = Get-ChildItem -Path (Join-Path $sdk 'build-tools/*/aapt.exe') -File |
    Sort-Object -Property FullName -Descending | Select-Object -First 1
if (!$aapt) { throw 'Android SDK aapt is required.' }
$permissions = & $aapt.FullName dump permissions $apk
$allowed = @('android.permission.ACCESS_NETWORK_STATE','android.permission.VIBRATE',
    "$identity.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION")
if ($interactiveHost) { $allowed += 'android.permission.INTERNET' }
$requested = [regex]::Matches(($permissions -join "`n"), "uses-permission(?:-sdk-\d+)?: name='([^']+)'") |
    ForEach-Object { $_.Groups[1].Value }
if ($LASTEXITCODE -ne 0 -or !$($permissions -contains "package: $identity") -or
    @($permissions -match '^\s*uses-permission').Count -ne @($requested).Count -or
    ($PublicDirectory -and 'android.permission.INTERNET' -notin $requested) -or
    ($requested | Where-Object { $_ -notin $allowed })) {
    throw 'The development APK contains the wrong identity or a prohibited permission.'
}
$badging = & $aapt.FullName dump badging $apk
if (!($badging -contains 'application-debuggable')) { throw 'Expected a debug APK.' }
$manifestTree = & $aapt.FullName dump xmltree $apk AndroidManifest.xml
if ($LASTEXITCODE -ne 0 -or $manifestTree -match 'FirebaseInitProvider') {
    throw 'The development manifest permits Firebase auto-initialization.'
}
$signer = Join-Path $aapt.DirectoryName 'apksigner.bat'
$signing = & $signer verify --print-certs $apk
if ($LASTEXITCODE -ne 0 -or !($signing -match 'Signer #1 certificate DN:.*CN=Android Debug')) {
    throw 'Expected the standard Android debug signing certificate.'
}
@'
import re, sys
from pathlib import Path
from zipfile import ZipFile

source, package = Path(sys.argv[1]), Path(sys.argv[2])
public_directory = sys.argv[3] == 'True'
patterns = (
    (source / 'lib/core/services/public_directory_development.dart', rb"https://[a-z0-9]+\.supabase\.co|sb_publishable_[A-Za-z0-9_-]+"),
    (source / 'lib/firebase_options.dart', rb"AIza[A-Za-z0-9_-]{20,}"),
)
prohibited = {match for path, pattern in patterns for match in re.findall(pattern, path.read_bytes())}
with ZipFile(package) as apk:
    for name in apk.namelist():
        if name.endswith(('.dex', '.xml', '.json')) or (not public_directory and name.endswith('kernel_blob.bin')):
            if any(value in apk.read(name) for value in prohibited):
                raise SystemExit('Production configuration detected in development APK')
'@ | python - $source $apk ([string][bool]$interactiveHost)
if ($LASTEXITCODE -ne 0) { throw 'Development APK configuration check failed.' }
$permissions
$signing
Get-FileHash -LiteralPath $apk -Algorithm SHA256
Write-Output "Verified isolated development APK: $apk"
if ($Run) {
    if (!$interactiveHost) { throw 'Use -PublicDirectory or -ConsultationFixture for an interactive Android session.' }
    $deviceOption = @()
    if ($Device) { $deviceOption += @('-d', $Device) }
    $debugTemp = Join-Path $stage 'debug-runtime'
    New-Item -ItemType Directory -Path $debugTemp -Force | Out-Null
    $originalTemp = $env:TEMP
    $originalTmp = $env:TMP
    Push-Location -LiteralPath $stage
    try {
        $adbDevice = @()
        if ($Device) { $adbDevice += @('-s', $Device) }
        if ((adb @adbDevice get-state) -ne 'device') { throw 'Connect an authorized Android device.' }
        if ((adb @adbDevice shell dumpsys window policy) -match '^\s*showing=true\s*$') {
            throw 'Unlock the device before launching the development application.'
        }
        adb @adbDevice install -r $apk
        if ($LASTEXITCODE -ne 0) { throw 'The development application could not be installed.' }
        adb @adbDevice shell am start -W -n "$identity/.MainActivity"
        if ($LASTEXITCODE -ne 0) { throw 'The development application could not be launched.' }

        $env:TEMP = $debugTemp
        $env:TMP = $debugTemp
        flutter attach --app-id $identity --initialize-from-dill build/app/intermediates/flutter/debug/flutter_assets/kernel_blob.bin @buildDefines @deviceOption
        if ($LASTEXITCODE -ne 0) { throw 'Flutter could not attach to the development application.' }
    } finally {
        $env:TEMP = $originalTemp
        $env:TMP = $originalTmp
        Pop-Location
    }
}
