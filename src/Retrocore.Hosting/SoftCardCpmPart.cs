// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A part of Microsoft's CP/M for the Z-80 SoftCard that the SDK has the source of. Digital Research's CCP and BDOS,
///  between the loader and the BIOS on the disk, are not among them.
/// </summary>
internal enum SoftCardCpmPart
{
    /// <summary>
    ///  Track 0 sector 0, which the Disk II's ROM reads to $0800 and the 6502 runs.
    /// </summary>
    BootSector,

    /// <summary>
    ///  The 6502's half of the BIOS, the ten sectors the boot sector reads to $0A00-$13FF: the disk driver, the cold
    ///  start and the I/O Configuration Block.
    /// </summary>
    Loader,

    /// <summary>
    ///  The BIOS proper, the six sectors the Z80 runs at its $AA00-$AFFF.
    /// </summary>
    Bios
}
