// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A part of the Kaypro II's CP/M 2.2, in the order of the disk's system records.
/// </summary>
internal enum KayproCpmPart
{
    /// <summary>
    ///  The first record, which tells the ROM what to load.
    /// </summary>
    BootRecord,

    /// <summary>
    ///  Digital Research's console command processor, at <c>$E400</c>.
    /// </summary>
    CommandProcessor,

    /// <summary>
    ///  Digital Research's basic disk operating system, at <c>$EC00</c>.
    /// </summary>
    Bdos,

    /// <summary>
    ///  Kaypro's BIOS, at <c>$FA00</c>.
    /// </summary>
    Bios
}
