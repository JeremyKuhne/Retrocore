// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Starts a program that runs in one 64K segment, whose addresses are offsets in it, on a machine with an
///  8088 or an 80286.
/// </summary>
internal interface ISegmentedProgramLoader
{
    /// <summary>
    ///  Gets the segment of the code the CPU runs, <c>CS</c>.
    /// </summary>
    ushort CodeSegment { get; }

    /// <summary>
    ///  Runs the machine until the CPU is between instructions with no hardware interrupt in service, so the program
    ///  that takes its place leaves no interrupt that the interrupt controller still waits for the end of.
    /// </summary>
    /// <exception cref="ArgumentException">The CPU has halted, and nothing ends its wait.</exception>
    void Settle();

    /// <summary>
    ///  Starts the program that is in memory, as MS-DOS starts a <c>.COM</c> file: with <c>CS</c>, <c>DS</c>, <c>ES</c>
    ///  and <c>SS</c> all its segment, <c>SP</c> <c>$FFFE</c>, and interrupts enabled.
    /// </summary>
    /// <param name="segment">The segment.</param>
    /// <param name="entry">The entry's offset in the segment.</param>
    /// <exception cref="ArgumentException">The segment's 64K ends past the machine's RAM for programs.</exception>
    void Enter(ushort segment, ushort entry);
}
