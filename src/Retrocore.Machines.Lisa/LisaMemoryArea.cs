// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Lisa;

/// <summary>
///  What backs a Lisa address once the MMU has translated it (see <see cref="LisaBus.Area"/>).
/// </summary>
public enum LisaMemoryArea : byte
{
    /// <summary>
    ///  Nothing: the access ends in a bus error, or reaches memory above main memory, the high byte of a device on
    ///  the low byte of the bus, an address nothing answers, or the floppy disk controller's RAM while DIS is set.
    /// </summary>
    None,

    /// <summary>
    ///  Main memory.
    /// </summary>
    Ram,

    /// <summary>
    ///  The boot ROM, in special I/O space.
    /// </summary>
    Rom,

    /// <summary>
    ///  The MMU's segment registers, in special I/O space.
    /// </summary>
    MmuRegisters,

    /// <summary>
    ///  The expansion slots, which are empty.
    /// </summary>
    Slots,

    /// <summary>
    ///  The floppy disk controller's shared RAM, on the odd bytes.
    /// </summary>
    FloppyRam,

    /// <summary>
    ///  The I/O board's devices: the VIAs and the serial controller.
    /// </summary>
    Devices,

    /// <summary>
    ///  The processor board's control latches, video address latch, memory error address latch and status register.
    /// </summary>
    Board
}
