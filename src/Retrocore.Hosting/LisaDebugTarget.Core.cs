// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines.Lisa;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

internal sealed partial class LisaDebugTarget
{
    /// <summary>
    ///  Reaches the Lisa's 68000 for the stepper.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal readonly struct Core(LisaMachine machine) : IM68000Core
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
        ///   The 68000 is idle with the power off, and in reset after a double bus fault until the next step resets the
        ///   system.
        ///  </para>
        /// </remarks>
        public bool IsIdle => !machine.IsRunning || machine.Processor.IsStopped || machine.Processor.IsHalted;

        /// <inheritdoc/>
        public bool IsWaiting => machine.IsRunning && machine.Processor.IsStopped;

        /// <inheritdoc/>
        public bool FetchedOpcode => machine.Bus.LastOperation == BusOperation.Read && machine.Bus.LastWasProgram;

        /// <inheritdoc/>
        public ulong CycleCount => machine.Clock;

        /// <inheritdoc/>
        public byte Peek(uint address, bool supervisor) => machine.Bus.Peek(address, supervisor);

        /// <inheritdoc/>
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void StepCycle() => machine.Step();
    }
}
