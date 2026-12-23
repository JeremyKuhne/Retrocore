// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  The processor a segment of a p-System IV.0 code file has native code for, from its segment dictionary.
/// </summary>
public enum PSystemMachineType
{
    /// <summary>
    ///  None: the segment is all p-code.
    /// </summary>
    Pcode = 0,

    /// <summary>
    ///  The 6809.
    /// </summary>
    M6809 = 1,

    /// <summary>
    ///  The PDP-11.
    /// </summary>
    Pdp11 = 2,

    /// <summary>
    ///  The 8080.
    /// </summary>
    I8080 = 3,

    /// <summary>
    ///  The Z80.
    /// </summary>
    Z80 = 4,

    /// <summary>
    ///  The GA 440.
    /// </summary>
    Ga440 = 5,

    /// <summary>
    ///  The 6502.
    /// </summary>
    M6502 = 6,

    /// <summary>
    ///  The 6800.
    /// </summary>
    M6800 = 7,

    /// <summary>
    ///  The TMS 9900.
    /// </summary>
    Tms9900 = 8,

    /// <summary>
    ///  The 8086.
    /// </summary>
    I8086 = 9,

    /// <summary>
    ///  The Z8000.
    /// </summary>
    Z8000 = 10,

    /// <summary>
    ///  The 68000.
    /// </summary>
    M68000 = 11,

    /// <summary>
    ///  The HP-87.
    /// </summary>
    Hp87 = 12
}
