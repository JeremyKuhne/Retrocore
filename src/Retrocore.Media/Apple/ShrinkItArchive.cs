// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Floppy;

namespace Retrocore.Media;

/// <summary>
///  Reads a ShrinkIt archive, whose format is called NuFX: a <c>.shk</c>, a disk's <c>.sdk</c>, or a <c>.bxy</c>, which
///  has a Binary II header before it.
/// </summary>
/// <remarks>
///  <para>
///   An archive has a master header and then its records. A record is a file or a disk: a header, a list of
///   <i>threads</i>, and the threads' data in the same order. A thread is a fork of the file, the disk's blocks, the
///   file's name or a comment, and each is compressed for itself (<see cref="ShrinkItThread"/>).
///  </para>
///  <para>
///   The format is from Apple's <i>Apple II File Type Note</i> for type $E0, auxiliary type $8002, <i>ShrinkIt (NuFX)
///   Document</i> (Matt Deatherage and Andy Nicholas, July 1990), and the Binary II header from the note for $E0, $8000.
///   An archive's own checksums settled what the first of them leaves open, as <see cref="ShrinkItThread"/> says.
///  </para>
/// </remarks>
public sealed class ShrinkItArchive
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "ShrinkIt";

    /// <summary>
    ///  Why a change to an archive is refused.
    /// </summary>
    internal const string OnlyRead = "A ShrinkIt archive is only read. Convert its disk to PO to change it.";

    private const int BinaryIIHeaderSize = 128;
    private const int MasterHeaderSize = 48;
    private const int ThreadSize = 16;

    // The attributes that every record has, up to the length of its name.
    private const int LeastAttributes = 58;

    private static readonly string[] s_extensions = ["shk", "sdk", "bxy"];

    private ShrinkItArchive(IReadOnlyList<ShrinkItRecord> records, string? problem)
    {
        Records = records;
        Problem = problem;
        Disks = [.. records.Where(record => record.Disk is not null)];
    }

    /// <summary>
    ///  Gets the extensions that archives have, in lowercase and without their dots.
    /// </summary>
    public static IReadOnlyList<string> Extensions => s_extensions;

    /// <summary>
    ///  Gets the files and disks in the archive, in its order.
    /// </summary>
    public IReadOnlyList<ShrinkItRecord> Records { get; }

    /// <summary>
    ///  Gets the records that are disks.
    /// </summary>
    public IReadOnlyList<ShrinkItRecord> Disks { get; }

    /// <summary>
    ///  Gets why the records after the last one here do not read, or null when all of them do.
    /// </summary>
    public string? Problem { get; }

    /// <summary>
    ///  Gets whether a file is an archive.
    /// </summary>
    /// <param name="file">The file, or its first 134 bytes.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsArchive(ReadOnlySpan<byte> file) => StartOf(file) >= 0;

    /// <summary>
    ///  Reads what is in an archive, without its contents.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The archive.</returns>
    /// <exception cref="InvalidDataException">It is no archive, or its header is damaged.</exception>
    public static ShrinkItArchive Open(byte[] file)
    {
        ArgumentNullException.ThrowIfNull(file);
        int start = StartOf(file);
        if (start < 0) { throw new InvalidDataException("The file is not a ShrinkIt archive."); }
        ReadOnlySpan<byte> master = file.AsSpan(start);
        if (master.Length < MasterHeaderSize || DmkFormat.Crc(0, master[8..MasterHeaderSize]) != Word(master, 6))
        {
            throw new InvalidDataException("The ShrinkIt archive's header is damaged.");
        }

        uint count = Long(master, 8);
        List<ShrinkItRecord> records = [];
        string? problem = null;
        int at = start + MasterHeaderSize;
        for (uint number = 1; number <= count; number++)
        {
            if (ReadRecord(file, ref at) is not { } record)
            {
                problem = $"The ShrinkIt archive is damaged or cut short at item {number} of {count}.";
                break;
            }

            records.Add(record);
        }

        return new(records, problem);
    }

    /// <summary>
    ///  Unpacks the disk in an archive that has one.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The disk, as <see cref="ShrinkItRecord.ReadDisk"/> gives it.</returns>
    /// <exception cref="InvalidDataException">It has no disk or several, or is damaged.</exception>
    internal static byte[] ReadDisk(byte[] file) => ReadDisk(file, out _);

    /// <summary>
    ///  Unpacks the disk in an archive that has one, and says what else in it does not read.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="problem">The archive's <see cref="Problem"/>.</param>
    /// <returns>The disk, as <see cref="ShrinkItRecord.ReadDisk"/> gives it.</returns>
    /// <exception cref="InvalidDataException">It has no disk or several, or is damaged.</exception>
    internal static byte[] ReadDisk(byte[] file, out string? problem)
    {
        ShrinkItArchive archive = Open(file);
        problem = archive.Problem;
        return archive.Disks switch
        {
            [var disk] => disk.ReadDisk(),
            [] => throw new InvalidDataException(archive.Problem ?? "The ShrinkIt archive has files, not a disk."),
            _ => throw new InvalidDataException($"The ShrinkIt archive has {archive.Disks.Count} disks, and only the disk of an archive with one is read here.")
        };
    }

    // Where the archive starts in the file, or -1. Its first six bytes are NuFile with every other letter's top bit set.
    private static int StartOf(ReadOnlySpan<byte> file)
    {
        ReadOnlySpan<byte> mark = [0x4E, 0xF5, 0x46, 0xE9, 0x6C, 0xE5];
        return file.StartsWith(mark)
            ? 0
            : file.Length > BinaryIIHeaderSize
                && file.StartsWith((ReadOnlySpan<byte>)[0x0A, 0x47, 0x4C])
                && file[18] == 0x02
                && file[BinaryIIHeaderSize..].StartsWith(mark)
                    ? BinaryIIHeaderSize
                    : -1;
    }

    // Reads the record at a place and moves the place after its data, or gives null for one that is not whole there. One whose
    // data is cut short is still listed.
    private static ShrinkItRecord? ReadRecord(byte[] file, ref int at)
    {
        if (at > file.Length) { return null; }

        // It starts with NuFX, with every other letter's top bit set.
        ReadOnlySpan<byte> header = file.AsSpan(at);
        ReadOnlySpan<byte> mark = [0x4E, 0xF5, 0x46, 0xD8];
        if (header.Length < LeastAttributes || !header.StartsWith(mark)) { return null; }
        int attributes = Word(header, 6);
        int version = Word(header, 8);
        uint count = Long(header, 10);
        if (attributes < LeastAttributes || attributes > header.Length) { return null; }
        int nameLength = Word(header, attributes - 2);
        long end = attributes + nameLength + ((long)count * ThreadSize);
        if (end > header.Length || DmkFormat.Crc(0, header[6..(int)end]) != Word(header, 4)) { return null; }

        ReadOnlySpan<byte> name = header.Slice(attributes, nameLength);
        List<ShrinkItThread> threads = [];
        long data = at + end;
        for (int index = attributes + nameLength; index < end; index += ThreadSize)
        {
            ReadOnlySpan<byte> thread = header.Slice(index, ThreadSize);
            uint packed = Long(thread, 12);
            int kind = Word(thread, 4);
            ShrinkItThreadClass threadClass = (ShrinkItThreadClass)Word(thread, 0);

            // A disk's length is in the record, as its blocks: that of its thread can be 0 or less than the disk. They are of
            // 512 bytes, though the record's field for it can say 2.
            bool isDisk = threadClass == ShrinkItThreadClass.Data && kind == ShrinkItThread.DiskKind;
            long length = isDisk ? Long(header, 26) * (long)DiskBlocks.BlockSize : Long(thread, 8);
            int from = (int)Math.Min(data, file.Length);
            threads.Add(new(
                threadClass,
                kind,
                Word(thread, 2),
                length,
                version >= 3 ? Word(thread, 6) : null,
                file.AsMemory(from, (int)Math.Min(packed, file.Length - from)),
                isCutShort: data + packed > file.Length));

            data += packed;
        }

        // The name is after the attributes in older archives, and in a thread in newer ones, where it can be changed. The room
        // for it there can be longer than it.
        ShrinkItThread? own = threads.Find(thread => thread.Class == ShrinkItThreadClass.FileName);
        if (name.IsEmpty && own is not null) { name = own.Text; }

        at = (int)Math.Min(data, int.MaxValue);
        return new(Characters(name), threads);
    }

    // A name's letters can have their top bits set, as an Apple II's text has them.
    private static string Characters(ReadOnlySpan<byte> name)
    {
        Span<char> characters = stackalloc char[Math.Min(name.Length, 1024)];
        for (int index = 0; index < characters.Length; index++) { characters[index] = (char)(name[index] & 0x7F); }
        return new string(characters).Trim('\0', ' ');
    }

    private static int Word(ReadOnlySpan<byte> bytes, int at) => BinaryPrimitives.ReadUInt16LittleEndian(bytes[at..]);

    private static uint Long(ReadOnlySpan<byte> bytes, int at) => BinaryPrimitives.ReadUInt32LittleEndian(bytes[at..]);
}
