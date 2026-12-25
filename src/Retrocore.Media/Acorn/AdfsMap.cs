// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Acorn;

/// <summary>
///  The free space map of an ADFS disk, its sectors 0 and 1.
/// </summary>
/// <remarks>
///  <para>
///   It is as the <em>Advanced Disc Filing System User Guide</em> (Acorn, 1985), "The free space map", has it: the first
///   sector of each run of free ones in sector 0 and its length in sector 1, three bytes each, with the count of the disk's
///   sectors, the disk's identifier, the boot option, and a checksum of each sector. The guide does not say how the
///   checksums are made. RISC OS Open's documentation of FileCore's old map does: the other 255 bytes are added, each time
///   with the carry of the last, and the images of 99 real disks agree.
///  </para>
/// </remarks>
internal static class AdfsMap
{
    /// <summary>
    ///  The sectors that it has.
    /// </summary>
    internal const int Sectors = 2;

    /// <summary>
    ///  The most runs that are written. There is room for 82, but the ADFS finds the map full at 80.
    /// </summary>
    internal const int MaximumRuns = 80;

    private const int SectorSize = AdfsDiskFormat.SectorSize;
    private const int RunSize = 3;
    private const int RunsInMap = 82;
    private const int CountAt = 252;
    private const int IdentifierAt = SectorSize + 251;
    private const int EndAt = SectorSize + 254;
    private const int ChecksumAt = 255;

    /// <summary>
    ///  Gets the free runs.
    /// </summary>
    /// <param name="map">The map's sectors.</param>
    /// <returns>Each one's first sector and length.</returns>
    internal static IReadOnlyList<(int Start, int Length)> Runs(ReadOnlySpan<byte> map)
    {
        List<(int, int)> runs = [];
        int end = Math.Min((int)map[EndAt], RunsInMap * RunSize);
        for (int at = 0; at + RunSize <= end; at += RunSize)
        {
            runs.Add((Three(map[at..]), Three(map[(SectorSize + at)..])));
        }

        return runs;
    }

    /// <summary>
    ///  Says what is wrong with a map, whose runs go up the disk and do not overlap.
    /// </summary>
    /// <param name="map">The map's sectors.</param>
    /// <returns>What is wrong, or null.</returns>
    internal static string? Problem(ReadOnlySpan<byte> map)
    {
        if (Checksum(map) != map[ChecksumAt] || Checksum(map[SectorSize..]) != map[SectorSize + ChecksumAt])
        {
            return "The free space map has a bad checksum, so what is free is not known.";
        }

        int sectors = AdfsDiskFormat.Sectors(map);
        long last = AdfsVolume.FirstFree;
        foreach ((int start, int length) in Runs(map))
        {
            if (start < last || (long)start + length > sectors)
            {
                return "The free space map is damaged: a free space in it is not where one can be.";
            }

            last = start + length;
        }

        return map[EndAt] % RunSize == 0 && map[EndAt] <= RunsInMap * RunSize ? null : "The free space map is damaged: its end is not where one can be.";
    }

    /// <summary>
    ///  Writes which sectors are free, and gives the disk another identifier, by which the ADFS tells that a disk is not as
    ///  it was.
    /// </summary>
    /// <param name="map">The map's sectors.</param>
    /// <param name="free">Whether each of the disk's sectors is free.</param>
    /// <exception cref="IOException">There are more runs than the map takes, and more than it had.</exception>
    internal static void Write(Span<byte> map, ReadOnlySpan<bool> free)
    {
        int before = Runs(map).Count;
        List<(int Start, int Length)> runs = [];
        for (int start = 0; start < free.Length;)
        {
            int length = 0;
            while (start + length < free.Length && free[start + length]) { length++; }
            if (length != 0) { runs.Add((start, length)); }
            start += length + 1;
        }

        if (runs.Count > Math.Max(before, MaximumRuns))
        {
            throw new IOException("The free space is in too many pieces for the disk's map. The machine's own *COMPACT joins them.");
        }

        map[..(RunsInMap * RunSize)].Clear();
        map.Slice(SectorSize, RunsInMap * RunSize).Clear();
        for (int index = 0; index < runs.Count; index++)
        {
            PutThree(map[(index * RunSize)..], runs[index].Start);
            PutThree(map[(SectorSize + (index * RunSize))..], runs[index].Length);
        }

        map[EndAt] = (byte)(runs.Count * RunSize);
        Span<byte> identifier = map[IdentifierAt..];
        BinaryPrimitives.WriteUInt16LittleEndian(identifier, (ushort)(BinaryPrimitives.ReadUInt16LittleEndian(identifier) + 1));
        Seal(map);
    }

    /// <summary>
    ///  Makes the map of an empty disk.
    /// </summary>
    /// <param name="map">Where its sectors go.</param>
    /// <param name="sectors">How many sectors the disk has.</param>
    internal static void Format(Span<byte> map, int sectors)
    {
        map.Clear();
        PutThree(map[CountAt..], sectors);
        PutThree(map, AdfsVolume.FirstFree);
        PutThree(map[SectorSize..], sectors - AdfsVolume.FirstFree);
        map[EndAt] = RunSize;
        BinaryPrimitives.WriteUInt16LittleEndian(map[IdentifierAt..], (ushort)Random.Shared.Next(ushort.MaxValue + 1));
        Seal(map);
    }

    /// <summary>
    ///  Reads three bytes, the lowest first.
    /// </summary>
    /// <param name="bytes">Where they are.</param>
    /// <returns>The number.</returns>
    internal static int Three(ReadOnlySpan<byte> bytes) => bytes[0] | (bytes[1] << 8) | (bytes[2] << 16);

    /// <summary>
    ///  Writes a number in three bytes, the lowest first.
    /// </summary>
    /// <param name="bytes">Where they go.</param>
    /// <param name="value">The number.</param>
    internal static void PutThree(Span<byte> bytes, int value)
    {
        BinaryPrimitives.WriteUInt16LittleEndian(bytes, (ushort)value);
        bytes[2] = (byte)(value >> 16);
    }

    private static void Seal(Span<byte> map)
    {
        map[ChecksumAt] = Checksum(map);
        map[SectorSize + ChecksumAt] = Checksum(map[SectorSize..]);
    }

    // From the last byte before the checksum down to the first.
    private static byte Checksum(ReadOnlySpan<byte> sector)
    {
        int sum = 0;
        int carry = 0;
        for (int index = ChecksumAt - 1; index >= 0; index--)
        {
            sum += sector[index] + carry;
            carry = sum >> 8;
            sum &= 0xFF;
        }

        return (byte)sum;
    }
}
