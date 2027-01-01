// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Z80;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The Model III, 4 and 4P: their memory maps, interrupts, video, keyboard and FD1793, run with a test ROM in native
///  Z80 source.
/// </summary>
[TestClass]
public class Trs80Model3Tests
{
    // Shows READY, counts clock interrupts at $4001 (acknowledged by reading $EC), records port $E4 at $4002 and
    // counts NMIs at $4003, and copies keyboard row 0 to $4000.
    private const string TestRom = """
        .cpu Z80
                .org 0
                DI
                JP   Start
                .org $38
        Tick:   PUSH AF
                IN   A,[$E0]
                IN   A,[$EC]            ; reading the options port acknowledges the clock
                LD   A,[$4001]
                INC  A
                LD   [$4001],A
                POP  AF
                EI
                RETI
                .org $66
        Nmi:    PUSH AF
                IN   A,[$E4]
                LD   [$4002],A
                LD   A,[$4003]
                INC  A
                LD   [$4003],A
                POP  AF
                RETN
                .org $100
        Start:  LD   SP,$8000
                IM   1
                LD   HL,$3C00
                LD   BC,$0400
        Clear:  LD   [HL],' '
                INC  HL
                DEC  BC
                LD   A,B
                OR   C
                JR   NZ,Clear
                LD   HL,Ready
                LD   DE,$3C00
                LD   BC,5
                LDIR
                XOR  A
                LD   [$4001],A
                LD   [$4003],A
                LD   A,$04
                OUT  [$E0],A            ; enable the clock interrupt
                EI
        Loop:   LD   A,[$3801]
                LD   [$4000],A
                JR   Loop
        Ready:  .byte "READY"
        """;

    /// <summary>
    ///  The test ROM boots, shows READY, takes the 30 Hz clock interrupt when enabled and reads the keyboard.
    /// </summary>
    [TestMethod]
    public void TestRomRunsOnTheModelIII()
    {
        Trs80Model3Machine machine = Create(new());
        machine.Run(Trs80Model3Timing.CyclesPerFrame * 2);
        Text(machine, 0, 6).Should().Be("READY ");

        machine.Run(Trs80Model3Timing.CyclesPerTick * 10);
        int ticks = machine.Bus.Peek(0x4001);
        ticks.Should().BeInRange(10, 11);

        machine.Bus.Keyboard.Set(Trs80Key.A, pressed: true);
        machine.Run(200);
        machine.Bus.Peek(0x4000).Should().Be(0x02, "A is row 0, bit 1");
    }

    /// <summary>
    ///  Level II on the Model III and 4, and the DOSes of the Model III, 4 and 4P, read shift and a letter as
    ///  uppercase and the letter alone as lowercase while caps lock is off, so an uppercase letter is typed with shift
    ///  and a lowercase one without, and ` as shift and @.
    /// </summary>
    /// <param name="variant">The model.</param>
    [TestMethod]
    [DataRow(Trs80Model3Variant.Model3)]
    [DataRow(Trs80Model3Variant.Model4)]
    [DataRow(Trs80Model3Variant.Model4P)]
    public void TypingLettersShiftsUppercase(Trs80Model3Variant variant)
    {
        Trs80Model3Bus bus = new(
            new Trs80Model3Configuration { Variant = variant },
            new Trs80Model3Roms(new byte[Trs80Model3Roms.SystemSize], new byte[Trs80Model3Roms.CharacterGeneratorSize]));

        Trs80Keyboard keyboard = bus.Keyboard;

        Trs80MachineTests.TypedKeys(keyboard, 'A').Should().Be((true, true));
        Trs80MachineTests.TypedKeys(keyboard, 'z').Should().Be((true, false));
        Trs80MachineTests.TypedKeys(keyboard, '`').Should().Be((true, true));
        Trs80MachineTests.TypedKeys(keyboard, '@').Should().Be((true, false));
    }

    /// <summary>
    ///  Level I reads shift and a letter as its control code, so on a Model III running Level I every letter is typed
    ///  as its key alone.
    /// </summary>
    [TestMethod]
    public void TypingLettersOnLevelIIsUnshifted()
    {
        Trs80Model3Bus bus = new(
            new Trs80Model3Configuration { Rom = Trs80Rom.Level1 },
            new Trs80Model3Roms(new byte[Trs80Model3Roms.BootSize], new byte[Trs80Model3Roms.CharacterGeneratorSize]));

        Trs80Keyboard keyboard = bus.Keyboard;

        Trs80MachineTests.TypedKeys(keyboard, 'A').Should().Be((true, false));
        Trs80MachineTests.TypedKeys(keyboard, 'z').Should().Be((true, false));
        keyboard.Type((byte)'`').Should().BeFalse();
    }

    /// <summary>
    ///  A typed ^ is the up arrow's key in the Model III's memory map. In the maps that the Model 4's own DOSes run in
    ///  it is CLEAR and then ; with it, also when the keyboard's state is captured and restored between the two.
    /// </summary>
    [TestMethod]
    public void TypingTheExponentSignFollowsTheMap()
    {
        Trs80Model3Bus bus = new(
            new Trs80Model3Configuration { Variant = Trs80Model3Variant.Model4 },
            new Trs80Model3Roms(new byte[Trs80Model3Roms.SystemSize], new byte[Trs80Model3Roms.CharacterGeneratorSize]));

        Trs80Keyboard keyboard = bus.Keyboard;
        keyboard.Type((byte)'^').Should().BeTrue();
        keyboard.Tick();
        keyboard.IsPressed(Trs80Key.Up).Should().BeTrue();
        while (keyboard.IsTyping) { keyboard.Tick(); }
        keyboard.Type((byte)']').Should().BeFalse("Level II has no key for it");

        bus.Out(0x84, 0x03);
        keyboard.Type((byte)'^').Should().BeTrue();
        while (!keyboard.IsPressed(Trs80Key.Clear)) { keyboard.Tick(); }
        keyboard.IsPressed(Trs80Key.Semicolon).Should().BeFalse("the DOS must see CLEAR first");

        Trs80Keyboard restored = new(Trs80Model3Timing.ClockHertz);
        restored.RestoreState(keyboard.CaptureState());
        foreach (Trs80Keyboard typing in new[] { keyboard, restored })
        {
            for (int ticks = 0; ticks < Trs80Model3Timing.ClockHertz / 20; ticks++) { typing.Tick(); }
            typing.IsPressed(Trs80Key.Clear).Should().BeTrue();
            typing.IsPressed(Trs80Key.Semicolon).Should().BeTrue();
            while (typing.IsTyping) { typing.Tick(); }
            typing.IsPressed(Trs80Key.Clear).Should().BeFalse();
            typing.IsPressed(Trs80Key.Semicolon).Should().BeFalse();
        }
    }

    /// <summary>
    ///  A typed key waits until the program reads its row after the gap that follows the last key, also when the
    ///  keyboard's state is captured and restored meanwhile. After 10 seconds without a read, keys go down without one.
    /// </summary>
    [TestMethod]
    public void TypedKeysWaitForTheProgram()
    {
        const int Gap = Trs80Model3Timing.ClockHertz / 1000 * 60;
        Trs80Keyboard keyboard = new(Trs80Model3Timing.ClockHertz);
        foreach (char character in "A12") { keyboard.Type((byte)character).Should().BeTrue(); }
        keyboard.Tick();
        keyboard.IsPressed(Trs80Key.A).Should().BeTrue();
        while (keyboard.IsPressed(Trs80Key.A)) { keyboard.Tick(); }

        // The read that sees the last key come up doesn't count, nor one of another row.
        keyboard.Read(0x387F);
        for (int ticks = 0; ticks < 2 * Gap; ticks++) { keyboard.Tick(); }
        keyboard.Read(0x3801);
        keyboard.Tick();
        keyboard.IsPressed(Trs80Key.D1).Should().BeFalse();

        Trs80Keyboard restored = new(Trs80Model3Timing.ClockHertz);
        restored.RestoreState(keyboard.CaptureState());
        foreach (Trs80Keyboard typing in new[] { keyboard, restored })
        {
            typing.Tick();
            typing.IsPressed(Trs80Key.D1).Should().BeFalse();
            typing.Read(0x3810);
            typing.Tick();
            typing.IsPressed(Trs80Key.D1).Should().BeTrue();
        }

        int waited = 0;
        while (!keyboard.IsPressed(Trs80Key.D2)) { keyboard.Tick(); waited++; }
        waited.Should().BeInRange(10 * Trs80Model3Timing.ClockHertz, 11 * Trs80Model3Timing.ClockHertz);
    }

    /// <summary>
    ///  The debugger's reads of the keyboard, on either bus, show its keys but are not the read that a typed key waits
    ///  for.
    /// </summary>
    [TestMethod]
    public void TypedKeysDoNotTakeTheDebuggersReads()
    {
        Trs80Bus model1 = Trs80MachineTests.Create(new()).Bus;
        Trs80Model3Bus model3 = Create(new()).Bus;
        foreach ((Trs80Keyboard keyboard, Func<ushort, byte> peek, Func<ushort, byte> read) in new[]
        {
            (model1.Keyboard, (Func<ushort, byte>)model1.Peek, (Func<ushort, byte>)model1.Read),
            (model3.Keyboard, model3.Peek, model3.Read)
        })
        {
            keyboard.Type((byte)'A').Should().BeTrue();
            keyboard.Type((byte)'B').Should().BeTrue();
            keyboard.Tick();
            peek(0x3801).Should().Be(1 << (int)Trs80Key.A);

            // A tenth of a second and a little more: A's hold and the gap after it.
            for (int ticks = 0; ticks < Trs80Model3Timing.ClockHertz / 8; ticks++) { keyboard.Tick(); }
            peek(0x3801).Should().Be(0);
            keyboard.Tick();
            keyboard.IsPressed(Trs80Key.B).Should().BeFalse();
            read(0x3801).Should().Be(0);
            keyboard.Tick();
            keyboard.IsPressed(Trs80Key.B).Should().BeTrue();
        }
    }

    /// <summary>
    ///  The clock interrupt does not latch while port <c>$E0</c> masks it, as the Model 4P's technical reference says
    ///  ("If the real time clock is enabled (ENRTC ...), the interrupt is latched"); once enabled it holds until a
    ///  read of <c>$EC</c>-<c>$EF</c> (the Model III's reference names <c>$EC</c>, RTCIN*, and the Model 4's any read
    ///  of the four, as clearing it), and reading the status does not clear it.
    /// </summary>
    [TestMethod]
    public void ClockInterruptFollowsTheMask()
    {
        Trs80Model3Bus bus = Create(new()).Bus;
        bus.Out(0xE0, 0x00);
        Tick(bus, Trs80Model3Timing.CyclesPerTick);
        bus.InterruptRequested.Should().BeFalse();
        bus.In(0xE0).Should().Be(0xFF, "nothing enabled interrupts");
        bus.Out(0xE0, 0x04);
        bus.InterruptRequested.Should().BeFalse("the tick came while the clock was masked");
        Tick(bus, Trs80Model3Timing.CyclesPerTick);
        bus.InterruptRequested.Should().BeTrue();
        bus.In(0xE0).Should().Be(0xFB, "bit 2, active low, is the clock");
        bus.In(0xE0).Should().Be(0xFB, "reading the status leaves it latched");
        bus.In(0xEF);
        bus.InterruptRequested.Should().BeFalse("reading $EC-$EF acknowledges it");
        bus.In(0xE0).Should().Be(0xFF);
    }

    /// <summary>
    ///  The clock divides the 60 Hz vertical sync by two: 30 interrupts a second on a Model III and on a Model 4 at
    ///  2 MHz, and 60 on a Model 4 at 4 MHz, whose FAST signal stops the divider (the Model 4's and 4P's technical
    ///  references, "Real Time Clock"). A Model III ignores port <c>$EC</c> bit 6.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="fast">Whether port <c>$EC</c> bit 6 is set.</param>
    /// <param name="perSecond">The interrupts a second.</param>
    [TestMethod]
    [DataRow(Trs80Model3Variant.Model3, false, 30)]
    [DataRow(Trs80Model3Variant.Model3, true, 30)]
    [DataRow(Trs80Model3Variant.Model4, false, 30)]
    [DataRow(Trs80Model3Variant.Model4, true, 60)]
    [DataRow(Trs80Model3Variant.Model4P, false, 30)]
    [DataRow(Trs80Model3Variant.Model4P, true, 60)]
    public void ClockInterruptRate(Trs80Model3Variant variant, bool fast, int perSecond)
    {
        Trs80Model3Configuration configuration = new()
        {
            Variant = variant,
            RamKilobytes = Trs80Model3Configuration.DefaultRam(variant)
        };

        // The 4P's ROM is its 4K boot loader; the bus does not run it here.
        byte[]? rom = variant == Trs80Model3Variant.Model4P ? new byte[Trs80Model3Roms.BootSize] : null;
        Trs80Model3Bus bus = Create(configuration, rom).Bus;
        bus.Out(0xE0, 0x04);
        bus.Out(0xEC, fast ? (byte)0x40 : (byte)0x00);
        int count = 0;
        int sinceLast = 0;
        int shortest = int.MaxValue;
        bool first = true;

        // A second of device time, which counts 2 MHz T-states at either speed.
        for (int cycle = 0; cycle < Trs80Model3Timing.ClockHertz; cycle++)
        {
            bus.Tick();
            sinceLast++;
            if (!bus.InterruptRequested) { continue; }
            count++;
            if (!first) { shortest = Math.Min(shortest, sinceLast); }
            first = false;
            sinceLast = 0;
            bus.In(0xEC);
        }

        count.Should().Be(perSecond);
        shortest.Should().Be(Trs80Model3Timing.ClockHertz / perSecond, "the ticks are evenly spaced");
    }

    /// <summary>
    ///  Switching a Model 4 between 2 and 4 MHz changes the clock's rate from the next frame.
    /// </summary>
    [TestMethod]
    public void Model4ClockFollowsTheSpeed()
    {
        Trs80Model3Bus bus = Create(new() { Variant = Trs80Model3Variant.Model4, RamKilobytes = 64 }).Bus;
        bus.Out(0xE0, 0x04);
        int Count(int frames)
        {
            int count = 0;
            for (int cycle = 0; cycle < frames * Trs80Model3Timing.CyclesPerFrame; cycle++)
            {
                bus.Tick();
                if (!bus.InterruptRequested) { continue; }
                count++;
                bus.In(0xEC);
            }

            return count;
        }

        Count(60).Should().Be(30);
        bus.Out(0xEC, 0x40);
        Count(60).Should().Be(60);
        bus.Out(0xEC, 0x00);
        Count(60).Should().Be(30);
    }

    /// <summary>
    ///  The Model III's map: ROM to <c>$37FF</c> with the printer at <c>$37E8</c>, the keyboard, 1K of video RAM and RAM
    ///  from <c>$4000</c>, as much as is fitted.
    /// </summary>
    [TestMethod]
    public void ModelIIIMemoryMap()
    {
        Trs80Model3Bus bus = Create(new() { RamKilobytes = 16 }).Bus;
        bus.Area(0x0000).Should().Be(Trs80Model3MemoryArea.Rom);
        bus.Area(0x37E8).Should().Be(Trs80Model3MemoryArea.Printer);
        bus.Area(0x3800).Should().Be(Trs80Model3MemoryArea.Keyboard);
        bus.Area(0x3C00).Should().Be(Trs80Model3MemoryArea.Video);
        bus.Area(0x4000).Should().Be(Trs80Model3MemoryArea.Ram);
        bus.Area(0x7FFF).Should().Be(Trs80Model3MemoryArea.Ram);
        bus.Area(0x8000).Should().Be(Trs80Model3MemoryArea.None);
        bus.Read(0x8000).Should().Be(0xFF);
        bus.Write(0x0000, 0x12);
        bus.Read(0x0000).Should().Be(0xF3, "ROM is DI");
        bus.Out(0x84, 0x03);
        bus.Area(0x0000).Should().Be(Trs80Model3MemoryArea.Rom, "a Model III has no memory maps");
    }

    /// <summary>
    ///  A Model 4's four maps: Model III, RAM under ROM for writes, RAM with the keyboard and 2K of video at the top,
    ///  and all RAM.
    /// </summary>
    [TestMethod]
    public void Model4MemoryMaps()
    {
        Trs80Model3Bus bus = Create(new() { Variant = Trs80Model3Variant.Model4, RamKilobytes = 64 }).Bus;
        bus.Area(0x1000).Should().Be(Trs80Model3MemoryArea.Rom);

        bus.Out(0x84, 0x01);
        bus.Write(0x1000, 0x5A);
        bus.Read(0x1000).Should().Be(0x00, "map 1 still reads the ROM");
        bus.Area(0x1000).Should().Be(Trs80Model3MemoryArea.Rom);

        bus.Out(0x84, 0x03);
        bus.Area(0x1000).Should().Be(Trs80Model3MemoryArea.Ram);
        bus.Read(0x1000).Should().Be(0x5A, "map 1 wrote the RAM under the ROM");
        bus.Area(0xF800).Should().Be(Trs80Model3MemoryArea.Ram);

        bus.Out(0x84, 0x02);
        bus.Area(0x3C00).Should().Be(Trs80Model3MemoryArea.Ram);
        bus.Area(0xF400).Should().Be(Trs80Model3MemoryArea.Keyboard);
        bus.Area(0xF800).Should().Be(Trs80Model3MemoryArea.Video);
        bus.Write(0xFC00, (byte)'Z');
        bus.Video.Read(0x400).Should().Be((byte)'Z', "map 2 shows all 2K");

        // Back in map 0, port $84 bit 7 shows the second 1K page at $3C00.
        bus.Out(0x84, 0x80);
        bus.Read(0x3C00).Should().Be((byte)'Z');
        bus.Out(0x84, 0x00);
        bus.Read(0x3C00).Should().NotBe((byte)'Z');
    }

    /// <summary>
    ///  With 128K, port <c>$84</c>'s paging bits swap a 32K half of the second 64K into either half of the address
    ///  space.
    /// </summary>
    [TestMethod]
    public void Model4PagesTheSecondBank()
    {
        Trs80Model3Bus bus = Create(new() { Variant = Trs80Model3Variant.Model4, RamKilobytes = 128 }).Bus;
        bus.Out(0x84, 0x03);
        bus.Write(0x9000, 0x11);
        bus.Write(0x1000, 0x22);

        // ENPAGE with SRCPAGE clear: the upper half shows the second bank's lower 32K.
        bus.Out(0x84, 0x23);
        bus.Read(0x9000).Should().Be(0x00);
        bus.Write(0x9000, 0x33);
        bus.Read(0x1000).Should().Be(0x22, "the lower half is unchanged");

        // ENPAGE with DESPAGE: the lower half shows it instead.
        bus.Out(0x84, 0x63);
        bus.Read(0x1000).Should().Be(0x33);
        bus.Read(0x9000).Should().Be(0x11);

        // SRCPAGE picks the second bank's upper 32K.
        bus.Out(0x84, 0x73);
        bus.Read(0x1000).Should().Be(0x00);
        bus.Out(0x84, 0x03);
        bus.Read(0x1000).Should().Be(0x22);
        bus.Read(0x9000).Should().Be(0x11);
    }

    /// <summary>
    ///  The 4P's boot ROM fills only <c>$0000</c>-<c>$0FFF</c> and port <c>$9C</c> switches it out; it has no
    ///  cassette.
    /// </summary>
    [TestMethod]
    public void Model4PBootRomSwitchesOut()
    {
        byte[] boot = new byte[Trs80Model3Roms.BootSize];
        boot[0] = 0xC9;
        Trs80Model3Machine machine = Create(new() { Variant = Trs80Model3Variant.Model4P, RamKilobytes = 64 }, boot);
        Trs80Model3Bus bus = machine.Bus;
        machine.Cassette.Should().BeNull();
        bus.Area(0x0000).Should().Be(Trs80Model3MemoryArea.Rom);
        bus.Area(0x1000).Should().Be(Trs80Model3MemoryArea.Ram);
        bus.Out(0x84, 0x01);
        bus.Write(0x0000, 0x77);
        bus.Read(0x0000).Should().Be(0xC9);
        bus.Out(0x9C, 0x00);
        bus.Read(0x0000).Should().Be(0x77);
        bus.BootRomEnabled.Should().BeFalse();
    }

    /// <summary>
    ///  Port <c>$EC</c> bit 6 runs a Model 4 at 4 MHz, with the devices still counting 2 MHz time.
    /// </summary>
    [TestMethod]
    public void Model4RunsFast()
    {
        Trs80Model3Machine machine = Create(new() { Variant = Trs80Model3Variant.Model4, RamKilobytes = 64 });
        machine.ClockHertz.Should().Be(Trs80Model3Timing.ClockHertz);
        machine.Bus.Out(0xEC, 0x40);
        machine.ClockHertz.Should().Be(Trs80Model3Timing.FastClockHertz);
        ulong frames = machine.Bus.Video.Frames;
        machine.Run(Trs80Model3Timing.CyclesPerFrame * 2);
        (machine.Bus.Video.Frames - frames).Should().Be(1, "two frames of T-states at 4 MHz are one frame of time");
    }

    /// <summary>
    ///  The 80x24 display shows from the 6845's start address, 8 pixels a character and 10 lines a row; the 64x16
    ///  display is centered on the Model 4's screen.
    /// </summary>
    [TestMethod]
    public void Model4Shows80Columns()
    {
        Trs80Model3Bus bus = Create(new() { Variant = Trs80Model3Variant.Model4, RamKilobytes = 64 }).Bus;
        Trs80Model3Video video = bus.Video;
        video.Width.Should().Be(640);
        video.Height.Should().Be(240);
        bus.Out(0x84, 0x04);
        video.Columns.Should().Be(80);
        video.Rows.Should().Be(24);
        bus.Out(0x88, 12);
        bus.Out(0x89, 0x00);
        bus.Out(0x88, 13);
        bus.Out(0x89, 0x10);
        video.StartAddress.Should().Be(0x10);
        video.Write(0x10, 0xBF);
        video.Displayed(0, 0).Should().Be(0xBF);

        byte[] pixels = new byte[video.Width * video.Height * 4];
        video.Render(pixels, scanned: false);
        Lit(pixels, video, 0, 0).Should().BeTrue("a full graphics block");
        Lit(pixels, video, 7, 9).Should().BeTrue();
        Lit(pixels, video, 8, 0).Should().BeFalse("the next cell is empty");

        bus.Out(0x84, 0x00);
        video.Write(0, 0xBF);
        video.Render(pixels, scanned: false);
        Lit(pixels, video, 0, 0).Should().BeFalse("the 64x16 picture is centered");
        Lit(pixels, video, 64, 24).Should().BeTrue();
    }

    /// <summary>
    ///  The FD1793 reads a double-density sector; its INTRQ raises an NMI where port <c>$E4</c> enables it, and a
    ///  drive select with wait holds the Z80 until the controller asks for data. INTRQ ends the wait, so the NMI
    ///  handler's read of the status, which clears INTRQ, is not held, as the ROM's boot needs.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="drive">The installed drive number.</param>
    [TestMethod]
    [DataRow(Trs80Model3Variant.Model3, 0)]
    [DataRow(Trs80Model3Variant.Model3, 1)]
    [DataRow(Trs80Model3Variant.Model3, 2)]
    [DataRow(Trs80Model3Variant.Model3, 3)]
    [DataRow(Trs80Model3Variant.Model4, 0)]
    [DataRow(Trs80Model3Variant.Model4P, 0)]
    public void ReadsSectorsThroughTheFd1793(Trs80Model3Variant variant, int drive)
    {
        Trs80Model3Machine machine = Create(
            new()
            {
                Variant = variant,
                RamKilobytes = Trs80Model3Configuration.DefaultRam(variant),
                DiskController = true
            },
            variant == Trs80Model3Variant.Model4P ? new byte[Trs80Model3Roms.BootSize] : null);

        Trs80Model3Bus bus = machine.Bus;
        MediaSpeedPolicy speed = new(new Trs80Model3DebugTarget(machine));
        speed.Apply((MediaSpeed.Fast, MediaSpeed.Fast));
        speed.HasDisk.Should().BeTrue();
        speed.HasTape.Should().Be(variant != Trs80Model3Variant.Model4P);
        speed.Accelerated.Should().BeFalse();
        FloppyDisk disk = new();
        for (int sector = 0; sector < 18; sector++)
        {
            byte[] data = new byte[256];
            for (int index = 0; index < data.Length; index++) { data[index] = (byte)(sector + index); }
            disk.Add(0, 0, new FloppySector(0, 0, (byte)sector, data, doubleDensity: true));
        }

        machine.Drives[drive].Insert(disk, "test", "JV3");
        bus.Out(0xE4, 0x80);
        bus.Out(0xF4, (byte)(0x80 | (1 << drive)));
        bus.Out(0xF2, 5);
        bus.Out(0xF0, 0x80);
        speed.Active(tape: false).Should().BeSameAs(machine.Drives[drive]);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: false, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: false, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        bus.Out(0xF4, (byte)(0xC0 | (1 << drive)));
        bus.WaitRequested.Should().BeTrue("wait holds the Z80 until DRQ");
        List<byte> read = [];
        for (int cycle = 0; cycle < Trs80Model3Timing.ClockHertz && !bus.NmiRequested; cycle++)
        {
            bus.Tick();
            if (bus.Disks.DataRequest)
            {
                bus.WaitRequested.Should().BeFalse();
                read.Add(bus.In(0xF3));
            }
        }

        read.Should().HaveCount(256);
        speed.Active(tape: false).Should().BeNull();
        speed.Accelerated.Should().BeFalse();
        read[0].Should().Be(5);
        read[255].Should().Be(4);
        bus.NmiRequested.Should().BeTrue("INTRQ raises the NMI");
        bus.In(0xE4).Should().Be(0x7F, "bit 7, active low, is INTRQ");
        bus.In(0xF0).Should().Be(0x00, "success, and reading status clears INTRQ");
        bus.NmiRequested.Should().BeFalse();
        bus.WaitRequested.Should().BeFalse("INTRQ ended the wait, until drive select sets it again");
        bus.Out(0xF4, 0xC1);
        bus.WaitRequested.Should().BeTrue();

        // INTRQ alone, with no DRQ, ends it too: a forced interrupt.
        bus.Out(0xF0, 0xD8);
        bus.Tick();
        bus.In(0xF0);
        bus.Disks.InterruptRequest.Should().BeFalse("reading status clears INTRQ");
        bus.WaitRequested.Should().BeFalse("INTRQ ended the wait without a DRQ");
    }

    /// <summary>
    ///  Drive select's wait ends after 1,024 µs when the controller has nothing to say, as LDOS's sector read relies on
    ///  after an error.
    /// </summary>
    [TestMethod]
    public void TheDiskWaitEndsByItself()
    {
        Trs80Model3Bus bus = Create(new()).Bus;
        bus.Out(0xF4, 0xC1);
        for (int cycle = 0; cycle < Trs80Model3Timing.LongestDiskWait; cycle++)
        {
            bus.WaitRequested.Should().BeTrue();
            bus.Tick();
        }

        bus.WaitRequested.Should().BeFalse();
        Trs80Model3Timing.LongestDiskWait.Should().Be(2076);
        bus.Out(0xF4, 0xC1);
        bus.WaitRequested.Should().BeTrue("each drive select asks for its own wait");
    }

    /// <summary>
    ///  The reset button raises an NMI with port <c>$E4</c> bit 5 showing why, whatever the mask.
    /// </summary>
    [TestMethod]
    public void ResetRaisesNmi()
    {
        Trs80Model3Machine machine = Create(new());
        machine.Run(Trs80Model3Timing.CyclesPerFrame);
        machine.Reset();
        machine.Run(2000);
        machine.Bus.Peek(0x4003).Should().Be(1);
        machine.Bus.Peek(0x4002).Should().Be(0xDF, "bit 5, active low, is reset");
    }

    /// <summary>
    ///  The cassette's 500 baud input latch reads in port <c>$FF</c> bit 7, and port <c>$EC</c> bit 1 runs the motor.
    /// </summary>
    /// <param name="variant">The model.</param>
    [TestMethod]
    [DataRow(Trs80Model3Variant.Model3)]
    [DataRow(Trs80Model3Variant.Model4)]
    public void CassetteMotorIsOnPortEC(Trs80Model3Variant variant)
    {
        Trs80Model3Machine machine = Create(new()
        {
            Variant = variant,
            RamKilobytes = Trs80Model3Configuration.DefaultRam(variant)
        });

        MediaSpeedPolicy speed = new(new Trs80Model3DebugTarget(machine));
        speed.Apply((MediaSpeed.Fast, MediaSpeed.Fast));
        speed.Accelerated.Should().BeFalse();
        Trs80CassetteDrive cassette = machine.Cassette ?? throw new InvalidOperationException();
        cassette.Play(new CassetteImage([0xFF, 0xFF]), "tape");
        machine.Bus.Out(0xEC, 0x02);
        machine.Bus.Cassette.MotorOn.Should().BeTrue();
        speed.Active(tape: true).Should().BeSameAs(machine.Cassette);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: true, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: true, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        machine.Bus.Tick();
        (machine.Bus.In(0xFF) & 0x80).Should().Be(0x80, "the first clock pulse");
        machine.Bus.Out(0xFF, 0x00);
        (machine.Bus.In(0xFF) & 0x80).Should().Be(0, "writing $FF clears the latch");
        machine.Bus.Cassette.Stop();
        speed.Active(tape: true).Should().BeNull();
        speed.Accelerated.Should().BeFalse("a closed relay does not make a stopped tape active");
        cassette.Play(new CassetteImage([0xFF, 0xFF]), "tape");
        speed.Accelerated.Should().BeTrue();
        machine.Bus.Out(0xEC, 0x00);
        machine.Bus.Cassette.MotorOn.Should().BeFalse();
        speed.Active(tape: true).Should().BeNull();
        speed.Accelerated.Should().BeFalse();
    }

    /// <summary>
    ///  The machine describes itself through <see cref="IMachine"/>.
    /// </summary>
    [TestMethod]
    public void IdentifiesItself()
    {
        Trs80Model3Machine model3 = Create(new() { DiskController = false });
        model3.Id.Should().Be("trs80-model3");
        ((IMachine)model3).Devices.Select(device => device.Id).Should().Equal(
            ["cassette", "printer"],
            "the cassette and printer, and no drives without the controller");

        Trs80Model3Machine model4 = Create(new()
        {
            Variant = Trs80Model3Variant.Model4,
            RamKilobytes = 128,
            DiskController = true
        });

        model4.Id.Should().Be("trs80-model4");
        model4.Devices.Should().HaveCount(6);
        FluentActions.Invoking(() => Create(new() { Variant = Trs80Model3Variant.Model4, RamKilobytes = 48 }))
            .Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Assembles a 14K test ROM.
    /// </summary>
    /// <param name="source">The native Z80 source.</param>
    /// <returns>The ROM.</returns>
    internal static byte[] AssembleRom(string source)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(source, "rom.asm"),
            new AssemblyOptions(Z80Isa.Name, 0, Trs80Model3Roms.SystemSize));

        result.Diagnostics.Should().BeEmpty();
        return result.Sections[0].Bytes.ToArray();
    }

    /// <summary>
    ///  Creates a Model III with a test ROM and a patterned character generator.
    /// </summary>
    /// <param name="configuration">The machine's configuration.</param>
    /// <param name="rom">The system ROM, or <see langword="null"/> for the test ROM.</param>
    /// <returns>The machine, not yet reset.</returns>
    internal static Trs80Model3Machine Create(Trs80Model3Configuration configuration, byte[]? rom = null)
    {
        byte[] font = new byte[Trs80Model3Roms.CharacterGeneratorSize];
        for (int index = 0; index < font.Length; index++) { font[index] = (byte)(index >> 3); }
        return new(configuration, new Trs80Model3Roms(rom ?? AssembleRom(TestRom), font));
    }

    private static void Tick(Trs80Model3Bus bus, int cycles)
    {
        for (int index = 0; index < cycles; index++) { bus.Tick(); }
    }

    private static string Text(Trs80Model3Machine machine, int offset, int length) =>
        new([.. Enumerable.Range(offset, length).Select(index => (char)machine.Bus.Video.Read(index))]);

    private static bool Lit(byte[] pixels, Trs80Model3Video video, int x, int y) => pixels[((y * video.Width) + x) * 4] > 0x80;
}
