// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Alto;

/// <summary>
///  The pages of a file system on a Trident disk pack's image: 1,024 words of data and a 10-word label.
/// </summary>
/// <remarks>
///  <para>
///   This is the <i>Alto Subsystems</i> manual's (October 1979) "Software and Utilities for Trident Disks: Tfs and Tfu",
///   section 5. A real disk address is two words, the cylinder, and the head and the sector in a byte each. A label has the
///   file's serial number and version, the pack's number, which TFU leaves 0, the characters, the page number, and the
///   addresses of the page before and the next one.
///  </para>
///  <para>
///   Virtual addresses have 16 bits, so a T-300's pack has up to three file systems: two of 383 cylinders and one of the
///   last 49. Each counts its pages from its own first cylinder, and its labels have the pack's addresses. Page 0 is in
///   none of the files: the first file system's has a table of the pack's bad pages.
///  </para>
///  <para>
///   The manual leaves the disk descriptor's words to a file of declarations. They are here as Xerox's own TFU writes them.
///  </para>
///  <para>
///   An image has a track's sectors from the index mark on, and the first of them is the format's last, sector 8.
///  </para>
/// </remarks>
internal sealed class TridentPages : AltoPages
{
    /// <summary>
    ///  A page's bytes of data.
    /// </summary>
    internal const int Bytes = 2048;

    /// <summary>
    ///  A T-80 pack's sides.
    /// </summary>
    internal const int T80Heads = 5;

    /// <summary>
    ///  A T-300 pack's sides.
    /// </summary>
    internal const int T300Heads = 19;

    private const int Cylinders = 815;
    private const int Sectors = 9;
    private const int SectorBytes = 1037 * 2;
    private const int HeaderWord = 1;
    private const int LabelWord = 3;
    private const int DataWord = 13;

    // The most whole cylinders of a T-300 whose pages 16 bits count.
    private const int SystemCylinders = 383;

    // A disk descriptor's words. The first page of it has them alone, and the table is from the second on.
    private const int VersionWord = 16;
    private const int ModelWord = 17;
    private const int PagesWord = 19;
    private const int FirstCylinderWord = 24;
    private const int CylindersWord = 25;
    private const ushort Version = 2;

    // What the table of bad pages starts with.
    private const ushort BadPagesMark = 0xA72E;

    private readonly int _heads;
    private readonly int _system;
    private readonly int _first;

    private TridentPages(byte[] image, int heads, int system, int first, int cylinders)
        : base(image, cylinders * heads * Sectors, Bytes, DataWord)
    {
        _heads = heads;
        _system = system;
        _first = first * heads * Sectors;
    }

    /// <summary>
    ///  Gets whether an image is the size of a pack.
    /// </summary>
    /// <param name="length">The image's length.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsPack(int length) => HeadsOf(length) != 0;

    /// <summary>
    ///  Gets the places for file systems on a pack.
    /// </summary>
    /// <param name="image">The pack's image.</param>
    /// <returns>Each one's pages: one of them on a T-80, and three on a T-300.</returns>
    internal static IReadOnlyList<TridentPages> Systems(byte[] image) => HeadsOf(image.Length) switch
    {
        T80Heads => [Whole(image)],
        T300Heads =>
        [
            new(image, T300Heads, system: 0, first: 0, SystemCylinders),
            new(image, T300Heads, system: 1, SystemCylinders, SystemCylinders),
            new(image, T300Heads, system: 2, 2 * SystemCylinders, Cylinders - (2 * SystemCylinders))
        ],
        _ => throw Size(image)
    };

    /// <summary>
    ///  Gets all of a pack's pages, whatever file system each is in.
    /// </summary>
    /// <param name="image">The pack's image.</param>
    /// <returns>The pages.</returns>
    /// <exception cref="ArgumentException">The image is neither model's size.</exception>
    internal static TridentPages Whole(byte[] image) =>
        HeadsOf(image.Length) is not 0 and int heads ? new(image, heads, system: 0, first: 0, Cylinders) : throw Size(image);

    /// <summary>
    ///  Makes a pack whose sectors have their addresses and no more, but for an empty table of bad pages.
    /// </summary>
    /// <param name="heads">The pack's sides.</param>
    /// <returns>The image.</returns>
    internal static byte[] Create(int heads)
    {
        TridentPages pages = Whole(new byte[Cylinders * heads * Sectors * SectorBytes]);
        for (int page = 0; page < pages.Count; page++)
        {
            uint address = pages.RealAddress(page);
            pages.SetSectorWord(page, HeaderWord, (ushort)(address >> 16));
            pages.SetSectorWord(page, HeaderWord + 1, (ushort)address);
        }

        pages.SetWord(0, 0, BadPagesMark);
        return pages.Image;
    }

    /// <inheritdoc/>
    internal override AltoPages Copied() =>
        new TridentPages([.. Image], _heads, _system, FirstCylinder, Count / (_heads * Sectors));

    /// <inheritdoc/>
    internal override string Format => _heads == T300Heads ? "Trident T-300" : "Trident T-80";

    /// <summary>
    ///  Gets the file system's number on the pack.
    /// </summary>
    internal int System => _system;

    /// <inheritdoc/>
    internal override bool CanStart => false;

    /// <inheritdoc/>
    internal override int NewDirectoryWords => 25000;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   It is in the middle, so that the heads move less between it and the files.
    ///  </para>
    /// </remarks>
    internal override int NewDescriptorLeader(int directoryPages) => (Count / 2) + 1;

    /// <inheritdoc/>
    internal override int TableWord => Bytes / 2;

    /// <inheritdoc/>
    internal override void Describe(Span<ushort> descriptor, int leader)
    {
        // These are the drive's cylinders. The file system's own have words after the ones for the descriptor's pages.
        ((ReadOnlySpan<ushort>)[1, Cylinders, (ushort)_heads, Sectors]).CopyTo(descriptor);
        descriptor[VersionWord] = Version;
        descriptor[ModelWord] = (ushort)(_heads == T300Heads ? 300 : 80);
        descriptor[FirstCylinderWord] = (ushort)FirstCylinder;
        descriptor[CylindersWord] = (ushort)(Count / (_heads * Sectors));
        int pages = (descriptor.Length * 2 / Bytes) + 1;
        for (int page = 0; page < pages; page++)
        {
            descriptor[PagesWord + page] = (ushort)(leader + 1 + page);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   TFU makes one of so many tracks when it is asked to, which need not be whole cylinders. Its table then ends
    ///   first, and the bits of its last word that are past the file system's end are set.
    ///  </para>
    /// </remarks>
    internal override int CountOf(ReadOnlySpan<ushort> descriptor, int tablePages) =>
        descriptor[2] == _heads
            && descriptor[3] == Sectors
            && descriptor[VersionWord] == Version
            && descriptor[FirstCylinderWord] == FirstCylinder
                ? Math.Min(descriptor[CylindersWord] * _heads * Sectors, tablePages)
                : 0;

    /// <inheritdoc/>
    internal override bool CanEndInTable => true;

    private int FirstCylinder => _first / (_heads * Sectors);

    /// <inheritdoc/>
    internal override uint RealAddress(int page)
    {
        (int track, int sector) = Math.DivRem(page + _first, Sectors);
        (int cylinder, int head) = Math.DivRem(track, _heads);
        return ((uint)cylinder << 16) | ((uint)head << 8) | (uint)sector;
    }

    /// <inheritdoc/>
    internal override int PageAt(uint address)
    {
        (uint cylinder, uint head, uint sector) = (address >> 16, address >> 8 & 0xFF, address & 0xFF);
        if (cylinder >= Cylinders || head >= _heads || sector >= Sectors) { return -1; }
        int page = (int)((((cylinder * (uint)_heads) + head) * Sectors) + sector) - _first;
        return page >= 0 && page < Count ? page : -1;
    }

    /// <inheritdoc/>
    internal override AltoLabel Label(int page) => new(
        Address(page, LabelWord + 8),
        Address(page, LabelWord + 6),
        SectorWord(page, LabelWord + 4),
        SectorWord(page, LabelWord + 5),
        new(SectorWord(page, LabelWord), SectorWord(page, LabelWord + 1), SectorWord(page, LabelWord + 2)));

    /// <inheritdoc/>
    internal override void SetLabel(int page, AltoLabel label)
    {
        ReadOnlySpan<ushort> words =
        [
            label.Id.SerialHigh, label.Id.SerialLow, label.Id.Version, 0, label.Characters, label.Number,
            (ushort)(label.Previous >> 16), (ushort)label.Previous, (ushort)(label.Next >> 16), (ushort)label.Next
        ];

        for (int word = 0; word < words.Length; word++) { SetSectorWord(page, LabelWord + word, words[word]); }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Its page number is its virtual address, as TFU writes it.
    ///  </para>
    /// </remarks>
    internal override void SetFree(int page) => SetLabel(page, new(0, 0, 0, (ushort)page, AltoFileId.Free));

    /// <inheritdoc/>
    protected override int SectorAt(int page)
    {
        (int track, int sector) = Math.DivRem(page + _first, Sectors);
        return ((track * Sectors) + ((sector + 1) % Sectors)) * SectorBytes;
    }

    private uint Address(int page, int word) => ((uint)SectorWord(page, word) << 16) | SectorWord(page, word + 1);

    private static int HeadsOf(int length) => length switch
    {
        Cylinders * T80Heads * Sectors * SectorBytes => T80Heads,
        Cylinders * T300Heads * Sectors * SectorBytes => T300Heads,
        _ => 0
    };

    private static ArgumentException Size(byte[] image) =>
        new($"A Trident pack's image is not {image.Length} bytes.", nameof(image));
}
