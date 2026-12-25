// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Alto;

/// <summary>
///  The pages of an Alto file system in a disk pack's image, by their virtual disk addresses.
/// </summary>
/// <remarks>
///  <para>
///   The file system is the <i>Alto Operating System Reference Manual</i>'s (October 1979), "Disks &amp; Bfs", section 2.
///   A page is a sector: a 2-word header, a label and the data. A virtual address counts the sectors of a track, the
///   tracks of a cylinder and the cylinders; the real one, in a header or a label, is the hardware's.
///  </para>
///  <para>
///   An image has one word of its own before each sector's, and each word with its low byte first.
///  </para>
/// </remarks>
/// <param name="image">The image, which the pages' setters change.</param>
/// <param name="count">The pages.</param>
/// <param name="pageBytes">A page's bytes of data.</param>
/// <param name="dataWord">The place of the data in an image's sector, in words.</param>
internal abstract class AltoPages(byte[] image, int count, int pageBytes, int dataWord)
{
    /// <summary>
    ///  Gets the image.
    /// </summary>
    internal byte[] Image => image;

    /// <summary>
    ///  Gets how many pages there are.
    /// </summary>
    internal int Count => count;

    /// <summary>
    ///  Gets a page's bytes of data.
    /// </summary>
    internal int PageBytes => pageBytes;

    /// <summary>
    ///  Gets a page's words of data.
    /// </summary>
    internal int PageWords => pageBytes / 2;

    /// <summary>
    ///  Copies the image, to change the copy.
    /// </summary>
    /// <returns>The copy's pages.</returns>
    internal abstract AltoPages Copied();

    /// <summary>
    ///  Gets the pack's kind.
    /// </summary>
    internal abstract string Format { get; }

    /// <summary>
    ///  Gets whether the Alto starts from such a pack. Then page 0 is a copy of the first data page of the file it starts, and
    ///  the main directory's leader page has the pack's shape.
    /// </summary>
    internal abstract bool CanStart { get; }

    /// <summary>
    ///  Gets the words of a new main directory.
    /// </summary>
    internal abstract int NewDirectoryWords { get; }

    /// <summary>
    ///  Gets the page that a new disk descriptor's leader is on, after a main directory of so many pages.
    /// </summary>
    /// <param name="directoryPages">The directory's pages.</param>
    /// <returns>The page.</returns>
    internal abstract int NewDescriptorLeader(int directoryPages);

    /// <summary>
    ///  Gets the place in the disk descriptor of the table of pages in use, in words.
    /// </summary>
    internal abstract int TableWord { get; }

    /// <summary>
    ///  Sets the words of a new disk descriptor that say what the pack is.
    /// </summary>
    /// <param name="descriptor">The descriptor's words.</param>
    /// <param name="leader">The page that its leader is on; the others follow.</param>
    internal abstract void Describe(Span<ushort> descriptor, int leader);

    /// <summary>
    ///  Gets how many pages a disk descriptor's file system has.
    /// </summary>
    /// <param name="descriptor">The descriptor's first 32 words.</param>
    /// <param name="tablePages">The pages that its table has bits for.</param>
    /// <returns>The pages, or 0 when it is not of this kind of pack.</returns>
    internal abstract int CountOf(ReadOnlySpan<ushort> descriptor, int tablePages);

    /// <summary>
    ///  Gets whether the file system can end up to 15 pages before the ones that <see cref="CountOf"/> gives, which only the
    ///  bits at the end of its table then show.
    /// </summary>
    internal abstract bool CanEndInTable { get; }

    /// <summary>
    ///  Gets a page's real disk address.
    /// </summary>
    /// <param name="page">The page's virtual address.</param>
    /// <returns>The address.</returns>
    internal abstract uint RealAddress(int page);

    /// <summary>
    ///  Finds the page at a real disk address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Its virtual address, or -1 when there is no such page.</returns>
    internal abstract int PageAt(uint address);

    /// <summary>
    ///  Gets a page's label.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <returns>The label.</returns>
    internal abstract AltoLabel Label(int page);

    /// <summary>
    ///  Sets a page's label.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <param name="label">The label.</param>
    internal abstract void SetLabel(int page, AltoLabel label);

    /// <summary>
    ///  Labels a page as free.
    /// </summary>
    /// <param name="page">The page.</param>
    internal abstract void SetFree(int page);

    /// <summary>
    ///  Gets a word of a page's data.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <param name="word">The word's place in the data.</param>
    /// <returns>The word.</returns>
    internal ushort Word(int page, int word) => SectorWord(page, dataWord + word);

    /// <summary>
    ///  Sets a word of a page's data.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <param name="word">The word's place in the data.</param>
    /// <param name="value">The word.</param>
    internal void SetWord(int page, int word, ushort value) => SetSectorWord(page, dataWord + word, value);

    /// <summary>
    ///  Copies a page's data, each word's high byte first, as the Alto counts bytes.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <param name="data">Where the first of the bytes go.</param>
    internal void Read(int page, Span<byte> data)
    {
        ReadOnlySpan<byte> stored = Data(page);
        for (int index = 0; index < data.Length; index++) { data[index] = stored[index ^ 1]; }
    }

    /// <summary>
    ///  Sets a page's data, as <see cref="Read"/> gives it.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <param name="data">The first of the bytes; the others are 0.</param>
    internal void Write(int page, ReadOnlySpan<byte> data)
    {
        Span<byte> stored = Data(page);
        stored.Clear();
        for (int index = 0; index < data.Length; index++) { stored[index ^ 1] = data[index]; }
    }

    /// <summary>
    ///  Gets the place of a page's sector in the image, in bytes.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <returns>The place.</returns>
    protected abstract int SectorAt(int page);

    /// <summary>
    ///  Gets a word of a page's sector.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <param name="word">The word, 0 being the image's own.</param>
    /// <returns>The word.</returns>
    protected ushort SectorWord(int page, int word) =>
        BinaryPrimitives.ReadUInt16LittleEndian(image.AsSpan(SectorAt(page) + (word * 2)));

    /// <summary>
    ///  Sets a word of a page's sector.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <param name="word">The word, 0 being the image's own.</param>
    /// <param name="value">The word.</param>
    protected void SetSectorWord(int page, int word, ushort value) =>
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(SectorAt(page) + (word * 2)), value);

    private Span<byte> Data(int page) => image.AsSpan(SectorAt(page) + (dataWord * 2), pageBytes);
}
