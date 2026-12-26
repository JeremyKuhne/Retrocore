// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Whose drive a disk image goes in, which says which formats it reads besides those of flux, which every one does.
/// </summary>
internal enum FloppyFamily
{
    /// <summary>
    ///  A TRS-80's: JV1, JV3, DMK, IMD and Teledisk.
    /// </summary>
    Trs80,

    /// <summary>
    ///  A Color Computer's or a Dragon's: JVC, VDK and DMK.
    /// </summary>
    Coco,

    /// <summary>
    ///  A Kaypro's: raw images, IMD and DMK.
    /// </summary>
    Kaypro,

    /// <summary>
    ///  A Coleco Adam's: raw <c>.dsk</c> images, IMD and DMK.
    /// </summary>
    Adam,

    /// <summary>
    ///  A TI-99/4A's: sector dumps (<c>.dsk</c>) and DMK.
    /// </summary>
    Ti99,

    /// <summary>
    ///  An Atari ST's: ST, MSA, STX, IPF, IMD and DMK.
    /// </summary>
    AtariSt,

    /// <summary>
    ///  An MSX's: raw <c>.dsk</c> images, IMD and DMK.
    /// </summary>
    Msx,

    /// <summary>
    ///  An IBM PC's or a compatible's: raw images (<c>.img</c>, <c>.ima</c>), DMK, IMD and Teledisk.
    /// </summary>
    Pc,

    /// <summary>
    ///  A Spectrum +3's or an Amstrad CPC's: a CPC emulator's <c>.dsk</c>, IPF, IMD and DMK.
    /// </summary>
    Spectrum,

    /// <summary>
    ///  A Commodore 1581's: D81, IMD and DMK.
    /// </summary>
    Commodore1581
}
