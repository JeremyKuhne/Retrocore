// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  An MSX that <see cref="MsxMachine"/> models.
/// </summary>
public enum MsxModel
{
    /// <summary>
    ///  Spectravideo's SVI-728 (1984), an MSX with 64K of RAM.
    /// </summary>
    Svi728,

    /// <summary>
    ///  Yamaha's CX5M (1984), an MSX with 32K of RAM and an FM synthesizer, or its sibling without one, the YIS503F.
    /// </summary>
    Cx5m,

    /// <summary>
    ///  Philips's NMS 8250 (1986), an MSX2 with 128K of RAM, 128K of video memory and a disk drive.
    /// </summary>
    Nms8250,

    /// <summary>
    ///  Panasonic's FS-A1WX (1988), a Japanese MSX2+ with 64K of RAM, 128K of video memory, FM sound, a disk drive and
    ///  a word processor in ROM.
    /// </summary>
    FsA1wx,

    /// <summary>
    ///  Panasonic's FS-A1ST (1990), a Japanese MSX turbo R: an R800 beside the Z80, 256K of RAM, PCM sound, MSX-DOS2 and
    ///  the rest of an MSX2+.
    /// </summary>
    FsA1st
}
