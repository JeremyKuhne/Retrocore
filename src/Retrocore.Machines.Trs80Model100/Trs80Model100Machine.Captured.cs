// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Media;

namespace Retrocore.Machines.Trs80Model100;

public sealed partial class Trs80Model100Machine
{
    /// <summary>
    ///  A Model 100's captured state: the 8085, the bus and its devices, the power, the elapsed cycles, and the tape in
    ///  the deck when it was captured.
    /// </summary>
    private sealed class Captured : MachineState
    {
        /// <summary>
        ///  Captures a machine's state.
        /// </summary>
        /// <param name="machine">The machine.</param>
        public Captured(Trs80Model100Machine machine)
            : base(machine, machine.ElapsedCycles)
        {
            Processor = machine.Processor.CaptureState();
            Bus = machine.Bus.CaptureState();
            IsPoweredOff = machine.IsPoweredOff;
            Media =
            [
                MediumMark.Of(machine.Bus.CassetteDrive, machine.Bus.CassetteDrive.Info.Name),
                MediumMark.Of(machine.Bus.Serial.DiskDrive, machine.Bus.Serial.DiskDrive.Info.Name)
            ];
        }

        /// <summary>
        ///  Gets the 8085's state.
        /// </summary>
        public I8080Snapshot Processor { get; }

        /// <summary>
        ///  Gets the bus's state.
        /// </summary>
        public Trs80Model100Bus.Snapshot Bus { get; }

        /// <summary>
        ///  Gets whether the power was off.
        /// </summary>
        public bool IsPoweredOff { get; }

        /// <summary>
        ///  Gets the tape in the deck when the state was captured.
        /// </summary>
        public MediumMark[] Media { get; }

        /// <summary>
        ///  Gets a state as this machine's, checking it came from the machine.
        /// </summary>
        /// <param name="state">The state.</param>
        /// <param name="machine">The machine restoring it.</param>
        /// <returns>The state.</returns>
        public static Captured From(MachineState state, Trs80Model100Machine machine) => From<Captured>(state, machine);
    }
}
