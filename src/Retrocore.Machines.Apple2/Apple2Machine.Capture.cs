// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

// A IIe or enhanced IIe is captured with its Disk II cards, its Mockingboard and its Retrocore Block Controller. A II,
// a II Plus, a IIc or a IIc Plus, a SoftCard, the mouse card, the 3.5 controller, a ProFile card, a SCSI card, a Super Serial Card or a
// Grappler+ is not captured yet. The speaker's and the Mockingboard's sound is the host's output and stays as it is, as
// does the external interrupt line the host drives. A restore also refuses once a card has been put in or taken out
// since the capture, or a Disk II card's firmware has changed.
public sealed partial class Apple2Machine
{
    /// <inheritdoc/>
    public MachineState Capture()
    {
        string? uncaptured = UncapturedDevice();
        return uncaptured is null
            ? new Captured(this)
            : throw new NotSupportedException($"{uncaptured}'s state is not captured yet.");
    }

    /// <inheritdoc/>
    /// <exception cref="InvalidOperationException">
    ///  A medium has changed, a card has been put in or taken out, or a Disk II card's firmware has changed since the
    ///  capture.
    /// </exception>
    public void Restore(MachineState state)
    {
        Captured captured = Captured.From(state, this);
        MediumMark.ThrowIfChanged(captured.Media);
        if (!Bus.HasCardsOf(captured.Bus))
        {
            throw new InvalidOperationException(
                "A card has been put in or taken out, or a Disk II card's firmware changed, since the state was "
                    + "captured.");
        }

        Processor.RestoreState(captured.Processor);
        Bus.RestoreState(captured.Bus);
        _deviceIrq = captured.DeviceIrq;
        _held = captured.Held;
    }

    // The model or card whose state is not captured yet, if the machine has one.
    private string? UncapturedDevice()
    {
        if (Model.IsIIc()) { return $"The {Model.DisplayName()}"; }
        if (!Model.IsIIe()) { return Model == Apple2Model.IIPlus ? "The Apple II Plus" : "The Apple II"; }
        if (Bus.SoftCard is not null) { return "The SoftCard"; }
        if (Bus.MouseSlot != 0) { return "The mouse card"; }
        if (Bus.Disk35ControllerSlot != 0) { return "The 3.5 controller"; }
        if (Enumerable.Range(1, 7).Any(slot => Bus.ProFileIn(slot) is not null)) { return "The ProFile card"; }
        if (Enumerable.Range(1, 7).Any(slot => Bus.ScsiIn(slot) is not null)) { return "The SCSI card"; }

        if (Enumerable.Range(1, 7).Any(slot => Bus.SuperSerialIn(slot) is not null)) { return "The Super Serial Card"; }
        if (Enumerable.Range(1, 7).Any(slot => Bus.GrapplerIn(slot) is not null)) { return "The Grappler+"; }

        // A block device that is not an image has no version for a mark to watch.
        return BlockController?.Disk is { } device && device is not IMedium ? "A non-image Retrocore Block Controller device" : null;
    }

    // What each drive and the Retrocore Block Controller hold now.
    private MediumMark[] MarkMedia() =>
        [.. Devices.OfType<IMediumSlot>().Select(slot => MediumMark.Of(slot, ((IDevice)slot).Info.Name))];
}
