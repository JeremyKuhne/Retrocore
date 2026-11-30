// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Media;

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Machine
{
    /// <summary>
    ///  A Model I's state: the Z80, the bus with its RAM and chips, the reset button, and what each drive held.
    /// </summary>
    private sealed class Captured : MachineState
    {
        /// <summary>
        ///  Captures a Model I's state.
        /// </summary>
        /// <param name="machine">The machine.</param>
        internal Captured(Trs80Machine machine)
            : base(machine, machine.Processor.CycleCount)
        {
            Processor = machine.Processor.CaptureState();
            Bus = machine.Bus.CaptureState();
            ResetHeld = machine._resetHeld;
            Media = [.. machine.MediumSlots().Select(MediumMark.Of)];
        }

        /// <summary>
        ///  Gets the Z80's state.
        /// </summary>
        internal Z80Snapshot Processor { get; }

        /// <summary>
        ///  Gets the bus's state, with its RAM and chips.
        /// </summary>
        internal Trs80Bus.Snapshot Bus { get; }

        /// <summary>
        ///  Gets the T-states the reset button still holds NMI low.
        /// </summary>
        internal int ResetHeld { get; }

        /// <summary>
        ///  Gets what each drive held: the cassette, then the floppy drives.
        /// </summary>
        internal MediumMark[] Media { get; }

        /// <summary>
        ///  Gets a state as a Model I's, checking that it came from this machine.
        /// </summary>
        /// <param name="state">The state to restore.</param>
        /// <param name="machine">The machine restoring it.</param>
        /// <returns>The state.</returns>
        internal static Captured From(MachineState state, Trs80Machine machine) => From<Captured>(state, machine);
    }
}
