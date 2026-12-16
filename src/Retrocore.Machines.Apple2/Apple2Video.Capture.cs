// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

public sealed partial class Apple2Video
{
    /// <summary>
    ///  Captures the video's state. The monitor and the original IIe's timing are the host's settings, and are not
    ///  captured.
    /// </summary>
    /// <returns>The snapshot.</returns>
    internal Snapshot CaptureState() => new(
        [.. _main],
        [.. _auxiliary],
        [.. _switches],
        [.. _flash],
        _fetchCycle,
        _fetchAddress,
        _floatingBus);

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    internal void RestoreState(Snapshot snapshot)
    {
        snapshot.Main.CopyTo(_main, 0);
        snapshot.Auxiliary.CopyTo(_auxiliary, 0);
        snapshot.Switches.CopyTo(_switches, 0);
        snapshot.Flash.CopyTo(_flash, 0);
        _fetchCycle = snapshot.FetchCycle;
        _fetchAddress = snapshot.FetchAddress;
        _floatingBus = snapshot.FloatingBus;
    }
}
