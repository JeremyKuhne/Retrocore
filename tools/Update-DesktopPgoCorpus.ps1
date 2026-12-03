# Trains equal-cycle math, graphics, active-stereo, and active Disk II workloads on the IIe, a PAL 64 running
# tools\PgoWorkloads\C64\Training.asm (raster splits through each graphics mode, sprites, three SID voices and loads
# from a 1541), and the other cores idling at their prompts.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [Parameter(Mandatory)][string]$PgoTool,
    [string]$OutputProfile = (Join-Path $PSScriptRoot '..\src\Retrocore.Desktop\Profiles\Apple2-win-x64-net11.mibc')
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$PgoTool = (Resolve-Path -LiteralPath $PgoTool).Path
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Use a new corpus directory to preserve previous evidence.' }
$null = New-Item -ItemType Directory -Path $OutputDirectory
$output = (Resolve-Path -LiteralPath $OutputDirectory).Path
$profiles = [Collections.Generic.List[string]]::new()
foreach ($workload in @('math', 'Graphics', 'Mockingboard', 'ActiveDisk')) {
    $trainingProfile = Join-Path $output "$workload.mibc"
    $arguments = @{
        OutputDirectory = Join-Path $output $workload
        PgoTool = $PgoTool
        OutputProfile = $trainingProfile
    }
    if ($workload -ne 'math') {
        $disk = Join-Path $output "$workload.dsk"
        dotnet run --project (Join-Path $root 'tools\DosDisk') -c Release -- `
            --output $disk --files (Join-Path $PSScriptRoot "PgoWorkloads\$workload") --run BENCH
        if ($LASTEXITCODE -ne 0) { throw "Building the $workload training disk failed." }
        $arguments.TrainingDisk = $disk
        $arguments.Sound = if ($workload -eq 'Mockingboard') { 'mockingboard' } else { 'off' }
    }

    & (Join-Path $PSScriptRoot 'Update-DesktopPgo.ps1') @arguments
    $profiles.Add($trainingProfile)
}

# The 64's workload: its cartridge, assembled, and a disk holding the file it loads.
$c64 = Join-Path $output 'C64-media'
$null = New-Item -ItemType Directory -Path $c64
$assembled = Join-Path $c64 'Training.bin'
dotnet run --project (Join-Path $root 'src\Retrocore.Debug') -c Release -- `
    --assemble (Join-Path $PSScriptRoot 'PgoWorkloads\C64\Training.asm') $assembled --origin '$8000'
if ($LASTEXITCODE -ne 0) { throw 'Assembling the 64''s training cartridge failed.' }

# The assembler's image runs on to the top of memory; the cartridge is its first 8K.
$cartridge = Join-Path $c64 'Training.cart'
[IO.File]::WriteAllBytes($cartridge, [byte[]]([IO.File]::ReadAllBytes($assembled)[0..8191]))

# The disk, through a copy of the media library, so this session doesn't hold the build's: the cartridge's first 2K
# as the program TRAINING, loading at $C000.
dotnet build (Join-Path $root 'src\Retrocore.Media') -c Release -v minimal --nologo
if ($LASTEXITCODE -ne 0) { throw 'Building the media library failed.' }
$library = Join-Path $c64 'Retrocore.Media.dll'
# The .NET 10 build, which PowerShell 7.6 and later can load.
Copy-Item -LiteralPath (Join-Path $root 'artifacts\AnyCPU\Release\Retrocore.Media\net10.0\Retrocore.Media.dll') -Destination $library
Add-Type -LiteralPath $library
$training = [Retrocore.Media.Commodore.CbmDosDisk]::Format('TRAINING', 'TR')
$program = [byte[]](@(0x00, 0xC0) + [IO.File]::ReadAllBytes($cartridge)[0..2047])
$training.AddProgram('TRAINING', $program)
$disk = Join-Path $c64 'Training.d64'
[IO.File]::WriteAllBytes($disk, $training.ToD64())

$trainingProfile = Join-Path $output 'C64.mibc'
$configuration = [ordered]@{
    machine = 'c64'; video = 'pal'; sound = 'speaker'
    cartridge = $cartridge.Replace('\', '/'); disks = @($disk.Replace('\', '/'))
} | ConvertTo-Json -Compress
& (Join-Path $PSScriptRoot 'Update-DesktopPgo.ps1') -OutputDirectory (Join-Path $output 'C64') -PgoTool $PgoTool `
    -OutputProfile $trainingProfile -Configuration $configuration -Media @($cartridge, $disk) -Seconds 5
$profiles.Add($trainingProfile)

# The other cores shipped in the same binary, idling as a launch builds them, so the 64's and the IIe's counts don't
# tune the code they share against these: the PET, VIC-20, Atari 800 and BBC Micro (6502 on other buses), the Model I
# (Z80) and the CoCo 2 (6809).
foreach ($machine in @('pet', 'vic20', 'atari800', 'bbc', 'trs80-model1', 'coco')) {
    $trainingProfile = Join-Path $output "$machine.mibc"
    & (Join-Path $PSScriptRoot 'Update-DesktopPgo.ps1') -OutputDirectory (Join-Path $output $machine) -PgoTool $PgoTool `
        -OutputProfile $trainingProfile -Configuration (@{ machine = $machine } | ConvertTo-Json -Compress) -Seconds 5
    $profiles.Add($trainingProfile)
}

$merged = Join-Path $output 'merged.mibc'
$mergeArguments = @('merge', '--output', $merged)
foreach ($trainingProfile in $profiles) { $mergeArguments += @('--input', $trainingProfile) }
& $PgoTool @mergeArguments
if ($LASTEXITCODE -ne 0) { throw 'Merging the training corpus failed.' }
& $PgoTool dump --input $merged --output (Join-Path $output 'merged.json')
if ($LASTEXITCODE -ne 0) { throw 'Validating the merged profile failed.' }
$destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputProfile)
$null = New-Item -ItemType Directory -Path (Split-Path $destination) -Force
Copy-Item -LiteralPath $merged -Destination $destination -Force
[ordered]@{
    Target = 'net11.0/win-x64'
    ProfileSha256 = (Get-FileHash $destination).Hash
    Workloads = @($profiles | ForEach-Object {
        Get-Content -LiteralPath ([IO.Path]::ChangeExtension($_, '.json')) -Raw | ConvertFrom-Json
    })
} | ConvertTo-Json -Depth 8 | Set-Content ([IO.Path]::ChangeExtension($destination, '.json'))
Write-Output "Validated corpus profile: $destination"
