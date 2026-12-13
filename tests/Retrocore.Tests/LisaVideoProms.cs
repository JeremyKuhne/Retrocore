// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  Video state PROMs for the Lisa's tests: a synthetic one built here, and Apple's from MAME's sets.
/// </summary>
internal static class LisaVideoProms
{
    /// <summary>
    ///  Gets a synthetic video state PROM with the Lisa's geometry: 56 states a line, 45 words shown on each line
    ///  until video address bit 14 sets, partway into line 364, then vertical sync until bit 8 next sets, when the
    ///  line ends the frame: 370 lines. The interrupt is requested from where bit 14 sets. State 9 of each shown line
    ///  carries a serial number bit.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Apple's PROM, 341-0229-A, makes the same picture and requests the interrupt at the same state, but takes 371
    ///   lines, with its own sync pulses and serial number.
    ///  </para>
    /// </remarks>
    public static byte[] Synthetic { get; } = BuildSynthetic();

    /// <summary>
    ///  Gets COP firmware that runs <c>CLRA</c> at every address, which leaves D, L and G as reset sets them.
    /// </summary>
    public static byte[] IdleCop { get; } = new byte[Retrocore.Machines.Lisa.LisaCops.RomSize];

    /// <summary>
    ///  Gets COP firmware that turns the power on at once and then loops: <c>LBI 0,1</c>, <c>OBD</c> (D at 1, the
    ///  power), and a <c>JP</c> to itself.
    /// </summary>
    public static byte[] PowerOnCop { get; } = BuildPowerOnCop();

    /// <summary>
    ///  Gets a floppy disk controller ROM whose reset vector points at a <c>JMP</c> to itself at <c>$1000</c>, which
    ///  leaves the shared RAM and the latches alone.
    /// </summary>
    public static byte[] IdleFloppy { get; } = BuildIdleFloppy();

    /// <summary>
    ///  Gets a disk state machine PROM that only clears its register.
    /// </summary>
    public static byte[] IdleFloppyState { get; } = new byte[0x100];

    /// <summary>
    ///  Gets the folder holding MAME's <c>lisavideo</c> and <c>macxlvideo</c> sets, each in its folder.
    /// </summary>
    public static string Directory => Environment.GetEnvironmentVariable("RETROCORE_LISA_ROMS")
        ?? Path.Join(ExternalTestData.Root, "lisa-roms", "extract");

    /// <summary>
    ///  Loads a PROM from MAME's sets, or ends the test inconclusive without them.
    /// </summary>
    /// <param name="set">The set's folder, such as <c>lisavideo</c>.</param>
    /// <param name="file">The PROM's name in the set.</param>
    /// <returns>The PROM.</returns>
    public static byte[] Load(string set, string file)
    {
        string path = Path.Join(Directory, set, file);
        if (!File.Exists(path))
        {
            Assert.Inconclusive(
                "Set RETROCORE_LISA_ROMS to a folder with MAME's lisavideo and macxlvideo sets unzipped.");
        }

        return File.ReadAllBytes(path);
    }

    private static byte[] BuildPowerOnCop()
    {
        byte[] rom = new byte[Retrocore.Machines.Lisa.LisaCops.RomSize];
        ReadOnlySpan<byte> program = [0x33, 0x81, 0x33, 0x3E, 0xC4];
        program.CopyTo(rom);
        return rom;
    }

    private static byte[] BuildIdleFloppy()
    {
        byte[] rom = new byte[Retrocore.Machines.Lisa.LisaFloppyController.RomSize];
        rom[0] = 0x4C;          // JMP $1000
        rom[2] = 0x10;
        rom[0xFFD] = 0x10;      // reset vector: $1000
        return rom;
    }

    private static byte[] BuildSynthetic()
    {
        // Bit 0 ends the line, bit 1 is clear in vertical sync, bit 2 fetches, bit 3 ends the frame, bit 4 is
        // clear in composite sync, bit 5 is clear while the interrupt is requested, and bit 7 is a serial number bit.
        byte[] prom = new byte[256];
        for (int count = 0; count < 64; count++)
        {
            byte end = count >= 55 ? (byte)0x01 : (byte)0x00;

            // Address bit 14 clear: a shown line.
            byte shown = count < 45 ? (byte)0x36 : (byte)0x32;
            if (count == 9) { shown |= 0x80; }
            prom[count] = prom[0x40 | count] = (byte)(shown | end);

            // Bit 14 set, bit 8 clear: vertical sync, fetching on as the Lisa's does.
            prom[0x80 | count] = (byte)((count < 45 ? 0x04 : 0x00) | end);

            // Bit 14 and bit 8 set: the frame's last line.
            prom[0xC0 | count] = count >= 55 ? (byte)0x09 : (byte)0x04;
        }

        return prom;
    }
}
