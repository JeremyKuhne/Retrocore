// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media.Floppy;

/// <summary>
///  Builds an Atari ST disk that holds files: the sectors of a double-sided disk of 80 tracks of 9 sectors, 720 KB, as
///  the desktop's Format makes it, with the files in its root directory.
/// </summary>
/// <remarks>
///  <para>
///   The volume is as Atari's <em>GEMDOS Reference Manual</em>, "Volume Structure", and <em>A Hitchhiker's Guide to the
///   BIOS</em>, "Boot Sectors", describe it: a boot sector, two file allocation tables of 12-bit entries, the root
///   directory and clusters of two sectors. The boot sector's words don't add to <c>$1234</c>, so TOS doesn't run it.
///  </para>
/// </remarks>
public static class StFileDisk
{
    /// <summary>
    ///  The most files a disk holds, the root directory's entries.
    /// </summary>
    public const int MostFiles = 112;

    private const int TableSectors = 5;
    private const int Tables = 2;
    private const int EntryLength = 32;
    private const int DirectorySectors = MostFiles * EntryLength / StGeometry.SectorSize;
    private const int FirstDataSector = 1 + (Tables * TableSectors) + DirectorySectors;
    private const int ClusterSectors = 2;
    private const int ClusterLength = ClusterSectors * StGeometry.SectorSize;
    private const int FirstCluster = 2;
    private const int LastOfFile = 0xFFF;
    private const byte Media = 0xF9;

    private static readonly StGeometry s_geometry = new(StGeometry.UsualCylinders, Sides: 2, SectorsPerTrack: 9);

    /// <summary>
    ///  Gets the disk's clusters for files, of 1 KB.
    /// </summary>
    public static int Clusters { get; } =
        ((s_geometry.Length / StGeometry.SectorSize) - FirstDataSector) / ClusterSectors;

    /// <summary>
    ///  Gets the name GEMDOS has for a file: the host's in capitals, as long as it has 1 to 8 characters, and up to
    ///  three after a dot.
    /// </summary>
    /// <param name="name">The host's name, with no folder.</param>
    /// <returns>The name, or null if GEMDOS can't have it.</returns>
    public static string? Name(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        string upper = name.ToUpperInvariant();
        int dot = upper.IndexOf('.');
        (string stem, string extension) = dot < 0 ? (upper, "") : (upper[..dot], upper[(dot + 1)..]);
        return stem.Length is >= 1 and <= 8 && extension.Length <= 3 && (stem + extension).All(Allowed)
            ? extension.Length == 0 ? stem : upper
            : null;
    }

    private static bool Allowed(char character) =>
        char.IsAsciiLetterOrDigit(character) || "!#$%&'()-@^_`{}~".Contains(character);

    /// <summary>
    ///  Builds a disk.
    /// </summary>
    /// <param name="files">
    ///  Each file's name, as <see cref="Name"/> gives it, and its bytes, in the directory's order.
    /// </param>
    /// <returns>The disk's sectors in order.</returns>
    /// <exception cref="ArgumentException">
    ///  GEMDOS can't have a file's name, two are the same, or the files don't fit.
    /// </exception>
    public static byte[] Build(IReadOnlyList<(string Name, byte[] Bytes)> files)
    {
        ArgumentNullException.ThrowIfNull(files);
        if (files.Count > MostFiles)
        {
            throw new ArgumentException($"A disk's root directory holds {MostFiles} files.", nameof(files));
        }

        int needed = files.Sum(file => ClustersFor(file.Bytes.Length));
        if (needed > Clusters)
        {
            throw new ArgumentException($"The files take {needed} KB, and the disk has {Clusters}.", nameof(files));
        }

        byte[] image = new byte[s_geometry.Length];
        WriteBootSector(image);
        Span<byte> table = image.AsSpan(StGeometry.SectorSize, TableSectors * StGeometry.SectorSize);
        SetEntry(table, 0, 0xF00 | Media);
        SetEntry(table, 1, LastOfFile);

        HashSet<string> names = [];
        int cluster = FirstCluster;
        for (int i = 0; i < files.Count; i++)
        {
            (string name, byte[] bytes) = files[i];
            if (Name(name) != name || !names.Add(name))
            {
                throw new ArgumentException($"{name} can't be a file's name here, or is another's.", nameof(files));
            }

            int count = ClustersFor(bytes.Length);
            int directory = ((1 + (Tables * TableSectors)) * StGeometry.SectorSize) + (i * EntryLength);
            WriteEntry(image.AsSpan(directory, EntryLength), name, count == 0 ? 0 : cluster, bytes.Length);
            int start = (FirstDataSector * StGeometry.SectorSize) + ((cluster - FirstCluster) * ClusterLength);
            bytes.CopyTo(image, start);
            for (int left = count; left > 0; left--, cluster++)
            {
                SetEntry(table, cluster, left == 1 ? LastOfFile : cluster + 1);
            }
        }

        table.CopyTo(image.AsSpan((1 + TableSectors) * StGeometry.SectorSize));
        return image;
    }

    private static int ClustersFor(int length) => (length + ClusterLength - 1) / ClusterLength;

    // The BIOS parameters, low byte first, from the boot sector's twelfth byte.
    private static void WriteBootSector(Span<byte> sector)
    {
        Word(sector, 0x0B, StGeometry.SectorSize);
        sector[0x0D] = ClusterSectors;
        Word(sector, 0x0E, 1);
        sector[0x10] = Tables;
        Word(sector, 0x11, MostFiles);
        Word(sector, 0x13, s_geometry.Length / StGeometry.SectorSize);
        sector[0x15] = Media;
        Word(sector, 0x16, TableSectors);
        Word(sector, 0x18, s_geometry.SectorsPerTrack);
        Word(sector, 0x1A, s_geometry.Sides);
    }

    // The name in 11 bytes padded with spaces, then from byte 26 the first cluster and the length.
    private static void WriteEntry(Span<byte> entry, string name, int cluster, int length)
    {
        entry[..11].Fill((byte)' ');
        int dot = name.IndexOf('.');
        Encoding.ASCII.GetBytes(dot < 0 ? name : name.AsSpan(0, dot), entry);
        if (dot >= 0) { Encoding.ASCII.GetBytes(name.AsSpan(dot + 1), entry[8..]); }
        Word(entry, 26, cluster);
        BinaryPrimitives.WriteInt32LittleEndian(entry[28..], length);
    }

    // Two 12-bit entries take three bytes, the first's low bits first.
    private static void SetEntry(Span<byte> table, int cluster, int value)
    {
        Span<byte> pair = table[(cluster * 3 / 2)..];
        bool odd = (cluster & 1) != 0;
        int word = BinaryPrimitives.ReadUInt16LittleEndian(pair);
        Word(pair, 0, odd ? (word & 0x000F) | (value << 4) : (word & 0xF000) | value);
    }

    private static void Word(Span<byte> bytes, int offset, int value) =>
        BinaryPrimitives.WriteUInt16LittleEndian(bytes[offset..], (ushort)value);
}
