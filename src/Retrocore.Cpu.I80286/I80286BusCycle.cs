// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  What a bus cycle is for, as COD/INTA#, M/IO#, S1# and S0# report it (80286 Hardware Reference Manual, table 3-1).
/// </summary>
public enum I80286BusCycle : byte
{
    /// <summary>
    ///  No bus cycle.
    /// </summary>
    None,

    /// <summary>
    ///  Fetches instruction bytes for the prefetch queue.
    /// </summary>
    Fetch,

    /// <summary>
    ///  Reads memory.
    /// </summary>
    MemoryRead,

    /// <summary>
    ///  Writes memory.
    /// </summary>
    MemoryWrite,

    /// <summary>
    ///  Reads an I/O port.
    /// </summary>
    IoRead,

    /// <summary>
    ///  Writes an I/O port.
    /// </summary>
    IoWrite,

    /// <summary>
    ///  Acknowledges a maskable interrupt. Each interrupt runs two, and the second reads its vector.
    /// </summary>
    InterruptAcknowledge,

    /// <summary>
    ///  Says that the processor has halted. It moves nothing, so the bus isn't called for it.
    /// </summary>
    Halt,

    /// <summary>
    ///  Says that the processor has shut down, after an exception it could not deliver. It moves nothing, so the bus
    ///  isn't called for it; <see cref="I80286Processor{TBus}.IsShutDown"/> stays set.
    /// </summary>
    Shutdown
}
