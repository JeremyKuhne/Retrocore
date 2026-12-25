// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media.Trs80;

// Making an OS-9 disk and changing its files.
internal sealed partial class Os9Disk
{
    // A file's attributes: its owner reads and writes it and others read it, and a program's say that it runs too.
    private const byte PublicWrites = 0x10;
    private const byte DataAttributes = 0x0B;
    private const byte ProgramAttributes = 0x2F;
    private const byte DirectoryAttributes = 0xBF;
    private const byte DiskAttributes = 0xFF;

    private const int DirectorySectors = 8;
    private const int MostInSegment = ushort.MaxValue;

    // What the controller's format leaves in every sector's data.
    private const byte Filler = 0xE5;

    /// <summary>
    ///  Makes an empty disk, as <c>FORMAT</c> does.
    /// </summary>
    /// <param name="tracks">Its tracks.</param>
    /// <param name="sides">Its sides.</param>
    /// <param name="name">Its name.</param>
    /// <param name="now">The time to give it.</param>
    /// <param name="id">A number that tells it from other disks.</param>
    /// <returns>Its sectors, by number.</returns>
    internal static byte[] Create(int tracks, int sides, string name, DateTime now, ushort id)
    {
        const int TrackSectors = 18;
        const byte DoubleDensity = 2;
        const byte EightyTracks = 4;
        int count = tracks * sides * TrackSectors;
        byte[] sectors = new byte[count * SectorSize];
        sectors.AsSpan().Fill(Filler);

        int mapBytes = (count + 7) / 8;
        int root = 1 + SectorsFor(mapBytes);
        int end = root + DirectorySectors;
        Span<byte> own = sectors.AsSpan(0, end * SectorSize);
        own.Clear();

        SetTriple(own, count);
        own[3] = TrackSectors;
        BinaryPrimitives.WriteUInt16BigEndian(own[MapBytesPlace..], (ushort)mapBytes);
        own[ClusterPlace + 1] = 1;
        SetTriple(own[RootPlace..], root);
        own[AttributesPlace] = DiskAttributes;
        BinaryPrimitives.WriteUInt16BigEndian(own[IdPlace..], id);
        own[FormatPlace] = (byte)(DoubleDensity | (sides - 1) | (tracks > 40 ? EightyTracks : 0));
        own[TrackPlace + 1] = TrackSectors;
        SetDate(own[CreatedPlace..], now);
        SetText(own.Slice(NamePlace, LongestDiskName), name);

        // The drive's, as FORMAT copies them: a disk, its step rate, a 5-inch drive, its density, its tracks and sides, the sectors
        // on a track, how they are interleaved, and the fewest that a file grows by.
        ReadOnlySpan<byte> options =
        [
            1, 0, 0, 0x20, (byte)(tracks > 40 ? 3 : 1), 0, (byte)tracks, (byte)sides, 0, 0, TrackSectors, 0, TrackSectors, 3, DirectorySectors
        ];

        options.CopyTo(own[OptionsPlace..]);

        // What the map has past the disk's end is in use.
        Span<byte> map = own[SectorSize..(root * SectorSize)];
        for (int sector = 0; sector < map.Length * 8; sector++)
        {
            if (sector < end || sector >= count) { map[sector / 8] |= (byte)(0x80 >> (sector % 8)); }
        }

        Span<byte> descriptor = own.Slice(root * SectorSize, SectorSize);
        descriptor[0] = DirectoryAttributes;
        SetDate(descriptor[ModifiedPlace..], now);
        descriptor[LinksPlace] = 2;
        SetTriple(descriptor[SegmentsPlace..], root + 1);
        descriptor[SegmentsPlace + 4] = DirectorySectors - 1;
        StartDirectory(own[((root + 1) * SectorSize)..], descriptor, parent: root, own: root);
        return sectors;
    }

    /// <summary>
    ///  Gets whether a file's contents start as an OS-9 module does, such as a program.
    /// </summary>
    /// <param name="contents">The contents.</param>
    /// <returns>Whether they do.</returns>
    internal static bool IsModule(ReadOnlySpan<byte> contents) => contents.StartsWith((ReadOnlySpan<byte>)[0x87, 0xCD]);

    /// <summary>
    ///  Writes a file.
    /// </summary>
    /// <param name="parent">The descriptor of the directory it goes in.</param>
    /// <param name="name">Its name.</param>
    /// <param name="bytes">Its contents.</param>
    /// <param name="isLocked">Whether nobody may write it.</param>
    /// <param name="replaced">The file that it takes the place, name and attributes of, or null for none.</param>
    /// <param name="now">The time to give it.</param>
    /// <param name="isBad">Whether a sector cannot be used.</param>
    /// <exception cref="IOException">It does not fit. The disk is then not one to keep.</exception>
    internal void Write(
        int parent,
        string name,
        ReadOnlySpan<byte> bytes,
        bool isLocked,
        Os9File? replaced,
        DateTime now,
        Func<int, bool> isBad)
    {
        // OS-9 calls the file that the disk starts from OS9Boot, though another entry can have it too.
        bool isBoot = replaced is not null
            && IsBoot(replaced)
            && (!OthersBoot(replaced) || replaced.Name.Equals("OS9Boot", StringComparison.OrdinalIgnoreCase));

        // An entry whose descriptor is not on the disk has nothing to keep but its name.
        byte[] was = replaced is null or { Descriptor: 0 } ? [] : Sector(replaced.Descriptor).ToArray();
        if (replaced is not null) { Free(replaced); }

        List<(int Start, int Count)> runs = Allocate(1 + SectorsFor(bytes.Length), replaced, isBad);
        int own = runs[0].Start;
        runs[0] = (own + 1, runs[0].Count - 1);
        if (runs[0].Count == 0) { runs.RemoveAt(0); }

        Span<byte> descriptor = Clear(own);
        if (was.Length == 0)
        {
            descriptor[0] = IsModule(bytes) ? ProgramAttributes : DataAttributes;
            SetDate(descriptor[FileCreatedPlace..], now, withTime: false);
        }
        else
        {
            was.AsSpan(0, SegmentsPlace).CopyTo(descriptor);
        }

        if (isLocked) { descriptor[0] &= unchecked((byte)~(OwnerWrites | PublicWrites)); }
        descriptor[LinksPlace] = 1;
        SetDate(descriptor[ModifiedPlace..], now);
        BinaryPrimitives.WriteUInt32BigEndian(descriptor[LengthPlace..], (uint)bytes.Length);
        SetSegments(descriptor, runs);

        int at = 0;
        foreach (int sector in runs.SelectMany(run => Enumerable.Range(run.Start, run.Count)))
        {
            bytes[at..Math.Min(bytes.Length, at + SectorSize)].CopyTo(Clear(sector));
            at += SectorSize;
        }

        if (isBoot) { SetBoot(runs, bytes.Length); }
        if (replaced is null) { AddEntry(parent, name, own, isBad); }
        else { SetTriple(Entry(replaced)[LongestName..], own); }

        SetDate(Raw(parent)[ModifiedPlace..], now);
    }

    /// <summary>
    ///  Makes an empty directory.
    /// </summary>
    /// <param name="parent">The descriptor of the directory it goes in.</param>
    /// <param name="name">Its name.</param>
    /// <param name="now">The time to give it.</param>
    /// <param name="isBad">Whether a sector cannot be used.</param>
    /// <exception cref="IOException">It does not fit. The disk is then not one to keep.</exception>
    internal void MakeDirectory(int parent, string name, DateTime now, Func<int, bool> isBad)
    {
        // A nearly full disk's has only what there is.
        int most = FreeClusters(replaced: null, isBad).Count * Shape.Cluster;
        List<(int Start, int Count)> runs = Allocate(Math.Clamp(most, 2, 1 + DirectorySectors), replaced: null, isBad);
        int own = runs[0].Start;
        runs[0] = (own + 1, runs[0].Count - 1);
        if (runs[0].Count == 0) { runs.RemoveAt(0); }

        foreach (int sector in runs.SelectMany(run => Enumerable.Range(run.Start, run.Count))) { Clear(sector); }
        Span<byte> descriptor = Clear(own);
        descriptor[0] = DirectoryAttributes;
        descriptor[LinksPlace] = 1;
        SetDate(descriptor[ModifiedPlace..], now);
        SetDate(descriptor[FileCreatedPlace..], now, withTime: false);
        SetSegments(descriptor, runs);
        StartDirectory(Raw(runs[0].Start), descriptor, parent, own);
        AddEntry(parent, name, own, isBad);
        SetDate(Raw(parent)[ModifiedPlace..], now);
    }

    /// <summary>
    ///  Deletes a file, or an empty directory: its entry's first byte is 0, its descriptor has no links, and its sectors are
    ///  free, but for what another entry or file has too.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   OS-9 leaves the link and takes the length and the sectors out of the descriptor instead. Nothing reads one that no
    ///   entry has, and with those in it <see cref="Recover"/> can bring the file back.
    ///  </para>
    /// </remarks>
    /// <param name="file">The file.</param>
    /// <param name="now">The time to give its directory.</param>
    internal void Delete(Os9File file, DateTime now)
    {
        // The disk would start from whatever is there next, unless another entry has the file or its sectors too.
        if (IsBoot(file) && !OthersBoot(file)) { _sectors.AsSpan(BootPlace, 5).Clear(); }

        Free(file);
        if (file.Descriptor != 0 && !Others(file).Contains(file.Descriptor)) { Raw(file.Descriptor)[LinksPlace] = 0; }
        Entry(file)[0] = 0;
        SetDate(Raw(file.Parent)[ModifiedPlace..], now);
    }

    /// <summary>
    ///  Renames a file or a directory.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">Its new name.</param>
    /// <param name="now">The time to give its directory.</param>
    internal void Rename(Os9File file, string name, DateTime now)
    {
        SetText(Entry(file)[..LongestName], name);
        SetDate(Raw(file.Parent)[ModifiedPlace..], now);
    }

    /// <summary>
    ///  Says whether a file may be written.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="isLocked">Whether nobody may, or else its owner may.</param>
    internal void SetLocked(Os9File file, bool isLocked)
    {
        ref byte attributes = ref Raw(file.Descriptor)[0];
        attributes = (byte)(isLocked ? attributes & ~(OwnerWrites | PublicWrites) : attributes | OwnerWrites);
    }

    /// <summary>
    ///  Brings a deleted file back.
    /// </summary>
    /// <param name="file">The file, as <see cref="DeletedFiles"/> gives it.</param>
    /// <param name="name">The name to give it.</param>
    internal void Recover(Os9File file, string name)
    {
        Mark(SectorsOf(file), free: false);
        Raw(file.Descriptor)[LinksPlace] = 1;
        SetText(Entry(file)[..LongestName], name);
    }

    /// <summary>
    ///  Says in the map whether sectors' clusters are free.
    /// </summary>
    /// <param name="sectors">The sectors.</param>
    /// <param name="free">Whether they are.</param>
    internal void Mark(IEnumerable<int> sectors, bool free)
    {
        foreach (int sector in sectors)
        {
            int cluster = sector / Shape.Cluster;
            ref byte map = ref _sectors[SectorSize + (cluster / 8)];
            int mask = 0x80 >> (cluster % 8);
            map = (byte)(free ? map & ~mask : map | mask);
        }
    }

    // Whether two are one entry of one directory.
    private static bool IsSame(Os9File one, Os9File other) => one.Parent == other.Parent && one.Entry == other.Entry;

    private static void SetTriple(Span<byte> bytes, int value) =>
        (bytes[0], bytes[1], bytes[2]) = ((byte)(value >> 16), (byte)(value >> 8), (byte)value);

    // A year is one byte, from 1900.
    private static void SetDate(Span<byte> bytes, DateTime date, bool withTime = true)
    {
        (bytes[0], bytes[1], bytes[2]) = ((byte)Math.Clamp(date.Year - 1900, 0, byte.MaxValue), (byte)date.Month, (byte)date.Day);
        if (withTime) { (bytes[3], bytes[4]) = ((byte)date.Hour, (byte)date.Minute); }
    }

    private static void SetText(Span<byte> bytes, string text)
    {
        bytes.Clear();
        Encoding.ASCII.GetBytes(text).CopyTo(bytes);
        bytes[text.Length - 1] |= LastCharacter;
    }

    private static void SetSegments(Span<byte> descriptor, List<(int Start, int Count)> segments)
    {
        if (segments.Count > MostSegments)
        {
            throw new IOException($"The disk's free sectors are in too many pieces: a file can have {MostSegments}.");
        }

        Span<byte> places = descriptor[SegmentsPlace..];
        places.Clear();
        foreach ((int start, int count) in segments)
        {
            SetTriple(places, start);
            BinaryPrimitives.WriteUInt16BigEndian(places[3..], (ushort)count);
            places = places[SegmentSize..];
        }
    }

    // Puts a directory's first two entries in it: the one above it, and itself.
    private static void StartDirectory(Span<byte> entries, Span<byte> descriptor, int parent, int own)
    {
        SetText(entries[..LongestName], "..");
        SetTriple(entries[LongestName..], parent);
        SetText(entries.Slice(EntrySize, LongestName), ".");
        SetTriple(entries[(EntrySize + LongestName)..], own);
        BinaryPrimitives.WriteUInt32BigEndian(descriptor[LengthPlace..], 2 * EntrySize);
    }

    private Span<byte> Raw(int sector) => _sectors.AsSpan(sector * SectorSize, SectorSize);

    private Span<byte> Clear(int sector)
    {
        Span<byte> bytes = Raw(sector);
        bytes.Clear();
        return bytes;
    }

    // Whether the disk starts from a file.
    private bool IsBoot(Os9File file) => file.Segments is [(int start, _), ..] && start == Triple(Sector(0)[BootPlace..]);

    private bool OthersBoot(Os9File file) => Files.Any(other => IsBoot(other) && !IsSame(other, file));

    private void SetBoot(List<(int Start, int Count)> runs, int length)
    {
        if (runs.Count != 1 || length > ushort.MaxValue)
        {
            throw new IOException("The disk starts from this file, which has to be in one piece and shorter than 64K, and there is no such place for it.");
        }

        SetTriple(_sectors.AsSpan(BootPlace), runs[0].Start);
        BinaryPrimitives.WriteUInt16BigEndian(_sectors.AsSpan(BootLengthPlace), (ushort)length);
    }

    private Span<byte> Entry(Os9File file) => Entry(File("", "", parent: 0, entry: 0, file.Parent), file.Entry);

    private Span<byte> Entry(Os9File directory, int index)
    {
        (int sector, int place) = Math.DivRem(index * EntrySize, SectorSize);
        foreach ((int start, int count) in directory.Segments)
        {
            if (sector < count) { return _sectors.AsSpan(((start + sector) * SectorSize) + place, EntrySize); }
            sector -= count;
        }

        throw new InvalidDataException("The directory has no such entry.");
    }

    // Puts a file in a directory: in the first free entry, or a new one after the last.
    private void AddEntry(int parent, string name, int descriptor, Func<int, bool> isBad)
    {
        Os9File directory = File("", "", parent: 0, entry: 0, parent);
        int count = (int)(directory.Length / EntrySize);
        int index = 0;
        while (index < count && Entry(directory, index)[0] != 0) { index++; }
        if (index == count)
        {
            if (count * EntrySize >= directory.Segments.Sum(segment => segment.Count) * SectorSize)
            {
                Grow(directory, isBad);
                directory = File("", "", parent: 0, entry: 0, parent);
            }

            BinaryPrimitives.WriteUInt32BigEndian(Raw(parent)[LengthPlace..], (uint)((count + 1) * EntrySize));
        }

        Span<byte> entry = Entry(directory, index);
        SetText(entry[..LongestName], name);
        SetTriple(entry[LongestName..], descriptor);
    }

    private void Grow(Os9File directory, Func<int, bool> isBad)
    {
        int most = FreeClusters(replaced: null, isBad).Count * Shape.Cluster;
        List<(int Start, int Count)> segments = [.. directory.Segments];
        foreach ((int start, int count) in Allocate(Math.Clamp(most, 1, DirectorySectors), replaced: null, isBad))
        {
            for (int sector = start; sector < start + count; sector++) { Clear(sector); }
            if (segments is [.., (int last, int length)] && last + length == start && length + count <= MostInSegment)
            {
                segments[^1] = (last, length + count);
            }
            else
            {
                segments.Add((start, count));
            }
        }

        SetSegments(Raw(directory.Descriptor), segments);
    }

    private void Free(Os9File file)
    {
        HashSet<int> others = Others(file);
        Mark(SectorsOf(file).Where(sector => !others.Contains(sector) && !IsSystem(sector)), free: true);
    }

    // What the other files have. A disk's own files are as they were when it was read.
    private HashSet<int> Others(Os9File? file) =>
    [
        .. SectorsOf(Root),
        .. Files.Where(other => file is null || !IsSame(other, file)).Where(other => other.Descriptor != 0).SelectMany(SectorsOf)
    ];

    private List<int> FreeClusters(Os9File? replaced, Func<int, bool> isBad)
    {
        HashSet<int> others = Others(replaced);
        return
        [
            .. from cluster in Enumerable.Range(0, Shape.Sectors / Shape.Cluster)
               where !IsUsed(cluster)
               let own = Enumerable.Range(cluster * Shape.Cluster, Shape.Cluster)
               where !own.Any(sector => sector < Shape.Root || others.Contains(sector) || isBad(sector))
               select cluster
        ];
    }

    // Takes the first run of clusters that all the sectors fit in, or as many as they need from the longest down. What is left of the last
    // cluster stays with it.
    private List<(int Start, int Count)> Allocate(int count, Os9File? replaced, Func<int, bool> isBad)
    {
        List<int> free = FreeClusters(replaced, isBad);
        if (free.Count * (long)Shape.Cluster < count)
        {
            throw new IOException($"The disk is full: this needs {count:N0} sectors, and {free.Count * (long)Shape.Cluster:N0} are free.");
        }

        List<(int Start, int Count)> runs = [];
        foreach (int cluster in free)
        {
            if (runs is [.., (int start, int length)] && start + length == cluster * Shape.Cluster)
            {
                runs[^1] = (start, length + Shape.Cluster);
            }
            else
            {
                runs.Add((cluster * Shape.Cluster, Shape.Cluster));
            }
        }

        int whole = runs.FindIndex(run => run.Count >= count);
        runs = whole < 0 ? [.. runs.OrderByDescending(run => run.Count)] : [runs[whole]];
        List<(int Start, int Count)> taken = [];
        foreach ((int start, int length) in runs)
        {
            for (int at = 0; at < length && count > 0;)
            {
                int part = Math.Min(count, Math.Min(length - at, MostInSegment));
                taken.Add((start + at, part));
                at += part;
                count -= part;
            }
        }

        Mark(taken.SelectMany(run => Enumerable.Range(run.Start, run.Count)), free: false);
        return taken;
    }
}
