// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

public sealed partial class Apple2Machine
{
    /// <summary>
    ///  A IIe's captured state: the 6502, the bus and its devices, the interrupt line as last driven, and the media in
    ///  its drives when it was captured.
    /// </summary>
    private sealed class Captured : MachineState
    {
        /// <summary>
        ///  Captures a machine's state.
        /// </summary>
        /// <param name="machine">The machine.</param>
        public Captured(Apple2Machine machine)
            : base(machine, machine.Bus.CycleCount)
        {
            Processor = machine.Processor.CaptureState();
            Bus = machine.Bus.CaptureState();
            DeviceIrq = machine._deviceIrq;
            Held = machine._held;
            Media = machine.MarkMedia();
        }

        /// <summary>
        ///  Gets the 6502's state.
        /// </summary>
        public ProcessorSnapshot Processor { get; }

        /// <summary>
        ///  Gets the bus's state.
        /// </summary>
        public Apple2Bus.Snapshot Bus { get; }

        /// <summary>
        ///  Gets whether the cards drove the interrupt line in the last cycle.
        /// </summary>
        public bool DeviceIrq { get; }

        /// <summary>
        ///  Gets whether a card held the 6502 in the last cycle.
        /// </summary>
        public bool Held { get; }

        /// <summary>
        ///  Gets the media in the drives and the Retrocore Block Controller when the state was captured.
        /// </summary>
        public MediumMark[] Media { get; }

        /// <summary>
        ///  Gets a state as this machine's, checking it came from the machine.
        /// </summary>
        /// <param name="state">The state.</param>
        /// <param name="machine">The machine restoring it.</param>
        /// <returns>The state.</returns>
        public static Captured From(MachineState state, Apple2Machine machine) => From<Captured>(state, machine);
    }
}
