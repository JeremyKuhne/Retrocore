// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  The 128's C64 mode: the MCR's bit 6 hands the map to the 64's PLA rules and C64 mode's ROM, and
///  the three ways in, <c>GO 64</c>, the Commodore key at reset and a 64 cartridge, reach the 64's BASIC or the
///  cartridge.
/// </summary>
/// <remarks>
///  <para>
///   The tests that start from the 128's own reset run on its dumps or the SDK's builds (<see
///   cref="C128MachineTests.Machine"/>). Those that start in C64 mode run on the 64's BASIC and kernal (MAME's
///   <c>c64</c> dumps or, without them, the SDK's byte-identical build), which <see
///   cref="TheSixtyFourModeRomIsTheSixtyFoursBasicAndKernal"/> checks against 251913-01's bytes.
///  </para>
/// </remarks>
[TestClass]
public class C128C64ModeTests
{
    // The kernal's C64_MODE value for the MCR (Mapping, $E24B): the 8502, C64 mode, fast serial in, the lines high.
    private const byte C64ModeMcr = 0xF7;

    /// <summary>
    ///  The 251913-01 chip is the 64's BASIC (901226-01) then its last kernal (901227-03), as the guide's chapter 16
    ///  says C64 mode's ROM gives "the normal Commodore 64 operating system", and its first 4K of characters (390059)
    ///  is the 64's 901225 (the plans repository's <c>c128-roms</c> README). This is what lets the SDK's build stand in
    ///  for the dump.
    /// </summary>
    [TestMethod]
    public void TheSixtyFourModeRomIsTheSixtyFoursBasicAndKernal()
    {
        string path = Path.Join(C128MachineTests.RomDirectory, C128Roms.Files()[4]);
        string characters = Path.Join(C128MachineTests.RomDirectory, C128Roms.Files()[3]);
        if (!File.Exists(path) || !File.Exists(characters))
        {
            Assert.Inconclusive("Set RETROCORE_C128_ROMS to a folder with MAME's c128 set unzipped as c128.");
        }

        byte[] rom = File.ReadAllBytes(path);
        C64Roms sixtyFour = C64MachineTests.Roms(kernalRevision: 3);
        rom.AsSpan(0, 0x2000).SequenceEqual(sixtyFour.Basic).Should().BeTrue("the first 8K is BASIC");
        rom.AsSpan(0x2000).SequenceEqual(sixtyFour.Kernal).Should().BeTrue("the second 8K is the kernal");
        File.ReadAllBytes(characters).AsSpan(0, 0x1000).SequenceEqual(sixtyFour.Characters).Should().BeTrue();
    }

    /// <summary>
    ///  With the MCR set as C64_MODE sets it, the 8502's reset takes the 64 kernal's vector and the 64's BASIC
    ///  starts, with the 64's banner and free memory.
    /// </summary>
    [TestMethod]
    public void TheSixtyFoursBasicStartsInC64Mode()
    {
        C128Machine machine = SixtyFourMachine();
        machine.Mmu.WriteIo(5, C64ModeMcr);
        AssertSixtyFourReady(machine);
    }

    /// <summary>
    ///  <c>GO 64</c> asks <c>ARE YOU SURE?</c> and, on <c>Y</c>, the kernal's C64_MODE (<em>Mapping</em>'s
    ///  <c>$E24B</c>) sets the MCR to <c>$F7</c> and the 64's reset runs (the System Guide's GO64).
    /// </summary>
    [TestMethod]
    public void GoSixtyFourEntersC64Mode()
    {
        C128Machine machine = C128MachineTests.ReadyMachine();
        C128MachineTests.Type(machine, "GO64\r");
        bool asked = machine.RunUntil(static m => m.Cycles % 10_000 == 0 && Asked(m), 2_000_000);
        Assert.IsTrue(asked, Screen(machine));
        C128MachineTests.Type(machine, "Y\r");
        AssertSixtyFourReady(machine);
        // MCR bits 1 and 2 are not latched (they read 1), so they are put back to compare with what C64_MODE wrote.
        Assert.AreEqual(C64ModeMcr, machine.Mmu.ModeLatches | 0x06);
    }

    /// <summary>
    ///  The Commodore key held at reset sends the start-up to C64 mode (<em>Mapping</em>'s <c>$D505</c> and the
    ///  kernal's reset sequence). Both ROM years.
    /// </summary>
    /// <param name="year">The ROMs' year.</param>
    [TestMethod]
    [DataRow(1986)]
    [DataRow(1985)]
    public void TheCommodoreKeyAtResetEntersC64Mode(int year)
    {
        C128Machine machine = C128MachineTests.Machine(year);
        machine.Bus.Keyboard.Main.Set(CommodoreKey.Commodore, pressed: true);
        AssertSixtyFourReady(machine);
    }

    /// <summary>
    ///  A 64 cartridge pulls EXROM low, which the kernal's reset reads in the MCR (<em>Mapping</em>'s <c>$E242</c>)
    ///  and enters C64 mode, where the 64's kernal's reset finds the cartridge's <c>CBM80</c> key after its two vectors
    ///  (at <c>$8004</c>, as the 64's kernal compares it; the guide's chapter 13 table, "Commodore 64 mode", is garbled
    ///  there) and starts it from ROML.
    /// </summary>
    [TestMethod]
    public void ASixtyFourCartridgeStartsInC64Mode()
    {
        C128Machine machine = C128MachineTests.Machine();
        machine.Bus.InsertCartridge(AutoStartCartridge());
        machine.Reset();
        Assert.AreEqual(0, machine.Mmu.ReadIo(5) & C128Mmu.McrExRom, "The MCR reads EXROM low.");
        bool started = machine.RunUntil(static m => m.Bus.Ram[0xC000] == 0x5A, 5_000_000);
        Assert.IsTrue(started, "The cartridge never ran.");
        Assert.IsTrue(machine.Mmu.C64Mode);
    }

    /// <summary>
    ///  In C64 mode the MMU leaves the map (the guide's chapter 13, figure 13-7): <c>$D500</c> no longer answers and
    ///  <c>$FF00</c> is the kernal's, and writes there leave the MMU's registers as they were. The VDC and the
    ///  VIC-IIe's two extra registers stay (<em>Mapping</em>'s appendix E). A reset brings C128 mode back.
    /// </summary>
    [TestMethod]
    public void TheMmuLeavesTheMapInC64Mode()
    {
        C128Machine machine = SixtyFourMachine();
        machine.Mmu.WriteIo(6, 0x04);
        machine.Mmu.WriteIo(5, C64ModeMcr);
        C128Bus bus = machine.Bus;
        bus.Write(0, 0x2F);
        bus.Write(1, 0x37);
        Assert.AreEqual(0xFF, bus.Read(0xD505));
        bus.Write(0xD505, 0x00);
        Assert.IsTrue(machine.Mmu.C64Mode, "$D505 no longer reaches the MCR.");
        bus.Write(0xD506, 0x0B);
        Assert.AreEqual(0x04, machine.Mmu.RamConfiguration, "$D506 no longer reaches the RCR.");

        byte kernal = machine.Bus.Read(0xFF00);
        Assert.AreEqual(C128MachineTests.SixtyFourRoms().C64[0x3F00], kernal);
        bus.Write(0xFF00, 0x3F);
        Assert.AreEqual(0, machine.Mmu.Configuration, "$FF00 no longer reaches the CR.");
        Assert.AreEqual(0x3F, bus.Ram[0xFF00], "The write goes to the RAM under the kernal, as on the 64.");

        bus.Write(0xD030, 0x01);
        Assert.IsTrue(bus.FastClock, "CLKRATE still works.");
        bus.Write(0xD030, 0x00);
        bus.Write(0xD600, 18);
        bus.Write(0xD601, 0x12);
        bus.Write(0xD600, 18);
        Assert.AreEqual(0x12, bus.Read(0xD601), "The VDC still answers at $D600.");

        machine.Reset();
        Assert.IsFalse(machine.Mmu.C64Mode);
        Assert.AreEqual(C128Mmu.Version, bus.Read(0xD50B));
    }

    /// <summary>
    ///  C64 mode's map is the 64's PLA's: BASIC at <c>$A000</c> and the kernal at <c>$E000</c> from 251913-01, the
    ///  character ROM's 64 set at <c>$D000</c> with CHAREN low, RAM everywhere with LORAM and HIRAM low. The RAM is
    ///  still the bank's the CR picked, but for the common RAM, and the page a pointer names still comes back to page
    ///  0, which itself stays, as VICE's <c>c64modemmu</c> programs find.
    /// </summary>
    [TestMethod]
    public void TheMapIsTheSixtyFours()
    {
        C128Machine machine = SixtyFourMachine();
        C128Roms roms = C128MachineTests.SixtyFourRoms();
        C128Mmu mmu = machine.Mmu;

        // Bank 1 selected and page 0 relocated in C128 mode.
        mmu.WriteIo(0, 0x40);
        mmu.WriteIo(6, 0x07);
        mmu.WriteIo(8, 0x01);
        mmu.WriteIo(7, 0x40);
        mmu.WriteIo(5, C64ModeMcr);
        C128Bus bus = machine.Bus;
        bus.Write(0, 0x2F);
        bus.Write(1, 0x37);
        Assert.AreEqual(roms.C64[0x0123], bus.Read(0xA123));
        Assert.AreEqual(roms.C64[0x2123], bus.Read(0xE123));

        bus.Write(0x0080, 0xA5);
        Assert.AreEqual(0xA5, bus.Ram[0x0080], "Page 0 is common RAM, and stays.");
        bus.Ram[0x10080] = 0x3C;
        Assert.AreEqual(0x3C, bus.Read(0x4080), "Page $40, which page 0's pointer names, comes back to bank 1's.");
        bus.Write(0x5000, 0x5A);
        Assert.AreEqual(0x5A, bus.Ram[0x15000]);
        Assert.AreEqual(C128MemoryArea.Ram1, bus.Area(0x5000));

        bus.Write(1, 0x33);
        Assert.AreEqual(roms.Characters[0x0123], bus.Read(0xD123), "The 64 set, the character ROM's first 4K.");

        bus.Write(1, 0x30);
        bus.Ram[0x1E123] = 0x77;
        bus.Ram[0x1D123] = 0x66;
        Assert.AreEqual(0x77, bus.Read(0xE123));
        Assert.AreEqual(0x66, bus.Read(0xD123));
    }

    /// <summary>
    ///  In C64 mode the colour RAM has one bank, whatever LORAM and HIRAM say (the guide's chapter 8, "Color RAM
    ///  banking"), and the VIC-IIe sees the character ROM's 64 set only in its banks at <c>$0000</c> and <c>$8000</c>
    ///  (chapter 8: "In C64 mode the character ROM is available only in banks 0 and 2"), not by CHAREN.
    /// </summary>
    [TestMethod]
    public void TheVideoSeesTheSixtyFoursMap()
    {
        C128Machine machine = SixtyFourMachine();
        C128Roms roms = C128MachineTests.SixtyFourRoms();
        machine.Mmu.WriteIo(5, C64ModeMcr);
        C128Bus bus = machine.Bus;
        bus.Write(0, 0x2F);
        bus.Write(1, 0x37);
        Assert.AreEqual(1, bus.ProcessorColourBank);
        Assert.AreEqual(1, bus.VideoColourBank);
        bus.Write(1, 0x34);
        Assert.AreEqual(1, bus.ProcessorColourBank);
        Assert.AreEqual(1, bus.VideoColourBank);
        bus.Write(1, 0x37);

        // CIA 2's PA0-PA1 as outputs: %11 is the bank at $0000, %10 the bank at $4000.
        bus.Write(0xDD02, 0x03);
        bus.Write(0xDD00, 0x03);
        Retrocore.Machines.Commodore.C64.IVicIIMemory video = bus;
        bus.Ram[0x1123] = 0x99;
        Assert.AreEqual(roms.Characters[0x0123], video.Fetch(0x1123));
        bus.Write(0xDD00, 0x02);
        bus.Ram[0x5123] = 0x99;
        Assert.AreEqual(0x99, video.Fetch(0x1123), "No character ROM in the bank at $4000.");

        // The RAM bank the RCR gave the VIC-IIe in C128 mode is still its own.
        bus.Ram[0x15123] = 0x44;
        machine.Mmu.WriteIo(6, 0x40);
        Assert.AreEqual(0x44, video.Fetch(0x1123));
    }

    /// <summary>
    ///  An 8K cartridge's ROML answers at <c>$8000</c> in C64 mode, but not in C128 mode, where the map is the MMU's.
    /// </summary>
    [TestMethod]
    public void ACartridgeAnswersOnlyInC64Mode()
    {
        C128Machine machine = SixtyFourMachine();
        C64Cartridge cartridge = AutoStartCartridge();
        machine.Bus.InsertCartridge(cartridge);
        C128Bus bus = machine.Bus;
        bus.Ram[0x8004] = 0x11;
        machine.Mmu.WriteIo(0, 0x0E);
        Assert.AreEqual(0x11, bus.Read(0x8004), "C128 mode's RAM.");
        machine.Mmu.WriteIo(5, C64ModeMcr);
        bus.Write(0, 0x2F);
        bus.Write(1, 0x37);
        Assert.AreEqual(0xC3, bus.Read(0x8004), "The cartridge's CBM80.");
        Assert.AreEqual(0, bus.C64Lines & C64Pla.ExRom);
    }

    /// <summary>
    ///  A freezer's button pulls NMI; a read of the NMI vector at <c>$FFFA</c>, as the processor's fetch does, maps the
    ///  cartridge in Ultimax, so <c>$E000-$FFFF</c> is its ROM, as on the 64 (<see cref="C64CartridgeTests"/>).
    /// </summary>
    [TestMethod]
    public void AFreezerTakesTheNmi()
    {
        C128Machine machine = SixtyFourMachine();
        byte[][] banks = new byte[4][];
        for (int bank = 0; bank < banks.Length; bank++)
        {
            banks[bank] = new byte[0x2000];
            banks[bank].AsSpan().Fill((byte)(10 + bank));
        }

        machine.Bus.InsertCartridge(new(C64CartridgeType.ActionReplay, exrom: false, game: true, banks, []));
        machine.Mmu.WriteIo(5, C64ModeMcr);
        C128Bus bus = machine.Bus;
        bus.Write(0, 0x2F);
        bus.Write(1, 0x37);
        Assert.AreEqual(10, bus.Read(0x8000), "ROML's bank 0.");
        Assert.IsFalse(bus.NonMaskableInterruptRequested);

        Assert.IsTrue(bus.FreezeCartridge());
        Assert.IsTrue(bus.NonMaskableInterruptRequested);
        byte kernal = C128MachineTests.SixtyFourRoms().C64[0x3FFA];
        Assert.AreEqual(kernal, bus.Peek(0xFFFA), "The memory stays until the processor takes the NMI.");
        bus.Read(0xFFFA);
        Assert.AreEqual(10, bus.Read(0xE000), "The read of the vector maps the cartridge in Ultimax.");
    }

    private static void AssertSixtyFourReady(C128Machine machine)
    {
        bool ready = machine.RunUntil(static m => m.Cycles % 10_000 == 0 && SixtyFourReady(m), 6_000_000);
        string screen = Screen(machine);
        Assert.IsTrue(ready, screen);
        StringAssert.Contains(screen, "**** COMMODORE 64 BASIC V2 ****");
        StringAssert.Contains(screen, "38911 BASIC BYTES FREE");
    }

    // The 64's banner on a screen with READY.; the 128's screen may still show its own READY. as C64 mode starts.
    private static bool SixtyFourReady(C128Machine machine) => machine.Mmu.C64Mode
        && C128MachineTests.Ready(machine)
        && Screen(machine).Contains("COMMODORE 64 BASIC V2", StringComparison.Ordinal);

    private static bool Asked(C128Machine machine) =>
        Screen(machine).Contains("ARE YOU SURE?", StringComparison.Ordinal);

    private static string Screen(C128Machine machine) => string.Join("\n", machine.ReadTextScreen());

    // A machine whose C128 chips are blank and whose C64 mode ROM is the 64's: the dumps, or the SDK's build.
    private static C128Machine SixtyFourMachine() => new(C128MachineTests.SixtyFourRoms());

    // An 8K cartridge (EXROM low) whose cold start, at $8009 after the CBM80 key, stores $5A at $C000 and loops.
    private static C64Cartridge AutoStartCartridge()
    {
        byte[] rom = new byte[0x2000];
        byte[] header = [0x09, 0x80, 0x09, 0x80, 0xC3, 0xC2, 0xCD, 0x38, 0x30];
        byte[] code = [0xA9, 0x5A, 0x8D, 0x00, 0xC0, 0x4C, 0x0E, 0x80];
        header.CopyTo(rom, 0);
        code.CopyTo(rom, header.Length);
        return new(C64CartridgeType.Normal, exrom: false, game: true, [rom], []);
    }
}
