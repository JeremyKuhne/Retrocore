// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Floppy;
using Retrocore.Media.Ti99;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Reads the volumes of the TI-99/4A's disks.
/// </summary>
internal static class Ti99Volumes
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string FileSystem = "TI-99/4A disk";

    // The file of TI's that has the sectors of a p-System's disk.
    private const string PascalHolder = "PASCAL";

    /// <summary>
    ///  The length of the header that a program in machine code starts with, which says whether more files follow, the
    ///  length, and where the bytes after it load.
    /// </summary>
    internal const int ProgramHeader = 6;

    /// <summary>
    ///  Reads the volumes of an image: its files, and the p-System's volume of a disk that has one.
    /// </summary>
    /// <param name="image">The disk's sectors, in TI's order.</param>
    /// <param name="save">Makes the image from changed sectors, or null when it is only read.</param>
    /// <param name="isLost">
    ///  Whether the image lacks a sector or has it damaged, or null when it has all of them whole.
    /// </param>
    /// <returns>The volumes, none when the disk is not a TI's.</returns>
    /// <remarks>
    ///  <para>
    ///   The p-System's disk is also a disk of TI's, whose one file, <c>PASCAL</c>, has all of its sectors, so that
    ///   nothing else is put in them. When that file no longer has them, the volume is second and is not changed. The volume's blocks are the disk's sectors, two in a block, from the first.
    ///  </para>
    /// </remarks>
    internal static IReadOnlyList<IMediaVolume> ReadAll(byte[] image, Func<byte[], byte[]>? save, Func<int, bool>? isLost = null)
    {
        if (Read(image, save, isLost) is not { } own) { return []; }
        bool isHeld = IsPascalHeld(image);
        IMediaVolume? pascal = AppleVolumes.PascalBlocks(
            image,
            PascalFiles.PSystem,
            save,
            isLost is null ? null : block => isLost(block * 2) || isLost((block * 2) + 1),
            isHeld ? null : $"TI's own index no longer has the file {PascalHolder} on all of its sectors, so other files can be there.");

        return pascal is null ? [own] : isHeld ? [pascal, own] : [own, pascal];
    }

    // Whether the file of TI's that keeps the p-System's sectors has all of them. Without it, TI's files go there.
    private static bool IsPascalHeld(byte[] image)
    {
        if (!PascalVolume.IsVolume(image)
            || Ti99Directory.Read(image) is not { } directory
            || directory.Files.FirstOrDefault(file => file.Name == PascalHolder) is not { } holder)
        {
            return false;
        }

        // The index's two sectors and the file's own descriptor are before the volume's directory, which is at block 2.
        HashSet<int> held = [.. directory.SectorsOf(holder)];
        int end = Math.Min(PascalVolume.Read(image).Blocks * 2, directory.Present);
        return Enumerable.Range(4, Math.Max(0, end - 4)).All(held.Contains);
    }

    /// <summary>
    ///  Reads the volume of TI's files of an image.
    /// </summary>
    /// <param name="image">The disk's sectors, in TI's order.</param>
    /// <param name="save">Makes the image from changed sectors, or null when it is only read.</param>
    /// <param name="isLost">
    ///  Whether the image lacks a sector or has it damaged, or null when it has all of them whole.
    /// </param>
    /// <returns>The volume, or null when it has none.</returns>
    internal static IMediaVolume? Read(byte[] image, Func<byte[], byte[]>? save, Func<int, bool>? isLost = null)
    {
        if (Ti99Directory.Read(image) is not { } directory) { return null; }
        FlatVolume volume = new(
            FileSystem,
            directory.Name,
            new(directory.FreeSectors, directory.Count, Ti99Directory.SectorSize, "sectors"));

        if (isLost is not null && Enumerable.Range(0, Ti99Directory.FirstRecord).Any(isLost))
        {
            volume.Report("A sector of the index or of the table of what is free did not read, so files can be missing.");
        }

        if (directory.IsDamaged) { volume.Report("Its index has an entry that is not a file's."); }
        foreach (Ti99File file in directory.Files)
        {
            string? problem = directory.ProblemOf(file);
            byte[]? contents = problem is null ? directory.ReadFile(file) : null;
            if (contents is not null && isLost is not null && directory.SectorsOf(file).Any(isLost))
            {
                problem = "The image lacks some of its sectors or has them damaged, and they read as they are or as zeros.";
            }

            string name = file.Name.Length == 0 ? " " : file.Name;
            volume.Add(
                new(
                    name,
                    name,
                    file.Type.ToString(),
                    contents?.Length,
                    Locked: file.IsLocked,
                    Address: contents is null || !file.Type.IsProgram ? null : AddressOf(contents),
                    Sectors: file.Allocated + 1,
                    Problem: problem),
                contents,
                TiFilesFile.HostName(name),
                copy: contents is null ? null : TiFilesFile.Write(file, contents));
        }

        return save is null ? volume : new Ti99Files(volume, directory, save);
    }

    /// <summary>
    ///  Reads the volumes of a floppy disk's image that has each sector by itself.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="make">Makes the image from changes to the disk, or null when it is only read.</param>
    /// <returns>
    ///  The volumes, none when it is not a TI's. One whose first sector tells other sectors on a track than the disk has is
    ///  not read, as its sectors are in an order that is not known, nor is one with double density that tells none.
    /// </returns>
    internal static IReadOnlyList<IMediaVolume> ReadAll(FloppyDisk disk, Func<Action<FloppyDisk>, byte[]>? make)
    {
        byte[] sectors = Ti99DiskFormat.Encode(disk).Bytes;
        (int SectorsPerTrack, int Tracks, int Sides) geometry = Ti99DiskFormat.GeometryOf(disk);
        int told = sectors[Ti99Directory.SectorsPerTrackAt];
        bool isTold = told == geometry.SectorsPerTrack || (told == 0 && !HasDoubleDensity(disk));
        bool isOwn = isTold
            && BinaryPrimitives.ReadUInt16BigEndian(sectors.AsSpan(Ti99Directory.CountAt)) * Ti99DiskFormat.SectorSize <= sectors.Length;

        if (!isOwn) { return []; }
        return ReadAll(
            sectors,
            make is null ? null : changed => make(written => Write(written, geometry, sectors, changed)),
            index => Ti99DiskFormat.SectorAt(disk, geometry, index) is null or { CrcError: true });
    }

    /// <summary>
    ///  Makes the image of a new disk.
    /// </summary>
    /// <param name="name">The disk's name.</param>
    /// <param name="sides">How many sides it has.</param>
    /// <returns>The image.</returns>
    internal static byte[] Create(string name, int sides)
    {
        Ti99Directory.CheckName(name);
        return Ti99Directory.Format(sides, name).ToSectors();
    }

    /// <summary>
    ///  Makes the image of a new disk of the p-System, as the Filer's Z(ero leaves a formatted one: TI's index has the
    ///  volume's name and a file named <c>PASCAL</c> that has every sector, and an empty volume is in them.
    /// </summary>
    /// <param name="name">The volume's name.</param>
    /// <param name="sides">How many sides it has.</param>
    /// <returns>The image.</returns>
    internal static byte[] CreatePascal(string name, int sides)
    {
        Ti99Directory directory = Ti99Directory.Format(sides, name);
        byte[] whole = new byte[(directory.FreeSectors - 1) * Ti99Directory.SectorSize];
        directory.Write(PascalHolder, Ti99FileType.Parse("DIS/FIX 128"), locked: false, whole, there: null);
        byte[] image = directory.ToSectors();
        PascalVolume.Format(image, name, proDosOrder: true, mostFirst: true);
        return image;
    }

    /// <summary>
    ///  Gets where a program in machine code loads, as the Editor/Assembler's RUN PROGRAM FILE reads its header.
    /// </summary>
    /// <param name="contents">The program. Some programs' lengths count the header, and others' do not.</param>
    /// <returns>The address, or null for another program.</returns>
    internal static int? AddressOf(ReadOnlySpan<byte> contents)
    {
        if (contents.Length <= ProgramHeader) { return null; }
        int more = BinaryPrimitives.ReadUInt16BigEndian(contents);
        int length = BinaryPrimitives.ReadUInt16BigEndian(contents[2..]);
        int address = BinaryPrimitives.ReadUInt16BigEndian(contents[4..]);
        return more is 0 or 0xFFFF
            && (length == contents.Length || length == contents.Length - ProgramHeader)
            && address != 0
            && address % 2 == 0
            && address + contents.Length - ProgramHeader <= 0x10000
                ? address
                : null;
    }

    private static void Write(FloppyDisk disk, (int SectorsPerTrack, int Tracks, int Sides) geometry, byte[] before, byte[] changed)
    {
        for (int offset = 0; offset < changed.Length; offset += Ti99DiskFormat.SectorSize)
        {
            ReadOnlySpan<byte> data = changed.AsSpan(offset, Ti99DiskFormat.SectorSize);
            if (data.SequenceEqual(before.AsSpan(offset, Ti99DiskFormat.SectorSize))) { continue; }
            int index = offset / Ti99DiskFormat.SectorSize;
            FloppySector sector = Ti99DiskFormat.SectorAt(disk, geometry, index)
                ?? throw new InvalidDataException($"The change needs sector {index}, which the image lacks, so it is not made.");

            disk.Write(sector, data, sector.DataAddressMark);
        }
    }

    private static bool HasDoubleDensity(FloppyDisk disk) =>
        Enumerable.Range(0, disk.Cylinders).Any(cylinder =>
            Enumerable.Range(0, disk.Sides).Any(side => disk.Track(cylinder, side).Any(sector => sector.DoubleDensity)));
}
