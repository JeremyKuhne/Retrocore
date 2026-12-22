// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines.Macintosh;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

internal sealed partial class MacDebugTarget
{
    /// <summary>
    ///  Reaches the Macintosh's 68000 for the stepper.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal readonly struct Core(MacintoshMachine machine) : IM68000Core
    {
        /// <inheritdoc/>
        public M68000Registers Registers => machine.Processor.Registers;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => machine.Processor.IsInstructionBoundary;

        /// <inheritdoc/>
        public M68000Sequence Sequence => machine.Processor.Sequence;

        /// <inheritdoc/>
        /// <remarks>
        ///  <para>
        ///   The 68000 is halted after a double bus fault until the reset switch is pressed.
        ///  </para>
        /// </remarks>
        public bool IsIdle => machine.Processor.IsStopped || machine.Processor.IsHalted;

        /// <inheritdoc/>
        public bool IsWaiting => machine.Processor.IsStopped;

        /// <inheritdoc/>
        public bool FetchedOpcode => machine.Bus.LastOperation == BusOperation.Read && machine.Bus.LastWasProgram;

        /// <inheritdoc/>
        public ulong CycleCount => machine.Clock;

        /// <inheritdoc/>
        /// <remarks>
        ///  <para>
        ///   The board reads the same memory in either of the 68000's modes.
        ///  </para>
        /// </remarks>
        public byte Peek(uint address, bool supervisor) => machine.Peek(address);

        /// <inheritdoc/>
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void StepCycle() => machine.Step();
    }
}
