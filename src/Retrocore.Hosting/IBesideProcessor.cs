// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A processor that runs beside the machine's CPU, in the machine's steps, rather than taking the bus from it, such
///  as one of the Adam's 6801s: its instructions start and end anywhere in the CPU's.
/// </summary>
internal interface IBesideProcessor
{
    /// <summary>
    ///  Gets the instruction boundaries it has reached: each time it ends an instruction, an interrupt's response or a
    ///  reset, at the instruction at its PC; not where an instruction leaves it waiting for an interrupt, nor while it
    ///  waits, nor where an interrupt returns to the boundary it was taken at, which was reached before.
    /// </summary>
    ulong Boundaries { get; }

    /// <summary>
    ///  Gets whether it may be running within the CPU's current instruction, which then lasts for as long as it runs, as Mesa's
    ///  byte codes run within the emulated instruction that started them on an Alto.
    /// </summary>
    bool RunsWithinInstruction => false;
}
