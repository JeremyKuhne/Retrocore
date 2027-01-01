// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using Retrocore.Hosting;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  The 128's start-up on its own ROMs: MAME's <c>c128</c> set, unzipped, in <c>RETROCORE_C128_ROMS</c> (a folder
///  holding it as <c>c128</c>) or <c>c128-roms\extract</c> in the cache folder
///  (<c>RETROCORE_CACHE</c>, or <c>%USERPROFILE%\Retrocore</c>). Without the dumps they run on the SDK's
///  byte-identical builds of the chips (<see cref="C128RomSourceTests"/>).
/// </summary>
[TestClass]
public class C128MachineTests
{
    /// <summary>
    ///  Gets the folder holding each MAME set's chips in a folder named for the set.
    /// </summary>
    internal static string RomRoot => Environment.GetEnvironmentVariable("RETROCORE_C128_ROMS")
        ?? Path.Join(ExternalTestData.Root, "c128-roms", "extract");

    /// <summary>
    ///  Gets the folder of MAME's <c>c128</c> set.
    /// </summary>
    internal static string RomDirectory => Path.Join(RomRoot, "c128");

    /// <summary>
    ///  Makes a machine at power-on on the dumps, or without them on the SDK's byte-identical builds of the chips.
    /// </summary>
    /// <param name="year">The ROMs' year.</param>
    /// <returns>The machine.</returns>
    internal static C128Machine Machine(int year = 1986) => new(Roms(year));

    /// <summary>
    ///  Gets the 128's chips of a year: MAME's <c>c128</c> set, or the SDK's byte-identical build without it.
    /// </summary>
    /// <param name="year">The ROMs' year.</param>
    /// <returns>The ROMs.</returns>
    internal static C128Roms Roms(int year = 1986) =>
        C128Roms.Files(year).All(file => File.Exists(Path.Join(RomDirectory, file)))
            ? C128Roms.LoadFromDirectory(RomDirectory, year)
            : s_sdkRoms.GetOrAdd(year, static y => C128SdkModules.BuildRoms(y));

    private static readonly ConcurrentDictionary<int, C128Roms> s_sdkRoms = new();

    /// <summary>
    ///  Gets a ROM set whose C128 mode chips are blank and whose C64 mode ROM is the 64's BASIC and kernal, with the
    ///  64's characters as the character ROM's first 4K: MAME's <c>c64</c> dumps, or without them the SDK's
    ///  byte-identical build
    ///  (<see cref="C128C64ModeTests.TheSixtyFourModeRomIsTheSixtyFoursBasicAndKernal"/>).
    /// </summary>
    /// <returns>The ROMs.</returns>
    internal static C128Roms SixtyFourRoms()
    {
        C64Roms sixtyFour = C64MachineTests.Roms(kernalRevision: 3);
        byte[] characters = new byte[0x2000];
        sixtyFour.Characters.CopyTo(characters);
        byte[] c64 = [.. sixtyFour.Basic, .. sixtyFour.Kernal];
        return new(new byte[0x4000], new byte[0x4000], new byte[0x4000], characters, c64);
    }

    /// <summary>
    ///  At power-on the Z80 has the bus and starts at <c>$0000</c>, where it reads the BIOS: the kernal chip's
    ///  <c>$D000</c> (guide, chapter 13, "The Mode Configuration Register").
    /// </summary>
    [TestMethod]
    public void TheZ80StartsTheMachineFromItsBios()
    {
        C128Roms roms = Roms();
        C128Machine machine = new(roms);
        Assert.IsTrue(machine.Mmu.Z80Enabled);
        for (int address = 0; address < 0x1000; address += 0x101)
        {
            Assert.AreEqual(roms.Kernal[0x1000 + address], machine.Bus.Z80.Read((ushort)address));
        }

        // With the I/O switched out, bank 0 still has the BIOS there; bank 1 has RAM. (Pages 0 and 1 follow the
        // page pointers, so the check uses a later page.)
        machine.Mmu.WriteHigh(0, 0x3F);
        Assert.AreEqual(roms.Kernal[0x1823], machine.Bus.Z80.Read(0x0823));
        machine.Mmu.WriteHigh(0, 0x7F);
        machine.Bus.Ram[0x10823] = 0x5A;
        Assert.AreEqual(0x5A, machine.Bus.Z80.Read(0x0823));

        // Either bank bit takes the BIOS away, though bank 2 has bank 0's RAM, and so does C64 mode.
        machine.Bus.Ram[0x0823] = 0x3C;
        machine.Mmu.WriteHigh(0, 0xBF);
        Assert.AreEqual(0x3C, machine.Bus.Z80.Read(0x0823));
        machine.Mmu.WriteHigh(0, 0x3F);
        machine.Mmu.WriteIo(5, C128Mmu.McrC64 | C128Mmu.McrGame | C128Mmu.McrExRom);
        Assert.AreEqual(0x3C, machine.Bus.Z80.Read(0x0823));
    }

    /// <summary>
    ///  The Z80 reaches the I/O block with I/O cycles only, whatever the I/O bit says but for the MMU's registers, and
    ///  its I/O cycles elsewhere reach memory: under the BIOS, bank 0's RAM at <c>$D000</c>. (VICE's
    ///  <c>c128modez80</c> and <c>tstouti2</c> programs.)
    /// </summary>
    [TestMethod]
    public void TheZ80ReachesTheIoWithIoCycles()
    {
        C128Machine machine = new(Roms());
        C128Z80Bus z80 = machine.Bus.Z80;
        machine.Mmu.WriteHigh(0, 0x3E);
        machine.Bus.Ram[0xD021] = 0x5A;
        z80.Out(0xD021, 0x07);
        Assert.AreEqual(0xF7, z80.In(0xD021));
        Assert.AreEqual(0x5A, z80.Read(0xD021), "Its memory cycle reads the RAM under the I/O.");
        Assert.AreEqual(C128MemoryArea.Ram0, z80.Area(0xD021));
        z80.Write(0xD021, 0xA5);
        Assert.AreEqual(0xA5, machine.Bus.Ram[0xD021]);
        Assert.AreEqual(0xF7, z80.In(0xD021));

        z80.Out(0x0823, 0x42);
        Assert.AreEqual(0x42, machine.Bus.Ram[0xD823]);
        Assert.AreEqual(0x42, z80.In(0x0823));
        z80.Out(0x4080, 0x24);
        Assert.AreEqual(0x24, machine.Bus.Ram[0x4080]);
        Assert.AreEqual(0x24, z80.In(0x4080));

        // The MMU's registers read only while the I/O is selected, and take a write all the same.
        Assert.AreEqual(0x3E, z80.In(0xD500));
        z80.Out(0xD500, 0x3F);
        Assert.AreEqual(0x3F, machine.Mmu.Configuration);
        Assert.AreEqual(machine.Bus.Vic.LastFetch, z80.In(0xD500));
        Assert.AreEqual(0xF7, z80.In(0xD021));
        z80.Out(0xD506, 0x04);
        Assert.AreEqual(0x04, machine.Mmu.RamConfiguration);
    }

    /// <summary>
    ///  A write to the 8502's port leaves the VIC-IIe's last byte in the RAM there, where the page pointer has it, not
    ///  the value (VICE's <c>ram0001</c> and <c>ram0001mmu</c> programs).
    /// </summary>
    [TestMethod]
    public void AWriteToThePortLeavesTheBusInRam()
    {
        C128Machine machine = new(Roms());
        machine.Bus.Ram[0x3001] = 0xA5;
        machine.Mmu.WriteIo(7, 0x30);
        byte value = (byte)~machine.Bus.Vic.LastFetch;
        machine.Bus.Write(1, value);
        Assert.AreEqual(machine.Bus.Vic.LastFetch, machine.Bus.Ram[0x3001]);
    }

    /// <summary>
    ///  The Z80 runs its start-up and hands the bus to the 8502, which takes the reset vector the BIOS left (its
    ///  start-up copied to <c>$1100</c>) into the kernal, whose START (Mapping, <c>$D506</c>) leaves 1K of common
    ///  RAM at the bottom; the BIOS's MMU table (<c>$0FAA</c>) leaves the RCR at <c>$0B</c>. Both ROM years.
    /// </summary>
    /// <param name="year">The ROMs' year.</param>
    [TestMethod]
    [DataRow(1986)]
    [DataRow(1985)]
    public void TheZ80HandsOverToTheKernal(int year)
    {
        C128Machine machine = Machine(year);
        bool started = machine.RunUntil(static m => m.ProcessorStarted, 2_000_000);
        ushort z80 = machine.Z80.Registers.PC;
        Assert.IsTrue(started, $"The Z80 never started the 8502; it is at 0x{z80:X4}.");

        // The BIOS points the 8502's reset vector at its start-up code, copied to RAM at $1100.
        Assert.IsTrue(machine.RunUntil(static m => m.Processor.IsInstructionBoundary, 20));
        ushort vector = (ushort)(machine.Bus.Read(0xFFFC) | (machine.Bus.Read(0xFFFD) << 8));
        Assert.AreEqual((ushort)0x1100, vector);
        Assert.AreEqual(vector, machine.Processor.Registers.ProgramCounter);

        // That code switches to the system map and jumps into the kernal.
        bool kernal = machine.RunUntil(static m => m.Processor.Registers.ProgramCounter >= 0xE000, 1_000);
        ushort at = machine.Processor.Registers.ProgramCounter;
        Assert.IsTrue(kernal, $"The 8502 never reached the kernal; it is at 0x{at:X4}.");

        // START sets the RAM configuration (the BIOS's table left $0B).
        bool initialized = machine.RunUntil(static m => m.Mmu.RamConfiguration == 0x04, 200_000);
        ushort pc = machine.Processor.Registers.ProgramCounter;
        Assert.IsTrue(initialized, $"RCR 0x{machine.Mmu.RamConfiguration:X2}, PC 0x{pc:X4}");
    }

    /// <summary>
    ///  From power-on the kernal clears the 40-column screen and BASIC prints its banner and <c>READY.</c> there (the
    ///  power-on message, <em>Mapping</em>'s <c>$41BB</c>). Both ROM years.
    /// </summary>
    /// <param name="year">The ROMs' year.</param>
    [TestMethod]
    [DataRow(1986)]
    [DataRow(1985)]
    public void BasicIsReadyOnTheFortyColumnScreen(int year)
    {
        C128Machine machine = Machine(year);
        bool ready = machine.RunUntil(static m => m.Cycles % 10_000 == 0 && Ready(m), 5_000_000);
        string screen = string.Join("\n", machine.ReadTextScreen());
        Assert.IsTrue(ready, screen);
        StringAssert.Contains(screen, "COMMODORE BASIC V7.0");
        StringAssert.Contains(screen, "122365 BYTES FREE");
    }

    /// <summary>
    ///  A key on K0-K2 reaches the kernal's keyboard buffer (<em>Mapping</em>: <c>$034A</c>, its count at <c>$D0</c>)
    ///  as the kernal's key table (<c>$FA80</c>, its 128 entries from <c>$FAC0</c>) decodes it.
    /// </summary>
    /// <param name="key">The 128's key.</param>
    /// <param name="code">The PETSCII code the buffer should get.</param>
    [TestMethod]
    [DataRow(C128Key.Keypad1, 0x31)]
    [DataRow(C128Key.Keypad9, 0x39)]
    [DataRow(C128Key.KeypadPeriod, 0x2E)]
    [DataRow(C128Key.Tab, 0x09)]
    [DataRow(C128Key.Up, 0x91)]
    public void TheKernalReadsTheExtraKeys(C128Key key, int code)
    {
        C128Machine machine = ReadyMachine();
        machine.Bus.Keyboard.Set(key, pressed: true);
        bool typed = machine.RunUntil(static m => m.Bus.Ram[0xD0] != 0, 200_000);
        Assert.IsTrue(typed, "No key reached the buffer.");
        Assert.AreEqual(code, machine.Bus.Ram[0x034A]);
    }

    /// <summary>
    ///  CAPS LOCK down reads 0 on the port's bit 6, and the kernal's scan sets bit 4 of <c>$D3</c> to the opposite
    ///  (<em>Mapping</em>'s <c>$01</c>).
    /// </summary>
    [TestMethod]
    public void TheKernalReadsCapsLock()
    {
        C128Machine machine = ReadyMachine();
        Assert.AreEqual(0, machine.Bus.Ram[0xD3] & 0x10);
        machine.Bus.Keyboard.CapsLock = true;
        Assert.AreEqual(0, machine.Bus.PortLines & 0x40);
        bool locked = machine.RunUntil(static m => (m.Bus.Ram[0xD3] & 0x10) != 0, 100_000);
        Assert.IsTrue(locked);
    }

    /// <summary>
    ///  The kernal's POLL finds a ROM in the internal function ROM socket by its <c>CBM</c> key at <c>$8007</c>, logs
    ///  its ID in the physical address table and, for ID 1, calls its cold start at once (the guide's chapter 13,
    ///  START's step 8, POLL). The table at <c>$0AC1-$0AC4</c> is internal high, internal low, external high and
    ///  external low, as the kernal's loop at <c>$E26B</c> indexes it (<c>$0AC1</c> plus the slot, its address high
    ///  bytes at <c>$E2BC</c> and banks at <c>$E2C0</c>); <em>Mapping</em>'s <c>$0AC1</c> entry gives another order.
    ///  Both ROM years.
    /// </summary>
    /// <param name="year">The ROMs' year.</param>
    [TestMethod]
    [DataRow(1986)]
    [DataRow(1985)]
    public void AnAutoStartFunctionRomRunsAtPowerOn(int year)
    {
        C128Machine machine = Machine(year);
        byte[] rom = FunctionRom(id: 1, [0x78, 0x4C, 0x0A, 0x80]);
        machine.Bus.InsertFunctionRom(external: false, rom);
        bool started = machine.RunUntil(static m => InRom(m), 5_000_000);
        Assert.IsTrue(started, "The kernal didn't start the ROM.");
        Assert.AreEqual(1, machine.Bus.Ram[0x0AC2]);
    }

    /// <summary>
    ///  A cartridge's function ROM with an ID other than 1 is logged by POLL, and BASIC's call of PHOENIX at the end of
    ///  its start-up calls its cold start, which returns, and BASIC goes on to <c>READY.</c> (the guide's chapter 13,
    ///  POLL and PHOENIX).
    /// </summary>
    [TestMethod]
    public void BasicCallsAFunctionRomThroughPhoenix()
    {
        C128Machine machine = Machine();
        byte[] rom = FunctionRom(id: 0x42, [0xEE, 0x00, 0x0C, 0x60]);
        machine.Bus.InsertFunctionRom(external: true, rom.AsSpan(0, 0x4000));
        Assert.IsTrue(machine.RunUntil(static m => m.Cycles % 10_000 == 0 && Ready(m), 5_000_000));
        Assert.AreEqual(0x42, machine.Bus.Ram[0x0AC4]);
        Assert.AreEqual(1, machine.Bus.Ram[0x0C00], "PHOENIX called the cold start once.");
    }

    /// <summary>
    ///  BASIC's <c>FAST</c> sets CLKRATE's bit 0 and turns the 40-column screen off, and <c>SLOW</c> clears it and
    ///  turns it on (the System Guide's "The FAST and SLOW Commands", the guide's chapter 2, FAST, and
    ///  <em>Mapping</em>'s <c>$D011</c>); BASIC still answers at 2 MHz.
    /// </summary>
    [TestMethod]
    public void FastAndSlowSwitchTheClock()
    {
        C128Machine machine = ReadyMachine();
        Type(machine, "FAST\r");
        Assert.IsTrue(machine.RunUntil(static m => m.Bus.FastClock, 1_000_000), "FAST didn't set CLKRATE.");
        Assert.AreEqual(0, machine.Bus.ReadIo(0x011, sideEffects: false) & 0x10, "FAST blanks the screen.");
        Assert.IsTrue(machine.RunUntil(static m => m.Bus.Ram[0xD0] == 0 && ReadyCount(m) == 2, 1_000_000));

        Type(machine, "SLOW\r");
        Assert.IsTrue(machine.RunUntil(static m => !m.Bus.FastClock, 1_000_000), "SLOW didn't clear CLKRATE.");
        Assert.IsTrue(machine.RunUntil(static m => ReadyCount(m) == 3, 1_000_000));
        Assert.AreEqual(0x10, machine.Bus.ReadIo(0x011, sideEffects: false) & 0x10, "SLOW shows the screen.");
    }

    /// <summary>
    ///  A line typed while BASIC is busy, longer than the kernal's ten-key buffer, arrives whole.
    /// </summary>
    [TestMethod]
    public void ALongLineTypedWhileBasicIsBusyArrives()
    {
        C128Machine machine = ReadyMachine();
        foreach (char c in "FORI=1TO3000:NEXT\rPRINT123456789+1\r") { machine.Bus.Keyboard.Main.Type((byte)c); }
        Assert.IsTrue(machine.RunUntil(static m => !m.Bus.Keyboard.Main.IsTyping && ReadyCount(m) == 3, 20_000_000));
        Assert.Contains(static line => line.StartsWith(" 123456790", StringComparison.Ordinal), machine.ReadTextScreen());
    }

    /// <summary>
    ///  With the 40/80 key down at power-on, the kernal starts on the 80-column screen (<em>Mapping</em>'s
    ///  <c>$D505</c>: bit 7 reads the key) and BASIC's banner and <c>READY.</c> appear in the VDC's RAM, drawn from the
    ///  character set the kernal copies there. Both ROM years.
    /// </summary>
    /// <param name="year">The ROMs' year.</param>
    [TestMethod]
    [DataRow(1986)]
    [DataRow(1985)]
    public void BasicIsReadyOnTheEightyColumnScreen(int year)
    {
        C128Machine machine = Machine(year);
        machine.Mmu.Key4080Down = true;
        C128Vdc vdc = machine.Bus.Vdc;
        bool ready = machine.RunUntil(static m => m.Cycles % 10_000 == 0 && ReadyAtEighty(m), 5_000_000);
        string screen = vdc.Rows == 0 ? string.Empty : string.Join("\n", vdc.ReadTextScreen());
        Assert.IsTrue(ready, screen);
        StringAssert.Contains(screen, "COMMODORE BASIC V7.0");
        StringAssert.Contains(screen, "122365 BYTES FREE");
        Assert.AreEqual(80, vdc.Columns);
        Assert.AreEqual(25, vdc.Rows);

        // The rendered picture draws each character from the set in the VDC's RAM: find the banner's C and compare its
        // scan lines with the set's bytes for its pointer.
        byte[] pixels = new byte[vdc.Width * vdc.Height];
        vdc.Render(pixels);
        string[] lines = vdc.ReadTextScreen();
        int row = Array.FindIndex(lines, static line => line.Contains("COMMODORE BASIC", StringComparison.Ordinal));
        int column = lines[row].IndexOf('C', StringComparison.Ordinal);
        int background = vdc.PeekRegister(26) & 0x0F;
        int cell = (row * (vdc.Columns + vdc.PeekRegister(27))) + column;
        int pointer = vdc.Ram[(vdc.DisplayStart + cell) & 0x3FFF];
        int attribute = vdc.Ram[(vdc.AttributeStart + cell) & 0x3FFF];
        Assert.AreEqual(0x40, vdc.PeekRegister(25) & 0xC0, "Text mode with attributes.");
        Assert.AreEqual(0, attribute & 0x70, "No blink, underline or reverse on the C.");
        Assert.AreEqual(0, vdc.PeekRegister(24) & 0x40, "No reversed screen.");
        int glyph = ((vdc.PeekRegister(28) & 0xE0) << 8) + ((pointer + ((attribute & 0x80) << 1)) * 16);
        int drawn = 0;
        for (int scan = 0; scan < 8; scan++)
        {
            int start = (((row * vdc.CharacterHeight) + scan) * vdc.Width) + (column * 8);
            int bits = 0;
            for (int dot = 0; dot < 8; dot++)
            {
                if (pixels[start + dot] != background)
                {
                    bits |= 0x80 >> dot;
                }
            }

            Assert.AreEqual(vdc.Ram[(glyph + scan) & 0x3FFF], bits, $"Scan line {scan}.");
            drawn |= bits;
        }

        Assert.AreNotEqual(0, drawn, "The C draws no dots.");
    }

    /// <summary>
    ///  After <c>CHR$(14)</c> both screens read in the lower-case set: the 40-column screen follows the VIC-IIe's
    ///  character base, and the 80-column screen reads the glyphs drawn, so the next <c>READY.</c> (its letters screen
    ///  codes 1-26 on both) reads as <c>ready.</c>.
    /// </summary>
    /// <param name="columns">The screen to start on: 40 or 80 columns.</param>
    [TestMethod]
    [DataRow(40)]
    [DataRow(80)]
    public void LowerCaseReadsAsLowerCase(int columns)
    {
        C128Machine machine = Machine();
        machine.Mmu.Key4080Down = columns == 80;
        Assert.IsTrue(machine.RunUntil(m => m.Cycles % 10_000 == 0 && Shows(m, columns, "READY."), 5_000_000));

        foreach (char c in "PRINT CHR$(14)\r")
        {
            Assert.IsTrue(machine.Bus.Keyboard.Main.Type((byte)c), $"No key for {c}.");
        }

        bool lower = machine.RunUntil(m => m.Cycles % 10_000 == 0 && Shows(m, columns, "ready."), 5_000_000);
        Assert.IsTrue(lower, string.Join("\n", Screen(machine, columns)));
    }

    // The 40- or 80-column screen's text, none while the VDC has no rows.
    private static string[] Screen(C128Machine machine, int columns)
    {
        if (columns == 40)
        {
            return machine.ReadTextScreen();
        }

        return machine.Bus.Vdc.Rows == 0 ? [] : machine.Bus.Vdc.ReadTextScreen();
    }

    // Whether a line of the screen starts with the text.
    private static bool Shows(C128Machine machine, int columns, string text) =>
        Array.Exists(Screen(machine, columns), line => line.StartsWith(text, StringComparison.Ordinal));

    /// <summary>
    ///  The kernal's VDC set-up gives about 60 frames a second (59.65) from a 16 MHz dot clock, and VBLANK comes and
    ///  goes: a check of the timing model's assumed clock against the kernal's NTSC register values.
    /// </summary>
    [TestMethod]
    public void TheVdcScansAboutSixtyFramesASecond()
    {
        C128Machine machine = ReadyMachine();
        C128Vdc vdc = machine.Bus.Vdc;
        long frames = vdc.Frames;
        bool blank = false;
        bool shown = false;
        for (int cycle = 0; cycle < 1_022_727; cycle++)
        {
            machine.Step();
            blank |= vdc.VerticalBlank;
            shown |= !vdc.VerticalBlank;
        }

        long rate = vdc.Frames - frames;
        Assert.IsTrue(rate is >= 59 and <= 61, $"{rate} frames a second.");
        Assert.IsTrue(blank && shown);
        Assert.AreEqual(vdc.VerticalBlank, (vdc.Peek(0) & 0x20) != 0, "VBLANK in the status register matches.");
    }

    /// <summary>
    ///  Makes a machine (<see cref="Machine"/>) and runs it to BASIC's <c>READY.</c>.
    /// </summary>
    /// <returns>The machine.</returns>
    internal static C128Machine ReadyMachine()
    {
        C128Machine machine = Machine();
        Assert.IsTrue(machine.RunUntil(static m => m.Cycles % 10_000 == 0 && Ready(m), 5_000_000));
        return machine;
    }

    private static bool ReadyAtEighty(C128Machine machine)
    {
        if (machine.Bus.Vdc.Rows == 0)
        {
            return false;
        }

        return Array.Exists(
            machine.Bus.Vdc.ReadTextScreen(),
            static line => line.StartsWith("READY.", StringComparison.Ordinal));
    }

    // Whether the 8502 is in the test function ROM's loop at $800A, with the configuration's bits 2-3 %01 mapping the
    // internal function ROM there.
    private static bool InRom(C128Machine machine)
    {
        bool mapped = machine.ProcessorStarted && (machine.Mmu.Configuration & C128Pla.MiddleMask) == 0x04;
        return mapped && machine.Processor.Registers.ProgramCounter is >= 0x800A and < 0x800D;
    }

    // A 32K function ROM, $FF elsewhere, with the guide's header at $8000: a cold start entry jumping to the code at
    // $800A, the ID at $8006 and "CBM" at $8007.
    private static byte[] FunctionRom(byte id, byte[] code)
    {
        byte[] rom = new byte[0x8000];
        rom.AsSpan().Fill(0xFF);
        byte[] header = [0x4C, 0x0A, 0x80, 0x4C, 0x0A, 0x80, id, (byte)'C', (byte)'B', (byte)'M'];
        header.CopyTo(rom, 0);
        code.CopyTo(rom, 0x0A);
        return rom;
    }

    /// <summary>
    ///  Puts text in the 128 kernal's key buffer (<em>Mapping</em>'s <c>$034A</c>, its count at <c>$D0</c>).
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="text">The text, at most ten characters.</param>
    internal static void Type(C128Machine machine, string text)
    {
        for (int index = 0; index < text.Length; index++)
        {
            machine.Bus.Ram[0x034A + index] = (byte)text[index];
        }

        machine.Bus.Ram[0xD0] = (byte)text.Length;
    }

    private static int ReadyCount(C128Machine machine) =>
        machine.ReadTextScreen().Count(static line => line.StartsWith("READY.", StringComparison.Ordinal));

    /// <summary>
    ///  Gets whether a line of the 40-column screen starts with <c>READY.</c>.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>Whether BASIC is ready.</returns>
    internal static bool Ready(C128Machine machine) =>
        Array.Exists(machine.ReadTextScreen(), static line => line.StartsWith("READY.", StringComparison.Ordinal));
}
