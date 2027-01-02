// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  An MSX's ROMs: the BIOS and MSX BASIC, 32K, an MSX2's extension of them, 16K, and the others of the FS-A1WX and
///  FS-A1ST.
/// </summary>
public sealed class MsxRoms
{
    /// <summary>
    ///  The ROM's size.
    /// </summary>
    public const int BiosSize = 0x8000;

    /// <summary>
    ///  The size of an MSX2's extension ROM.
    /// </summary>
    public const int SubRomSize = 0x4000;

    /// <summary>
    ///  The size of the FS-A1WX's Kanji driver.
    /// </summary>
    public const int KanjiDriverSize = 0x8000;

    /// <summary>
    ///  The size of the FS-A1WX's MSX-MUSIC ROM.
    /// </summary>
    public const int MusicSize = 0x4000;

    // Where the FS-A1ST's are in its 4 MB.
    private const int StBios = 0x5_0000;
    private const int StDisk = 0x6_0000;
    private const int StSubRom = 0x7_0000;
    private const int StKanjiDriver = 0x7_4000;
    private const int StMusic = 0x7_C000;

    /// <summary>
    ///  Creates the ROM set.
    /// </summary>
    /// <param name="bios">The 32K ROM, copied: for the SVI-728, MAME's <c>svi728</c> set's <c>728bios.rom</c>.</param>
    /// <exception cref="ArgumentException">The ROM is not 32K.</exception>
    public MsxRoms(ReadOnlySpan<byte> bios)
    {
        if (bios.Length != BiosSize)
        {
            throw new ArgumentException($"An MSX's BIOS and BASIC are 32K, not {bios.Length} bytes.", nameof(bios));
        }

        Bios = bios.ToArray();
    }

    /// <summary>
    ///  Creates an MSX2's ROM set.
    /// </summary>
    /// <param name="bios">
    ///  The 32K ROM, copied: for the NMS 8250, MAME's <c>nms8250</c> set's <c>d23c256eac.ic119</c>.
    /// </param>
    /// <param name="subRom">The 16K extension ROM, copied: that set's <c>d23128ec.ic118</c>.</param>
    /// <exception cref="ArgumentException">A ROM is the wrong size.</exception>
    public MsxRoms(ReadOnlySpan<byte> bios, ReadOnlySpan<byte> subRom)
        : this(bios)
    {
        if (subRom.Length != SubRomSize)
        {
            throw new ArgumentException($"An MSX2's extension ROM is 16K, not {subRom.Length} bytes.", nameof(subRom));
        }

        SubRom = subRom.ToArray();
    }

    /// <summary>
    ///  Creates the FS-A1WX's ROM set, but for its disk interface's.
    /// </summary>
    /// <param name="bios">The 32K ROM, copied: MAME's <c>fsa1wx</c> set's <c>a1wxbios.rom</c>.</param>
    /// <param name="subRom">The 16K extension ROM, copied: that set's <c>a1wxext.rom</c>.</param>
    /// <param name="kanjiDriver">The 32K Kanji driver, copied: <c>a1wxkdr.rom</c>.</param>
    /// <param name="music">The 16K MSX-MUSIC ROM, copied: <c>a1wxmusp.rom</c>.</param>
    /// <param name="firmware">The 2 MB of built-in programs, copied: <c>a1wxfirm.rom</c>.</param>
    /// <param name="kanjiFont">The 256K Kanji ROM, copied: <c>a1wxkfn.rom</c>.</param>
    /// <exception cref="ArgumentException">A ROM is the wrong size.</exception>
    public MsxRoms(
        ReadOnlySpan<byte> bios,
        ReadOnlySpan<byte> subRom,
        ReadOnlySpan<byte> kanjiDriver,
        ReadOnlySpan<byte> music,
        ReadOnlySpan<byte> firmware,
        ReadOnlySpan<byte> kanjiFont)
        : this(bios, subRom)
    {
        KanjiDriver = Copy(kanjiDriver, KanjiDriverSize, "Kanji driver", nameof(kanjiDriver));
        Music = Copy(music, MusicSize, "MSX-MUSIC ROM", nameof(music));
        Firmware = Copy(firmware, MsxFirmware.RomSize, "firmware", nameof(firmware));
        KanjiFont = Copy(kanjiFont, MsxKanjiRom.Size, "Kanji ROM", nameof(kanjiFont));
    }

    // An FS-A1ST's, out of its 4 MB.
    private MsxRoms(byte[] firmware, ReadOnlySpan<byte> kanjiFont)
        : this(firmware.AsSpan(StBios, BiosSize), firmware.AsSpan(StSubRom, SubRomSize))
    {
        KanjiDriver = firmware.AsMemory(StKanjiDriver, KanjiDriverSize);
        Music = firmware.AsMemory(StMusic, MusicSize);
        DiskRom = firmware.AsMemory(StDisk, MsxTc8566DiskInterface.StRomSize);
        Firmware = firmware;
        KanjiFont = Copy(kanjiFont, MsxKanjiRom.Size, "Kanji ROM", nameof(kanjiFont));
    }

    /// <summary>
    ///  Creates the ROM set of an FS-A1WX without its built-in programs, which has <c>$FF</c> where they are and still
    ///  starts BASIC.
    /// </summary>
    /// <param name="bios">The 32K BIOS and BASIC, copied.</param>
    /// <param name="subRom">The 16K extension ROM, copied.</param>
    /// <param name="kanjiDriver">The 32K Kanji driver, copied.</param>
    /// <param name="music">The 16K MSX-MUSIC ROM, copied.</param>
    /// <param name="kanjiFont">The 256K Kanji ROM, copied.</param>
    /// <returns>The ROM set.</returns>
    /// <exception cref="ArgumentException">A ROM is the wrong size.</exception>
    public static MsxRoms CreateFsA1wxWithoutPrograms(
        ReadOnlySpan<byte> bios,
        ReadOnlySpan<byte> subRom,
        ReadOnlySpan<byte> kanjiDriver,
        ReadOnlySpan<byte> music,
        ReadOnlySpan<byte> kanjiFont)
    {
        return new(bios, subRom, kanjiDriver, music, Blank(MsxFirmware.RomSize), kanjiFont);
    }

    /// <summary>
    ///  Creates the FS-A1ST's ROM set: the system IC has all but the Kanji ROM in one space.
    /// </summary>
    /// <param name="firmware">The 4 MB, copied: MAME's <c>fsa1st</c> set's <c>a1stfirm.rom</c>.</param>
    /// <param name="kanjiFont">The 256K Kanji ROM, copied: that set's <c>a1stkfn.rom</c>.</param>
    /// <returns>The ROM set, with <see cref="DiskRom"/>.</returns>
    /// <exception cref="ArgumentException">A ROM is the wrong size.</exception>
    /// <remarks>
    ///  <para>
    ///   Where each is within the 4 MB is by what is there: the technical guide has only their slots.
    ///  </para>
    /// </remarks>
    public static MsxRoms CreateFsA1st(ReadOnlySpan<byte> firmware, ReadOnlySpan<byte> kanjiFont) =>
        firmware.Length == MsxFirmware.StRomSize
            ? new(firmware.ToArray(), kanjiFont)
            : throw new ArgumentException($"An FS-A1ST's firmware is 4 MB, not {firmware.Length} bytes.", nameof(firmware));

    /// <summary>
    ///  Creates the ROM set of an FS-A1ST without its built-in programs, which has <c>$FF</c> where they are and still
    ///  starts BASIC.
    /// </summary>
    /// <param name="bios">The 32K BIOS and BASIC, copied.</param>
    /// <param name="subRom">The 16K extension ROM, copied.</param>
    /// <param name="kanjiDriver">The 32K Kanji driver, copied.</param>
    /// <param name="music">The 16K MSX-MUSIC ROM, copied.</param>
    /// <param name="diskRom">The disk interface's 64K, copied.</param>
    /// <param name="kanjiFont">The 256K Kanji ROM, copied.</param>
    /// <returns>The ROM set.</returns>
    /// <exception cref="ArgumentException">A ROM is the wrong size.</exception>
    public static MsxRoms CreateFsA1stWithoutPrograms(
        ReadOnlySpan<byte> bios,
        ReadOnlySpan<byte> subRom,
        ReadOnlySpan<byte> kanjiDriver,
        ReadOnlySpan<byte> music,
        ReadOnlySpan<byte> diskRom,
        ReadOnlySpan<byte> kanjiFont)
    {
        byte[] firmware = Blank(MsxFirmware.StRomSize);
        Put(bios, StBios, BiosSize, "BIOS", nameof(bios));
        Put(subRom, StSubRom, SubRomSize, "extension ROM", nameof(subRom));
        Put(kanjiDriver, StKanjiDriver, KanjiDriverSize, "Kanji driver", nameof(kanjiDriver));
        Put(music, StMusic, MusicSize, "MSX-MUSIC ROM", nameof(music));
        Put(diskRom, StDisk, MsxTc8566DiskInterface.StRomSize, "disk ROM", nameof(diskRom));
        return new(firmware, kanjiFont);

        void Put(ReadOnlySpan<byte> rom, int offset, int size, string name, string parameter) =>
            Copy(rom, size, name, parameter).CopyTo(firmware, offset);
    }

    /// <summary>
    ///  Gets the FS-A1WX's or FS-A1ST's Kanji driver, empty for another model.
    /// </summary>
    public ReadOnlyMemory<byte> KanjiDriver { get; }

    /// <summary>
    ///  Gets the FS-A1WX's or FS-A1ST's MSX-MUSIC ROM, empty for another model.
    /// </summary>
    public ReadOnlyMemory<byte> Music { get; }

    /// <summary>
    ///  Gets the FS-A1WX's or FS-A1ST's built-in programs, empty for another model. Without a dump
    ///  of them it is <c>$FF</c> but for the FS-A1ST's other ROMs.
    /// </summary>
    public ReadOnlyMemory<byte> Firmware { get; }

    /// <summary>
    ///  Gets whether <see cref="Firmware"/> has the Panasonics' built-in programs.
    /// </summary>
    public bool HasPrograms
    {
        get
        {
            // The FS-A1ST's has the other ROMs among the programs.
            ReadOnlySpan<byte> firmware = Firmware.Span;
            return firmware.Length == MsxFirmware.StRomSize
                ? firmware[..StBios].ContainsAnyExcept((byte)0xFF) || firmware[(StMusic + MusicSize)..].ContainsAnyExcept((byte)0xFF)
                : firmware.ContainsAnyExcept((byte)0xFF);
        }
    }

    /// <summary>
    ///  Gets the FS-A1ST's disk interface's ROM, 64K, empty for another model, whose is a file of its own.
    /// </summary>
    public ReadOnlyMemory<byte> DiskRom { get; }

    /// <summary>
    ///  Gets the FS-A1WX's or FS-A1ST's Kanji ROM, empty for another model.
    /// </summary>
    public ReadOnlyMemory<byte> KanjiFont { get; }

    /// <summary>
    ///  Gets the extension ROM, empty for an MSX.
    /// </summary>
    public ReadOnlyMemory<byte> SubRom { get; }

    /// <summary>
    ///  Gets the BIOS and BASIC.
    /// </summary>
    public ReadOnlyMemory<byte> Bios { get; }

    private static byte[] Blank(int size)
    {
        byte[] blank = new byte[size];
        blank.AsSpan().Fill(0xFF);
        return blank;
    }

    private static byte[] Copy(ReadOnlySpan<byte> rom, int size, string name, string parameter) => rom.Length == size
        ? rom.ToArray()
        : throw new ArgumentException($"The {name} is {size} bytes, not {rom.Length}.", parameter);
}
