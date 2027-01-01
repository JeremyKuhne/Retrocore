# Trains equal-cycle math, graphics, active-stereo, and active Disk II workloads on the IIe, a PAL 64 running
# tools\PgoWorkloads\C64\Training.asm (raster splits through each graphics mode, sprites, three SID voices and loads
# from a 1541), and the other machines idling at their prompts.
#
# -Train and -ReuseFrom make only some of the recordings again, and take the rest from earlier runs' output folders, the
# first that has each. Reuse one only when the code that it runs hasn't changed since. A .mibc and its .json are enough.
#
# -Keep adds recordings to an earlier profile instead, for when the recordings that it was merged from are gone or a full
# run costs the machines that haven't changed too much. Only those of -Train are made, or taken from -ReuseFrom where
# it has them. -KeepWithout names assemblies whose counts to leave out of the earlier profile, as edited code's are wrong.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [Parameter(Mandatory)][string]$PgoTool,
    [string[]]$Train,
    [string[]]$ReuseFrom,
    [string]$Keep,
    [string[]]$KeepWithout,
    [string]$OutputProfile = (Join-Path $PSScriptRoot '..\src\Retrocore.Desktop\Profiles\Apple2-win-x64-net11.mibc')
)

$ErrorActionPreference = 'Stop'
if (!$Keep -and !$Train -ne !$ReuseFrom) { throw 'Give -Train and -ReuseFrom together.' }
if ($Keep -and !$Train) { throw 'Give -Train with -Keep.' }
if ($KeepWithout -and !$Keep) { throw 'Give -Keep with -KeepWithout.' }
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$PgoTool = (Resolve-Path -LiteralPath $PgoTool).Path
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Use a new corpus directory to preserve previous evidence.' }
$null = New-Item -ItemType Directory -Path $OutputDirectory
$output = (Resolve-Path -LiteralPath $OutputDirectory).Path
$profiles = [Collections.Generic.List[string]]::new()
$trained = [Collections.Generic.List[string]]::new()
$kept = $null

if ($Keep) {
    $kept = Get-Content -LiteralPath ([IO.Path]::ChangeExtension($Keep, '.json')) -Raw | ConvertFrom-Json
    if ((Get-FileHash -LiteralPath $Keep).Hash -ne $kept.ProfileSha256) { throw "The profile to keep isn't the one in its .json." }
    $keptDump = Join-Path $output 'kept.json'
    & $PgoTool dump --input $Keep --output $keptDump
    if ($LASTEXITCODE -ne 0) { throw 'Reading the profile to keep failed.' }

    # The converter filters by the assemblies to include, so name all those of the profile but the ones left out.
    $assemblies = [Collections.Generic.HashSet[string]]::new()
    foreach ($line in [IO.File]::ReadLines($keptDump)) {
        if (!$line.Contains('"Method"')) { continue }
        foreach ($match in [regex]::Matches($line, '\[([A-Za-z0-9_.\-]+)\]')) { $null = $assemblies.Add($match.Groups[1].Value) }
    }

    foreach ($name in $KeepWithout) { if (!$assemblies.Remove($name)) { throw "The profile to keep has no $name." } }
    $keptRecording = Join-Path $output 'kept.mibc'
    $keepArguments = @('merge', '--output', $keptRecording, '--input', $Keep, '--include-reference', 'System.Runtime')
    foreach ($name in $assemblies) {
        $keepArguments += @('--include-reference', ($name -eq 'S.P.CoreLib' ? 'System.Private.CoreLib' : $name))
    }

    & $PgoTool @keepArguments
    if ($LASTEXITCODE -ne 0) { throw 'Filtering the profile to keep failed.' }
    Remove-Item -LiteralPath $keptDump
    $profiles.Add($keptRecording)
}

# Adds a workload's recording to the merge: an earlier run's, if it isn't one to train, or a new one.
function Add-Recording([string]$Name, [scriptblock]$Record) {
    if ($Keep -and $Name -notin $Train) { return }
    $recording = Join-Path $output "$Name.mibc"
    $profiles.Add($recording)
    $folder = $ReuseFrom | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ "$Name.mibc")) } | Select-Object -First 1
    if ($Name -in $Train) { $trained.Add($Name) }
    if (!$ReuseFrom -or ($Name -in $Train -and !($Keep -and $folder))) {
        & $Record $recording
        return
    }

    if (!$folder) { throw "No earlier run has $Name. Add it to -Train." }
    $provenance = Get-Content -LiteralPath (Join-Path $folder "$Name.json") -Raw | ConvertFrom-Json
    Copy-Item -LiteralPath (Join-Path $folder "$Name.mibc"), (Join-Path $folder "$Name.json") -Destination $output
    if ((Get-FileHash $recording).Hash -ne $provenance.ProfileSha256) { throw "$Name's recording isn't the one in its .json." }
    Write-Output "Reused $Name from $($provenance.SourceCommit): $folder"
}

foreach ($workload in @('math', 'Graphics', 'Mockingboard', 'ActiveDisk')) {
    Add-Recording $workload {
        param($recording)
        $arguments = @{
            OutputDirectory = Join-Path $output $workload
            PgoTool = $PgoTool
            OutputProfile = $recording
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
    }
}

# The 64's workload: its cartridge, assembled, and a disk holding the file it loads.
Add-Recording 'C64' {
    param($recording)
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

    $configuration = [ordered]@{
        machine = 'c64'; video = 'pal'; sound = 'speaker'
        cartridge = $cartridge.Replace('\', '/'); disks = @($disk.Replace('\', '/'))
    } | ConvertTo-Json -Compress
    & (Join-Path $PSScriptRoot 'Update-DesktopPgo.ps1') -OutputDirectory (Join-Path $output 'C64') -PgoTool $PgoTool `
        -OutputProfile $recording -Configuration $configuration -Media @($cartridge, $disk) -Seconds 5
}

# The Atari ST on its desktop, which it reaches quickly only with a disk: without one it looks for one for a minute.
Add-Recording 'atarist-desktop' {
    param($recording)
    $disk = Join-Path $output 'AtariST.st'
    dotnet run --project (Join-Path $root 'src\Retrocore.Debug') -c Release -- media new $disk atarist
    if ($LASTEXITCODE -ne 0) { throw 'Making the Atari ST''s training disk failed.' }
    $configuration = [ordered]@{ machine = 'atarist'; disks = @($disk.Replace('\', '/')) } | ConvertTo-Json -Compress
    & (Join-Path $PSScriptRoot 'Update-DesktopPgo.ps1') -OutputDirectory (Join-Path $output 'atarist-desktop') -PgoTool $PgoTool `
        -OutputProfile $recording -Configuration $configuration -Media @($disk) -Seconds 1
}

# An optional color desktop using GEM's saved medium-resolution setting (#E, video mode 2).
if ('atarist-desktop-medium' -in $Train) {
    Add-Recording 'atarist-desktop-medium' {
        param($recording)
        $disk = Join-Path $output 'AtariST-medium.st'
        $settings = Join-Path $output 'DESKTOP.INF'
        $preferences = @(
            '#a000000'
            '#b000000'
            '#c7770007000600070055200505552220770557075055507703111103'
            '#d                                             '
            '#E 18 12 '
            '#W 00 00 00 07 26 0C 08 @'
            '#M 00 00 00 FF A FLOPPY DISK@ @ '
            '#M 00 01 00 FF B FLOPPY DISK@ @ '
            '#T 00 03 02 FF   TRASH@ @ '
            '#F FF 04   @ *.*@ '
            '#D FF 01   @ *.*@ '
            '#G 03 FF   *.APP@ @ '
            '#G 03 FF   *.PRG@ @ '
        )
        [IO.File]::WriteAllText($settings, ($preferences -join "`r`n") + "`r`n", [Text.Encoding]::ASCII)
        $debug = Join-Path $root 'src\Retrocore.Debug'
        dotnet run --project $debug -c Release -- media new $disk atarist
        if ($LASTEXITCODE -ne 0) { throw 'Making the Atari ST''s medium-resolution training disk failed.' }
        dotnet run --project $debug -c Release --no-build -- media put $disk $settings
        if ($LASTEXITCODE -ne 0) { throw 'Saving the Atari ST''s medium-resolution desktop settings failed.' }
        $configuration = [ordered]@{ machine = 'atarist'; disks = @($disk.Replace('\', '/')) } | ConvertTo-Json -Compress
        & (Join-Path $PSScriptRoot 'Update-DesktopPgo.ps1') -OutputDirectory (Join-Path $output 'atarist-desktop-medium') `
            -PgoTool $PgoTool -OutputProfile $recording -Configuration $configuration -Media @($disk) -Seconds 1
    }
}

# The other machines shipped in the same binary, idling as a launch builds them, so that code they share is tuned for
# them too and code of their own is tuned at all. Each needs only what its launch does without a disk or tape. The
# machines slowest against their own clocks train for less of it. The CoCo 3 is left out: it shares the CoCo 2's code
# over another bus, and training on both took 13% from the CoCo 2. So is the Dragon, for the same reason. The other
# Macintoshes and the FS-A1WX, whose ROMs the SDK builds, aren't in the list yet. The Lisa, the Model 100 and the PC AT
# have clocks that would otherwise start at the host's time; the Apple III's always reads it, which no launch setting
# changes.
$time = '2026-01-01T00:00:00'
$others = @(
    @{ machine = 'apple1' }, @{ machine = 'apple3' }, @{ machine = 'pet' }, @{ machine = 'vic20' }, @{ machine = 'c128' }
    @{ machine = 'atari800' }, @{ machine = 'bbc' }, @{ machine = 'osi400' }, @{ machine = 'trs80-model1' }
    @{ machine = 'trs80-model2' }, @{ machine = 'trs80-model3' }, @{ machine = 'trs80-model4' }
    @{ machine = 'trs80-model100'; time = $time }, @{ machine = 'altair' }, @{ machine = 'kaypro2' }, @{ machine = 'coco' }
    @{ machine = 'colecovision' }, @{ machine = 'adam' }, @{ machine = 'lisa'; time = $time }, @{ machine = 'alto' }
    @{ machine = 'macplus' }, @{ machine = 'ti99-4a' }, @{ machine = 'msx' }, @{ machine = 'imsai' }, @{ machine = 'spectrum' }
    @{ machine = 'atarist' }, @{ machine = 'atarist'; model = 'megaste'; time = $time }, @{ machine = 'apple2gs' }
    @{ machine = 'ibmpc' }, @{ machine = 'ibmpc'; displayAdapter = 'ega' }
    @{ machine = 'ibmpc'; displayAdapter = 'vga' }, @{ machine = 'ibmpc'; displayAdapter = 'mda' }
    @{ machine = 'ibmpc'; model = '5170'; time = $time }
    @{ machine = 'ibmpc'; model = '5170'; displayAdapter = 'vga'; time = $time }, @{ machine = 'pcjr' }, @{ machine = 'tandy1000' }
    @{ machine = 'msx'; model = 'nms8250' }, @{ machine = 'msx'; model = 'fsa1st' }, @{ machine = 'cpc' }
)
$slow = @(
    'adam', 'lisa', 'alto', 'atarist', 'atarist-megaste', 'apple2gs', 'ibmpc', 'ibmpc-ega', 'ibmpc-vga',
    'ibmpc-mda', 'ibmpc-5170', 'ibmpc-5170-vga', 'pcjr', 'tandy1000', 'msx-fsa1st'
)
foreach ($configuration in $others) {
    $machine = @($configuration.machine, $configuration.model, $configuration.displayAdapter | Where-Object { $_ }) -join '-'
    Add-Recording $machine {
        param($recording)
        & (Join-Path $PSScriptRoot 'Update-DesktopPgo.ps1') -OutputDirectory (Join-Path $output $machine) -PgoTool $PgoTool `
            -OutputProfile $recording -Configuration ($configuration | ConvertTo-Json -Compress) `
            -Seconds ($machine -in $slow ? 1 : 5)
    }
}

$unknown = @($Train | Where-Object { $_ -and $_ -notin $trained })
if ($unknown) { throw "No such workload: $($unknown -join ', ')." }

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
$provenance = [ordered]@{ Target = 'net11.0/win-x64'; ProfileSha256 = (Get-FileHash $destination).Hash }
if ($kept) {
    $provenance.Kept = [ordered]@{
        ProfileSha256 = $kept.ProfileSha256
        Without = @($KeepWithout | Where-Object { $_ })
        Kept = $kept.Kept
        Workloads = @($kept.Workloads)
    }
}

$provenance.Workloads = @($profiles | Where-Object { !$kept -or $_ -ne $keptRecording } | ForEach-Object {
    Get-Content -LiteralPath ([IO.Path]::ChangeExtension($_, '.json')) -Raw | ConvertFrom-Json
})
$provenance | ConvertTo-Json -Depth 16 | Set-Content ([IO.Path]::ChangeExtension($destination, '.json'))
Write-Output "Validated corpus profile: $destination"
