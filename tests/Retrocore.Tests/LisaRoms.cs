// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using Retrocore.Hosting;
using Retrocore.Machines.Lisa;

namespace Retrocore.Tests;

/// <summary>
///  Builds a Lisa 2 from MAME's <c>lisa2</c>, <c>lisa2fdc</c> and <c>lisavideo</c> sets in
///  <see cref="LisaVideoProms.Directory"/>, with the Rev H boot ROM, or without them from the SDK's byte-identical
///  builds of the chips.
/// </summary>
internal static class LisaRoms
{
    /// <summary>
    ///  Creates the machine at power-up, on the sets' chips or, without them, the SDK's byte-identical builds.
    /// </summary>
    /// <param name="ramSize">The size of main memory.</param>
    /// <param name="doubleSided">
    ///  Whether the floppy drive is Sun Remarketing's 800K drive, with its floppy disk controller ROM, 341-8003-B,
    ///  from the <c>sun800k</c> folder.
    /// </param>
    /// <returns>The machine.</returns>
    public static LisaMachine CreateMachine(int ramSize = 0x10_0000, bool doubleSided = false)
    {
        LisaMachine machine = new(
            BootRom(),
            Chip(VideoProm),
            Chip(CopRom),
            Chip(doubleSided ? SunFloppyRom : FloppyRom),
            Chip(FloppyStateProm),
            ramSize);

        machine.Bus.Floppy.Drive.IsDoubleSided = doubleSided;
        return machine;
    }

    /// <summary>
    ///  The video state PROM, 341-0229-A, in its set's folder.
    /// </summary>
    public const string VideoProm = "lisavideo/341-0229-a.rom";

    /// <summary>
    ///  The COPs' ROM, 341-0064A.
    /// </summary>
    public const string CopRom = "lisa2/341-0064a.u9f";

    /// <summary>
    ///  The floppy disk controller's ROM, 341-0290-B.
    /// </summary>
    public const string FloppyRom = "lisa2fdc/341-0290-b";

    /// <summary>
    ///  Sun Remarketing's floppy disk controller ROM for the 800K drive, 341-8003-B.
    /// </summary>
    public const string SunFloppyRom = "sun800k/341-8003-b";

    /// <summary>
    ///  The floppy disk controller's state PROM, 341-0172-A.
    /// </summary>
    public const string FloppyStateProm = "lisa2/341-0172-a";

    /// <summary>
    ///  Gets a chip: its dump in MAME's set in <see cref="LisaVideoProms.Directory"/>, or the SDK's byte-identical
    ///  build of it without the dump.
    /// </summary>
    /// <param name="chip">The chip, as its set's folder and file: <see cref="VideoProm"/> and the like.</param>
    /// <returns>The chip's bytes.</returns>
    public static byte[] Chip(string chip)
    {
        string path = Path.Join(LisaVideoProms.Directory, chip);
        if (File.Exists(path)) { return File.ReadAllBytes(path); }
        (string source, int origin, int size) = chip switch
        {
            VideoProm => ("VideoStateProm.asm", 0, LisaVideo.StatePromSize),
            CopRom => ("CopRom.asm", 0, LisaCops.RomSize),
            FloppyRom => ("FloppyRom.asm", FloppyRomOrigin, LisaFloppyController.RomSize),
            SunFloppyRom => ("SunFloppyRom.asm", FloppyRomOrigin, LisaFloppyController.RomSize),
            FloppyStateProm => ("FloppyStateProm.asm", 0, LisaFloppyController.StatePromSize),
            _ => throw new ArgumentException($"The SDK builds no {chip}.", nameof(chip))
        };

        return s_sdkChips.GetOrAdd(source, file => Build(file, origin, size)).ToArray();
    }

    /// <summary>
    ///  Gets the Rev H boot ROM: MAME's <c>lisa2</c> chips, interleaved, or the SDK's byte-identical build without
    ///  them.
    /// </summary>
    /// <returns>The ROM's 16K, as the 68000 reads it.</returns>
    public static byte[] BootRom()
    {
        string high = Path.Join(LisaVideoProms.Directory, "lisa2", "341-0175-h");
        string low = Path.Join(LisaVideoProms.Directory, "lisa2", "341-0176-h");
        return File.Exists(high) && File.Exists(low)
            ? Interleave(File.ReadAllBytes(high), File.ReadAllBytes(low))
            : s_sdkChips.GetOrAdd("BootRom.asm", static file => Build(file, BootRomOrigin, LisaBus.BootRomSize)).ToArray();
    }

    // The floppy disk controller's ROM is at $1000 in the 6504's space, the boot ROM at $FE0000 in the 68000's.
    private const int FloppyRomOrigin = 0x1000;
    private const int BootRomOrigin = 0xFE_0000;

    private static readonly ConcurrentDictionary<string, byte[]> s_sdkChips = new();

    // Builds a chip from its SDK source beside the test host.
    private static byte[] Build(string file, int origin, int size) => LisaDebugTarget
        .AssembleChip(Path.Join(LisaDebugTarget.SourceFolder(directory: null), file), origin, size)
        .Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Reads the Rev H boot ROM from MAME's <c>lisa2</c> set, or ends the test inconclusive without it: for tests of
    ///  the dump itself; the rest take <see cref="BootRom"/>.
    /// </summary>
    /// <returns>The ROM's 16K, as the 68000 reads it.</returns>
    public static byte[] BootRomOrSkip()
    {
        string high = Path.Join(LisaVideoProms.Directory, "lisa2", "341-0175-h");
        string low = Path.Join(LisaVideoProms.Directory, "lisa2", "341-0176-h");
        if (!File.Exists(high) || !File.Exists(low))
        {
            Assert.Inconclusive("Set RETROCORE_LISA_ROMS to a folder with MAME's lisa2 set unzipped.");
        }

        return Interleave(File.ReadAllBytes(high), File.ReadAllBytes(low));
    }

    // The boot ROM's two chips hold the high and the low bytes.
    private static byte[] Interleave(byte[] high, byte[] low)
    {
        byte[] boot = new byte[LisaBus.BootRomSize];
        for (int i = 0; i < boot.Length / 2; i++)
        {
            boot[2 * i] = high[i];
            boot[(2 * i) + 1] = low[i];
        }

        return boot;
    }

    /// <summary>
    ///  Runs the machine until the 68000 starts the instruction at <paramref name="address"/>.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="address">The instruction's address.</param>
    /// <param name="seconds">The emulated seconds from power-up to give up at.</param>
    /// <returns>Whether the 68000 got there in time.</returns>
    public static bool RunUntil(LisaMachine machine, uint address, double seconds)
    {
        ulong end = (ulong)(seconds * LisaMachine.ClocksPerSecond);
        while (machine.Clock < end)
        {
            machine.Step();
            if (machine.IsRunning
                && machine.Processor.IsInstructionBoundary
                && !machine.Processor.IsHalted
                && machine.Processor.Registers.ProgramCounter == address)
            {
                return true;
            }
        }

        return false;
    }
}
