// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media.Commodore;
using System.IO.Compression;

namespace Retrocore.Tests;

/// <summary>
///  A sample of MAME's <c>c64_flop</c> and <c>c64_cart</c> lists, which <see cref="C64DiskTests"/> and
///  <see cref="C64CartridgeTests"/> run on the 64, run in the 128's C64 mode: plain loads, a fast loader that times
///  its own transfers over the serial bus, and a cartridge of each of several boards; and of the 128's own
///  <c>c128_cart</c> and <c>c128_rom</c> lists in C128 mode.
/// </summary>
/// <remarks>
///  <para>
///   The lists come from the plans repository's <c>c64-media</c> and <c>c128-media</c> folders (<see cref="TestMedia"/>);
///   without them the tests are inconclusive. The disk tests start C64 mode by writing the MCR on the 64's ROMs (<see
///   cref="C128MachineTests.SixtyFourRoms"/>), the dumps or the SDK's build; the cartridges start it as the 128's
///   kernal does, from the cartridge's GAME and EXROM at reset, so they run on the 128's ROMs, the dumps or the SDK's
///   builds.
///  </para>
/// </remarks>
[TestClass]
public class C128MameMediaTests
{
    private const ulong Second = 1_022_727;

    /// <summary>
    ///  A disk from the list loads with <c>LOAD"*",8</c> to BASIC's start.
    /// </summary>
    /// <param name="software">The list's name for the disk.</param>
    [TestMethod]
    [DataRow("c64demo")]
    [DataRow("bldrdash")]
    public void MameDiskLoads(string software)
    {
        C128Machine machine = DiskMachine(software);
        C128TapeTests.Type(machine, "LOAD\"*\",8\r");
        C128TapeTests.WaitForReady(machine);
        string screen = C128TapeTests.Screen(machine);
        StringAssert.Contains(screen, "LOADING");
        Assert.IsFalse(screen.Contains("ERROR", StringComparison.Ordinal), screen);
        int end = machine.Bus.Ram[0x2D] | (machine.Bus.Ram[0x2E] << 8);
        Assert.IsTrue(end > 0x0810, "a program loaded");
    }

    /// <summary>
    ///  The Second Reality demo's fast loader, which puts code in the drive's RAM and moves bytes over CLK and DATA on
    ///  its own timing, loads it to its menu, as it does on the 64: the drive runs against the 128's 1 MHz cycle as it
    ///  does against the 64's.
    /// </summary>
    [TestMethod]
    public void AFastLoaderLoads()
    {
        const string Menu = "1 - AUTOSTART DEMO";
        C128Machine machine = DiskMachine("2ndreal");
        Cbm1541 drive = (Cbm1541)machine.Disks[0];
        drive.Drive.SetWriteProtected(writeProtected: true);
        C128TapeTests.Type(machine, "LOAD\"*\",8,1\r");
        C128TapeTests.WaitForReady(machine);
        C128TapeTests.Type(machine, "RUN\r");
        bool ranInDrive = false;
        for (int tenth = 0; tenth < 600 && !Shows(machine, Menu); tenth++)
        {
            machine.RunUntil(static _ => false, Second / 10);
            ranInDrive |= drive.Processor.Registers.ProgramCounter < 0x0800;
        }

        Assert.IsTrue(Shows(machine, Menu), C128TapeTests.Screen(machine));
        Assert.IsTrue(ranInDrive, "the loader ran code it put in the drive's RAM");
    }

    /// <summary>
    ///  A cartridge from the list, written as a <c>.crt</c> and read back, starts the 128 in C64 mode and shows its
    ///  screen. The sample covers an Ultimax board, an 8K board, Magic Desk and Fun Play bank switching, the C64GS's
    ///  System 3 board and Action Replay's freezer.
    /// </summary>
    /// <param name="software">The list's name for the cartridge.</param>
    /// <param name="text">Text the cartridge's screen shows.</param>
    [TestMethod]
    [DataRow("deadtest", "DEAD TEST")]
    [DataRow("pthelp", "PRINT TECHNIK-HELP")]
    [DataRow("magicdsk", "MAGIC DESK I")]
    [DataRow("funplay", "F A S T   F O O D")]
    [DataRow("c64gs", "FIENDISH FREDDY")]
    [DataRow("ar6", "ACTION REPLAY PROFESSIONAL  V6.0")]
    public void MameCartridgeStarts(string software, string text)
    {
        C64Cartridge cartridge = C64Cartridge.Load(C64CartridgeTests.FromList(software).ToCrt(), software);
        C128Machine machine = C128MachineTests.Machine();
        machine.Bus.InsertCartridge(cartridge);
        machine.Reset();
        for (int tenth = 0; tenth < 300 && !Shows(machine, text); tenth++)
        {
            machine.RunUntil(static _ => false, Second / 10);
        }

        Assert.IsTrue(machine.Mmu.C64Mode, "the cartridge's lines start C64 mode");
        Assert.IsTrue(Shows(machine, text), C128TapeTests.Screen(machine));
    }

    /// <summary>
    ///  A cartridge of MAME's <c>c128_cart</c> list, or a function ROM of its <c>c128_rom</c> list in the socket inside,
    ///  starts in C128 mode and shows its screen.
    /// </summary>
    /// <param name="list">The list.</param>
    /// <param name="software">The list's name for the software.</param>
    /// <param name="file">The chip's file.</param>
    /// <param name="text">Text the screen shows.</param>
    [TestMethod]
    [DataRow("c128_cart", "c128diag", "c128diag.bin", "C-128 DIAGNOSTIC REV 1.1")]
    [DataRow("c128_cart", "c128dg40", "c128diag_588121.bin", "C-128/40 DIAGNOSTIC REV 588121")]
    [DataRow("c128_cart", "mach128", "mach_128_v1a.bin", "MACH-128 V.1A WITH WARP DRIVE!")]
    [DataRow("c128_rom", "keydos", "keydos.bin", "TO ACTIVATE KEYDOS ROM.")]
    [DataRow("c128_rom", "servant", "servant.bin", "The Servant V4.84")]
    public void A128CartridgeStarts(string list, string software, string file, string text)
    {
        string zip = TestMedia.PathOf("c128-media", "extract", list, list, software + ".zip");
        if (!File.Exists(zip))
        {
            Assert.Inconclusive($"MAME's {list} list is missing; see c128-media's README.");
        }

        using ZipArchive archive = ZipFile.OpenRead(zip);
        using Stream entry = (archive.GetEntry(file) ?? throw new InvalidDataException($"No {file}.")).Open();
        using MemoryStream bytes = new();
        entry.CopyTo(bytes);

        C128Machine machine = C128MachineTests.Machine();
        if (list == "c128_rom")
        {
            machine.Bus.InsertFunctionRom(bytes.ToArray());
        }
        else
        {
            Assert.IsTrue(C128Cartridge.IsCartridge(bytes.ToArray()));
            machine.Bus.InsertFunctionCartridge(C128Cartridge.Load(bytes.ToArray()));
        }

        for (int tenth = 0; tenth < 80 && !Shows(machine, text); tenth++)
        {
            machine.RunUntil(static _ => false, Second / 10);
        }

        Assert.IsFalse(machine.Mmu.C64Mode);
        Assert.IsTrue(Shows(machine, text), C128TapeTests.Screen(machine));
    }

    // C64 mode on the 64's ROMs with a 1541 holding the list's disk, at READY.
    private static C128Machine DiskMachine(string software)
    {
        byte[] image = C64DiskTests.Image(software);
        C128Machine machine = new(C128MachineTests.SixtyFourRoms());
        Cbm1541 drive = machine.AddDisk(C64DiskTests.DriveRoms());
        (CommodoreDisk disk, CommodoreDiskCodec codec) = CommodoreDiskCodec.Load(image);
        drive.Drive.Insert(disk, software, codec.Format);
        machine.Mmu.WriteIo(5, 0xF7);
        C128TapeTests.WaitForReady(machine);

        return machine;
    }

    private static bool Shows(C128Machine machine, string text) =>
        C128TapeTests.Screen(machine).Contains(text, StringComparison.Ordinal);
}
