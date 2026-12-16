// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Bus
{
    /// <summary>
    ///  The bus's state, a copy of its RAM, and its chips' states.
    /// </summary>
    /// <param name="State">The Expansion Interface's clock.</param>
    /// <param name="Ram">The RAM.</param>
    /// <param name="Video">The video's state.</param>
    /// <param name="Keyboard">The keyboard's state.</param>
    /// <param name="Cassette">The cassette interface's state.</param>
    /// <param name="Disks">The disk controller's state.</param>
    internal readonly record struct Snapshot(
        State State,
        byte[] Ram,
        Trs80Video.Snapshot Video,
        Trs80Keyboard.Snapshot Keyboard,
        Trs80Cassette.Snapshot Cassette,
        WesternDigitalFloppyDiskController.Snapshot Disks);
}
