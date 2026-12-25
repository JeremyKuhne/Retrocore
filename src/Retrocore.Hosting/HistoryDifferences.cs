// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Floppy;
using System.Buffers.Binary;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  What changed between two snapshots of one medium, by the snapshot's own unit: the tracks of a WOZ2, MOOF, DMK or STX, the
///  blocks of a 2MG, and the bytes of any other, such as a tape's.
/// </summary>
/// <remarks>
///  <para>
///   The snapshots are compared as their lossless images lay the medium out, so a track or block is changed when its
///   bytes are, without decoding its sectors; a lock that changed is told on its own.
///  </para>
/// </remarks>
internal static class HistoryDifferences
{
    // How many runs a summary names before it says how many more.
    private const int SummaryRuns = 4;

    // How many lines a comparison lists before it says how many more.
    private const int MostLines = 500;

    /// <summary>
    ///  Compares two snapshots of one kind.
    /// </summary>
    /// <param name="kind">The snapshots' kind, such as <c>woz2</c>.</param>
    /// <param name="older">The older snapshot's image.</param>
    /// <param name="newer">The newer snapshot's image.</param>
    /// <returns>What changed.</returns>
    internal static HistoryComparison Compare(string kind, ReadOnlySpan<byte> older, ReadOnlySpan<byte> newer)
    {
        try
        {
            switch (kind)
            {
                case WozDisk.SnapshotKind:
                    if (Woz(older) is { } first && Woz(newer) is { } second)
                    {
                        // A track's bits are mapped to the quarter tracks around it, 4n-1 to 4n+1, and a half track's to
                        // 4n+2, so a changed quarter is named by the track or half track it reads as.
                        List<string> changed = [];
                        for (int quarter = 0; quarter < 160; quarter++)
                        {
                            if (Track(older, first, quarter).SequenceEqual(Track(newer, second, quarter)))
                            {
                                continue;
                            }

                            string name = TrackName(quarter);
                            if (!changed.Contains(name))
                            {
                                changed.Add(name);
                            }
                        }

                        return new("track", changed.Count, changed, first.Locked != second.Locked);
                    }

                    break;
                case RecordedDisk35.WozSnapshotKind or RecordedDisk35.MoofSnapshotKind:
                    RecordedDisk35 before = RecordedDisk35.Load(older, writable: true);
                    RecordedDisk35 after = RecordedDisk35.Load(newer, writable: true);
                    List<string> differ = [];
                    for (int place = 0; place < DiskCopyImage.Tracks * 2; place++)
                    {
                        RecordedTrack35? then = after.Track(place / 2, place % 2);
                        bool isSame = before.Track(place / 2, place % 2)?.Matches(then) ?? then is null;
                        if (isSame) { continue; }
                        differ.Add(after.Sides == 1 ? $"{place / 2}" : $"{place / 2} side {place % 2}");
                    }

                    return new("track", differ.Count, differ, before.IsWriteProtected != after.IsWriteProtected);
                case TwoImgContainer.SnapshotKind when TwoImgContainer.IsTwoImg(older) && TwoImgContainer.IsTwoImg(newer):
                    TwoImgContainer.Read(older, out ReadOnlySpan<byte> oldBlocks, out bool oldLocked);
                    TwoImgContainer.Read(newer, out ReadOnlySpan<byte> newBlocks, out bool newLocked);
                    List<int> blocks = Units(oldBlocks, newBlocks, 0, 0, 512);
                    return new("block", blocks.Count, [.. blocks.Select(block => block.ToString(CultureInfo.InvariantCulture))], oldLocked != newLocked);
                case DmkFormat.SnapshotKind when older.Length >= 16 && newer.Length >= 16:
                    int length = BinaryPrimitives.ReadUInt16LittleEndian(newer[2..]);
                    if (length > 0 && length == BinaryPrimitives.ReadUInt16LittleEndian(older[2..]))
                    {
                        int sides = (newer[4] & 0x10) != 0 ? 1 : 2;
                        List<int> tracks = Units(older, newer, 16, 16, length);
                        List<string> names = [.. tracks.Select(track => sides == 1
                            ? (track).ToString(CultureInfo.InvariantCulture)
                            : $"{track / 2} side {track % 2}")];

                        return new("track", tracks.Count, names, older[0] != newer[0]);
                    }

                    break;
                case StxFormat.SnapshotKind when StxFormat.IsStx(older) && StxFormat.IsStx(newer):
                    Dictionary<(int Cylinder, int Side), List<byte>> was = StxTracks(older);
                    Dictionary<(int Cylinder, int Side), List<byte>> now = StxTracks(newer);
                    List<string> places = [];
                    foreach ((int Cylinder, int Side) place in was.Keys.Union(now.Keys).Order())
                    {
                        List<byte> oldTrack = was.GetValueOrDefault(place, []);
                        List<byte> newTrack = now.GetValueOrDefault(place, []);
                        if (!oldTrack.SequenceEqual(newTrack)) { places.Add($"{place.Cylinder} side {place.Side}"); }
                    }

                    return new("track", places.Count, places, Lock: false);
            }
        }
        catch (InvalidDataException)
        {
            // Read as bytes below.
        }

        List<(int First, int Last)> runs = [];
        int count = 0;
        int end = Math.Max(older.Length, newer.Length);
        for (int offset = 0; offset < end; offset++)
        {
            bool same = offset < older.Length && offset < newer.Length && older[offset] == newer[offset];
            if (same) { continue; }
            count++;
            if (runs.Count > 0 && runs[^1].Last == offset - 1) { runs[^1] = (runs[^1].First, offset); }
            else { runs.Add((offset, offset)); }
        }

        return new("byte", count, [.. runs.Select(run => run.First == run.Last ? $"{run.First}" : $"{run.First}-{run.Last}")], Lock: false);
    }

    /// <summary>
    ///  Sums a comparison up as the protocol gives a version's differences.
    /// </summary>
    /// <param name="comparison">The comparison.</param>
    /// <returns><c>{ unit, count, summary }</c>, with <c>lock</c> when the lock changed.</returns>
    internal static JsonObject Summary(HistoryComparison comparison)
    {
        string noun = comparison.Unit;
        string named = comparison.Changed.Count == 0 ? ""
            : $"{noun}{(comparison.Changed.Count == 1 && comparison.Unit != "byte" ? "" : "s")} {Runs(comparison.Changed)}";

        if (comparison.Unit == "byte" && comparison.Changed.Count != 0) { named = $"bytes {Runs(comparison.Changed)}"; }
        JsonObject json = new() { ["unit"] = comparison.Unit, ["count"] = comparison.Count, ["summary"] = named };
        if (comparison.Lock) { json["lock"] = true; }
        return json;
    }

    /// <summary>
    ///  Writes a comparison as the read-only document Compare opens.
    /// </summary>
    /// <param name="title">Its first line, such as <c>work.woz: 10:31 (saved) against now (not saved)</c>.</param>
    /// <param name="comparison">The comparison.</param>
    /// <returns>The document's text.</returns>
    internal static string Document(string title, HistoryComparison comparison)
    {
        List<string> lines = [title, ""];
        if (comparison.Count == 0 && !comparison.Lock)
        {
            lines.Add("They are the same.");
        }
        else
        {
            string noun = char.ToUpperInvariant(comparison.Unit[0]) + comparison.Unit[1..];
            foreach (string unit in comparison.Changed.Take(MostLines))
            {
                string where = comparison.Unit == "byte" ? $"Bytes {unit}" : $"{noun} {unit}";
                lines.Add($"{where,-28}changed");
            }

            if (comparison.Changed.Count > MostLines) { lines.Add($"and {comparison.Changed.Count - MostLines} more"); }
            if (comparison.Lock) { lines.Add("The lock changed."); }
        }

        return string.Join(Environment.NewLine, lines) + Environment.NewLine;
    }

    // Each unit of a size from a start whose bytes differ, a unit one side lacks counting as changed.
    private static List<int> Units(ReadOnlySpan<byte> older, ReadOnlySpan<byte> newer, int oldStart, int newStart, int size)
    {
        int units = Math.Max(older.Length - oldStart, newer.Length - newStart) / size;
        List<int> changed = [];
        for (int unit = 0; unit < units; unit++)
        {
            if (!Unit(older, oldStart + (unit * size), size).SequenceEqual(Unit(newer, newStart + (unit * size), size)))
            {
                changed.Add(unit);
            }
        }

        return changed;
    }

    // Each track's bytes in a protected disk's snapshot: its STX record, and what the snapshot has of it that no STX does.
    private static Dictionary<(int Cylinder, int Side), List<byte>> StxTracks(ReadOnlySpan<byte> snapshot)
    {
        Dictionary<(int Cylinder, int Side), List<byte>> tracks = [];
        foreach (((int Cylinder, int Side) place, Range record) in StxFormat.Records(snapshot))
        {
            tracks[place] = [.. snapshot[record]];
        }

        foreach ((int cylinder, int side, Range record) in StxFormat.SnapshotRecords(snapshot))
        {
            if (!tracks.TryGetValue((cylinder, side), out List<byte>? track)) { tracks[(cylinder, side)] = track = []; }
            track.AddRange(snapshot[record]);
        }

        return tracks;
    }

    private static ReadOnlySpan<byte> Unit(ReadOnlySpan<byte> image, int offset, int size) =>
        offset >= image.Length ? [] : image.Slice(offset, Math.Min(size, image.Length - offset));

    // The track a quarter track reads as: 17 for quarters 67 to 69, 17.5 for quarter 70, and 39 for 159, the last.
    private static string TrackName(int quarter) => quarter % 4 == 2
        ? (quarter / 4.0).ToString("0.#", CultureInfo.InvariantCulture)
        : Math.Min((quarter + 1) / 4, 39).ToString(CultureInfo.InvariantCulture);

    // Where a WOZ2 keeps its lock, its track map and its track descriptors.
    private static (bool Locked, int Map, int Tracks)? Woz(ReadOnlySpan<byte> image)
    {
        if (image.Length < 12 || image[0] != (byte)'W' || image[1] != (byte)'O' || image[2] != (byte)'Z' || image[3] != (byte)'2')
        {
            return null;
        }

        int info = -1, map = -1, tracks = -1;
        for (int offset = 12; offset + 8 <= image.Length;)
        {
            uint id = BinaryPrimitives.ReadUInt32LittleEndian(image[offset..]);
            uint length = BinaryPrimitives.ReadUInt32LittleEndian(image[(offset + 4)..]);
            if (length > image.Length - offset - 8) { return null; }
            switch (id)
            {
                case 0x4F464E49: info = offset + 8; break;
                case 0x50414D54: map = offset + 8; break;
                case 0x534B5254: tracks = offset + 8; break;
            }

            offset += 8 + (int)length;
        }

        return info < 0 || map < 0 || tracks < 0 || map + 160 > image.Length || tracks + (160 * 8) > image.Length
            ? null
            : (image[info + 2] != 0, map, tracks);
    }

    // A quarter track's bits and their count, or nothing for one the map leaves empty.
    private static ReadOnlySpan<byte> Track(ReadOnlySpan<byte> image, (bool Locked, int Map, int Tracks) woz, int quarter)
    {
        int index = image[woz.Map + quarter];
        if (index >= 160) { return []; }
        int descriptor = woz.Tracks + (index * 8);
        int start = BinaryPrimitives.ReadUInt16LittleEndian(image[descriptor..]) * 512;
        int bytes = BinaryPrimitives.ReadUInt16LittleEndian(image[(descriptor + 2)..]) * 512;
        if (start + bytes > image.Length) { throw new InvalidDataException("A WOZ2 track lies past the image."); }

        // The descriptor's bit count is part of the track: the same bytes with another length are another track.
        return image.Slice(descriptor + 4, 4).ToArray().Concat(image.Slice(start, bytes).ToArray()).ToArray();
    }

    // Numbers as runs, such as 3, 17-18, 40 and 2 more; whole numbers in order run, others are named alone.
    private static string Runs(IReadOnlyList<string> units)
    {
        List<(string First, string Last, int? End)> runs = [];
        foreach (string unit in units)
        {
            int? number = int.TryParse(unit, NumberStyles.None, CultureInfo.InvariantCulture, out int whole) ? whole : null;
            if (number is { } value && runs.Count > 0 && runs[^1].End == value - 1)
            {
                runs[^1] = (runs[^1].First, unit, value);
            }
            else if (unit.Contains('-', StringComparison.Ordinal) || number is null)
            {
                runs.Add((unit, unit, null));
            }
            else
            {
                runs.Add((unit, unit, number));
            }
        }

        string named = string.Join(", ", runs.Take(SummaryRuns).Select(run => run.First == run.Last ? run.First : $"{run.First}-{run.Last}"));
        return runs.Count > SummaryRuns ? $"{named} and {runs.Count - SummaryRuns} more" : named;
    }
}
