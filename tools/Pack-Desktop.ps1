# Packs a folder of Retrocore Desktop, as `dotnet publish` and the Desktop workflow leave it, into what people install and
# what installed copies update from, with Velopack's own tool: RetrocoreDesktop-win-Setup.exe for Windows,
# RetrocoreDesktop.AppImage for Linux, or RetrocoreDesktop-osx-Setup.pkg for macOS, which only a Mac can make, and the
# packages of the version and its changes. Publishes nothing.
#
#   .\tools\Pack-Desktop.ps1 -Folder <published> -Runtime win-x64 -Version 0.1.0-preview.1 -Output <empty folder>
#
# -Latest names where the release before is, a folder's address on the web; its changes are packed again beside this
# version's. Without it, a copy downloads the whole app.
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Folder,
    [Parameter(Mandatory)] [ValidateSet('win-x64', 'linux-x64', 'osx-arm64')] [string] $Runtime,
    [Parameter(Mandatory)] [string] $Version,
    [Parameter(Mandatory)] [string] $Output,
    [string] $Latest
)

$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot '../src/Retrocore.Desktop'
$isWindowsPackage = $Runtime -eq 'win-x64'
$isMacPackage = $Runtime -eq 'osx-arm64'
$channel = $isWindowsPackage ? 'win' : $isMacPackage ? 'osx' : 'linux'
$program = $isWindowsPackage ? 'retrocore-desktop.exe' : 'retrocore-desktop'
$work = New-Item -ItemType Directory (Join-Path ([IO.Path]::GetTempPath()) "retrocore-pack-$([guid]::NewGuid().ToString('N'))")
try {
    # Of the version the program has.
    $project = [xml](Get-Content (Join-Path $source 'Retrocore.Desktop.csproj'))
    $velopack = $project.SelectSingleNode("//PackageReference[@Include='Velopack']").Version
    $tools = Join-Path $work 'tools'
    dotnet tool install vpk --version $velopack --tool-path $tools
    if ($LASTEXITCODE -ne 0) { throw 'Velopack did not install.' }
    $vpk = Join-Path $tools ($IsWindows ? 'vpk.exe' : 'vpk')
    $packages = Join-Path $work 'packages'

    # An update downloads only what changed since the copy's version: this release's changes, and those of the ten before
    # it. A copy older than those downloads the whole app, as Velopack uses ten at most, and so does an AppImage or a Mac's
    # app that has not updated before. The first release has none before it.
    if ($Latest) {
        & $vpk download http --url $Latest --channel $channel --outputDir $packages --allowEmptyChannel
        if ($LASTEXITCODE -ne 0) { throw 'The release before could not be downloaded.' }
        if (Test-Path (Join-Path $packages '*-full.nupkg')) {
            $feed = Join-Path $work 'releases-before.json'
            Invoke-WebRequest "$Latest/releases.$channel.json" -OutFile $feed
            $before = (Get-Content $feed -Raw | ConvertFrom-Json).Assets
            if ($before | Where-Object { $_.Type -eq 'Full' -and [semver]$_.Version -ge [semver]$Version }) {
                # A preview of a number that is released already. Nothing updates to it, and Velopack would refuse to pack.
                Write-Warning "$Version is not newer than the release, so it has no changes."
                Remove-Item $packages -Recurse -Force
            }
            else {
                $before | Where-Object Type -EQ 'Delta' |
                    Sort-Object { [semver]$_.Version } -Descending | Select-Object -First 10 |
                    ForEach-Object { Invoke-WebRequest "$Latest/$($_.FileName)" -OutFile (Join-Path $packages $_.FileName) }
            }
        }
    }

    $icon = Join-Path $source 'Assets/app.ico'
    $options = if ($isWindowsPackage) {
        '--icon', $icon, '--shortcuts', 'StartMenuRoot', '--noPortable'
    }
    elseif ($isMacPackage) {
        # A bundle's folder for programs may have nothing else, or its signature doesn't hold, so the rest is in
        # Resources. The program looks for the SDK's archive beside itself, and finds a link.
        $app = Join-Path $work 'Retrocore.app'
        $programs = New-Item -ItemType Directory (Join-Path $app 'Contents/MacOS')
        $resources = New-Item -ItemType Directory (Join-Path $app 'Contents/Resources')
        Get-ChildItem $Folder | ForEach-Object {
            $isCode = $_.Name -eq $program -or $_.Extension -eq '.dylib'
            Copy-Item $_ ($isCode ? $programs : $resources) -Recurse
        }
        $null = New-Item -ItemType SymbolicLink (Join-Path $programs 'Sdk.tar.zst') -Target '../Resources/Sdk.tar.zst'
        Copy-Item (Join-Path $source 'Assets/app.icns') $resources

        # Apple's versions are numbers alone.
        $numbers = $Version -replace '-.*'
        $plist = Join-Path $app 'Contents/Info.plist'
        (Get-Content (Join-Path $source 'Mac/Info.plist') -Raw).Replace('0.0.0', $numbers) | Set-Content $plist -NoNewline
        $Folder = $app

        # Signed by nobody ('-'): it seals the bundle, without which macOS calls it damaged, but doesn't say who made it.
        '--signAppIdentity', '-', '--noPortable'
    }
    else {
        # Linux takes a picture, the largest in the icon.
        $bytes = [IO.File]::ReadAllBytes($icon)
        $largest = 0..([BitConverter]::ToUInt16($bytes, 4) - 1) | ForEach-Object { 6 + 16 * $_ } |
            Sort-Object { ($bytes[$_] + 255) % 256 } -Descending | Select-Object -First 1
        $start = [BitConverter]::ToInt32($bytes, $largest + 12)
        $picture = Join-Path $work 'app.png'
        [IO.File]::WriteAllBytes($picture, $bytes[$start..($start + [BitConverter]::ToInt32($bytes, $largest + 8) - 1)])
        '--icon', $picture, '--categories', 'Game;Emulator;Development'
    }

    # The identifier names the installed copy's folder, which must not be Retrocore: the person's machines are there.
    & $vpk pack --packId RetrocoreDesktop --packVersion $Version --packTitle Retrocore --packAuthors Retrocore `
        --packDir $Folder --mainExe $program --runtime $Runtime --channel $channel --outputDir $packages @options
    if ($LASTEXITCODE -ne 0) { throw 'The package was not made.' }

    $null = New-Item -ItemType Directory $Output -Force
    $installer = $isWindowsPackage ? 'RetrocoreDesktop-win-Setup.exe' : $isMacPackage ? 'RetrocoreDesktop-osx-Setup.pkg' : 'RetrocoreDesktop.AppImage'
    Get-ChildItem $packages | Where-Object {
        $_.Name -in $installer, "releases.$channel.json" -or
        $_.Name -like "RetrocoreDesktop-$Version-*full.nupkg" -or $_.Name -like '*-delta.nupkg'
    } | Copy-Item -Destination $Output
    Get-ChildItem $Output | Select-Object Length, Name | Format-Table -AutoSize
}
finally {
    Remove-Item $work -Recurse -Force
}
