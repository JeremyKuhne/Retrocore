// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Media.Sinclair;

/// <summary>
///  A ZX Microdrive cartridge: an endless loop of tape, with what a ZX Spectrum recorded on it.
/// </summary>
/// <remarks>
///  <para>
///   The tape has two tracks, which carry the bytes in turn, and at 80,000 bits a second on each a byte goes past the
///   heads every 50 µs. It is kept here as that: a cell for each byte, with a byte recorded in it or nothing. What is
///   recorded without a break is a block, and the parts with nothing are the gaps between them.
///  </para>
///  <para>
///   The Interface 1's ROM records two blocks for each sector, each after ten bytes of 0 and two of <c>$FF</c>: a
///   header of 15 bytes, and a record with a descriptor of 15, 512 of data and a checksum. The gaps after them are
///   3.75 and 7 ms (Ian Logan, <i>Spectrum Microdrive Book</i>, chapter 2).
///  </para>
///  <para>
///   A <c>.mdr</c> image has each sector's 543 bytes, usually for 254 sectors, and then a byte that isn't 0 for a
///   write-protected cartridge (comp.sys.sinclair FAQ, "Emulator File Formats"). It may have fewer sectors and no such
///   byte. It hasn't the gaps, so they are made anew when it is read. A sector with nothing recorded is all 0 in it.
///  </para>
///  <para>
///   Tapes differ in length, and most hold fewer than 254 sectors: many images have about 160 to 250, and 0 for the
///   others, in any place. So where over half of an image has sectors, the tape is as long as they are. The ROM finds no
///   cartridge where nothing passes for a tenth of a second or so.
///  </para>
/// </remarks>
public sealed class MicrodriveCartridge : IImageLock
{
    /// <summary>
    ///  The bytes of a sector in an image.
    /// </summary>
    public const int SectorSize = HeaderSize + RecordSize;

    /// <summary>
    ///  The most sectors, which the ROM numbers from 254 down to 1.
    /// </summary>
    public const int MaximumSectors = 254;

    /// <summary>
    ///  The kind of the cartridge's snapshots, whose image is a <c>.mdr</c> image.
    /// </summary>
    public const string SnapshotKind = "mdr";

    /// <summary>
    ///  The cells that go past the heads in a second.
    /// </summary>
    public const int CellsPerSecond = 20_000;

    /// <summary>
    ///  What a cell with nothing recorded reads as.
    /// </summary>
    public const int Blank = -1;

    /// <summary>
    ///  The bytes of a sector's header.
    /// </summary>
    internal const int HeaderSize = 15;

    /// <summary>
    ///  The bytes of a sector's record: its descriptor, its data and the data's checksum.
    /// </summary>
    internal const int RecordSize = 15 + 512 + 1;

    /// <summary>
    ///  The cells of a sector as an image's are laid out, 38 ms. Both ROMs take a little more to format one, so that the 254
    ///  that they make come round and leave nothing older on the longest tape.
    /// </summary>
    internal const int SectorCells = PreambleSize + HeaderSize + HeaderGap + PreambleSize + RecordSize + RecordGap;

    private const int PreambleSize = 12;

    // In a record's descriptor: the flag of a file's last record, the file's name, and the sum of the bytes before it, mod
    // 255.
    private const byte LastRecord = 0x02;
    private const int NameOffset = 4;
    private const int NameLength = 10;
    private const int ChecksumOffset = 14;

    // 3.75 ms, and 6.15 of the 7 that Logan gives, for the reason at SectorCells.
    private const int HeaderGap = 75;
    private const int RecordGap = 123;

    // A cell is a byte, Blank, or a byte with this added where a recording starts, which can be right after another.
    private const short Start = 0x100;

    private readonly short[] _cells;
    private readonly int _sectors;
    private bool _writeProtected;

    /// <summary>
    ///  Creates a cartridge with nothing recorded on it, as a new one before the ROM's <c>FORMAT</c>.
    /// </summary>
    public MicrodriveCartridge() : this(MaximumSectors, MaximumSectors)
    {
    }

    // The sectors of its image and of its tape.
    private MicrodriveCartridge(int sectors, int length)
    {
        _sectors = sectors;
        _cells = new short[length * SectorCells];
        Array.Fill<short>(_cells, Blank);
    }

    /// <summary>
    ///  Reads a <c>.mdr</c> image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="InvalidDataException">It isn't the size of one.</exception>
    public static MicrodriveCartridge Read(ReadOnlySpan<byte> image)
    {
        CheckLength(image);
        int sectors = Math.DivRem(image.Length, SectorSize, out int rest);
        List<int> recorded = [];
        for (int sector = 0; sector < sectors; sector++)
        {
            if (Sector(image, sector).ContainsAnyExcept((byte)0)) { recorded.Add(sector); }
        }

        bool isShort = recorded.Count > sectors / 2;
        MicrodriveCartridge cartridge = new(sectors, isShort ? recorded.Count : sectors)
        {
            _writeProtected = rest != 0 && image[^1] != 0
        };

        for (int index = 0; index < recorded.Count; index++)
        {
            ReadOnlySpan<byte> bytes = Sector(image, recorded[index]);
            int cell = (isShort ? index : recorded[index]) * SectorCells;
            cartridge.LayBlock(cell, bytes[..HeaderSize]);
            cartridge.LayBlock(cell + PreambleSize + HeaderSize + HeaderGap, bytes[HeaderSize..]);
        }

        return cartridge;
    }

    private static void CheckLength(ReadOnlySpan<byte> image)
    {
        if (!IsImageLength(image.Length))
        {
            throw new InvalidDataException(
                $"A Microdrive cartridge image has 1 to {MaximumSectors} sectors of {SectorSize} bytes and at most a byte more; "
                    + $"this file is {image.Length} bytes.");
        }
    }

    private static ReadOnlySpan<byte> Sector(ReadOnlySpan<byte> image, int sector) =>
        image.Slice(sector * SectorSize, SectorSize);

    /// <summary>
    ///  Gets whether a file of a length can be a <c>.mdr</c> image.
    /// </summary>
    /// <param name="length">The length in bytes.</param>
    /// <returns>Whether it can.</returns>
    public static bool IsImageLength(long length) =>
        length is >= SectorSize and <= (MaximumSectors * SectorSize) + 1 && length % SectorSize <= 1;

    /// <summary>
    ///  Lists the files that <c>CAT</c> does on a <c>.mdr</c> image's cartridge, by its sectors' records: each has its file's
    ///  name, how many bytes of it, which are none in a sector that no file uses, and those bytes' checksum (Logan,
    ///  chapter 2). <c>CAT</c> leaves out a name that starts with the code 0.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The files' names, without the spaces that fill them, in alphabetical order.</returns>
    /// <exception cref="InvalidDataException">It isn't the size of one.</exception>
    public static IReadOnlyList<string> FileNames(ReadOnlySpan<byte> image)
    {
        CheckLength(image);
        SortedSet<string> names = [with(StringComparer.Ordinal)];
        for (int sector = 0; sector < image.Length / SectorSize; sector++)
        {
            ReadOnlySpan<byte> record = Sector(image, sector)[HeaderSize..];
            bool isLast = (record[0] & LastRecord) != 0;
            int sum = 0;
            foreach (byte value in record[..ChecksumOffset]) { sum += value; }
            bool isUsed = isLast || record[2] != 0 || record[3] != 0;
            if (!isUsed || record[NameOffset] == 0 || record[ChecksumOffset] != sum % byte.MaxValue) { continue; }
            names.Add(Encoding.Latin1.GetString(record.Slice(NameOffset, NameLength)).TrimEnd(' '));
        }

        return [.. names];
    }

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   It is the cartridge's tab, and the image's last byte.
    ///  </para>
    /// </remarks>
    public bool IsWriteProtected
    {
        get => _writeProtected;
        set
        {
            if (value == _writeProtected) { return; }
            _writeProtected = value;
            Version++;
            if (LockInImage) { IsDirty = true; }
        }
    }

    /// <inheritdoc/>
    public bool LockInImage { get; set; }

    /// <inheritdoc/>
    public bool IsDirty { get; private set; }

    /// <summary>
    ///  Gets the cells of the loop.
    /// </summary>
    public int Length => _cells.Length;

    /// <inheritdoc/>
    public MediumSnapshot Snapshot() => new(SnapshotKind, Version, _writeProtected, ToImage());

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => IsDirty = true;

    /// <summary>
    ///  Gets what is recorded in a cell.
    /// </summary>
    /// <param name="cell">The cell, less than <see cref="Length"/>.</param>
    /// <param name="starts">Whether a recording starts in it.</param>
    /// <returns>The byte, or <see cref="Blank"/>.</returns>
    public int ReadCell(int cell, out bool starts)
    {
        short value = _cells[cell];
        starts = value >= Start;
        return value == Blank ? Blank : value & 0xFF;
    }

    /// <summary>
    ///  Records a byte in a cell.
    /// </summary>
    /// <param name="cell">The cell, less than <see cref="Length"/>.</param>
    /// <param name="value">The byte.</param>
    /// <param name="starts">Whether the recording starts with it.</param>
    /// <exception cref="InvalidOperationException">The cartridge is write protected.</exception>
    public void WriteCell(int cell, byte value, bool starts) => Set(cell, (short)(starts ? value | Start : value));

    /// <summary>
    ///  Erases a cell.
    /// </summary>
    /// <param name="cell">The cell, less than <see cref="Length"/>.</param>
    /// <exception cref="InvalidOperationException">The cartridge is write protected.</exception>
    public void EraseCell(int cell) => Set(cell, Blank);

    private void Set(int cell, short value)
    {
        if (_writeProtected) { throw new InvalidOperationException("The cartridge is write protected."); }
        if (_cells[cell] == value) { return; }
        _cells[cell] = value;
        Version++;
        IsDirty = true;
    }

    private void LayBlock(int cell, ReadOnlySpan<byte> bytes)
    {
        _cells.AsSpan(cell, PreambleSize - 2).Clear();
        _cells[cell] |= Start;
        _cells[cell + PreambleSize - 2] = _cells[cell + PreambleSize - 1] = 0xFF;
        for (int index = 0; index < bytes.Length; index++) { _cells[cell + PreambleSize + index] = bytes[index]; }
    }

    /// <summary>
    ///  Writes the cartridge as a <c>.mdr</c> image: each header, in the tape's order, with the record after it.
    /// </summary>
    /// <returns>
    ///  The image, with as many sectors as the one the cartridge was read from, or more if it has them now, those that
    ///  the tape hasn't 0 at its end.
    /// </returns>
    /// <remarks>
    ///  <para>
    ///   Where one of a sector's two blocks is missing, as where a <c>FORMAT</c> came round to its first sector and
    ///   recorded over part of it, that part of it is 0, and so is what a cut block lacks. Such sectors go first when the
    ///   tape has more than an image, and then the last ones do, which only a program's own way of recording can make.
    ///  </para>
    /// </remarks>
    public byte[] ToImage()
    {
        List<(byte[]? Header, byte[]? Record)> sectors = Sectors();
        for (int index = sectors.Count - 1; index >= 0 && sectors.Count > MaximumSectors; index--)
        {
            if (sectors[index] is not ({ }, { })) { sectors.RemoveAt(index); }
        }

        int count = Math.Min(Math.Max(_sectors, sectors.Count), MaximumSectors);
        byte[] image = new byte[(count * SectorSize) + 1];
        for (int sector = 0; sector < Math.Min(count, sectors.Count); sector++)
        {
            sectors[sector].Header?.CopyTo(image, sector * SectorSize);
            sectors[sector].Record?.CopyTo(image, (sector * SectorSize) + HeaderSize);
        }

        image[^1] = _writeProtected ? (byte)1 : (byte)0;
        return image;
    }

    private List<(byte[]? Header, byte[]? Record)> Sectors()
    {
        List<(byte[]? Header, byte[]? Record)> sectors = [];
        List<byte[]> blocks = Blocks();

        // The tape has no start, so a record that the first header comes after is the last header's.
        int first = Math.Max(0, blocks.FindIndex(IsHeader));
        for (int index = 0; index < blocks.Count; index++)
        {
            byte[] block = blocks[(first + index) % blocks.Count];
            if (IsHeader(block)) { sectors.Add((block, null)); }
            else if (sectors.Count > 0 && sectors[^1].Record is null) { sectors[^1] = (sectors[^1].Header, block); }
            else { sectors.Add((null, block)); }
        }

        return sectors;

        static bool IsHeader(byte[] block) => block.Length == HeaderSize;
    }

    // The bytes of each block after its preamble, cut or filled to a header's or a record's length.
    private List<byte[]> Blocks()
    {
        List<byte[]> blocks = [];
        List<byte> bytes = [];
        for (int start = 0; start < _cells.Length; start++)
        {
            if (_cells[start] == Blank || (_cells[start] < Start && _cells[Next(start, -1)] != Blank)) { continue; }
            bytes.Clear();
            int cell = start;
            do
            {
                bytes.Add((byte)_cells[cell]);
                cell = Next(cell, 1);
            }
            while (_cells[cell] is not Blank and < Start && bytes.Count < _cells.Length);

            int data = SyncEnd(bytes);
            int length = bytes.Count - data;
            if (data < 0 || length < HeaderSize) { continue; }

            // The ROM sends a few bytes more than a header has.
            byte[] block = new byte[length < HeaderSize * 2 ? HeaderSize : RecordSize];
            bytes.CopyTo(data, block, 0, Math.Min(length, block.Length));
            blocks.Add(block);
        }

        return blocks;
    }

    private static int SyncEnd(List<byte> bytes)
    {
        for (int index = 3; index <= bytes.Count; index++)
        {
            if (bytes[index - 3] == 0 && bytes[index - 2] == 0xFF && bytes[index - 1] == 0xFF) { return index; }
        }

        return -1;
    }

    private int Next(int cell, int step) => (cell + step + _cells.Length) % _cells.Length;
}
