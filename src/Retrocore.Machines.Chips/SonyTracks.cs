// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The tracks that a <see cref="SonyDrive"/> has had under its head, by track and side. One that was written has its
///  sectors where the writes put them, which the disk's blocks don't tell.
/// </summary>
internal sealed class SonyTracks : Dictionary<int, SonyTrack>, IStateful
{
    // The one layout so far of what WriteState writes.
    ulong IStateful.StateLayout => 1;

    void IStateful.WriteState(StateWriter writer)
    {
        writer.Value(Count);
        foreach ((int key, SonyTrack track) in this)
        {
            writer.Value(key);
            writer.Values(track.Bits);
            writer.Value(track.Count);
            writer.Value(track.IsMfm);
            writer.Value(track.CellTicks);
        }
    }

    void IStateful.ReadState(StateReader reader)
    {
        Clear();
        for (int count = reader.Value<int>(); count > 0; count--)
        {
            int key = reader.Value<int>();
            this[key] = new(reader.Values<byte>() ?? [], reader.Value<int>(), reader.Value<bool>(), reader.Value<int>());
        }
    }
}
