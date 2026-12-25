# Requires PowerShell 7, gh, and git. Downloads approximately 311 MiB into the external, pinned cache that
# Fetch-ProcessorTests.ps1 also uses: the real-mode suite of the MIT SingleStepTests 80286, captured from a real
# processor. Nothing is copied into the workspace.
# The cache follows the tests' precedence: RETROCORE_TEST_CACHE, then RETROCORE_CACHE\processor-tests, then the
# user profile's Retrocore\processor-tests.
param(
    [string] $Cache = $(if ($env:RETROCORE_TEST_CACHE) { $env:RETROCORE_TEST_CACHE } else { Join-Path $(if ($env:RETROCORE_CACHE) { $env:RETROCORE_CACHE } else { Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Retrocore' }) 'processor-tests' })
)

$ErrorActionPreference = 'Stop'
$Cache = [System.IO.Path]::GetFullPath($Cache)
$repo = [System.IO.Path]::GetFullPath((Split-Path $PSScriptRoot))
if ($Cache.Equals($repo, [StringComparison]::OrdinalIgnoreCase) -or $Cache.StartsWith("$repo$([System.IO.Path]::DirectorySeparatorChar)", [StringComparison]::OrdinalIgnoreCase)) {
    throw 'External fixtures must not be cached in the workspace.'
}

# Downloads the files a pinned tree lists, checking each one's Git blob hash, then writes the manifest the tests check
# them against.
function Get-Pinned([string] $Repository, [string] $Pin, [scriptblock] $Select, [int] $Expected) {
    $root = Join-Path $Cache $Pin
    New-Item -ItemType Directory -Path $root -Force | Out-Null
    $treeJson = gh api "repos/$Repository/git/trees/$Pin`?recursive=1"
    if ($LASTEXITCODE -ne 0) { throw "Unable to fetch the pinned $Repository manifest." }
    $files = @(($treeJson | ConvertFrom-Json).tree | Where-Object { $_.type -eq 'blob' } | Where-Object $Select)
    if ($files.Count -ne $Expected) { throw "Unexpected $Repository manifest: $($files.Count) files." }
    $files | ForEach-Object -Parallel {
        $ErrorActionPreference = 'Stop'
        $file = $_
        $path = Join-Path $using:root ($file.path.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
        New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
        if (-not (Test-Path -LiteralPath $path)) {
            $temporary = "$path.download"
            $url = "https://raw.githubusercontent.com/$using:Repository/$using:Pin/" + (($file.path -split '/' | ForEach-Object { [Uri]::EscapeDataString($_) }) -join '/')
            Invoke-WebRequest $url -OutFile $temporary
            Move-Item -LiteralPath $temporary -Destination $path
        }
        $hash = git hash-object -- $path
        if ($LASTEXITCODE -ne 0 -or $hash -ne $file.sha) { throw "Fixture hash mismatch: $path" }
    } -ThrottleLimit 12
    $files | Select-Object path, sha, size | ConvertTo-Json | Set-Content (Join-Path $root 'manifest.json')
    return $root
}

# I80286ConformanceTests.Pin names the same revision; change them together.
$i80286 = Get-Pinned 'SingleStepTests/80286' '9cfe9fa10a10738dc41c9c3f7c3402ec052d6642' {
    $_.path -match '^v1_real_mode/.*\.MOO\.gz$' -or $_.path -eq 'LICENSE'
} 327

Write-Output "Verified MIT SingleStepTests 80286 at $i80286."
