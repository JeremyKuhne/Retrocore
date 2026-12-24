// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Trs80Model100;

// A Model 100 is captured whole, but for a printer: its 8085, RAM, ports, 8155, clock, panel, keyboard and deck. The
// speaker's sound is the host's output and stays as it is.
public sealed partial class Trs80Model100Machine
{
    /// <inheritdoc/>
    public MachineState Capture() => Bus.PrinterPort.Printer is { } printer
        ? throw new NotSupportedException($"The state of {printer.Device.Info.Name} can't be captured.")
        : new Captured(this);

    /// <inheritdoc/>
    public void Restore(MachineState state)
    {
        Captured captured = Captured.From(state, this);
        MediumMark.ThrowIfChanged(captured.Media);
        Processor.RestoreState(captured.Processor);
        Bus.RestoreState(captured.Bus);
        IsPoweredOff = captured.IsPoweredOff;
        ElapsedCycles = captured.Ticks;
    }
}
