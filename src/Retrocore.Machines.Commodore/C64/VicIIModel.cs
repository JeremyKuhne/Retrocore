// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  The VIC-II chips the 64 shipped with, which differ in their lines and cycles and so in the machine's clock.
/// </summary>
public enum VicIIModel
{
    /// <summary>
    ///  The NTSC 6567R8: 263 lines of 65 cycles, at 14.318 MHz / 14.
    /// </summary>
    Mos6567R8,

    /// <summary>
    ///  The early NTSC 6567R56A: 262 lines of 64 cycles, at 14.318 MHz / 14.
    /// </summary>
    Mos6567R56A,

    /// <summary>
    ///  The PAL 6569: 312 lines of 63 cycles, at 17.734 MHz / 18.
    /// </summary>
    Mos6569
}
