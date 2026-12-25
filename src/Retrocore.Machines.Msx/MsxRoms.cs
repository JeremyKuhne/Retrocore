// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  An MSX's ROMs: the BIOS and MSX BASIC, 32K, an MSX2's extension of them, 16K, and the FS-A1WX's others.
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

    /// <summary>
    ///  Gets the FS-A1WX's Kanji driver, empty for another model.
    /// </summary>
    public ReadOnlyMemory<byte> KanjiDriver { get; }

    /// <summary>
    ///  Gets the FS-A1WX's MSX-MUSIC ROM, empty for another model.
    /// </summary>
    public ReadOnlyMemory<byte> Music { get; }

    /// <summary>
    ///  Gets the FS-A1WX's built-in programs, empty for another model.
    /// </summary>
    public ReadOnlyMemory<byte> Firmware { get; }

    /// <summary>
    ///  Gets the FS-A1WX's Kanji ROM, empty for another model.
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

    private static byte[] Copy(ReadOnlySpan<byte> rom, int size, string name, string parameter) => rom.Length == size
        ? rom.ToArray()
        : throw new ArgumentException($"An FS-A1WX's {name} is {size} bytes, not {rom.Length}.", parameter);
}
