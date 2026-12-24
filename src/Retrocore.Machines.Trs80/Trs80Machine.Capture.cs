// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Machine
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
        _resetHeld = captured.ResetHeld;
    }

    // What each drive holds, which a restore needs unchanged: the cassette, then the floppy drives.
    private MediumMark[] MarkMedia() =>
        [MediumMark.Of(Cassette, Cassette.Info.Name), .. Drives.Select(drive => MediumMark.Of(drive, drive.Info.Name))];
}
