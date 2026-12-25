// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Alto;

/// <summary>
///  The pages of a Diablo disk pack's image: 256 words of data and an 8-word label.
/// </summary>
/// <remarks>
///  <para>
///   A real disk address is a word, with the sector in bits 0-3, the cylinder in 4-12 and the head in 13, bit 0 being the
///   highest.
///  </para>
///  <para>
///   The manual names a label's fields but leaves their order to a file of declarations. It is here as every page of
///   Xerox's own packs has it: the next page, the one before, a word of 0, the characters, the page number, and the
///   file's version and serial number.
///  </para>
/// </remarks>
internal sealed class DiabloPages : AltoPages
{
    /// <summary>
    ///  A page's bytes of data.
    /// </summary>
    internal const int Bytes = 512;

    /// <summary>
    ///  A cylinder's pages, on both its tracks.
    /// </summary>
    internal const int CylinderPages = Heads * Sectors;

    /// <summary>
    ///  A Model 31 pack's cylinders.
    /// </summary>
    internal const int Model31Cylinders = 203;

    /// <summary>
    ///  A Model 44 pack's cylinders.
    /// </summary>
    internal const int Model44Cylinders = 406;

    private const int Sectors = 12;
    private const int Heads = 2;
    private const int SectorBytes = 267 * 2;
    private const int HeaderAddressWord = 2;
    private const int LabelWord = 3;
    private const int DataWord = 11;

    /// <summary>
    ///  Creates the pages of an image.
    /// </summary>
    /// <param name="image">The image, which the pages' setters change.</param>
    /// <exception cref="ArgumentException">The image is neither model's size.</exception>
    internal DiabloPages(byte[] image) : base(image, image.Length / SectorBytes, Bytes, DataWord)
    {
        if (!IsPack(image.Length))
        {
            throw new ArgumentException($"A Diablo pack's image is not {image.Length} bytes.", nameof(image));
        }
    }

    /// <summary>
    ///  Gets whether an image is the size of a pack.
    /// </summary>
    /// <param name="length">The image's length.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsPack(int length) =>
        length is Model31Cylinders * CylinderPages * SectorBytes or Model44Cylinders * CylinderPages * SectorBytes;

    /// <summary>
    ///  Makes a pack whose sectors have their addresses and no more.
    /// </summary>
    /// <param name="cylinders">The pack's cylinders.</param>
    /// <returns>The pages.</returns>
    internal static DiabloPages Create(int cylinders)
    {
        DiabloPages pages = new(new byte[cylinders * CylinderPages * SectorBytes]);
        for (int page = 0; page < pages.Count; page++)
        {
            pages.SetSectorWord(page, 0, (ushort)page);
            pages.SetSectorWord(page, HeaderAddressWord, (ushort)pages.RealAddress(page));
        }

        return pages;
    }

    /// <inheritdoc/>
    internal override AltoPages Copied() => new DiabloPages([.. Image]);

    /// <inheritdoc/>
    internal override string Format => Count == Model44Cylinders * CylinderPages ? "Diablo 44" : "Diablo 31";

    /// <inheritdoc/>
    internal override bool CanStart => true;

    /// <inheritdoc/>
    internal override int NewDirectoryWords => 3000;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Both files' pages are the pack's first, in order.
    ///  </para>
    /// </remarks>
    internal override int NewDescriptorLeader(int directoryPages) => 1 + directoryPages;

    /// <inheritdoc/>
    internal override int TableWord => 16;

    /// <inheritdoc/>
    internal override void Describe(Span<ushort> descriptor, int leader) =>
        ((ReadOnlySpan<ushort>)[1, (ushort)(Count / CylinderPages), Heads, Sectors]).CopyTo(descriptor);

    /// <inheritdoc/>
    internal override int CountOf(ReadOnlySpan<ushort> descriptor, int tablePages) =>
        descriptor[2] == Heads && descriptor[3] == Sectors && descriptor[1] * CylinderPages <= tablePages
            ? descriptor[1] * CylinderPages
            : 0;

    /// <inheritdoc/>
    internal override bool CanEndInTable => false;

    /// <inheritdoc/>
    internal override uint RealAddress(int page) =>
        (uint)(((page % Sectors) << 12) | ((page / CylinderPages) << 3) | ((page / Sectors % Heads) << 2));

    /// <inheritdoc/>
    internal override int PageAt(uint address)
    {
        int page = ((int)(address >> 3 & 0x1FF) * CylinderPages) + ((int)(address >> 2 & 1) * Sectors) + (int)(address >> 12);
        return page < Count && RealAddress(page) == address ? page : -1;
    }

    /// <inheritdoc/>
    internal override AltoLabel Label(int page) => new(
        SectorWord(page, LabelWord),
        SectorWord(page, LabelWord + 1),
        SectorWord(page, LabelWord + 3),
        SectorWord(page, LabelWord + 4),
        new(SectorWord(page, LabelWord + 6), SectorWord(page, LabelWord + 7), SectorWord(page, LabelWord + 5)));

    /// <inheritdoc/>
    internal override void SetLabel(int page, AltoLabel label)
    {
        ReadOnlySpan<ushort> words =
        [
            (ushort)label.Next, (ushort)label.Previous, 0, label.Characters, label.Number, label.Id.Version, label.Id.SerialHigh, label.Id.SerialLow
        ];

        for (int word = 0; word < words.Length; word++) { SetSectorWord(page, LabelWord + word, words[word]); }
    }

    /// <inheritdoc/>
    internal override void SetFree(int page) => SetLabel(page, new(0, 0, 0, 0, AltoFileId.Free));

    /// <summary>
    ///  Copies a page's label and data to another page, as the disk's boot sector is made.
    /// </summary>
    /// <param name="from">The page.</param>
    /// <param name="to">The other page.</param>
    internal void Copy(int from, int to) =>
        Image.AsSpan((from * SectorBytes) + (LabelWord * 2), SectorBytes - (LabelWord * 2))
            .CopyTo(Image.AsSpan((to * SectorBytes) + (LabelWord * 2)));

    /// <inheritdoc/>
    protected override int SectorAt(int page) => page * SectorBytes;
}
