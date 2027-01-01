// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;
using Retrocore.Media;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The IBM PC: its board's ports and memory, the keyboard, and its BIOS and BASIC when there are ROM dumps.
/// </summary>
[TestClass]
public class PcMachineTests
{
    /// <summary>
    ///  Gets ROMs with nothing in them.
    /// </summary>
    internal static PcRoms EmptyRoms => new(new byte[PcRoms.BiosSize], [], new byte[PcRoms.CharacterSize]);

    /// <summary>
    ///  Matches the original traces: CGA and EGA at d2673431f, MDA at ae79aef19 and VGA at 380f17b7d.
    ///  The CGA's have changed since only because its counter starts at 2.
    /// </summary>
    /// <param name="mouse">Whether the mouse replaces the serial line.</param>
    /// <param name="adapter">The installed display adapter.</param>
    /// <param name="expected">The original trace hash.</param>
    [TestMethod]
    [DataRow(false, PcAdapter.Cga, "0C151B9AC98AFA3D")]
    [DataRow(true, PcAdapter.Cga, "FB92F2DEB41232F6")]
    [DataRow(false, PcAdapter.Ega, "A764E43E3A07CE72")]
    [DataRow(false, PcAdapter.Mda, "86D7DA3DDF80B341")]
    [DataRow(false, PcAdapter.Vga, "CCFFFDD506B6B978")]
    public void IdleDevicesMatchTheOriginalClockTrace(bool mouse, PcAdapter adapter, string expected)
    {
        PcRoms roms = adapter switch
        {
            PcAdapter.Ega => new(new byte[PcRoms.BiosSize], [], [], new byte[PcRoms.EgaBiosSize]),
            PcAdapter.Vga => new(new byte[PcRoms.BiosSize], [], [], vgaBios: new byte[PcRoms.VgaBiosSize]),
            _ => EmptyRoms
        };

        PcMachine machine = new(roms, new()
        {
            Adapter = adapter,
            HasGameAdapter = true,
            HasPrinterAdapter = true,
            HasSerialAdapter = true,
            HasSerialMouse = mouse
        });

        PcBus bus = machine.Bus;
        PcSerialAdapter serial = machine.Serial ?? throw new AssertFailedException("No serial adapter.");
        PcGameAdapter game = machine.Game ?? throw new AssertFailedException("No game adapter.");
        PcPrinterPort printer = machine.Printer ?? throw new AssertFailedException("No printer adapter.");
        LevelTape tape = new();
        tape.Append(100, high: true);
        tape.Append(700, high: false);
        Write(machine, 0x63, 0x99);
        Write(machine, 0x61, 0x08);
        Write(machine, 0x3FB, 0x83);
        Write(machine, 0x3F8, mouse ? (byte)96 : (byte)1);
        Write(machine, 0x3FB, 0x03);
        Write(machine, 0x3F9, mouse ? (byte)0x01 : (byte)0x09);
        Write(machine, 0x3FC, mouse ? (byte)0x0B : (byte)0x08);
        if (machine.Cga is { } cga) { CgaTests.SetTextTiming(cga); }
        if (machine.Ega is { } ega)
        {
            EgaTests.SetMode(ega, "03");
            SetRetraceInterrupt(0x04);
            SetRetraceInterrupt(0x14);
        }

        if (machine.Vga is { } vga)
        {
            VgaTests.SetMode(vga, "03+");
            SetRetraceInterrupt(0x14);
        }

        if (machine.Mda is { } mda)
        {
            ReadOnlySpan<byte> timing = [0x61, 0x50, 0x52, 0x0F, 0x19, 0x06, 0x19, 0x19, 0x02, 0x0D];
            for (int index = 0; index < timing.Length; index++)
            {
                mda.WritePort(0x3B4, (byte)index);
                mda.WritePort(0x3B5, timing[index]);
            }

            Write(machine, 0x3B8, 0x09);
            Write(machine, 0x3BE, 0x10);
        }

        ulong trace = 0;
        for (int clock = 0; clock < 661_000; clock++)
        {
            switch (clock)
            {
                case 69_963: bus.Keyboard.SetKey(PcKey.A, down: true); break;
                case 70_017: Write(machine, 0x61, 0x48); break;
                case 75_921: bus.Keyboard.SetKey(PcKey.A, down: false); break;
                case 110_003: Write(machine, 0x201, 0); break;
                case 112_109: game.Set(0, 0.31f, 0.69f, button1: true, button2: false); break;
                case 112_701: game.Unplug(0); break;
                case 113_529: game.Set(0, 0.11f, 0.17f, button1: false, button2: true); break;
                case 120_023: Write(machine, 0x37A, 0x10); break;
                case 131_209: printer.Port.Strobe(0x57); break;
                case 142_027: Write(machine, 0x37A, 0x11); break;
                case 142_037 when adapter == PcAdapter.Mda: Write(machine, 0x3BE, 0x11); break;
                case 151_207: Write(machine, 0x61, 0x40); break;
                case 160_081: bus.Cassette.Play(tape); break;
                case 166_119: bus.Cassette.Stop(); break;
                case 175_213: bus.Typing.Type('b'); break;
                case 209_003: SetRetraceInterrupt(0x04); break;
                case 211_029: SetRetraceInterrupt(0x14); break;
                case 241_889 when !mouse: serial.Sender.Send([0x33, 0x61]); break;
                case 244_031: Write(machine, 0x3F8, 0xAC); break;
                case 283_103: serial.Uart.Receive(0x72); break;
                // Leave each host input enough time to finish before the next one can wake the bus.
                case 350_117 when !mouse:
                    serial.Uart.SetModemLines(clearToSend: false, dataSetReady: true, ring: false, carrier: true);
                    break;
                case 360_019 when !mouse: serial.Sender.Send(0x55); break;
                case 360_019: serial.Mouse?.Move(21, -17); break;
                case 520_009: serial.Mouse?.SetButtons(left: true, right: false); break;
                case 660_013:
                    SlowPrinter connected = new(37);
                    connected.Strobe(0x58);
                    printer.Port.Connect(connected);
                    break;
            }

            Idle(machine, 1);
            trace = (trace * 1_099_511_628_211) ^ bus.Interrupts.Requests;
            trace = (trace * 1_099_511_628_211) ^ (uint)bus.Keyboard.Pending;
            trace = (trace * 1_099_511_628_211) ^ bus.Keyboard.Data;
            trace = (trace * 1_099_511_628_211) ^ (ulong)bus.Cassette.Position;
            trace = (trace * 1_099_511_628_211) ^ (uint)printer.Port.Lines;
            trace = (trace * 1_099_511_628_211) ^ (serial.Uart.IsTransmitting ? 1UL : 0);
            if (machine.Mda is { } mono) { trace = (trace * 1_099_511_628_211) ^ mono.ReadPort(0x3BA); }
            if (clock % 997 == 0 && machine.Ega is { } egaCard)
            {
                trace = (trace * 1_099_511_628_211) ^ egaCard.ReadPort(0x3DA);
            }

            if (adapter == PcAdapter.Cga && clock % 313 == 0)
            {
                trace = (trace * 1_099_511_628_211) ^ Read(machine, 0x3DA);
            }

            if (bus.Keyboard.Interrupt && clock % 317 == 0)
            {
                Write(machine, 0x61, 0xC8);
                Write(machine, 0x61, 0x48);
            }

            if (serial.Uart.HasData) { trace = (trace * 1_099_511_628_211) ^ serial.ReadPort(0x3F8); }
            if (clock is >= 110_003 and < 116_000 && clock % 7 == 0)
            {
                trace = (trace * 1_099_511_628_211) ^ Read(machine, 0x201);
            }
        }

        Assert.AreEqual(expected, trace.ToString("X16"));

        void SetRetraceInterrupt(byte value)
        {
            IPcCard? video = machine.Vga ?? (IPcCard?)machine.Ega;
            if (video is null) { return; }
            video.WritePort(0x3D4, 0x11);
            video.WritePort(0x3D5, value);
        }
    }

    /// <summary>
    ///  The switches tell the BIOS the memory and the drives as the manual's tables have it: a switch that is off reads as
    ///  a one.
    /// </summary>
    /// <param name="ram">The RAM in kilobytes.</param>
    /// <param name="drives">The drives.</param>
    /// <param name="display">The display.</param>
    /// <param name="first">The first block, read at 60h with port B's bit 7 set.</param>
    /// <param name="second">The second block's switches 1 to 5.</param>
    [TestMethod]
    [DataRow(16, 0, PcDisplay.Color40, 0x10, 0)]
    [DataRow(48, 1, PcDisplay.Color80, 0x29, 0)]
    [DataRow(64, 2, PcDisplay.Color80, 0x6D, 0)]
    [DataRow(256, 2, PcDisplay.Monochrome, 0x7D, 6)]
    [DataRow(640, 4, PcDisplay.Color80, 0xED, 18)]
    public void SwitchesDescribeTheMachine(int ram, int drives, PcDisplay display, int first, int second)
    {
        PcDriveKind[] kinds = new PcDriveKind[drives];
        PcMachine machine = new(EmptyRoms, new() { RamKilobytes = ram, Drives = kinds, Display = display });
        Write(machine, 0x63, 0x99);
        Write(machine, 0x61, 0x84);
        Read(machine, 0x60).Should().Be((byte)first);
        int low = Read(machine, 0x62) & 0x0F;
        Write(machine, 0x61, 0x80);
        ((Read(machine, 0x62) & 1) << 4 | low).Should().Be(second);
        machine.Devices.OfType<FloppyDrive>().Should().HaveCount(drives);
    }

    /// <summary>
    ///  A machine that IBM's switches can't describe isn't made.
    /// </summary>
    /// <param name="ram">The RAM in kilobytes.</param>
    /// <param name="drives">The drives.</param>
    [TestMethod]
    [DataRow(0, 2)]
    [DataRow(80, 2)]
    [DataRow(672, 2)]
    [DataRow(64, 5)]
    [DataRow(64, -1)]
    public void ImpossibleMachinesAreRefused(int ram, int drives)
    {
        PcDriveKind[] kinds = new PcDriveKind[drives];
        Action create = () => _ = new PcMachine(EmptyRoms, new() { RamKilobytes = ram, Drives = kinds });
        create.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  RAM ends where the options say, the display's memory is in its place, and nothing answers in between.
    /// </summary>
    [TestMethod]
    public void MemoryMap()
    {
        byte[] basic = new byte[PcRoms.BasicSize];
        basic[0] = 0x12;
        byte[] bios = new byte[PcRoms.BiosSize];
        bios[^1] = 0x34;
        PcMachine machine = new(new(bios, basic, new byte[PcRoms.CharacterSize]), new() { RamKilobytes = 64 });
        machine.Bus.AreaAt(0x0FFFF).Should().Be(PcMemoryArea.Ram);
        machine.Bus.AreaAt(0x10000).Should().Be(PcMemoryArea.Empty);
        machine.Bus.Peek(0x10000).Should().Be(0xFF);
        machine.Bus.AreaAt(0xB8000).Should().Be(PcMemoryArea.Video);
        machine.Bus.AreaAt(0xF4000).Should().Be(PcMemoryArea.Empty);
        machine.Bus.AreaAt(0xF6000).Should().Be(PcMemoryArea.Rom);
        machine.Bus.Peek(0xF6000).Should().Be(0x12);
        machine.Bus.Peek(0xFFFFF).Should().Be(0x34);

        IMemoryInspection inspection = machine;
        inspection.Poke(0x1234, 0x56);
        machine.Bus.Ram[0x1234].Should().Be(0x56);
        inspection.CanPoke(0xF6000).Should().BeFalse();
        Action poke = () => inspection.Poke(0xF6000, 0);
        poke.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Each chip is at every address of its 32 ports, and nothing answers above them.
    /// </summary>
    [TestMethod]
    public void PortsRepeat()
    {
        PcMachine machine = new(EmptyRoms);
        Write(machine, 0x20, 0x13);
        Write(machine, 0x21, 0x08);
        Write(machine, 0x21, 0x09);
        Write(machine, 0x3F, 0x5A);
        machine.Bus.Interrupts.Mask.Should().Be(0x5A);
        Read(machine, 0x21).Should().Be(0x5A);
        Read(machine, 0x80).Should().Be(0xFF);
        Read(machine, 0xC0).Should().Be(0xFF);
        Read(machine, 0x201).Should().Be(0xFF);
        Write(machine, 0xBF, 0x80);
        machine.Bus.IsNmiEnabled.Should().BeTrue();
        Write(machine, 0xA0, 0x00);
        machine.Bus.IsNmiEnabled.Should().BeFalse();
    }

    /// <summary>
    ///  Holding the keyboard's clock low resets it, and it answers AAh; then its keys send their scan codes, one at a time
    ///  as the board clears the last.
    /// </summary>
    [TestMethod]
    public void KeyboardResetsAndSends()
    {
        PcMachine machine = new(EmptyRoms);
        Write(machine, 0x63, 0x99);
        Write(machine, 0x61, 0x0C);
        Idle(machine, PcTiming.ClockHertz / 40);
        Write(machine, 0x61, 0xCC);
        Write(machine, 0x61, 0x4C);
        Idle(machine, PcTiming.ClockHertz);
        NextCode(machine).Should().Be(0xAA);

        IKeyMatrix keys = machine;
        keys.Press(PcMachine.FirstMatrixKey + (int)PcKey.A).Should().BeTrue();
        keys.Release(PcMachine.FirstMatrixKey + (int)PcKey.A);
        Idle(machine, PcTiming.ClockHertz / 20);
        NextCode(machine).Should().Be(0x1E);
        Idle(machine, PcTiming.ClockHertz / 20);
        NextCode(machine).Should().Be(0x9E);
        Idle(machine, PcTiming.ClockHertz / 20);
        machine.Bus.Keyboard.Interrupt.Should().BeFalse();
        keys.Press(0x100).Should().BeFalse();
        keys.Press(0x154).Should().BeFalse();
    }

    /// <summary>
    ///  Each character types the key that has it on the 83-key keyboard's top or its shifted place.
    /// </summary>
    [TestMethod]
    public void CharactersHaveTheirKeys()
    {
        Dictionary<char, (int Key, PcKey? With)> expected = new()
        {
            ['1'] = (0x02, null),
            ['!'] = (0x02, PcKey.LeftShift),
            ['='] = (0x0D, null),
            ['+'] = (0x0D, PcKey.LeftShift),
            ['q'] = (0x10, null),
            ['}'] = (0x1B, PcKey.LeftShift),
            ['\r'] = (0x1C, null),
            ['A'] = (0x1E, PcKey.LeftShift),
            ['\''] = (0x28, null),
            ['`'] = (0x29, null),
            ['~'] = (0x29, PcKey.LeftShift),
            ['\\'] = (0x2B, null),
            ['|'] = (0x2B, PcKey.LeftShift),
            ['z'] = (0x2C, null),
            ['/'] = (0x35, null),
            ['?'] = (0x35, PcKey.LeftShift),
            [' '] = (0x39, null),
            ['\x03'] = (0x2E, PcKey.Control),
            ['\x81'] = (0x3B, null),
            ['\x8A'] = (0x44, null)
        };

        foreach ((char character, (int key, PcKey? with)) in expected)
        {
            PcTyping.Key(character).Should().Be(((PcKey)key, with), $"of '{character}'");
        }

        Enumerable.Range(' ', '~' - ' ' + 1).Select(PcTyping.Key).Should().OnlyHaveUniqueItems().And.NotContainNulls();
        PcTyping.Key(0x8B).Should().BeNull();
        PcTyping.Key(0).Should().BeNull();
    }

    /// <summary>
    ///  An access to the display's memory waits for as long as the dots that it can find the adapter in have it, 16 of
    ///  the color/graphics adapter's and 9 of the monochrome one's, and a fetch from ROM not at all.
    /// </summary>
    /// <param name="adapter">The display adapter.</param>
    /// <param name="segment">Its memory's segment.</param>
    /// <param name="least">The fewest clocks.</param>
    /// <param name="most">The most clocks.</param>
    [TestMethod]
    [DataRow(PcAdapter.Cga, 0xB800, 4, 9)]
    [DataRow(PcAdapter.Mda, 0xB000, 3, 5)]
    public void DisplayMemoryWaits(PcAdapter adapter, int segment, int least, int most)
    {
        // MOV AX,the segment; MOV DS,AX; then MOV AL,[0], ROL AL,CL and INC CL, whose clocks vary, over and over.
        byte[] bios = new byte[PcRoms.BiosSize];
        byte high = (byte)(segment >> 8);
        byte[] loop = [0xB8, 0x00, high, 0x8E, 0xD8, 0xA0, 0x00, 0x00, 0xD2, 0xC0, 0xFE, 0xC1, 0x90, 0xEB, 0xF6];
        loop.CopyTo(bios, 0);
        new byte[] { 0xEA, 0x00, 0x00, 0x00, 0xFE }.CopyTo(bios, 0x1FF0);
        PcMachine machine = new(new(bios, [], new byte[PcRoms.CharacterSize]), new() { Adapter = adapter });
        machine.Mda?.WritePort(0x3B8, 0x01);
        SortedSet<int> waits = [];
        int wait = 0;
        for (int clock = 0; clock < 100_000; clock++)
        {
            machine.StepCycle();
            if (machine.Processor.BusState == I8086BusState.Wait) { wait++; }
            if (machine.Processor.BusState != I8086BusState.T4) { continue; }
            if (machine.Processor.BusCycle == I8086BusCycle.MemoryRead)
            {
                waits.Add(wait);
            }
            else
            {
                wait.Should().Be(0);
            }

            wait = 0;
        }

        waits.Should().OnlyContain(count => count >= least && count <= most).And.HaveCountGreaterThan(2);
    }

    /// <summary>
    ///  A step ends with the first instruction after a reset, not with its fetch. HLT waits until the timer's interrupt
    ///  ends it, and the next step enters the handler.
    /// </summary>
    [TestMethod]
    public void StepsAreInstructions()
    {
        // The reset's far jump; then the timer's counter 0 and the 8259 set up, STI and HLT. The handler is at 0.
        byte[] bios = new byte[PcRoms.BiosSize];
        new byte[]
        {
            0xB0, 0x34, 0xE6, 0x43, 0xB0, 0xFF, 0xE6, 0x40, 0xB0, 0x00, 0xE6, 0x40,
            0xB0, 0x13, 0xE6, 0x20, 0xB0, 0x08, 0xE6, 0x21, 0xB0, 0x09, 0xE6, 0x21, 0xB0, 0xFE, 0xE6, 0x21, 0xFB, 0xF4
        }.CopyTo(bios, 0);

        new byte[] { 0xEA, 0x00, 0x00, 0x00, 0xFE }.CopyTo(bios, 0x1FF0);
        PcMachine machine = new(new(bios, [], new byte[PcRoms.CharacterSize]));
        ICpuDebugView view = machine.Processor;
        machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        view.ProgramCounter.Should().Be(0xFE000);
        for (int step = 0; step < 15; step++)
        {
            machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        }

        view.ProgramCounter.Should().Be(0xFE01D);
        machine.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        for (int clock = 0; clock < 2000 && machine.Processor.IsWaiting; clock++) { machine.StepCycle(); }
        machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired, "HLT ends");
        machine.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        view.ProgramCounter.Should().Be(0);
    }

    /// <summary>
    ///  IBM's BIOS starts Cassette BASIC, which runs a typed program.
    /// </summary>
    /// <param name="bios">The BIOS's version in the SDK's source.</param>
    /// <param name="basic">BASIC's version there.</param>
    /// <param name="shown">BASIC's version, as it says it.</param>
    [TestMethod]
    [DataRow(1, 1, "Version C1.00")]
    [DataRow(3, 2, "Version C1.10")]
    public void BiosStartsBasic(int bios, int basic, string shown)
    {
        // The sources are byte for byte the ROMs, as PcRomSourceTests checks.
        PcMachine machine = Start(new(
            PcSdkModules.AssembleBios(Inputs, bios).Sections[0].Bytes.Span,
            PcSdkModules.AssembleBasic(Inputs, basic).Sections[0].Bytes.Span,
            PcSdkModules.AssembleCharacters(Inputs).Sections[0].Bytes.Span));

        RunUntil(machine, "Ok");
        Screen(machine).Should().Contain(line => line.StartsWith(shown, StringComparison.Ordinal));
        Type(machine, "10 PRINT \"HELLO, WORLD\";2^10\rRUN\r");
        RunUntil(machine, "HELLO, WORLD 1024");
    }

    /// <summary>
    ///  IBM's BIOS reads a disk's first sector with DMA and starts it, and the sector's program reads the rest of the
    ///  track the same way.
    /// </summary>
    [TestMethod]
    public void BiosStartsADisk()
    {
        // MOV AX,0207h; MOV BX,0600h; MOV CX,0002h; MOV DX,0; INT 13h; then the program there.
        byte[] boot =
        [
            0xB8, 0x07, 0x02, 0xBB, 0x00, 0x06, 0xB9, 0x02, 0x00, 0xBA, 0x00, 0x00, 0xCD, 0x13, 0xEA, 0x00, 0x12, 0x00, 0x00
        ];

        // At the eighth sector: MOV SI,1220h; then LODSB, INT 10h's teletype and a loop until a zero.
        byte[] program =
        [
            0xBE, 0x20, 0x12, 0xAC, 0x3C, 0x00, 0x74, 0x09, 0xB4, 0x0E, 0xBB, 0x07, 0x00, 0xCD, 0x10, 0xEB, 0xF2, 0xEB, 0xFE
        ];

        FloppyDisk disk = new();
        for (int sector = 1; sector <= 8; sector++)
        {
            byte[] data = new byte[512];
            if (sector == 1) { boot.CopyTo(data, 0); }
            if (sector == 8)
            {
                program.CopyTo(data, 0);
                "Started from the disk\0"u8.CopyTo(data.AsSpan(0x20));
            }

            disk.Add(0, 0, new(0, 0, (byte)sector, data, doubleDensity: true));
        }

        PcMachine machine = Start(SdkRoms());
        ((FloppyDrive)machine.Devices[0]).Insert(disk, "test", "img");
        RunUntil(machine, "Started from the disk");
    }

    /// <summary>
    ///  PC DOS starts from its disk and lists it.
    /// </summary>
    /// <param name="file">The disk.</param>
    /// <param name="date">An answer to its question for the date, and one for the time where it has that.</param>
    /// <param name="last">How the listing's last line starts.</param>
    [TestMethod]
    [DataRow("pcdos100.img", "1-1-81\r", "COMM      BAS")]
    [DataRow("pcdos210-disk1.img", "\r\r", "       23 File(s)")]
    public void DosStarts(string file, string date, string last)
    {
        PcMachine machine = Start(DiskRoms());
        Insert(machine, 0, file);
        RunUntil(machine, "Enter ");
        foreach (char answer in date)
        {
            Type(machine, answer.ToString());
            if (answer == '\r') { machine.Run(PcTiming.ClockHertz); }
        }

        RunUntil(machine, "A>");
        Type(machine, "DIR\r");
        RunUntil(machine, last);
    }

    /// <summary>
    ///  The demo 8088 MPH times the processor, its waits and its memory refresh before it starts, and takes this machine for
    ///  a real one.
    /// </summary>
    [TestMethod]
    public void DemoTakesItForARealMachine()
    {
        PcMachine machine = Start(DiskRoms(), ram: 640);
        Insert(machine, 0, "pcdos210-disk1.img");
        Insert(machine, 1, "8088mph-final.img");
        RunUntil(machine, "Enter new date");
        Type(machine, "\r");
        RunUntil(machine, "Enter new time");
        Type(machine, "\r");
        RunUntil(machine, "A>");
        Type(machine, "B:8088MPH\r");
        RunUntil(machine, "4.77 MHz 8088: ");
        Screen(machine).Should().Contain(line => line.StartsWith("4.77 MHz 8088: TRUE", StringComparison.Ordinal));
    }

    /// <summary>
    ///  The Enhanced Graphics Adapter's BIOS finds its memory, its timing and its colors good, and starts BASIC on each
    ///  monitor.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    /// <param name="kilobytes">The adapter's memory.</param>
    /// <param name="mode">The video mode.</param>
    /// <param name="info">
    ///  The BIOS's byte at 40:87: the memory in bits 5 and 6, and bit 1 for a monochrome monitor.
    /// </param>
    [TestMethod]
    [DataRow(EgaMonitor.Enhanced, 256, 0x03, 0x60)]
    [DataRow(EgaMonitor.Color, 64, 0x03, 0x00)]
    [DataRow(EgaMonitor.Monochrome, 128, 0x07, 0x22)]
    public void EnhancedGraphicsBiosStarts(EgaMonitor monitor, int kilobytes, int mode, int info)
    {
        PcOptions options = new()
        {
            RamKilobytes = 64,
            Drives = [],
            Adapter = PcAdapter.Ega,
            EgaMonitor = monitor,
            EgaKilobytes = kilobytes
        };

        PcMachine machine = Start(DiskRoms(PcAdapter.Ega), options);
        RunUntil(machine, "The IBM Personal Computer Basic");
        machine.Bus.Peek(0x449).Should().Be((byte)mode);
        machine.Bus.Peek(0x487).Should().Be((byte)info);
    }

    /// <summary>
    ///  The BIOS finds the printer port, the monochrome adapter's or a Printer Adapter's, and BASIC prints there.
    /// </summary>
    /// <param name="adapter">The display adapter.</param>
    /// <param name="mode">The BIOS's video mode.</param>
    /// <param name="port">The port that the BIOS finds.</param>
    [TestMethod]
    [DataRow(PcAdapter.Mda, 0x07, 0x3BC)]
    [DataRow(PcAdapter.Cga, 0x03, 0x378)]
    public void BasicPrints(PcAdapter adapter, int mode, int port)
    {
        PcOptions options = new()
        {
            RamKilobytes = 64,
            Drives = [],
            Adapter = adapter,
            HasPrinterAdapter = adapter != PcAdapter.Mda
        };

        PcMachine machine = Start(DiskRoms(), options);
        RunUntil(machine, "The IBM Personal Computer Basic");
        machine.Bus.Peek(0x449).Should().Be((byte)mode);
        (machine.Bus.Peek(0x408) | (machine.Bus.Peek(0x409) << 8)).Should().Be(port);
        machine.Bus.Peek(0x40A).Should().Be(0x00, "there is no other port");
        if (machine.Printer?.Port.Device is not { } printer) { throw new AssertFailedException("There is no port."); }
        machine.Devices.Should().Contain(printer);
        printer.Watched = true;
        Type(machine, "LPRINT \"HELLO, 5152\"\r");
        RunUntil(machine, "Ok");
        machine.Run(PcTiming.ClockHertz);
        System.Text.Encoding.ASCII.GetString(printer.TakeWatched()).Should().StartWith("HELLO, 5152\r\n");
    }

    /// <summary>
    ///  The BIOS finds the Game Control Adapter, and BASIC reads the joysticks: a few at the left or the top, more
    ///  to the right and down, and -1 for a pressed button.
    /// </summary>
    [TestMethod]
    public void BasicReadsTheJoysticks()
    {
        PcMachine machine = Start(
            DiskRoms(),
            new PcOptions() { RamKilobytes = 64, Drives = [], HasGameAdapter = true });

        if (machine.Game is not { } game) { throw new AssertFailedException("There is no adapter."); }
        RunUntil(machine, "The IBM Personal Computer Basic");
        (machine.Bus.Peek(0x411) & 0x10).Should().Be(0x10, "the equipment word's bit 12 is the adapter");
        game.Set(0, x: 0, y: 1, button1: true, button2: false);
        game.Set(1, x: 0.5f, y: 0, button1: false, button2: false);
        Type(machine, "STRIG ON\rPRINT \"AT\";STICK(0);STICK(1);STICK(2);STICK(3);STRIG(1);STRIG(3)\r");
        RunUntil(machine, "AT ");
        machine.Run(PcTiming.ClockHertz);
        string line = Screen(machine).First(line => line.StartsWith("AT ", StringComparison.Ordinal));
        int[] values = [.. line[2..].Split(' ', StringSplitOptions.RemoveEmptyEntries).Select(int.Parse)];
        values.Should().HaveCount(6, line);
        values[0].Should().BeInRange(1, 10, line);
        values[1].Should().BeInRange(100, 255, line);
        values[2].Should().BeInRange((values[1] / 2) - 5, (values[1] / 2) + 10, line);
        values[3].Should().Be(values[0], line);
        values[4..].Should().Equal([-1, 0], line);
    }

    /// <summary>
    ///  The BIOS finds the serial port, and Advanced BASIC sends and receives over it.
    /// </summary>
    [TestMethod]
    public void BasicUsesTheSerialPort()
    {
        PcMachine machine = Start(DiskRoms(), new PcOptions() { RamKilobytes = 128, HasSerialAdapter = true });
        if (machine.Serial is not { } serial) { throw new AssertFailedException("There is no port."); }
        machine.Devices.Should().Contain(serial.Device);
        Insert(machine, 0, "pcdos210-disk1.img");
        RunUntil(machine, "Enter new date");
        Type(machine, "\r");
        RunUntil(machine, "Enter new time");
        Type(machine, "\r");
        RunUntil(machine, "A>");
        (machine.Bus.Peek(0x400) | (machine.Bus.Peek(0x401) << 8)).Should().Be(0x3F8);
        ((machine.Bus.Peek(0x411) >> 1) & 7).Should().Be(1, "the equipment word counts one port");
        Type(machine, "BASICA\r");
        RunUntil(machine, "Ok");
        Type(machine, "10 OPEN \"COM1:9600,N,8,1\" AS #1\r20 PRINT #1,\"HELLO, WORLD\"\r");
        Type(machine, "30 INPUT #1,A$,B$\r40 PRINT \"GOT \";B$;A$\rRUN\r");
        machine.Run(PcTiming.ClockHertz);
        System.Text.Encoding.ASCII.GetString(serial.Device.Held).Should().Be("HELLO, WORLD\r");
        serial.Uart.Divisor.Should().Be(12);
        serial.Sender.Send("AS IT SAYS,THE FAR END ANSWERS \r"u8);
        RunUntil(machine, "GOT THE FAR END ANSWERS AS IT SAYS");
    }

    /// <summary>
    ///  Microsoft's mouse driver of 1985 finds the mouse on the serial port, and counts its steps and sees its buttons.
    /// </summary>
    [TestMethod]
    public void MicrosoftsDriverFindsTheMouse()
    {
        PcMachine machine = Start(
            DiskRoms(),
            new PcOptions() { RamKilobytes = 128, HasSerialAdapter = true, HasSerialMouse = true });

        PcSerialMouse mouse = machine.Serial?.Mouse ?? throw new AssertFailedException("There is no mouse.");
        machine.Devices.Should().NotContain(device => device.Id == "serial");
        Insert(machine, 0, "pcdos210-disk1.img");
        Insert(machine, 1, "mouse400-disk1.img");
        RunUntil(machine, "Enter new date");
        Type(machine, "\r");
        RunUntil(machine, "Enter new time");
        Type(machine, "\r");
        RunUntil(machine, "A>");
        Type(machine, "B:MOUSE\r");
        RunUntil(machine, "--- Installing MOUSE");
        machine.Run(3 * PcTiming.ClockHertz);
        mouse.IsPowered.Should().BeTrue(string.Join('\n', Screen(machine)));

        // XOR AX,AX; INT 33h, which resets the driver, and MOV [200h],AX. Then, for good, MOV AX,3; INT 33h for the
        // buttons, column and row, and MOV [202h],BX; MOV [204h],CX; MOV [206h],DX.
        byte[] program =
        [
            0x31, 0xC0, 0xCD, 0x33, 0xA3, 0x00, 0x02,
            0xB8, 0x03, 0x00, 0xCD, 0x33, 0x89, 0x1E, 0x02, 0x02, 0x89, 0x0E, 0x04, 0x02, 0x89, 0x16, 0x06, 0x02, 0xEB, 0xED
        ];

        const uint start = 0x1_8000;
        for (int index = 0; index < program.Length; index++) { machine.Bus.Poke(start + (uint)index, program[index]); }
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with
        {
            CS = 0x1800,
            DS = 0x1800,
            SS = 0x1800,
            SP = 0x1000,
            IP = 0,
            Flags = I8086Flags.InterruptEnable
        };

        machine.Run(2 * PcTiming.ClockHertz);
        Word(0x200).Should().Be(0xFFFF, "the driver has its mouse");
        (Word(0x202), Word(0x204), Word(0x206)).Should().Be((0, 320, 96), "the pointer starts in the middle");

        // The driver doubles steps that come faster than 64 a second, so they come one by one: one of 640 dots for a step across, and one of
        // 200 lines for two down.
        for (int step = 0; step < 48; step++)
        {
            mouse.Move(1, -1);
            machine.Run(PcTiming.ClockHertz / 20);
        }

        mouse.SetButtons(left: false, right: true);
        machine.Run(PcTiming.ClockHertz / 10);
        (Word(0x202), Word(0x204), Word(0x206)).Should().Be((2, 368, 72));

        int Word(uint offset) => machine.Bus.Peek(start + offset) | (machine.Bus.Peek(start + offset + 1) << 8);
    }

    /// <summary>
    ///  Cassette BASIC saves a program on a tape and loads it back, also from the tape's <c>.wav</c> file, and runs the
    ///  motor only meanwhile.
    /// </summary>
    [TestMethod]
    public void BasicUsesTheCassette()
    {
        PcMachine machine = Start(SdkRoms(), new PcOptions() { RamKilobytes = 64, Drives = [] });
        machine.Devices.Should().Contain(Deck(machine));
        RunUntil(machine, "Ok");
        LevelTape tape = new();
        PcCassette recorder = machine.Bus.Cassette;
        Deck(machine).Record(tape, "tape");
        Type(machine, "10 PRINT \"FROM THE TAPE\"\r");
        tape.Frames.Should().Be(0, "the motor is off");
        Type(machine, "SAVE\"PROG\"\r");
        machine.Run(PcTiming.ClockHertz);
        Deck(machine).Activity.Should().Be(DeviceActivity.Writing);
        RunMotor(machine);

        // A leader of 256 bytes of 1 bits, two seconds each, before the header and before the program.
        ((double)tape.Frames / tape.SampleRate).Should().BeInRange(5, 15);
        Type(machine, "NEW\r");
        Deck(machine).Play(LevelTape.FromWave(tape.ToWave()), "copy");
        Type(machine, "CLS:LOAD\"PROG\"\r");
        RunUntil(machine, "PROG    .B Found.");
        RunMotor(machine);
        recorder.AtEnd.Should().BeFalse("the BIOS stops the motor once it has the program");
        long position = recorder.Position;
        Type(machine, "RUN\r");
        RunUntil(machine, "FROM THE TAPE");
        recorder.Position.Should().Be(position);
    }

    /// <summary>
    ///  Gets the cassette recorder of a machine that has one.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The recorder.</returns>
    internal static PcCassetteDrive Deck(PcMachine machine) =>
        machine.CassetteDrive ?? throw new AssertFailedException("The machine has no cassette port.");

    // Runs until the motor has been off for a while, as it stops between a file's header and its blocks.
    private static void RunMotor(PcMachine machine)
    {
        int off = 0;
        for (int step = 0; step < 600; step++)
        {
            machine.Run(PcTiming.ClockHertz / 10);
            off = machine.Bus.Cassette.Motor ? 0 : off + 1;
            if (off == 10) { return; }
        }

        Assert.Fail($"The motor still runs:\n{string.Join('\n', Screen(machine))}");
    }

    /// <summary>
    ///  Puts a raw image in a drive: 8 or 9 sectors on each of 40 tracks, on one side or two.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="drive">The drive.</param>
    /// <param name="file">The image, in <c>RETROCORE_IBMPC_MEDIA</c>.</param>
    internal static void Insert(PcMachine machine, int drive, string file)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_MEDIA");
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive("RETROCORE_IBMPC_MEDIA isn't set."); }
        byte[] image = File.ReadAllBytes(Path.Join(folder, file));
        int tracks = image.Length >= 320 * 1024 ? 80 : 40;
        int sectors = image.Length / tracks / 512;
        FloppyDisk disk = new();
        for (int index = 0; index < tracks * sectors; index++)
        {
            int track = index / sectors;
            byte cylinder = (byte)(track * 40 / tracks);
            byte side = (byte)(track % (tracks / 40));
            byte[] data = image[(index * 512)..((index + 1) * 512)];
            disk.Add(cylinder, side, new(cylinder, side, (byte)((index % sectors) + 1), data, doubleDensity: true));
        }

        ((FloppyDrive)machine.Devices[drive]).Insert(disk, file, "img");
    }

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Pc");

    private static PcRoms SdkRoms() => PcSdkModules.Build(Inputs);

    // The dumps, or without them the SDK's build.
    private static PcRoms DiskRoms(PcAdapter adapter = PcAdapter.Cga) =>
        string.IsNullOrEmpty(Environment.GetEnvironmentVariable("RETROCORE_IBMPC_ROMS"))
            ? PcSdkModules.Build(Inputs, adapter)
            : Roms();

    private static PcRoms Roms()
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_ROMS");
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive("RETROCORE_IBMPC_ROMS isn't set."); }
        string[] basic = ["5000019.u29", "5000021.u30", "5000022.u31", "5000023.u32"];
        return new(
            Read("1501476.u33"),
            basic.SelectMany(Read).ToArray(),
            File.ReadAllBytes(Path.Join(folder, "cga", "5788005.u33")),
            File.ReadAllBytes(Path.Join(folder, "ega", "6277356.u44")));

        byte[] Read(string file) => File.ReadAllBytes(Path.Join(folder, "ibm5150", file));
    }

    // Starts a machine as Ctrl+Alt+Del does, which leaves the memory test out.
    private static PcMachine Start(PcRoms roms, int ram = 64) => Start(roms, new PcOptions() { RamKilobytes = ram });

    private static PcMachine Start(PcRoms roms, PcOptions options)
    {
        PcMachine machine = new(roms, options);
        machine.Bus.Poke(0x472, 0x34);
        machine.Bus.Poke(0x473, 0x12);
        return machine;
    }

    /// <summary>
    ///  Types a text, as fast as the machine takes it.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="text">The text.</param>
    internal static void Type(PcMachine machine, string text)
    {
        IKeyboard keyboard = machine;
        foreach (char character in text)
        {
            keyboard.Type(character).Should().BeTrue();
            while (keyboard.Pending > 0) { machine.Run(10_000); }
        }
    }

    /// <summary>
    ///  Runs until a line of the screen starts with a text, for half a minute of the machine's at most.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="start">The text.</param>
    internal static void RunUntil(PcMachine machine, string start)
    {
        for (int step = 0; step < 300; step++)
        {
            if (Screen(machine).Any(line => line.StartsWith(start, StringComparison.Ordinal))) { return; }
            machine.Run(PcTiming.ClockHertz / 10);
        }

        Assert.Fail($"No line starts with \"{start}\":\n{string.Join('\n', Screen(machine))}");
    }

    /// <summary>
    ///  Reads the 80 columns of text on the screen.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The lines.</returns>
    internal static string[] Screen(PcMachine machine) =>
    [
        .. Enumerable.Range(0, 25).Select(row => new string(
            [.. Enumerable.Range(0, 80).Select(column =>
                (char)machine.Bus.Peek(TextAddress(machine) + (uint)(((row * 80) + column) * 2)))]))
    ];

    private static uint TextAddress(PcMachine machine) =>
        machine.Bus.AreaAt(0xB8000) == PcMemoryArea.Video ? 0xB8000u : 0xB0000;

    private static byte NextCode(PcMachine machine)
    {
        machine.Bus.Keyboard.Interrupt.Should().BeTrue();
        byte code = Read(machine, 0x60);
        Write(machine, 0x61, 0xCC);
        Write(machine, 0x61, 0x4C);
        return code;
    }

    private static void Idle(PcMachine machine, int clocks)
    {
        for (int clock = 0; clock < clocks; clock++)
        {
            machine.Bus.Clock(I8086BusState.Idle, I8086BusCycle.None, address: 0, data: 0, isLocked: false);
        }
    }

    /// <summary>
    ///  Reads a port as the processor does.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="port">The port.</param>
    /// <returns>The byte.</returns>
    internal static byte Read(PcMachine machine, uint port)
    {
        I8086BusAccess access = new() { Cycle = I8086BusCycle.IoRead };
        ((ISignaledBus<uint, ushort, I8086BusAccess>)machine.Bus).Read(port, access, out ushort value);
        return (byte)value;
    }

    /// <summary>
    ///  Writes a port as the processor does.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="port">The port.</param>
    /// <param name="value">The byte.</param>
    internal static void Write(PcMachine machine, uint port, byte value)
    {
        I8086BusAccess access = new() { Cycle = I8086BusCycle.IoWrite };
        ((ISignaledBus<uint, ushort, I8086BusAccess>)machine.Bus).Write(port, access, value);
        machine.Bus.Clock(I8086BusState.T4, I8086BusCycle.IoWrite, port, data: 0, isLocked: false);
    }
}
