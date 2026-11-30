// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Machine
{
    /// <inheritdoc/>
    public MachineState Capture() => new Captured(this);

    /// <inheritdoc/>
    public void Restore(MachineState state)
    {
        Captured captured = Captured.From(state, this);
        MediumMark.ThrowIfChanged(captured.Media);
        Processor.RestoreState(captured.Processor);
        Bus.RestoreState(captured.Bus);
        _resetHeld = captured.ResetHeld;
    }

    // The drives whose media a restore needs unchanged: the cassette, then the floppy drives.
    private IEnumerable<IMediumSlot> MediumSlots() => [Cassette, .. Drives];
}
