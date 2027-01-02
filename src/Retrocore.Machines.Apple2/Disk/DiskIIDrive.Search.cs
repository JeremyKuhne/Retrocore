// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

internal sealed partial class DiskIIDrive
{
    // D5 AA 96, which starts the address field of a 16-sector disk, and nowhere else on one.
    private const uint AddressMark = 0xD5AA96;

    // After the mark: the volume, track, sector and checksum, each as two nibbles, in 4-and-4.
    private const int AddressBits = 64;

    // Room before the mark for the read electronics to find the nibbles in the self-sync gap: five 10-bit
    // nibbles do it, and this is eight.
    private const int SyncBits = 80;

    /// <summary>
    ///  Turns the disk at once to where a sector's address field is about to come under the head, as it would in up to
    ///  a turn of the disk.
    /// </summary>
    /// <param name="sector">The number in the address field.</param>
    /// <returns>Whether the disk turned: the track has the field, and it wasn't about to come anyway.</returns>
    internal bool TurnTo(int sector)
    {
        if (Media?.Track(QuarterTrack) is not { } track || FindAddress(track, sector) is not { } mark) { return false; }
        int count = track.BitCount;
        int ahead = (mark - BitPosition + count) % count;
        if (ahead <= SyncBits) { return false; }
        BitPosition = (mark - SyncBits + count) % count;
        return true;
    }

    private static int? FindAddress(DiskTrack track, int sector)
    {
        int count = track.BitCount;
        if (count <= AddressBits + SyncBits) { return null; }
        uint window = 0;
        for (int i = 0; i < count + 23; i++)
        {
            window = ((window << 1) | Bit(i)) & 0xFFFFFF;
            if (i < 23 || window != AddressMark) { continue; }
            ulong field = 0;
            for (int bit = 1; bit <= AddressBits; bit++) { field = (field << 1) | Bit(i + bit); }
            byte found = Decode(field >> 16);
            int checksum = Decode(field >> 48) ^ Decode(field >> 32) ^ found;
            if (found == sector && checksum == Decode(field)) { return i - 23; }
        }

        return null;

        uint Bit(int position) => track.ReadBit(position % count) ? 1u : 0;

        // The odd bits come first, each followed by a 1, and then the even bits.
        static byte Decode(ulong nibbles) => (byte)(((nibbles >> 7) | 1) & nibbles);
    }
}
