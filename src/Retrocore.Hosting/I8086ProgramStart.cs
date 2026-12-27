// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Machines.Chips;

namespace Retrocore.Hosting;

/// <summary>
///  What an 8088 machine's <see cref="ISegmentedProgramLoader"/> does, whichever machine it is, and the
///  registers for the PC AT's too.
/// </summary>
internal static class I8086ProgramStart
{
    // The stack pointer a .COM file starts with, for a segment with 64K of memory.
    private const ushort StackPointer = 0xFFFE;

    // The BIOS's interrupt routines take milliseconds. A second of the 8088's clocks is far more than one needs.
    private const int LongestWait = 4_772_727;

    /// <inheritdoc cref="ISegmentedProgramLoader.Settle"/>
    /// <typeparam name="TCore">The machine's core.</typeparam>
    /// <param name="core">Reaches the machine's 8088.</param>
    /// <param name="interrupts">The machine's interrupt controller.</param>
    internal static void Settle<TCore>(TCore core, Pic8259 interrupts)
        where TCore : struct, II8086Core
    {
        for (int clock = 0; clock < LongestWait; clock++)
        {
            if (core.IsInstructionBoundary && !core.IsTakingInterrupt && interrupts.InService == 0) { return; }
            core.StepCycle();
        }

        // A routine that never ends its interrupt leaves it in service, and the program starts all the same.
        while (!core.IsInstructionBoundary)
        {
            if (core.IsHalted)
            {
                throw new ArgumentException("The BIOS halted the 8088 before the program was loaded.");
            }

            core.StepCycle();
        }
    }

    /// <summary>
    ///  Gets the registers a program starts with (<see cref="ISegmentedProgramLoader.Enter"/>).
    /// </summary>
    /// <param name="kilobytes">The RAM that the machine has for programs.</param>
    /// <param name="segment">The segment.</param>
    /// <param name="entry">The entry's offset in the segment.</param>
    /// <returns>The registers, those but the segments, <c>SP</c> and <c>IP</c> 0.</returns>
    /// <exception cref="ArgumentException">The segment's 64K ends past the RAM.</exception>
    internal static I8086Registers Registers(int kilobytes, ushort segment, ushort entry)
    {
        // A launch can give the machine less RAM than the target its build was checked for.
        if ((segment * 16) + 0x1_0000 > kilobytes * 1024)
        {
            throw new ArgumentException(
                $"The program has the 64K of segment ${segment:X4}, which ends past the {kilobytes}K of RAM that the machine has for programs.");
        }

        return new()
        {
            CS = segment,
            DS = segment,
            ES = segment,
            SS = segment,
            SP = StackPointer,
            IP = entry,
            Flags = I8086Flags.InterruptEnable
        };
    }
}
