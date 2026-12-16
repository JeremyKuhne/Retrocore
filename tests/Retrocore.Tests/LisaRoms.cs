// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Lisa;

namespace Retrocore.Tests;

/// <summary>
///  Builds a Lisa 2 from MAME's <c>lisa2</c>, <c>lisa2fdc</c> and <c>lisavideo</c> sets in
///  <see cref="LisaVideoProms.Directory"/>, with the Rev H boot ROM.
/// </summary>
internal static class LisaRoms
{
    /// <summary>
    ///  Creates the machine at power-up, or ends the test inconclusive without the sets.
    /// </summary>
    /// <param name="ramSize">The size of main memory.</param>
    /// <param name="doubleSided">
    ///  Whether the floppy drive is Sun Remarketing's 800K drive, with its floppy disk controller ROM, 341-8003-B,
    ///  from the <c>sun800k</c> folder.
    /// </param>
    /// <returns>The machine.</returns>
    public static LisaMachine CreateMachineOrSkip(int ramSize = 0x10_0000, bool doubleSided = false)
    {
        string[] files =
        [
            Path.Join(LisaVideoProms.Directory, "lisa2", "341-0175-h"),
            Path.Join(LisaVideoProms.Directory, "lisa2", "341-0176-h"),
            Path.Join(LisaVideoProms.Directory, "lisavideo", "341-0229-a.rom"),
            Path.Join(LisaVideoProms.Directory, "lisa2", "341-0064a.u9f"),
            Path.Join(LisaVideoProms.Directory, doubleSided ? "sun800k/341-8003-b" : "lisa2fdc/341-0290-b"),
            Path.Join(LisaVideoProms.Directory, "lisa2", "341-0172-a")
        ];

        if (!files.All(File.Exists))
        {
            Assert.Inconclusive(
                "Set RETROCORE_LISA_ROMS to a folder with MAME's lisa2, lisa2fdc and lisavideo sets unzipped (and sun800k for the 800K drive).");
        }

        byte[] boot = Interleave(File.ReadAllBytes(files[0]), File.ReadAllBytes(files[1]));
        byte[] video = File.ReadAllBytes(files[2]);
        byte[] cop = File.ReadAllBytes(files[3]);
        byte[] floppy = File.ReadAllBytes(files[4]);
        byte[] state = File.ReadAllBytes(files[5]);
        LisaMachine machine = new(boot, video, cop, floppy, state, ramSize);
        machine.Bus.Floppy.Drive.IsDoubleSided = doubleSided;
        return machine;
    }

    /// <summary>
    ///  Reads the Rev H boot ROM from MAME's <c>lisa2</c> set, or ends the test inconclusive without it.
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
