// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  An Atari ST model: what differs between the 68000 machines of the family.
/// </summary>
/// <param name="Id">The machine's id.</param>
/// <param name="Name">Its name.</param>
/// <param name="RamSize">The size of its memory, in bytes, unless it is given another.</param>
public sealed record StModel(string Id, string Name, int RamSize)
{
    private const int Megabyte = 0x10_0000;

    /// <summary>
    ///  The size of the ST's, Mega ST's and STacy's ROM, which holds TOS at <c>$FC0000</c>.
    /// </summary>
    public const int RomSize = 0x3_0000;

    /// <summary>
    ///  The size of the STE's ROM, which holds TOS at <c>$E00000</c>.
    /// </summary>
    public const int SteRomSize = 0x4_0000;

    /// <summary>
    ///  The size of the first 520STs' boot ROM, which loads TOS from a disk.
    /// </summary>
    public const int BootRomSize = 0x4000;

    /// <summary>
    ///  Gets the 520ST and 1040ST of 1985 and 1986, with 512 KB of memory or, as the 1040ST has, 1 MB.
    /// </summary>
    public static StModel St { get; } = new("atarist", "Atari ST", Megabyte);

    /// <summary>
    ///  Gets the Mega ST 2 and Mega ST 4 of 1987, with 2 or 4 MB of memory, the blitter and a clock.
    /// </summary>
    public static StModel MegaSt { get; } = new("megast", "Atari Mega ST", 2 * Megabyte)
    {
        HasBlitter = true,
        HasClock = true,
        RamSizes = [2 * Megabyte, 4 * Megabyte]
    };

    /// <summary>
    ///  Gets the STacy of 1989, a portable ST with 1, 2 or 4 MB of memory, a clock and an LCD panel, whose board has
    ///  no blitter (schematic C103419, Atari, 19 January 1989).
    /// </summary>
    public static StModel Stacy { get; } = new("stacy", "Atari STacy", Megabyte)
    {
        HasClock = true,
        HasLcd = true,
        RamSizes = [Megabyte, 2 * Megabyte, 4 * Megabyte]
    };

    /// <summary>
    ///  Gets the 520STE and 1040STE of 1989, with 512 KB or 1 MB of memory, which its four sockets take to 4 MB: the
    ///  blitter, 4096 colors, scrolling, sampled sound in stereo and two more controller ports.
    /// </summary>
    public static StModel Ste { get; } = new("atariste", "Atari STE", Megabyte)
    {
        HasBlitter = true,
        IsEnhanced = true
    };

    /// <summary>
    ///  Gets the Mega STE of 1991, with 1, 2 or 4 MB of memory: the STE without its controller ports, with a clock, a
    ///  68000 of 8 or 16 MHz, a cache, two more serial ports, a high-density floppy drive and a VME slot.
    /// </summary>
    public static StModel MegaSte { get; } = new("megaste", "Atari Mega STE", 2 * Megabyte)
    {
        HasBlitter = true,
        HasClock = true,
        IsEnhanced = true,
        IsAccelerated = true,
        RamSizes = [Megabyte, 2 * Megabyte, 4 * Megabyte]
    };

    /// <summary>
    ///  Gets the models.
    /// </summary>
    public static IReadOnlyList<StModel> All { get; } = [St, MegaSt, Stacy, Ste, MegaSte];

    /// <summary>
    ///  Gets the sizes of memory the model takes, in bytes: one or two banks of 512 KB or 2 MB.
    /// </summary>
    public IReadOnlyList<int> RamSizes { get; init; } = [Megabyte / 2, Megabyte, 2 * Megabyte, 4 * Megabyte];

    /// <summary>
    ///  Gets whether the model has the bit-block transfer processor (<see cref="StBlitter"/>).
    /// </summary>
    public bool HasBlitter { get; init; }

    /// <summary>
    ///  Gets whether it has a clock that a battery keeps running.
    /// </summary>
    public bool HasClock { get; init; }

    /// <summary>
    ///  Gets whether it has an LCD panel (<see cref="StLcdController"/>), which stands in for a monochrome monitor
    ///  until another monitor is on its port.
    /// </summary>
    public bool HasLcd { get; init; }

    /// <summary>
    ///  Gets the monitor the model comes with, or is taken to have.
    /// </summary>
    public StMonitor Monitor => HasLcd ? StMonitor.Monochrome : StMonitor.Color;

    /// <summary>
    ///  Gets whether it has the STE's chips, with their video and sampled sound, and its ROM.
    /// </summary>
    public bool IsEnhanced { get; init; }

    /// <summary>
    ///  Gets the board clock rate, independent of the current sync mode or CPU speed.
    /// </summary>
    // STE Field Service Manual §§2.5/2.11 and Mega STE schematic rev. 2, sheet 2: 32.084988 MHz divided by four.
    public ulong BoardClocksPerSecond => IsEnhanced ? 8_021_247 : StMachine.ClocksPerSecond;

    /// <summary>
    ///  Gets whether it has what the Mega STE adds to the STE, and not the STE's controller ports.
    /// </summary>
    public bool IsAccelerated { get; init; }

    /// <summary>
    ///  Gets the size of the ROM that holds TOS.
    /// </summary>
    public int TosSize => IsEnhanced ? SteRomSize : RomSize;

    /// <summary>
    ///  Gets the address that ROM starts at.
    /// </summary>
    public uint TosAddress => IsEnhanced ? 0xE0_0000 : 0xFC_0000u;
}
