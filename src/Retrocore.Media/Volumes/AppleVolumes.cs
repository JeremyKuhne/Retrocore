// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  The Apple II's DOS and Pascal disks as volumes. A ProDOS volume is one itself: <see cref="ProDosVolume"/>.
/// </summary>
internal static class AppleVolumes
{
    /// <summary>
    ///  Reads a DOS 3.3 or 3.2 disk.
    /// </summary>
    /// <param name="disk">The disk's sectors, in DOS's order.</param>
    /// <param name="sectorsPerTrack">16 or 13.</param>
    /// <param name="image">Makes the image of changed sectors, in DOS's order.</param>
    /// <param name="renumber">
    ///  Gives an image's sectors another volume number, or null when the image doesn't keep one for them.
    /// </param>
    /// <returns>The volume, named by its volume number.</returns>
    internal static IMediaVolume Dos(byte[] disk, int sectorsPerTrack, Func<byte[], byte[]> image, Func<byte[], byte, byte[]>? renumber = null)
    {
        byte number = DosDisk.Sector(disk, sectorsPerTrack, DosDisk.CatalogTrack, 0)[6];
        FlatVolume volume = new(
            sectorsPerTrack == 13 ? "DOS 3.2" : "DOS 3.3",
            number.ToString(System.Globalization.CultureInfo.InvariantCulture),
            new(DosDisk.FreeSectors(disk, sectorsPerTrack), disk.Length / DosDisk.SectorSize, DosDisk.SectorSize, "sectors"));

        IReadOnlyList<DosCatalogEntry> catalog = DosDisk.Catalog(disk, sectorsPerTrack, out string? broken);
        if (broken is not null) { volume.Report(broken); }
        foreach (DosCatalogEntry entry in catalog)
        {
            byte[]? contents = null;
            string? problem = null;
            int? address = null;
            try
            {
                DosFile file = DosDisk.ReadFile(disk, sectorsPerTrack, entry, holes: true);
                if (file.TryGetBinary(out int load, out ReadOnlyMemory<byte> data))
                {
                    contents = data.ToArray();
                    address = load;
                }
                else if (file.TryGetProgram(out ReadOnlyMemory<byte> program))
                {
                    contents = program.ToArray();
                }
                else
                {
                    contents = file.Contents.ToArray();
                    if (entry.Type == DosFileType.Text)
                    {
                        // DOS keeps no length: the text ends where the sectors have only zeros left.
                        contents = contents[..(contents.AsSpan().LastIndexOfAnyExcept((byte)0) + 1)];
                    }
                    else if (entry.Type is DosFileType.Binary or DosFileType.AppleSoft or DosFileType.IntegerBasic)
                    {
                        problem = "Its length does not fit its sectors, so it reads as all of them, length included.";
                    }
                }
            }
            catch (InvalidDataException exception)
            {
                problem = exception.Message;
            }

            (string letter, int proDosType) = Type(entry.Type);
            int auxiliary = address ?? (entry.Type == DosFileType.AppleSoft ? 0x0801 : 0);
            volume.Add(
                new(
                    entry.Name,
                    entry.Name,
                    letter,
                    contents?.Length,
                    Locked: entry.Locked,
                    Address: address,
                    Sectors: entry.Sectors,
                    TypeCode: (int)entry.Type,
                    Problem: problem)
                {
                    Inverse = entry.Inverse
                },
                contents,
                $"{entry.Name}#{proDosType:X2}{auxiliary:X4}");
        }

        return new DosVolume(volume, disk, sectorsPerTrack, image, renumber);
    }

    /// <summary>
    ///  Reads an Apple Pascal disk.
    /// </summary>
    /// <param name="sectors">The disk's sectors.</param>
    /// <param name="proDosOrder">Whether they are in ProDOS's order.</param>
    /// <param name="image">Makes the image of changed sectors, in the same order.</param>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidDataException">The disk is not a Pascal one.</exception>
    internal static IMediaVolume Pascal(byte[] sectors, bool proDosOrder, Func<byte[], byte[]> image) =>
        Pascal(PascalVolume.Read(sectors, proDosOrder), PascalFiles.Apple, sectors, proDosOrder, image);

    /// <summary>
    ///  Reads a volume of Apple Pascal or another p-System from blocks in order.
    /// </summary>
    /// <param name="blocks">The disk's blocks.</param>
    /// <param name="fileSystem">The file system's name, one of <see cref="PascalFiles"/>'s.</param>
    /// <param name="image">Makes the image of changed blocks, or null when the disk is only read.</param>
    /// <param name="isLost">Whether the image lacks a block or has it damaged, or null when it has all of them.</param>
    /// <param name="damage">What else is wrong with the disk, so that its files are not changed, or null.</param>
    /// <returns>The volume, or null when the blocks hold none.</returns>
    internal static IMediaVolume? PascalBlocks(
        byte[] blocks,
        string fileSystem,
        Func<byte[], byte[]>? image,
        Func<int, bool>? isLost = null,
        string? damage = null)
    {
        if (!PascalVolume.IsVolume(blocks)) { return null; }
        PascalVolume volume = PascalVolume.Read(blocks);

        // An Apple's disk has nothing else to tell it by, and the Filer offers the disk's whole size for one.
        return fileSystem == PascalFiles.Apple && volume.Blocks != blocks.Length / DiskBlocks.BlockSize
            ? null
            : Pascal(volume, fileSystem, blocks, proDosOrder: true, image, isLost, damage);
    }

    private static IMediaVolume Pascal(
        PascalVolume disk,
        string fileSystem,
        byte[] sectors,
        bool proDosOrder,
        Func<byte[], byte[]>? image,
        Func<int, bool>? isLost = null,
        string? damage = null)
    {
        // The blocks after the last file's, and those between files, as the Filer's E(xtended listing counts them.
        int free = disk.Blocks - disk.FirstFileBlock - disk.Files.Sum(file => Math.Max(0, file.NextBlock - file.FirstBlock));
        FlatVolume volume = new(fileSystem, disk.Name, new(Math.Max(0, free), disk.Blocks, DiskBlocks.BlockSize, "blocks"));
        if ((disk.Problem ?? damage) is { } problems) { volume.Report(problems); }
        if (isLost is not null && Enumerable.Range(2, disk.FirstFileBlock - 2).Any(isLost))
        {
            volume.Report("A sector of the directory did not read, so files can be missing.");
        }

        foreach (PascalFileEntry entry in disk.Files)
        {
            byte[]? contents = null;
            string? problem = null;
            try
            {
                contents = disk.ReadFile(entry);
                if (isLost is not null && Enumerable.Range(entry.FirstBlock, entry.NextBlock - entry.FirstBlock).Any(isLost))
                {
                    problem = "The image lacks some of its sectors or has them damaged, and they read as they are or as zeros.";
                }
            }
            catch (InvalidDataException exception)
            {
                problem = exception.Message;
            }

            // ProDOS's types for Pascal's code, text and data files; a file of another kind keeps no type.
            string type = entry.Kind switch
            {
                PascalFileKind.Code => "#020000",
                PascalFileKind.Text => "#030000",
                PascalFileKind.Data => "#050000",
                _ => ""
            };

            volume.Add(
                new(
                    entry.Name,
                    entry.Name,
                    entry.Kind.ToString(),
                    contents?.Length,
                    Sectors: Math.Max(0, entry.NextBlock - entry.FirstBlock),
                    TypeCode: (int)entry.Kind,
                    Modified: entry.Modified?.ToDateTime(TimeOnly.MinValue),
                    Problem: problem),
                contents,
                entry.Name + type);
        }

        return image is null ? volume : new PascalFiles(volume, sectors, proDosOrder, image);
    }

    /// <summary>
    ///  Gets a file type by its letter, as the volume lists it, or by its ProDOS type's name or its number in hex after a
    ///  <c>$</c>.
    /// </summary>
    /// <param name="type">The type.</param>
    /// <returns>DOS's type.</returns>
    /// <exception cref="ArgumentException">DOS has no such type.</exception>
    internal static DosFileType DosType(string type)
    {
        DosFileType[] types = Enum.GetValues<DosFileType>();
        foreach (DosFileType candidate in types)
        {
            (string letter, int proDosType) = Type(candidate);
            if (letter == type || $"${proDosType:X2}".Equals(type, StringComparison.OrdinalIgnoreCase))
            {
                return candidate;
            }

        }

        return type.ToUpperInvariant() switch
        {
            "T" or "TXT" => DosFileType.Text,
            "I" or "INT" => DosFileType.IntegerBasic,
            "BAS" => DosFileType.AppleSoft,
            "BIN" => DosFileType.Binary,
            "S" => DosFileType.TypeS,
            "R" or "REL" => DosFileType.Relocatable,
            _ => throw new ArgumentException($"DOS has no file type '{type}'; its types are T, I, A, B, S, R, a and b.", nameof(type))
        };
    }

    /// <summary>
    ///  Gets a type's letter in the <c>CATALOG</c>, but in lower case for the second types that DOS shows as A and B, and
    ///  the ProDOS type of a copy, as CiderPress II gives one.
    /// </summary>
    /// <param name="type">The type.</param>
    /// <returns>The letter and the ProDOS type.</returns>
    internal static (string Letter, int ProDosType) Type(DosFileType type) => type switch
    {
        DosFileType.Text => ("T", 0x04),
        DosFileType.IntegerBasic => ("I", 0xFA),
        DosFileType.AppleSoft => ("A", 0xFC),
        DosFileType.Binary => ("B", 0x06),
        DosFileType.TypeS => ("S", 0xF2),
        DosFileType.Relocatable => ("R", 0xFE),
        DosFileType.TypeA => ("a", 0xF3),
        _ => ("b", 0xF4)
    };
}
