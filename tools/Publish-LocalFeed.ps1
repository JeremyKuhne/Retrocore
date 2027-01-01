# Packs the retrocore .NET tool into a private folder feed on this machine and makes that folder a NuGet source of
# your user, so `dotnet tool restore` finds the tool in any repository that pins its version, as it finds a released
# one on NuGet.org. Nothing leaves the machine. Each run packs a new version, <prefix>-local.<seconds since 1970>
# (<VERSION>-local.<n>), so NuGet's package cache never hands back an older build under the same version. Old
# versions stay in the feed and in NuGet's cache until you delete them.
#
#   .\tools\Publish-LocalFeed.ps1                          # pack into the feed and add it as a source
#   .\tools\Publish-LocalFeed.ps1 -Update <repo>, <repo>   # then pin and restore that version in those repositories
#   .\tools\Publish-LocalFeed.ps1 -Extension               # also install the extension, its host of the same version
#   .\tools\Publish-LocalFeed.ps1 -Feed <folder>           # another folder than RETROCORE_FEED, else <cache>/feed
#
# A repository's own CI cannot see the folder: its workflow's restore needs a released version.
# `retrocore new` and `retrocore init` pin the version of the tool that runs them: the packed tool's version is in the
# feed, but a project made by another build (the extension's own host, say, <VERSION>-dev) needs -Update to pin one that is.
# The cache is RETROCORE_CACHE, else ~/Retrocore, as the tests and launches use it.
param(
    [string] $Feed,
    [string[]] $Update = @(),
    [switch] $Extension
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$sourceName = 'retrocore-local'

if (-not $Feed) {
    $cache = if ($env:RETROCORE_CACHE) { $env:RETROCORE_CACHE } else { Join-Path $HOME 'Retrocore' }
    $Feed = if ($env:RETROCORE_FEED) { $env:RETROCORE_FEED } else { Join-Path $cache 'feed' }
}

New-Item -ItemType Directory -Path $Feed -Force | Out-Null
$Feed = [IO.Path]::TrimEndingDirectorySeparator((Resolve-Path -LiteralPath $Feed).Path)

# A numeric prerelease identifier, increasing and without a leading zero. The prefix is the project's VersionPrefix.
$suffix = "local.$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())"

$project = Join-Path $root (Join-Path 'src' (Join-Path 'Retrocore.Debug' 'Retrocore.Debug.csproj'))
Push-Location $root
try {
    dotnet pack $project -c Release "-p:VersionSuffix=$suffix" -o $Feed -warnaserror
    if ($LASTEXITCODE -ne 0) {
        # A stale MSBuild server can fail to load projects that exist; one retry after shutting it down.
        dotnet build-server shutdown | Out-Null
        dotnet pack $project -c Release "-p:VersionSuffix=$suffix" -o $Feed -warnaserror
        if ($LASTEXITCODE -ne 0) { throw 'The tool did not pack.' }
    }

    $package = Get-ChildItem -LiteralPath $Feed -Filter "KlutzyNinja.Retrocore.*-$suffix.nupkg" | Select-Object -First 1
    if (-not $package) { throw "dotnet pack wrote no KlutzyNinja.Retrocore.*-$suffix.nupkg in $Feed." }
    $version = $package.BaseName.Substring('KlutzyNinja.Retrocore.'.Length)
}
finally { Pop-Location }

# The user's NuGet configuration gets the feed once; a source of that name elsewhere is pointed at this feed. These run
# in the home folder, so a nuget.config of the current folder's neither hides the user's sources nor takes the new one.
Push-Location $HOME
try {
    $sources = dotnet nuget list source --format short
    if ($LASTEXITCODE -ne 0) { throw 'dotnet nuget could not list the sources.' }
    $listed = $sources | Where-Object {
        $_ -match '^\s*E\s+(.+?)\s*$' -and [IO.Path]::TrimEndingDirectorySeparator($Matches[1]) -eq $Feed
    }
    if (-not $listed) {
        dotnet nuget remove source $sourceName 2>$null | Out-Null
        dotnet nuget add source $Feed --name $sourceName
        if ($LASTEXITCODE -ne 0) {
            throw "dotnet nuget could not add $Feed as the source $sourceName; is it a disabled source of another name?"
        }
    }
}
finally { Pop-Location }

"Packed retrocore $version into $Feed, a NuGet source of your user ($sourceName)."

foreach ($repository in $Update) {
    Push-Location -LiteralPath $repository
    try {
        # Pins the version in the repository's tool manifest, adding retrocore to it if need be, and restores it.
        dotnet tool update KlutzyNinja.Retrocore --local --version $version --allow-downgrade
        if ($LASTEXITCODE -ne 0) { throw "dotnet tool update failed in $repository." }
        "Pinned retrocore $version in $repository."
    }
    finally { Pop-Location }
}

if ($Extension) {
    & (Join-Path $PSScriptRoot 'Install-Extension.ps1') -VersionSuffix $suffix
}
elseif ($Update.Count -eq 0) {
    "Pin it in a repository with: dotnet tool update KlutzyNinja.Retrocore --local --version $version --allow-downgrade"
}
