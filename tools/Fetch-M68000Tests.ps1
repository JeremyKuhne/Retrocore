# Requires PowerShell 7, gh, and git. Downloads approximately 132 MiB into the external, pinned cache that
# Fetch-ProcessorTests.ps1 also uses: the MIT SingleStepTests m68000 files, one per instruction. Nothing is copied
# into the workspace.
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

# SingleStepTests/m68000: one binary file per instruction (v1/*.json.bin, the format its decode.py reads).
$repository = 'SingleStepTests/m68000'
# M68000ConformanceTests.Pin names the same revision; change both together.
$pin = '64b253116a3de04aaac4346c43680960dc9b67e5'
$root = Join-Path $Cache $pin
New-Item -ItemType Directory -Path $root -Force | Out-Null
$treeJson = gh api "repos/$repository/git/trees/$pin`?recursive=1"
if ($LASTEXITCODE -ne 0) { throw "Unable to fetch the pinned $repository manifest." }
$files = @(($treeJson | ConvertFrom-Json).tree | Where-Object { $_.type -eq 'blob' } | Where-Object {
    $_.path -match '^v1/[^/]+\.json\.bin$' -or $_.path -eq 'LICENSE'
})
if ($files.Count -ne 128) { throw "Unexpected $repository manifest: $($files.Count) files." }

# Downloads each file, checking its Git blob hash, then writes the manifest the tests check them against.
$files | ForEach-Object -Parallel {
    $ErrorActionPreference = 'Stop'
    $file = $_
    $path = Join-Path $using:root ($file.path.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
    New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
    if (-not (Test-Path -LiteralPath $path)) {
        $temporary = "$path.download"
        $url = "https://raw.githubusercontent.com/$using:repository/$using:pin/" + (($file.path -split '/' | ForEach-Object { [Uri]::EscapeDataString($_) }) -join '/')
        Invoke-WebRequest $url -OutFile $temporary
        Move-Item -LiteralPath $temporary -Destination $path
    }
    $hash = git hash-object -- $path
    if ($LASTEXITCODE -ne 0 -or $hash -ne $file.sha) { throw "Fixture hash mismatch: $path" }
} -ThrottleLimit 12
$files | Select-Object path, sha, size | ConvertTo-Json | Set-Content (Join-Path $root 'manifest.json')

Write-Output "Verified MIT SingleStepTests m68000 at $root."
