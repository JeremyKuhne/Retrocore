// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  What a bus cycle is for, with the values the processor drives on S2, S1 and S0 in maximum mode (iAPX 86/88 User's
///  Manual, "Status Bits").
/// </summary>
public enum I8086BusCycle : byte
{
    /// <summary>
    ///  Acknowledges a maskable interrupt. Each interrupt runs two, and the second reads its type.
    /// </summary>
    InterruptAcknowledge = 0,

    /// <summary>
    ///  Reads an I/O port.
    /// </summary>
    IoRead = 1,

    /// <summary>
    ///  Writes an I/O port.
    /// </summary>
    IoWrite = 2,

    /// <summary>
    ///  Says that the processor has halted. On the 8086 it has one clock, and on the V30 four. It
    ///  moves nothing, so the bus isn't called for it.
    /// </summary>
    Halt = 3,

    /// <summary>
    ///  Fetches instruction bytes for the queue.
    /// </summary>
    Fetch = 4,

    /// <summary>
    ///  Reads memory.
    /// </summary>
    MemoryRead = 5,

    /// <summary>
    ///  Writes memory.
    /// </summary>
    MemoryWrite = 6,

    /// <summary>
    ///  No bus cycle.
    /// </summary>
    None = 7
}
