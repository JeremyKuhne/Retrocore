# Requires PowerShell 7, gh, and git. The full MIT corpus is approximately 2.57 GiB.
# Fixtures are cached outside the workspace under RETROCORE_TEST_CACHE, RETROCORE_CACHE\processor-tests, or
# the user profile's Retrocore\processor-tests.
param(
    [string] $Cache = $(if ($env:RETROCORE_TEST_CACHE) { $env:RETROCORE_TEST_CACHE } else { Join-Path $(if ($env:RETROCORE_CACHE) { $env:RETROCORE_CACHE } else { Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Retrocore' }) 'processor-tests' }),
    [ValidatePattern('\A[0-9A-Fa-f]{2}\z')]
    [string[]] $Opcode,
    [ValidateSet('both', 'emulation', 'native')]
    [string] $Mode = 'both',
    [switch] $All,
    [switch] $ListOnly
)

$ErrorActionPreference = 'Stop'
if ($All -and $Opcode) { throw 'Use -All or -Opcode, not both.' }
if (-not $All -and -not $Opcode) { throw 'Specify -Opcode (for example -Opcode EA) or opt in to the full corpus with -All.' }

$Cache = [System.IO.Path]::GetFullPath($Cache)
$repo = [System.IO.Path]::GetFullPath((Split-Path $PSScriptRoot))
if ($Cache.Equals($repo, [StringComparison]::OrdinalIgnoreCase) -or $Cache.StartsWith("$repo$([System.IO.Path]::DirectorySeparatorChar)", [StringComparison]::OrdinalIgnoreCase)) {
    throw 'External MIT fixtures must not be cached in the workspace.'
}

$pinPath = Join-Path $repo 'tests\Retrocore.Tests\W65C816Corpus.pin'
$pin = (Get-Content -LiteralPath $pinPath -Raw).Trim()
if ($pin -cnotmatch '\A[0-9a-f]{40}\z') { throw "Invalid corpus pin: $pinPath" }

$root = Join-Path $Cache $pin
$cacheLock = $null
if (-not $ListOnly)
{
    New-Item -ItemType Directory -Path $root -Force | Out-Null
    $lockPath = Join-Path $root 'fetch.lock'
    while ($null -eq $cacheLock)
    {
        try
        {
            $cacheLock = [System.IO.File]::Open(
                $lockPath,
                [System.IO.FileMode]::OpenOrCreate,
                [System.IO.FileAccess]::ReadWrite,
                [System.IO.FileShare]::None)
        }
        catch [System.IO.IOException]
        {
            if (($_.Exception.HResult -band 0xFFFF) -notin @(32, 33)) { throw }
            Start-Sleep -Milliseconds 100
        }
    }
}

try
{
$repository = 'SingleStepTests/65816'

$treeJson = gh api "repos/$repository/git/trees/$pin`?recursive=1"
if ($LASTEXITCODE -ne 0) { throw "Unable to fetch the pinned $repository manifest." }

$tree = ($treeJson | ConvertFrom-Json).tree
$fixtures = @($tree | Where-Object { $_.type -eq 'blob' -and $_.path -match '^v1/[0-9a-f]{2}\.[en]\.json$' })
$license = @($tree | Where-Object { $_.type -eq 'blob' -and $_.path -eq 'LICENCE' })
if ($fixtures.Count -ne 512 -or $license.Count -ne 1) {
    throw "Unexpected $repository manifest: $($fixtures.Count) fixtures and $($license.Count) license files."
}

$byPath = @{}
foreach ($file in @($fixtures) + @($license))
{
    $byPath[$file.path] = $file
}

$opcodes = if ($All) { @() } else { @($Opcode | ForEach-Object { $_.ToLowerInvariant() } | Sort-Object -Unique) }
$selected = @($fixtures | Where-Object {
    [System.Text.RegularExpressions.Match] $match = [regex]::Match($_.path, '^v1/(?<opcode>[0-9a-f]{2})\.(?<mode>[en])\.json$')
    $opcodeMatches = $All -or $opcodes -contains $match.Groups['opcode'].Value
    $modeMatches = $Mode -eq 'both' -or ($Mode -eq 'emulation' -and $match.Groups['mode'].Value -eq 'e') -or ($Mode -eq 'native' -and $match.Groups['mode'].Value -eq 'n')
    $opcodeMatches -and $modeMatches
})
if ($selected.Count -eq 0) { throw 'The opcode and mode filters selected no fixtures.' }
if ($ListOnly)
{
    $selected.path
    Write-Output "Selected $($selected.Count) $Mode fixture(s) from $repository at $pin (list only)."
    return
}

$toFetch = @($selected) + @($license)

$toFetch | ForEach-Object -Parallel {
    $ErrorActionPreference = 'Stop'
    $file = $_
    $path = Join-Path $using:root ($file.path.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
    New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null

    if (Test-Path -LiteralPath $path)
    {
        $hash = git hash-object -- $path
        if ($LASTEXITCODE -ne 0) { throw "Unable to hash cached fixture: $($file.path)" }
        if ($hash -ne $file.sha)
        {
            Write-Warning "Cached fixture hash mismatch: $($file.path). Removing it and downloading once."
            Remove-Item -LiteralPath $path
        }
    }

    if (-not (Test-Path -LiteralPath $path))
    {
        $temporary = "$path.download"
        $url = "https://raw.githubusercontent.com/$using:repository/$using:pin/" + (($file.path -split '/' | ForEach-Object { [Uri]::EscapeDataString($_) }) -join '/')
        try
        {
            Invoke-WebRequest -Uri $url -OutFile $temporary
            $downloadHash = git hash-object -- $temporary
            if ($LASTEXITCODE -ne 0 -or $downloadHash -ne $file.sha) { throw "Fixture hash mismatch: $($file.path)" }
            Move-Item -LiteralPath $temporary -Destination $path
        }
        finally
        {
            if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary }
        }
    }

    $hash = git hash-object -- $path
    if ($LASTEXITCODE -ne 0 -or $hash -ne $file.sha) { throw "Fixture hash mismatch: $($file.path)" }
} -ThrottleLimit 4

$manifestPath = Join-Path $root 'manifest.json'
$manifest = @{}
if (Test-Path -LiteralPath $manifestPath)
{
    $existing = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json -NoEnumerate
    if ($existing -is [array])
    {
        Write-Warning 'Upgrading the legacy manifest after validating its entries against the pinned tree.'
        $entries = $existing
    }
    else
    {
        if ($existing.pin -cne $pin) { throw 'Existing manifest has a missing or mismatched corpus pin.' }
        $entries = $existing.files
    }

    foreach ($entry in @($entries))
    {
        if (-not $byPath.ContainsKey($entry.path) -or $byPath[$entry.path].sha -ne $entry.sha)
        {
            throw "Existing manifest entry is not in the pinned tree: $($entry.path)"
        }

        $cached = Join-Path $root ($entry.path.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
        if (Test-Path -LiteralPath $cached) { $manifest[$entry.path] = $byPath[$entry.path] }
    }
}

foreach ($file in $toFetch) { $manifest[$file.path] = $file }
$entries = @($manifest.Values | Sort-Object path | Select-Object path, sha, size)
$manifestTemporary = "$manifestPath.$PID.$([Guid]::NewGuid().ToString('N')).tmp"
try
{
    @{ pin = $pin; files = $entries } |
        ConvertTo-Json -Depth 4 |
        Set-Content -LiteralPath $manifestTemporary -Encoding utf8NoBOM
    [System.IO.File]::Move($manifestTemporary, $manifestPath, $true)
}
finally
{
    if (Test-Path -LiteralPath $manifestTemporary) { Remove-Item -LiteralPath $manifestTemporary }
}

$size = ($selected | Measure-Object -Property size -Sum).Sum
$sizeText = if ($size -ge 1GB) { "$([math]::Round($size / 1GB, 2)) GiB" } else { "$([math]::Round($size / 1MB, 2)) MiB" }
Write-Output "Verified $($selected.Count) $Mode fixture(s) from $repository at $root ($sizeText), plus LICENCE."
}
finally
{
    if ($null -ne $cacheLock) { $cacheLock.Dispose() }
}
