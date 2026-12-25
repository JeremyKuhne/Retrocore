// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Trs80;

/// <summary>
///  A disk in the file system of Microware's OS-9 for the 6809 (its Random Block File Manager), as the Color Computer
///  and the Dragon 64 have it, with directories in directories.
/// </summary>
/// <remarks>
///  <para>
///   A sector of 256 bytes is known by its number from the disk's first. Sector 0 identifies the disk: its size, the size of
///   the map of what is in use, which starts in sector 1, the sectors in each of the map's clusters, and where the root
///   directory is. Every file has a descriptor, a sector with its attributes, owner, dates, length, and up to 48 segments of
///   sectors that follow each other. A directory is a file of 32-byte entries: a name of up to 29 characters, the last with
///   its high bit set, and the sector of the file's descriptor. An entry whose first byte is 0 is free.
///  </para>
///  <para>
///   The layout is in chapter 5 of the <em>OS-9 Technical Reference</em> (Tandy, 1987). What it leaves out is as OS-9 Level
///   Two does it: a file's first segment follows its descriptor, in the same cluster when that has several sectors; a new
///   directory has eight sectors. OS-9 takes the length and segments out of a deleted file's descriptor, which this leaves.
///  </para>
/// </remarks>
internal sealed partial class Os9Disk
{
    /// <summary>
    ///  A sector's bytes.
    /// </summary>
    internal const int SectorSize = 256;

    /// <summary>
    ///  The longest name of a file.
    /// </summary>
    internal const int LongestName = 29;

    /// <summary>
    ///  The longest name of a disk.
    /// </summary>
    internal const int LongestDiskName = 32;

    /// <summary>
    ///  The attribute of a directory.
    /// </summary>
    internal const byte Directory = 0x80;

    /// <summary>
    ///  The attribute of a file that its owner may write.
    /// </summary>
    internal const byte OwnerWrites = 0x02;

    /// <summary>
    ///  The most directories that Retrocore follows into each other.
    /// </summary>
    internal const int DeepestDirectory = 32;

    // Sector 0, by the reference's names for its parts.
    private const int MapBytesPlace = 0x04;
    private const int ClusterPlace = 0x06;
    private const int RootPlace = 0x08;
    private const int AttributesPlace = 0x0D;
    private const int IdPlace = 0x0E;
    private const int FormatPlace = 0x10;
    private const int TrackPlace = 0x11;
    private const int BootPlace = 0x15;
    private const int BootLengthPlace = 0x18;
    private const int CreatedPlace = 0x1A;
    private const int NamePlace = 0x1F;
    private const int OptionsPlace = 0x3F;

    // A descriptor's parts.
    private const int OwnerPlace = 0x01;
    private const int ModifiedPlace = 0x03;
    private const int LinksPlace = 0x08;
    private const int LengthPlace = 0x09;
    private const int FileCreatedPlace = 0x0D;
    private const int SegmentsPlace = 0x10;
    private const int SegmentSize = 5;
    private const int MostSegments = 48;

    private const int EntrySize = 32;
    private const byte LastCharacter = 0x80;

    // How many times over the files can have the disk's sectors before the rest are not read.
    private const long MostListed = 4;

    // The Color Computer's track that Disk BASIC's DOS command loads, which starts with "OS".
    private const int BootTrack = 34;
    private const int BootTrackSectors = 18;

    private readonly byte[] _sectors;
    private readonly HashSet<int> _directories = [];
    private long _listed;

    private Os9Disk(byte[] sectors, Os9Shape shape)
    {
        _sectors = sectors;
        Shape = shape;
        List<Os9File> files = [];
        Os9File root = File("", "", parent: 0, entry: 0, shape.Root);
        Root = root;
        _directories.Add(root.Descriptor);
        List(root, depth: 1, files, []);
        Files = files;
        Boot = FindBoot();
    }

    /// <summary>
    ///  Gets the disk's shape, as its first sector gives it.
    /// </summary>
    internal Os9Shape Shape { get; }

    /// <summary>
    ///  Gets the disk's name.
    /// </summary>
    internal string Name => Text(Sector(0).Slice(NamePlace, LongestDiskName));

    /// <summary>
    ///  Gets the root directory.
    /// </summary>
    internal Os9File Root { get; }

    /// <summary>
    ///  Gets the files and directories, each directory before what is in it, as they were when the disk was read.
    /// </summary>
    internal IReadOnlyList<Os9File> Files { get; }

    /// <summary>
    ///  Gets the first sector of a disk's shape.
    /// </summary>
    /// <param name="first">The sector.</param>
    /// <returns>The shape, or null when it is not OS-9's.</returns>
    internal static Os9Shape? ShapeOf(ReadOnlySpan<byte> first)
    {
        if (first.Length != SectorSize) { return null; }
        int count = Triple(first);
        int mapBytes = BinaryPrimitives.ReadUInt16BigEndian(first[MapBytesPlace..]);
        int cluster = BinaryPrimitives.ReadUInt16BigEndian(first[ClusterPlace..]);
        int root = Triple(first[RootPlace..]);
        int track = BinaryPrimitives.ReadUInt16BigEndian(first[TrackPlace..]);
        if (cluster == 0 || (cluster & (cluster - 1)) != 0) { return null; }
        bool fits = mapBytes * 8L * cluster >= count && root > SectorsFor(mapBytes) && root < count;
        return fits ? new(count, cluster, mapBytes, root, track, (first[FormatPlace] & 1) + 1) : null;
    }

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="sectors">Its sectors, by number, all of them.</param>
    /// <returns>The disk, or null when it is not OS-9's.</returns>
    internal static Os9Disk? Read(ReadOnlySpan<byte> sectors)
    {
        Os9Shape? known = sectors.Length < SectorSize ? null : ShapeOf(sectors[..SectorSize]);
        if (known is not { } shape || sectors.Length != (long)shape.Sectors * SectorSize) { return null; }

        // The root's descriptor is a directory's, whose first entry is for the directory above it.
        ReadOnlySpan<byte> root = sectors.Slice(shape.Root * SectorSize, SectorSize);
        int data = Triple(root[SegmentsPlace..]);
        bool isRoot = (root[0] & Directory) != 0 && data > 0 && data < shape.Sectors;
        return isRoot && sectors.Slice(data * SectorSize, 2).SequenceEqual((ReadOnlySpan<byte>)[(byte)'.', '.' | LastCharacter])
            ? new(sectors.ToArray(), shape)
            : null;
    }

    /// <summary>
    ///  Reads a sector.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <returns>Its bytes.</returns>
    internal ReadOnlySpan<byte> Sector(int sector) => _sectors.AsSpan(sector * SectorSize, SectorSize);

    /// <summary>
    ///  Gets the disk's sectors as they are.
    /// </summary>
    /// <returns>The sectors, by number.</returns>
    internal byte[] ToSectors() => [.. _sectors];

    /// <summary>
    ///  Gets whether the map says that a sector's cluster is free.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <returns>Whether it does.</returns>
    internal bool IsFree(int sector) => !IsUsed(sector / Shape.Cluster);

    /// <summary>
    ///  Gets whether a sector is the disk's own: before the root directory, or its boot track.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsSystem(int sector) => sector < Shape.Root || (sector >= Boot.Start && sector < Boot.Start + Boot.Count);

    /// <summary>
    ///  Gets whether a sector is the map's.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsMap(int sector) => sector > 0 && sector <= SectorsFor(Shape.MapBytes);

    /// <summary>
    ///  Gets the sectors that a file has: its descriptor, its segments, and what is left of the clusters they are in.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The sectors, in order.</returns>
    internal IReadOnlyList<int> SectorsOf(Os9File file)
    {
        SortedSet<int> clusters = [file.Descriptor / Shape.Cluster];
        foreach ((int start, int count) in file.Segments)
        {
            int first = start / Shape.Cluster;
            int last = (start + count - 1) / Shape.Cluster;
            clusters.UnionWith(Enumerable.Range(first, last - first + 1));
        }

        return [.. clusters.SelectMany(cluster => Enumerable.Range(cluster * Shape.Cluster, Shape.Cluster)).Where(sector => sector < Shape.Sectors)];
    }

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="InvalidDataException">It is damaged.</exception>
    internal byte[] Contents(Os9File file)
    {
        if (file.Problem is { } problem) { throw new InvalidDataException(problem); }
        byte[] bytes = new byte[file.Length];
        int at = 0;
        foreach (int sector in file.Segments.SelectMany(segment => Enumerable.Range(segment.Start, segment.Count)))
        {
            if (at >= bytes.Length) { break; }
            Sector(sector)[..Math.Min(SectorSize, bytes.Length - at)].CopyTo(bytes.AsSpan(at));
            at += SectorSize;
        }

        return bytes;
    }

    /// <summary>
    ///  Gets the deleted files whose descriptors are still there, but not directories.
    /// </summary>
    /// <returns>The files, whose names have a question mark for the first character, which is gone.</returns>
    internal IReadOnlyList<Os9File> DeletedFiles()
    {
        List<Os9File> files = [];
        IEnumerable<Os9File> directories = Files.Prepend(Root).Where(file => file.IsDirectory && file.Problem is null);
        foreach (Os9File directory in directories)
        {
            byte[] entries = Contents(directory);
            for (int index = 0; (index + 1) * EntrySize <= entries.Length; index++)
            {
                ReadOnlySpan<byte> entry = entries.AsSpan(index * EntrySize, EntrySize);
                int descriptor = Triple(entry[LongestName..]);
                if (entry[0] != 0 || descriptor <= Shape.Root || descriptor >= Shape.Sectors) { continue; }

                // OS-9 empties a file's descriptor as it deletes it, so one that has a length was deleted by something else,
                // such as this class, which takes the last link away.
                string name = $"?{Text(entry[1..LongestName])}";
                Os9File file = File(name, Join(directory, name), directory.Descriptor, index, descriptor);
                int links = Sector(descriptor)[LinksPlace];
                bool isDeleted = links <= 1 && file.Length > 0 && !file.IsDirectory && file.Problem is null;
                if (isDeleted) { files.Add(file); }
            }
        }

        return files;
    }

    /// <summary>
    ///  Refuses a name that OS-9 does not take.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <exception cref="ArgumentException">It does not.</exception>
    internal static void CheckName(string name)
    {
        if (name.Length is 0 or > LongestName || !char.IsAsciiLetter(name[0]) || !name.All(IsNameCharacter))
        {
            throw new ArgumentException(
                $"'{name}' is not an OS-9 file name: 1 to {LongestName} letters, digits, periods and underscores, a letter first.",
                nameof(name));
        }
    }

    /// <summary>
    ///  Gets whether a file's name can have a character.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>Whether it can.</returns>
    internal static bool IsNameCharacter(char character) => char.IsAsciiLetterOrDigit(character) || character is '.' or '_';

    /// <summary>
    ///  Gets whether the files have so many of each other's sectors that some files' are left out, so that nothing on the
    ///  disk is safe to change.
    /// </summary>
    internal bool IsTangled { get; private set; }

    /// <summary>
    ///  Gets where the boot track is, and the rest of its clusters, when the disk has one and keeps it from files, or no
    ///  sectors.
    /// </summary>
    internal (int Start, int Count) Boot { get; }

    private static int SectorsFor(long bytes) => (int)((bytes + SectorSize - 1) / SectorSize);

    private static int Triple(ReadOnlySpan<byte> bytes) => (bytes[0] << 16) | (bytes[1] << 8) | bytes[2];

    private static string Join(Os9File directory, string name) => directory.Path.Length == 0 ? name : $"{directory.Path}/{name}";

    // A name, up to the character with its high bit set, or without one to the first zero or the end.
    private static string Text(ReadOnlySpan<byte> bytes)
    {
        int last = bytes.IndexOfAnyInRange(LastCharacter, byte.MaxValue);
        int zero = bytes.IndexOf((byte)0);
        int length = last >= 0 && (zero < 0 || last < zero) ? last + 1 : zero < 0 ? bytes.Length : zero;
        return string.Create(length, bytes, (text, from) =>
        {
            for (int index = 0; index < text.Length; index++)
            {
                char character = (char)(from[index] & 0x7F);
                text[index] = character is < ' ' or '/' or '\x7F' ? '?' : character;
            }
        });
    }

    private static DateTime? Date(ReadOnlySpan<byte> date)
    {
        (int year, int month, int day, int hour, int minute) = (date[0], date[1], date[2], date[3], date[4]);
        bool isDate = month is >= 1 and <= 12
            && day >= 1
            && day <= DateTime.DaysInMonth(1900 + year, month)
            && hour < 24
            && minute < 60;

        return isDate ? new(1900 + year, month, day, hour, minute, 0) : null;
    }

    // A file can have "OS" in the same place, so the track is the boot track only when no file has any of it.
    private (int Start, int Count) FindBoot()
    {
        int start = BootTrack * Shape.TrackSectors * Shape.Sides;
        int end = start + BootTrackSectors;
        bool hasTrack = Shape.TrackSectors == BootTrackSectors && end <= Shape.Sectors;
        if (!hasTrack || !Sector(start).StartsWith("OS"u8)) { return (0, 0); }

        // The map has the rest of its first and last clusters in use with it.
        start -= start % Shape.Cluster;
        end = Math.Min(Shape.Sectors, (end + Shape.Cluster - 1) / Shape.Cluster * Shape.Cluster);
        bool isBoot = !Enumerable.Range(start, end - start).Any(IsFree)
            && !Files.Where(file => file.Problem is null).Append(Root).SelectMany(SectorsOf).Any(sector => sector >= start && sector < end);

        return isBoot ? (start, end - start) : (0, 0);
    }

    private bool IsUsed(int cluster) => (_sectors[SectorSize + (cluster / 8)] >> (7 - (cluster % 8)) & 1) != 0;

    // Adds what is in a directory, and in the directories in it. One that is in itself, or in two others, is followed once.
    private void List(Os9File directory, int depth, List<Os9File> files, Dictionary<string, int> paths)
    {
        if (directory.Problem is not null) { return; }
        byte[] entries = Contents(directory);
        for (int index = 0; (index + 1) * EntrySize <= entries.Length; index++)
        {
            ReadOnlySpan<byte> entry = entries.AsSpan(index * EntrySize, EntrySize);
            string name = Text(entry[..LongestName]);
            if (entry[0] == 0 || name is "." or "..") { continue; }
            string path = Join(directory, name);
            string unique = path;
            while (!paths.TryAdd(unique, 1)) { unique = $"{path}#{++paths[path]}"; }
            Os9File file = File(name, unique, directory.Descriptor, index, Triple(entry[LongestName..]));
            if (file is { IsDirectory: true, Problem: null })
            {
                if (depth == DeepestDirectory)
                {
                    file = file with { Problem = $"Directories more than {DeepestDirectory} deep are not followed." };
                }
                else if (!_directories.Add(file.Descriptor))
                {
                    file = file with { Problem = "The directory is in another place on the disk too." };
                }
            }

            // Damaged entries can have the same sectors over and over, far more than there is memory for.
            _listed += file.Segments.Sum(segment => (long)segment.Count);
            if (_listed > MostListed * Shape.Sectors)
            {
                string problem = file.Problem ?? "The disk's files have far more sectors than it does.";
                file = file with { Problem = problem, Segments = [] };
                IsTangled = true;
            }

            files.Add(file);
            if (file is { IsDirectory: true, Problem: null }) { List(file, depth + 1, files, paths); }
        }
    }

    private Os9File File(string name, string path, int parent, int entry, int descriptor)
    {
        if (descriptor < Shape.Root || descriptor >= Shape.Sectors)
        {
            return new(name, path, parent, entry, Descriptor: 0, Attributes: 0, Length: 0, [], Modified: null, "Its descriptor is not on the disk.");
        }

        ReadOnlySpan<byte> bytes = Sector(descriptor);
        long length = BinaryPrimitives.ReadUInt32BigEndian(bytes[LengthPlace..]);
        List<(int Start, int Count)> segments = [];
        string? problem = null;
        long sectors = 0;
        for (int index = 0; index < MostSegments; index++)
        {
            ReadOnlySpan<byte> segment = bytes.Slice(SegmentsPlace + (index * SegmentSize), SegmentSize);
            (int start, int count) = (Triple(segment), BinaryPrimitives.ReadUInt16BigEndian(segment[3..]));
            if (count == 0) { break; }
            if (start < Shape.Root || start + count > Shape.Sectors)
            {
                problem = "Its descriptor gives sectors that the disk does not have.";
                break;
            }

            segments.Add((start, count));
            sectors += count;
        }

        if (sectors > Shape.Sectors)
        {
            // It has nothing that could be told from other files' sectors.
            segments = [];
            problem ??= "Its descriptor gives more sectors than the disk has.";
        }

        if (length > sectors * SectorSize)
        {
            problem ??= $"It has {sectors:N0} sectors, too few for its {length:N0} bytes.";
        }

        DateTime? modified = Date(bytes.Slice(ModifiedPlace, 5));
        return new(name, path, parent, entry, descriptor, bytes[0], length, segments, modified, problem);
    }
}
