// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  A machine's resets, and where each enters the machine's code.
/// </summary>
public interface IMachineLifecycle
{
    /// <summary>
    ///  Gets the kinds of reset <see cref="Reset"/> can do now.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It can change as the machine runs, as the Apple III's alternate reset is there only in its Apple II
    ///   emulation.
    ///  </para>
    /// </remarks>
    ResetKind Supported { get; }

    /// <summary>
    ///  Resets the machine.
    /// </summary>
    /// <param name="kind">One kind of <see cref="Supported"/>.</param>
    /// <exception cref="NotSupportedException">The machine cannot do that kind now.</exception>
    void Reset(ResetKind kind);

    /// <summary>
    ///  Gets whether the CPU is at the instruction boundary where the handler of the last <see cref="Reset"/> starts:
    ///  the 6502's reset vector, the Z80's address 0, or for a reset that is a non-maskable interrupt, its handler, as
    ///  the Model I's and III's at <c>$0066</c> and the Apple III's NMI vector are.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is true whenever the CPU is there, whether or not a reset took it there.
    ///  </para>
    /// </remarks>
    bool AtResetEntry { get; }

    /// <summary>
    ///  Checks that a reset is one kind a machine supports, for <see cref="Reset"/>.
    /// </summary>
    /// <param name="supported">The kinds the machine supports now.</param>
    /// <param name="kind">The kind asked for.</param>
    /// <exception cref="NotSupportedException">It is not one supported kind.</exception>
    static void Check(ResetKind supported, ResetKind kind)
    {
        if (kind == ResetKind.None || (kind & (kind - 1)) != 0 || (supported & kind) == 0)
        {
            throw new NotSupportedException($"This machine has no {kind} reset now.");
        }
    }

    /// <summary>
    ///  Gets whether a CPU is between instructions at a handler's first instruction, for <see cref="AtResetEntry"/>.
    /// </summary>
    /// <param name="cpu">The CPU.</param>
    /// <param name="entry">The handler's address.</param>
    /// <returns>Whether it is there.</returns>
    static bool AtEntry(Cpu.ICpuDebugView cpu, int entry) => cpu.IsInstructionBoundary && cpu.ProgramCounter == entry;
}
