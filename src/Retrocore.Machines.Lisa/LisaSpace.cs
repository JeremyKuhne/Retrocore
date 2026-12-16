// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The physical space a Lisa access reaches once the MMU has translated it.
/// </summary>
public enum LisaSpace : byte
{
    /// <summary>
    ///  None: the segment is invalid, the access is outside its limit, or it writes a read-only segment, so the MMU
    ///  ends the cycle with a bus error.
    /// </summary>
    None,

    /// <summary>
    ///  Main memory.
    /// </summary>
    Memory,

    /// <summary>
    ///  I/O space: the devices and the processor board's latches, which the boot ROM maps at <c>$FC0000</c>.
    /// </summary>
    Io,

    /// <summary>
    ///  Special I/O space: the boot ROM and the MMU's own registers, which the boot ROM maps at <c>$FE0000</c>.
    /// </summary>
    SpecialIo
}
