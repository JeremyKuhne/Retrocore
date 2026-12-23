// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The parts of the Apple IIgs's memory that the hardware and the firmware give a use: the screens, and what the
///  firmware keeps in banks <c>$E0</c> and <c>$E1</c>, by Apple's "Cortland Banks $E0/$E1 Memory Map" of May 1986.
/// </summary>
/// <remarks>
///  <para>
///   That map is older than ROM 00, and where the ROMs' code differs from it, the ROMs' use is here: the Memory
///   Manager's fixed handles run to <c>$E1/1AFF</c>, the Scheduler has the end of the Desk Manager's buffer, and the
///   Desktop Bus tools keep variables at <c>$E1/03D0</c>, in the map a queue. Memory that neither the map
///   nor the ROMs use has no region. Bank <c>$E1</c>'s hi-res pages are named as the Super Hi-Res screen they are
///   part of.
///  </para>
/// </remarks>
internal static class Apple2gsRegions
{
    private const int AuxiliaryBank = 0x01_0000;
    private const int MainSlowBank = 0xE0_0000;
    private const int AuxiliarySlowBank = 0xE1_0000;

    /// <summary>
    ///  Gets the regions, by address.
    /// </summary>
    internal static IReadOnlyList<DebugRegion> All { get; } =
    [
        new("Zero page", 0x0000, 0x100, "ram"),
        new("Stack page", 0x0100, 0x100, "ram"),
        .. Screens(0, ""),
        .. Screens(AuxiliaryBank, "Auxiliary "),

        Ram(MainSlowBank, "Desk Manager's kept stack page", 0x0300, 0x03FF),
        .. Screens(MainSlowBank, ""),
        Ram(MainSlowBank, "Desk Manager's buffer", 0x0C00, 0x1DDD),
        Ram(MainSlowBank, "Scheduler's tasks", 0x1DDE, 0x1DEF),
        Ram(MainSlowBank, "QuickDraw II's vectors", 0x1E00, 0x1FFF),

        Ram(AuxiliarySlowBank, "Firmware vectors", 0x0000, 0x00BF),
        Ram(AuxiliarySlowBank, "Monitor's and tools' variables", 0x00C0, 0x02B7),
        Ram(AuxiliarySlowBank, "Mouse clamps", 0x02B8, 0x02BF),
        Ram(AuxiliarySlowBank, "Battery RAM's copy", 0x02C0, 0x03BF),
        Ram(AuxiliarySlowBank, "Tool Locator's variables", 0x03C0, 0x03CF),
        Ram(AuxiliarySlowBank, "Desktop Bus variables", 0x03D0, 0x03DF),
        Ram(AuxiliarySlowBank, "Clock's buffer", 0x03E0, 0x03FF),
        Text(AuxiliarySlowBank, "Auxiliary text page 1", 0x0400),
        Text(AuxiliarySlowBank, "Auxiliary text page 2", 0x0800),
        Ram(AuxiliarySlowBank, "Disk ports' buffer and variables", 0x0C00, 0x0FCF),
        Ram(AuxiliarySlowBank, "Miscellaneous Tool Set's variables", 0x0FD0, 0x0FD5),
        Ram(AuxiliarySlowBank, "Desktop Bus variables", 0x0FD6, 0x0FFB),
        Ram(AuxiliarySlowBank, "Serial ports' variables", 0x0FFC, 0x0FFF),
        Ram(AuxiliarySlowBank, "AppleTalk", 0x1000, 0x14E1),
        Ram(AuxiliarySlowBank, "Disk ports' variables", 0x14E2, 0x1549),
        Ram(AuxiliarySlowBank, "Desktop Bus device list", 0x154A, 0x1589),
        Ram(AuxiliarySlowBank, "Serial ports' variables", 0x158A, 0x15A9),
        Ram(AuxiliarySlowBank, "Text Tool Set's variables", 0x15AA, 0x15C0),
        Ram(AuxiliarySlowBank, "Serial ports' variables", 0x15C1, 0x15CC),
        Ram(AuxiliarySlowBank, "Memory Manager's variables", 0x15FE, 0x1AFF),
        Ram(AuxiliarySlowBank, "Sound Tool Set's variables", 0x1DB0, 0x1DCF),
        Ram(AuxiliarySlowBank, "Miscellaneous Tool Set's variables", 0x1DD0, 0x1DD7),
        Ram(AuxiliarySlowBank, "Serial ports' buffers", 0x1DD8, 0x1FFF),
        new("Super Hi-Res pixels", AuxiliarySlowBank + 0x2000, 0x7D00, "video", SuperHiResPixel),
        new("Super Hi-Res line control bytes", AuxiliarySlowBank + 0x9D00, 200, "video", line => $"line {line}"),
        new("Super Hi-Res palettes", AuxiliarySlowBank + 0x9E00, 0x200, "video", PaletteColor)
    ];

    // The IIe's screens, which a bank has two pages of.
    private static DebugRegion[] Screens(int bank, string prefix)
    {
        string text = prefix.Length == 0 ? "Text" : $"{prefix}text";
        string hires = prefix.Length == 0 ? "Hi-res" : $"{prefix}hi-res";
        return
        [
            Text(bank, $"{text} page 1", 0x0400),
            Text(bank, $"{text} page 2", 0x0800),
            new($"{hires} page 1", bank + 0x2000, 0x2000, "video", DebugRegion.AppleHires),
            new($"{hires} page 2", bank + 0x4000, 0x2000, "video", DebugRegion.AppleHires)
        ];
    }

    private static DebugRegion Text(int bank, string name, int start) =>
        new(name, bank + start, 0x400, "video", DebugRegion.AppleText);

    private static DebugRegion Ram(int bank, string name, int first, int last) =>
        new(name, bank + first, last - first + 1, "ram");

    private static string SuperHiResPixel(int offset) => $"line {offset / 160}, byte {offset % 160}";

    private static string PaletteColor(int offset) => $"palette {offset / 32}, color {offset % 32 / 2}";
}
