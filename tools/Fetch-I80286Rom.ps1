# Requires PowerShell 7, git, and NASM on the path. Fetches the pinned test286.asm, a GPL test ROM for the 80286, and
# assembles it, unmodified, in the external processor-test cache; GPL files are never copied into the workspace.
# The cache follows the tests' precedence: RETROCORE_TEST_CACHE, then RETROCORE_CACHE\processor-tests, then the
# user profile's Retrocore\processor-tests.
param(
    [string] $Cache = $(if ($env:RETROCORE_TEST_CACHE) { $env:RETROCORE_TEST_CACHE } else { Join-Path $(if ($env:RETROCORE_CACHE) { $env:RETROCORE_CACHE } else { Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Retrocore' }) 'processor-tests' })
)

$ErrorActionPreference = 'Stop'
$Cache = [System.IO.Path]::GetFullPath($Cache)
$repo = [System.IO.Path]::GetFullPath((Split-Path $PSScriptRoot))
if ($Cache.Equals($repo, [StringComparison]::OrdinalIgnoreCase) -or $Cache.StartsWith("$repo$([System.IO.Path]::DirectorySeparatorChar)", [StringComparison]::OrdinalIgnoreCase)) {
    throw 'External GPL fixtures must not be cached in the workspace.'
}

# I80286RomTests.Pin names the same revision; change them together.
$pin = 'a0bfa0264c463494f6ef8b56769c993bd5cbb9e0'
$root = Join-Path $Cache $pin
if (-not (Test-Path -LiteralPath (Join-Path $root '.git'))) {
    git init --quiet $root
    if ($LASTEXITCODE -ne 0) { throw "Unable to create $root." }
}

git -C $root fetch --quiet --depth 1 https://github.com/dbalsom/test286.asm $pin
if ($LASTEXITCODE -ne 0) { throw 'Unable to fetch the pinned test286.asm.' }
git -C $root -c core.autocrlf=false checkout --quiet --force $pin
if ($LASTEXITCODE -ne 0) { throw 'Unable to check out the pinned test286.asm.' }

# The ROM resets the processor through a shutdown too, which the tests' bus answers.
Push-Location $root
try {
    nasm -I src/ -f bin -DRESET_ON_TRIPLE_FAULT=1 -o test286.bin src/test286.asm
    if ($LASTEXITCODE -ne 0) { throw 'NASM could not assemble test286.asm.' }
}
finally {
    Pop-Location
}

Write-Output "Assembled the GPL test286.asm at $root."
