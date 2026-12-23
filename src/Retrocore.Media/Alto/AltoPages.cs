// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Alto;

/// <summary>
///  The pages of an Alto disk pack's image, by their virtual disk addresses.
/// </summary>
/// <remarks>
///  <para>
///   The file system is the <i>Alto Operating System Reference Manual</i>'s (October 1979), "Disks &amp; Bfs", section 2.
///   A page is a sector: a 2-word header, an 8-word label and 256 words of data. A virtual address counts the sectors
///   of a track, the tracks of a cylinder and the cylinders; the real one, in a header or a label, is the hardware's:
///   the sector in bits 0-3, the cylinder in 4-12 and the head in 13.
///  </para>
///  <para>
///   The manual names a label's fields but leaves their order to a file of declarations. It is here as every page of
///   Xerox's own packs has it: the next page, the one before, a word of 0, the characters, the page number, and the
///   file's version and serial number.
///  </para>
///  <para>
///   An image has 267 words a sector, each with its low byte first: one of the image's own, then the sector's.
///  </para>
/// </remarks>
internal sealed class AltoPages
{
    /// <summary>
    ///  A page's bytes of data.
    /// </summary>
    internal const int PageBytes = 512;

    /// <summary>
    ///  A page's words of data.
    /// </summary>
    internal const int PageWords = PageBytes / 2;

    /// <summary>
    ///  A cylinder's pages, on both its tracks.
    /// </summary>
    internal const int CylinderPages = Heads * Sectors;

    /// <summary>
    ///  A track's sectors.
    /// </summary>
    internal const int Sectors = 12;

    /// <summary>
    ///  A pack's sides.
    /// </summary>
    internal const int Heads = 2;

    /// <summary>
    ///  A Diablo Model 31 pack's cylinders.
    /// </summary>
    internal const int Model31Cylinders = 203;

    /// <summary>
    ///  A Diablo Model 44 pack's cylinders.
    /// </summary>
    internal const int Model44Cylinders = 406;

    private const int SectorBytes = 267 * 2;
    private const int HeaderAddressWord = 2;
    private const int LabelWord = 3;
    private const int DataWord = 11;

    /// <summary>
    ///  Creates the pages of an image.
    /// </summary>
    /// <param name="image">The image, which the pages' setters change.</param>
    /// <exception cref="ArgumentException">The image is neither model's size.</exception>
    internal AltoPages(byte[] image)
    {
        Image = IsPack(image.Length)
            ? image
            : throw new ArgumentException($"An Alto pack's image is not {image.Length} bytes.", nameof(image));

        Count = image.Length / SectorBytes;
    }

    /// <summary>
    ///  Gets the image.
    /// </summary>
    internal byte[] Image { get; }

    /// <summary>
    ///  Gets the pack's pages.
    /// </summary>
    internal int Count { get; }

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
    internal static AltoPages Create(int cylinders)
    {
        AltoPages pages = new(new byte[cylinders * CylinderPages * SectorBytes]);
        for (int page = 0; page < pages.Count; page++)
        {
            pages.SetSectorWord(page, 0, (ushort)page);
            pages.SetSectorWord(page, HeaderAddressWord, RealAddress(page));
        }

        return pages;
    }

    /// <summary>
    ///  Gets a page's real disk address.
    /// </summary>
    /// <param name="page">The page's virtual address.</param>
    /// <returns>The address.</returns>
    internal static ushort RealAddress(int page) =>
        (ushort)(((page % Sectors) << 12) | ((page / CylinderPages) << 3) | ((page / Sectors % Heads) << 2));

    /// <summary>
    ///  Finds the page at a real disk address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Its virtual address, or -1 when the pack has no such page.</returns>
    internal int PageAt(ushort address)
    {
        int page = ((address >> 3 & 0x1FF) * CylinderPages) + ((address >> 2 & 1) * Sectors) + (address >> 12);
        return page < Count && RealAddress(page) == address ? page : -1;
    }

    /// <summary>
    ///  Gets a page's label.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <returns>The label.</returns>
    internal AltoLabel Label(int page) => new(
        SectorWord(page, LabelWord),
        SectorWord(page, LabelWord + 1),
        SectorWord(page, LabelWord + 3),
        SectorWord(page, LabelWord + 4),
        new(SectorWord(page, LabelWord + 6), SectorWord(page, LabelWord + 7), SectorWord(page, LabelWord + 5)));

    /// <summary>
    ///  Sets a page's label.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <param name="label">The label.</param>
    internal void SetLabel(int page, AltoLabel label)
    {
        ReadOnlySpan<ushort> words =
        [
            label.Next, label.Previous, 0, label.Characters, label.Number, label.Id.Version, label.Id.SerialHigh, label.Id.SerialLow
        ];

        for (int word = 0; word < words.Length; word++) { SetSectorWord(page, LabelWord + word, words[word]); }
    }

    /// <summary>
    ///  Gets a word of a page's data.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <param name="word">The word's place in the data.</param>
    /// <returns>The word.</returns>
    internal ushort Word(int page, int word) => SectorWord(page, DataWord + word);

    /// <summary>
    ///  Sets a word of a page's data.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <param name="word">The word's place in the data.</param>
    /// <param name="value">The word.</param>
    internal void SetWord(int page, int word, ushort value) => SetSectorWord(page, DataWord + word, value);

    /// <summary>
    ///  Copies a page's data, each word's high byte first, as the Alto counts bytes.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <param name="data">Where the first of the bytes go.</param>
    internal void Read(int page, Span<byte> data)
    {
        ReadOnlySpan<byte> stored = Image.AsSpan((page * SectorBytes) + (DataWord * 2), PageBytes);
        for (int index = 0; index < data.Length; index++) { data[index] = stored[index ^ 1]; }
    }

    /// <summary>
    ///  Sets a page's data, as <see cref="Read"/> gives it.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <param name="data">The first of the bytes; the others are 0.</param>
    internal void Write(int page, ReadOnlySpan<byte> data)
    {
        Span<byte> stored = Image.AsSpan((page * SectorBytes) + (DataWord * 2), PageBytes);
        stored.Clear();
        for (int index = 0; index < data.Length; index++) { stored[index ^ 1] = data[index]; }
    }

    /// <summary>
    ///  Copies a page's label and data to another page, as the disk's boot sector is made.
    /// </summary>
    /// <param name="from">The page.</param>
    /// <param name="to">The other page.</param>
    internal void Copy(int from, int to) =>
        Image.AsSpan((from * SectorBytes) + (LabelWord * 2), SectorBytes - (LabelWord * 2))
            .CopyTo(Image.AsSpan((to * SectorBytes) + (LabelWord * 2)));

    private ushort SectorWord(int page, int word) =>
        BinaryPrimitives.ReadUInt16LittleEndian(Image.AsSpan((page * SectorBytes) + (word * 2)));

    private void SetSectorWord(int page, int word, ushort value) =>
        BinaryPrimitives.WriteUInt16LittleEndian(Image.AsSpan((page * SectorBytes) + (word * 2)), value);
}
