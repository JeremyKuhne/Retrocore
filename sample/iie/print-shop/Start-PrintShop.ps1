# Copyright (c) 2026 Jeremy W Kuhne
# SPDX-License-Identifier: MIT
# See LICENSE file in the project root for full license information

#requires -Version 7

<#
.SYNOPSIS
    Sets up an Apple IIe to print in color with The Print Shop Color, and starts it in Retrocore Desktop.
.DESCRIPTION
    The machine is an original Apple IIe with a Grappler+ parallel card in slot 1, an Epson JX-80 color printer on it,
    and a Disk II controller in slot 6 with The Print Shop Color (Broderbund, 1986) in drive 1. A second Disk II
    controller, in slot 7, has a disk that this script assembles from PaperAlignment.asm: it starts first, turns the
    paper to the top of a page, where The Print Shop wants it, and goes on to The Print Shop.

    The Print Shop's disk is not part of Retrocore. It is fetched once from the Internet Archive, checked, and kept
    unchanged in the cache folder (RETROCORE_CACHE, or Retrocore in your profile). The machine and its own copy of the
    disk are in Documents\Retrocore\Machines\Print Shop Color. README.md, beside this script, says what to do in The
    Print Shop.
.PARAMETER RealSpeed
    Prints as fast as a JX-80 did. A page then takes minutes.
.PARAMETER Reset
    Makes the machine and its disk again, without what you saved on it. Close the machine in Retrocore first.
.PARAMETER NoStart
    Sets the machine up, and doesn't start it.
.EXAMPLE
    .\sample\iie\print-shop\Start-PrintShop.ps1
#>
[CmdletBinding()]
param(
    [switch] $RealSpeed,
    [switch] $Reset,
    [switch] $NoStart
)

$ErrorActionPreference = 'Stop'

$image = 'https://archive.org/download/wozaday_The_Print_Shop_Color/00playable.woz'
$imageHash = '9AD44806EAFB59796B3E3830DAD007150F44D8A0BC85D18BC8BBAF1F10ECD981'
$name = 'Print Shop Color'

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$cache = $env:RETROCORE_CACHE ? $env:RETROCORE_CACHE : (Join-Path $HOME 'Retrocore')
$documents = [Environment]::GetFolderPath('MyDocuments')
$data = $env:RETROCORE_DATA_FOLDER ? $env:RETROCORE_DATA_FOLDER : (Join-Path $documents 'Retrocore')
$originals = Join-Path $cache 'print-shop-color\disks'
$original = Join-Path $originals 'The Print Shop Color side A.woz'
$setUp = Join-Path $originals 'The Print Shop Color side A, set up for the JX-80.woz'
$machine = Join-Path $data "Machines\$name"
$machineFile = Join-Path $machine "$name.machine.retrocore"
$disk = Join-Path $machine 'Disks\The Print Shop Color.woz'
$paperDisk = Join-Path $machine 'Disks\Paper alignment.dsk'

function Invoke-Build([string] $project) {
    dotnet build (Join-Path $root "src\$project\$project.csproj") -c Release -v quiet -nologo
    if ($LASTEXITCODE -ne 0) { throw "$project did not build." }
}

Write-Host 'Building Retrocore...'
Invoke-Build 'Retrocore.Debug'
Invoke-Build 'Retrocore.Desktop'
$tools = Join-Path $root 'artifacts\AnyCPU\Release\Retrocore.Debug\net11.0\Retrocore.Debug.dll'
$desktop = Join-Path $root 'artifacts\AnyCPU\Release\Retrocore.Desktop\net11.0\retrocore-desktop.exe'

if (-not (Test-Path -LiteralPath $original)) {
    Write-Host "Fetching The Print Shop Color from $image"
    New-Item -ItemType Directory -Path $originals -Force | Out-Null
    $partial = "$original.partial"
    Invoke-WebRequest -Uri $image -OutFile $partial
    if ((Get-FileHash -LiteralPath $partial).Hash -ne $imageHash) {
        throw "What $image has is not the disk this script knows. It is in $partial."
    }

    Move-Item -LiteralPath $partial -Destination $original
}
elseif ((Get-FileHash -LiteralPath $original).Hash -ne $imageHash) {
    throw "$original is not the disk this script knows, or was changed. Move it away to fetch it again."
}

New-Item -ItemType Directory -Path (Join-Path $machine 'Disks') -Force | Out-Null

# The disk to print with is a copy, as The Print Shop saves its setup on it.
if ($Reset -or -not (Test-Path -LiteralPath $disk)) {
    Copy-Item -LiteralPath ((Test-Path -LiteralPath $setUp) ? $setUp : $original) -Destination $disk
}

# The paper's disk is its boot sector, and nothing else.
$sector = Join-Path ([IO.Path]::GetTempPath()) "PaperAlignment-$PID.bin"
try {
    dotnet $tools --assemble (Join-Path $PSScriptRoot 'PaperAlignment.asm') $sector --origin '$0800'
    if ($LASTEXITCODE -ne 0) { throw 'PaperAlignment.asm did not assemble.' }

    # The assembler's file goes on to the end of memory; the source checks that its code fits in the sector.
    $bytes = [byte[]]::new(35 * 16 * 256)
    [Array]::Copy([IO.File]::ReadAllBytes($sector), $bytes, 256)
    [IO.File]::WriteAllBytes($paperDisk, $bytes)
}
finally {
    Remove-Item -LiteralPath $sector -ErrorAction Ignore
}

# An existing machine keeps its id, which its unsaved disks are kept under, and any changes made to it.
if ($Reset -or -not (Test-Path -LiteralPath $machineFile)) {
    [ordered]@{
        format = 1
        id = [guid]::NewGuid().ToString()
        name = $name
        description = 'The Print Shop Color, a Grappler+ and an Epson JX-80 color printer'
        machine = 'apple2-iie'
        cards = [ordered]@{
            '1' = 'grapplerJx80'; '2' = 'empty'; '4' = 'empty'; '5' = 'empty'
            '6' = 'diskII16'; '7' = 'diskII16'
        }
        settings = @{ slot1 = @{ fullSpeed = -not $RealSpeed } }
        media = [ordered]@{
            disk1 = @{ path = 'Disks/The Print Shop Color.woz' }
            disk2 = $null
            slot7disk1 = @{ path = 'Disks/Paper alignment.dsk' }
            slot7disk2 = $null
        }
    } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $machineFile
}
elseif ($PSBoundParameters.ContainsKey('RealSpeed')) {
    Write-Warning "The machine exists already: change Full speed on the Grappler+'s row, or add -Reset."
}

Write-Host "The machine is $machineFile"
if (-not (Test-Path -LiteralPath $setUp)) {
    Write-Host "In The Print Shop, choose SETUP once: README.md has its answers."
}

if (-not $NoStart) { Start-Process -FilePath $desktop -ArgumentList "`"$machineFile`"", '--start' }
