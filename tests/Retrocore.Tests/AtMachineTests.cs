// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The IBM Personal Computer AT: its board's memory, ports and clocks, its BIOS, from the dumps or the SDK's
///  build, and DOS when there are its disks.
/// </summary>
[TestClass]
public class AtMachineTests
{
    /// <summary>
    ///  Matches the original traces: 51755fcba, CGA and EGA at d2673431f, MDA at dfdc90e6f, VGA at 380f17b7d.
    ///  The CGA's have changed since only because its counter starts at 2.
    /// </summary>
    /// <param name="hertz">The processor's clock rate.</param>
    /// <param name="adapter">The display adapter.</param>
    /// <param name="mouse">Whether a mouse replaces the serial line.</param>
    /// <param name="expected">The original trace hash.</param>
    [TestMethod]
    [DataRow(6_000_000, PcAdapter.Cga, false, "BBEE136A6B04AAF5")]
    [DataRow(8_000_000, PcAdapter.Cga, false, "0C6E0E6645D34352")]
    [DataRow(8_000_000, PcAdapter.Mda, true, "B54C3CEBFAF8F474")]
    [DataRow(8_000_000, PcAdapter.Vga, false, "F13BA14D1C77E176")]
    [DataRow(8_000_000, PcAdapter.Ega, false, "27D05E471F93BBA0")]
    public void IdleDevicesMatchTheOriginalClockTrace(int hertz, PcAdapter adapter, bool mouse, string expected)
    {
        AtRoms roms = adapter switch
        {
            PcAdapter.Ega => new(new byte[AtRoms.HalfSize], new byte[AtRoms.HalfSize], [], new byte[PcRoms.EgaBiosSize]),
            PcAdapter.Vga => new(new byte[AtRoms.HalfSize], new byte[AtRoms.HalfSize], [], vgaBios: new byte[PcRoms.VgaBiosSize]),
            _ => EmptyRoms
        };

        AtMachine machine = new(roms, Options with
        {
            ClockHertz = hertz,
            Adapter = adapter,
            HasGameAdapter = true,
            HasPrinterAdapter = adapter != PcAdapter.Mda,
            HasSerialAdapter = true,
            HasSerialMouse = mouse
        });

        AtBus bus = machine.Bus;
        PcSerialAdapter serial = machine.Serial ?? throw new AssertFailedException("No serial adapter.");
        PcGameAdapter game = machine.Game ?? throw new AssertFailedException("No game adapter.");
        PcPrinterPort printer = machine.Printer ?? throw new AssertFailedException("No printer adapter.");
        uint printerControl = adapter == PcAdapter.Mda ? 0x3BEu : 0x37Au;
        bus.Keyboard.Keyboard.EndPowerOn();
        StartInterruptController(machine, 0x20, mask: 0);
        StartInterruptController(machine, 0xA0, mask: 0);
        Write(machine, 0x70, 0x0B);
        Write(machine, 0x71, 0x42);
        Write(machine, 0x3FB, 0x83);
        Write(machine, 0x3F8, mouse ? (byte)96 : (byte)1);
        Write(machine, 0x3FB, 0x03);
        Write(machine, 0x3F9, mouse ? (byte)0x01 : (byte)0x09);
        Write(machine, 0x3FC, mouse ? (byte)0x0B : (byte)0x08);
        Write(machine, printerControl, 0x10);
        if (machine.Cga is { } cga) { CgaTests.SetTextTiming(cga); }
        if (machine.Mda is { } mda)
        {
            ReadOnlySpan<byte> timing = [0x61, 0x50, 0x52, 0x0F, 0x19, 0x06, 0x19, 0x19, 0x02, 0x0D];
            for (int index = 0; index < timing.Length; index++)
            {
                mda.WritePort(0x3B4, (byte)index);
                mda.WritePort(0x3B5, timing[index]);
            }

            Write(machine, 0x3B8, 0x09);
        }

        if (machine.Ega is { } ega)
        {
            EgaTests.SetMode(ega, "03*");
            SetRetraceInterrupt(0x0B);
            SetRetraceInterrupt(0x1B);
        }

        if (machine.Vga is { } video)
        {
            VgaTests.SetMode(video, "03+");
            SetRetraceInterrupt(0x14);
        }

        ulong trace = 0;
        int selfTest = 1_800_001;
        int afterSelfTest = selfTest + hertz / 5;
        for (int clock = 0; clock < afterSelfTest + 100_000; clock++)
        {
            switch (clock)
            {
                case 17: bus.Keyboard.Write(isCommand: true, 0x60); break;
                case 1_031: bus.Keyboard.Write(isCommand: false, 0x41); break;
                case 10_003: bus.Keyboard.Keyboard.SetKey(PcKey.A, down: true); break;
                case 26_117: bus.Keyboard.Keyboard.SetKey(PcKey.A, down: false); break;
                case 28_039: Sample(bus.Keyboard.Read(isStatus: false)); break;
                case 51_109: Sample(Read(machine, 0x60)); break;
                case 72_103: bus.Typing.Type('b'); break;
                case 89_087: Sample(Read(machine, 0x60)); break;
                case 130_001: bus.Keyboard.Reset(); break;
                case 140_023: Write(machine, 0x64, 0xFE); break;
                case 150_019: Write(machine, 0x201, 0); break;
                case 159_071: game.Set(0, 0.19f, 0.61f, button1: true, button2: false); break;
                case 169_079: game.WritePort(0x201, 0); break;
                case 180_029: printer.Port.Strobe(0x57); break;
                case 190_003: Write(machine, printerControl, 0x11); break;
                case 209_003: SetRetraceInterrupt(0x04); break;
                case 211_029: SetRetraceInterrupt(0x14); break;
                case 310_019 when !mouse: serial.Sender.Send([0x33, 0x61]); break;
                case 360_019: serial.Uart.Write(0, 0xAC); break;
                case 445_017: serial.Uart.Receive(0x72); break;
                case 460_009 when !mouse:
                    serial.Uart.SetModemLines(clearToSend: false, dataSetReady: true, ring: false, carrier: true);
                    break;
                case 490_007 when !mouse: Sample(Read(machine, 0x3FE)); break;
                case 490_007: serial.Mouse?.Move(21, -17); break;
                case 850_009: serial.Mouse?.SetButtons(left: true, right: false); break;
                case 1_240_013:
                    SlowPrinter connected = new(37);
                    connected.Strobe(0x58);
                    printer.Port.Connect(connected);
                    break;
            }

            if (clock == selfTest) { Write(machine, 0x64, 0xAA); }
            if (clock == afterSelfTest) { Sample(Read(machine, 0x60)); }
            if (clock == afterSelfTest + 50_003) { machine.Reset(); }

            bus.StepClock(isHoldAcknowledged: (bus.Signals & I80286Signals.Hold) != 0, isShutDown: false);
            Sample((uint)bus.Signals);
            Sample(bus.Interrupts.Requests);
            Sample(bus.SecondInterrupts.Requests);
            Sample(bus.Keyboard.Peek(isStatus: true));
            Sample(bus.Keyboard.Peek(isStatus: false));
            Sample((uint)printer.Port.Lines);
            Sample(serial.Uart.IsTransmitting ? 1u : 0);
            if (serial.Uart.HasData) { Sample(serial.ReadPort(0x3F8)); }
            if (clock is >= 150_019 and < 180_000 && clock % 7 == 0) { Sample(game.ReadPort(0x201)); }
            if (clock % 997 == 0) { Sample(Clock(machine, 0x0C)); }
            if (clock % 991 == 0 && machine.Ega is { } egaCard) { Sample(egaCard.ReadPort(0x3DA)); }
            if (clock % 983 == 0 && machine.Mda is { } mdaCard) { Sample(mdaCard.ReadPort(0x3BA)); }
            if (adapter == PcAdapter.Cga && clock % 313 == 0) { Sample(Read(machine, 0x3DA)); }
        }

        Assert.AreEqual(expected, trace.ToString("X16"));

        void SetRetraceInterrupt(byte value)
        {
            IPcCard? video = (IPcCard?)machine.Ega ?? machine.Vga;
            video?.WritePort(0x3D4, 0x11);
            video?.WritePort(0x3D5, value);
        }

        void Sample(uint value) => trace = (trace * 1_099_511_628_211) ^ value;
    }

    /// <summary>
    ///  RAM is at 0 and from the first megabyte up, and the ROM at the end of the first megabyte and of all sixteen,
    ///  its even bytes from one chip and its odd ones from the other.
    /// </summary>
    [TestMethod]
    public void MemoryMap()
    {
        byte[] even = new byte[AtRoms.HalfSize];
        byte[] odd = new byte[AtRoms.HalfSize];
        (even[0], odd[0], odd[^1]) = (0x12, 0x34, 0x56);
        AtMachine machine = new(
            new(even, odd, new byte[PcRoms.CharacterSize]),
            Options with { RamKilobytes = 512, ExtendedKilobytes = 512 });

        AtBus bus = machine.Bus;
        uint[] addresses = [0x7FFFF, 0x80000, 0xB8000, 0xEFFFF, 0xF0000, 0x100000, 0x17FFFF, 0x180000, 0xFEFFFF, 0xFF0000];
        addresses.Select(bus.AreaAt).Should().Equal(
            PcMemoryArea.Ram,
            PcMemoryArea.Empty,
            PcMemoryArea.Video,
            PcMemoryArea.Empty,
            PcMemoryArea.Rom,
            PcMemoryArea.Ram,
            PcMemoryArea.Ram,
            PcMemoryArea.Empty,
            PcMemoryArea.Empty,
            PcMemoryArea.Rom);

        ReadMemory(machine, 0xF0000, isWord: true).Should().Be((0x3412, 1));
        ReadMemory(machine, 0xFFFFFF).Should().Be((0x56, 1));
        ReadMemory(machine, 0x80000).Should().Be((0xFF, 1));
        WriteMemory(machine, 0x17FFFE, 0xBEEF);
        ReadMemory(machine, 0x17FFFE, isWord: true).Should().Be((0xBEEF, 1));
        bus.Peek(0x17FFFF).Should().Be(0xBE);

        // The adapter is 8 bits wide.
        WriteMemory(machine, 0xB8000, 0x0741);
        ReadMemory(machine, 0xB8000, isWord: true).Value.Should().Be(0x0741);
    }

    /// <summary>
    ///  A word to the monochrome adapter's 6845 is two cycles, its index's and its data's, and each waits for the
    ///  adapter.
    /// </summary>
    [TestMethod]
    public void AWordWaitsForTheAdapterTwice()
    {
        double single = Clocks(0x3B4, isWord: false) - Clocks(0x3A4, isWord: false);
        double word = Clocks(0x3B4, isWord: true) - Clocks(0x3A4, isWord: true);
        single.Should().BeInRange(2, 7);
        (word - single).Should().BeInRange(2, 7);

        // The clocks of a turn of the loop OUT DX,AX or AL; INC CX; JMP, after a MOV DX,port.
        static double Clocks(int port, bool isWord)
        {
            byte[] rom = new byte[AtRoms.HalfSize * 2];
            byte[] loop = [0xBA, (byte)port, (byte)(port >> 8), isWord ? (byte)0xEF : (byte)0xEE, 0x41, 0xEB, 0xFC];
            loop.CopyTo(rom, 0);
            new byte[] { 0xEA, 0x00, 0x00, 0x00, 0xF0 }.CopyTo(rom, 0xFFF0);
            byte[] even = [.. rom.Where(static (_, index) => index % 2 == 0)];
            byte[] odd = [.. rom.Where(static (_, index) => index % 2 == 1)];
            AtMachine machine = new(
                new(even, odd, new byte[PcRoms.CharacterSize]),
                Options with { Adapter = PcAdapter.Mda });

            machine.Run(1000);
            machine.Mda?.WritePort(0x3B8, 0x01);
            int before = machine.Processor.Registers.CX;
            machine.Run(100_000);
            return 100_000.0 / (machine.Processor.Registers.CX - before);
        }
    }

    /// <summary>
    ///  With the keyboard controller holding address line 20, the second megabyte is the first, as on an 8088, but the
    ///  processor's reset still finds the ROM. The controller's self-test lets the line through again.
    /// </summary>
    [TestMethod]
    public void AddressLine20()
    {
        AtMachine machine = new(EmptyRoms, Options with { ExtendedKilobytes = 512 });
        WriteMemory(machine, 0x100000, 0x1234);
        WriteMemory(machine, 0x000000, 0x5678);
        Write(machine, 0x64, 0xD1);
        machine.Run(1000);
        Write(machine, 0x60, 0xDD);
        machine.Run(1000);
        ReadMemory(machine, 0x100000, isWord: true).Value.Should().Be(0x5678);
        ReadMemory(machine, 0xFFFFF0).Value.Should().Be(0);
        Write(machine, 0x64, 0xAA);
        machine.Run(1000);
        ReadMemory(machine, 0x100000, isWord: true).Value.Should().Be(0x1234);
    }

    /// <summary>
    ///  A machine that IBM didn't make isn't made here.
    /// </summary>
    /// <param name="ram">The RAM in kilobytes.</param>
    /// <param name="extended">The RAM past the first megabyte.</param>
    /// <param name="drives">The drives.</param>
    [TestMethod]
    [DataRow(128, 0, 1)]
    [DataRow(640, 100, 1)]
    [DataRow(640, 15360, 1)]
    [DataRow(640, -512, 1)]
    [DataRow(640, 0, 0)]
    [DataRow(640, 0, 3)]
    public void ImpossibleMachinesAreRefused(int ram, int extended, int drives)
    {
        Action create = () => _ = new AtMachine(EmptyRoms, Options with
        {
            RamKilobytes = ram,
            ExtendedKilobytes = extended,
            Drives = [.. Enumerable.Repeat(AtDriveKind.DoubleSided, drives)]
        });

        create.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  The battery's memory says what the machine has, as the manual's tables have it, with its checksum, and the
    ///  date.
    /// </summary>
    [TestMethod]
    public void BatteryMemoryDescribesTheMachine()
    {
        AtMachine machine = new(EmptyRoms, Options with
        {
            RamKilobytes = 640,
            ExtendedKilobytes = 1536,
            Drives = [AtDriveKind.HighCapacity, AtDriveKind.DoubleSided]
        });

        Clock(machine, 0x10).Should().Be(0x21);
        Clock(machine, 0x12).Should().Be(0x00);
        Clock(machine, 0x14).Should().Be(0x61);
        (Clock(machine, 0x15) | (Clock(machine, 0x16) << 8)).Should().Be(640);
        (Clock(machine, 0x17) | (Clock(machine, 0x18) << 8)).Should().Be(1536);
        (Clock(machine, 0x30) | (Clock(machine, 0x31) << 8)).Should().Be(1536);
        Clock(machine, 0x33).Should().Be(0x80);
        Convert.ToHexString([Clock(machine, 0x32), Clock(machine, 9), Clock(machine, 8), Clock(machine, 7)])
            .Should().Be("19860304");

        CheckSum(machine);

        AtFixedDisk disk = machine.Bus.FixedDisks.Drives[1];
        disk.Mount(disk.CreateBlank("20MB", size: null), "disk", "img");
        Clock(machine, 0x12).Should().Be(0x02);
        CheckSum(machine);
        disk.Unmount();
        Clock(machine, 0x12).Should().Be(0x00);
    }

    /// <summary>
    ///  For Retrocore's BIOS the battery's memory has each fixed disk's own shape, and its sum with it, and the types of
    ///  the 3½-inch drives.
    /// </summary>
    [TestMethod]
    public void BatteryMemoryHasADisksOwnShape()
    {
        AtMachine machine = new(EmptyRoms, CloneOptions(16_000_000) with
        {
            HasFixedDisksOfAnySize = true,
            Drives = [AtDriveKind.Inch35HighDensity, AtDriveKind.Inch35]
        });

        Clock(machine, 0x10).Should().Be(0x43);
        AtFixedDisk disk = machine.Bus.FixedDisks.Drives[1];
        disk.Mount(disk.CreateBlank("MB", size: 200), "disk", "img");
        (disk.Type, disk.Cylinders, disk.Heads, disk.Sectors).Should().Be((47, 407, 16, 63));
        disk.BlockCount.Should().Be(407 * 16 * 63, "a new disk has whole cylinders");
        Clock(machine, 0x12).Should().Be(0x0F);
        Clock(machine, 0x1A).Should().Be(47);
        Convert.ToHexString([.. Enumerable.Range(0x24, 9).Select(address => Clock(machine, (byte)address))])
            .Should().Be("970110FFFF0897013F");

        CheckSum(machine, last: 0x2D);
        disk.Unmount();
        Enumerable.Range(0x1A, 0x14).Select(address => (int)Clock(machine, (byte)address)).Should().AllBeEquivalentTo(0);
        foreach (int size in (int[])[0, 505])
        {
            Action blank = () => disk.CreateBlank("MB", size);
            blank.Should().Throw<ArgumentException>().WithMessage("A blank MB disk is not of size*");
        }
    }

    /// <summary>
    ///  Each chip answers at its ports: the page registers, the second DMA controller at every other port, the second
    ///  interrupt controller, the timer and the clock.
    /// </summary>
    [TestMethod]
    public void ChipsAnswerAtTheirPorts()
    {
        AtMachine machine = new(EmptyRoms, Options);
        for (uint page = 0x80; page < 0x90; page++) { Write(machine, page, (byte)(page * 3)); }
        for (uint page = 0x80; page < 0x90; page++) { Read(machine, page).Should().Be((byte)(page * 3)); }
        machine.Bus.Checkpoint.Should().Be(0x80);

        // Channel 5's address, low byte first.
        Write(machine, 0xD8, 0);
        Write(machine, 0xC4, 0x34);
        Write(machine, 0xC4, 0x12);
        Read(machine, 0xC4).Should().Be(0x34);
        Read(machine, 0xC4).Should().Be(0x12);
        Write(machine, 0x0C, 0);
        Read(machine, 0x02).Should().Be(0);

        StartInterruptController(machine, 0x20, mask: 0xA5);
        StartInterruptController(machine, 0xA0, mask: 0x5A);
        (Read(machine, 0xA1), Read(machine, 0x21)).Should().Be((0x5A, 0xA5));

        Write(machine, 0x70, 0x8F);
        machine.Bus.IsNmiEnabled.Should().BeFalse();
        Write(machine, 0x71, 0x42);
        Clock(machine, 0x0F).Should().Be(0x42);
        machine.Bus.IsNmiEnabled.Should().BeTrue();
        Read(machine, 0x3FFF).Should().Be(0xFF);
    }

    /// <summary>
    ///  Matches the original AT's HOLD, cascade and diskette DMA timing at both board speeds.
    /// </summary>
    /// <param name="hertz">The processor's clock rate.</param>
    /// <param name="expected">The original trace hash.</param>
    [TestMethod]
    [DataRow(6_000_000, "3EE63E11B4E68B12")]
    [DataRow(8_000_000, "32B99ED87FDEFA12")]
    public void DmaMatchesTheOriginalClockTrace(int hertz, string expected)
    {
        AtMachine machine = new(EmptyRoms, Options with { ClockHertz = hertz, Drives = [AtDriveKind.DoubleSided] });
        AtBus bus = machine.Bus;
        byte[] image = new byte[512];
        for (int i = 0; i < image.Length; i++) { image[i] = (byte)(13 * i + 7); }
        Insert(machine, image);
        ulong trace = 0;
        int clock = 0;

        Write(machine, 0x0B, 0x85);
        Write(machine, 0x0A, 0x01);
        Write(machine, 0xD6, 0xC0);
        Write(machine, 0xD4, 0);
        Tick(109);
        Write(machine, 0x09, 0x05);
        Tick(10);
        Write(machine, 0x0D, 0);
        Tick(109);
        Write(machine, 0xD6, 0x81);
        Write(machine, 0xD4, 0x01);
        Tick(109);
        Write(machine, 0xD2, 0x05);
        Tick(109);
        Write(machine, 0xDA, 0);
        Tick(107);

        Write(machine, 0xD6, 0xC0);
        Write(machine, 0xD4, 0);
        Write(machine, 0x0C, 0);
        Write(machine, 0x04, 0);
        Write(machine, 0x04, 0x30);
        Write(machine, 0x05, 0xFF);
        Write(machine, 0x05, 0x01);
        Write(machine, 0x0B, 0x46);
        Write(machine, 0x0A, 0x02);
        Write(machine, 0x3F7, 0x02);
        Write(machine, 0x3F2, 0x1C);
        Tick(hertz / 4 + 13);
        foreach (byte value in new byte[] { 0x03, 0xDF, 0x02, 0x46, 0, 0, 0, 1, 2, 1, 0x2A, 0xFF })
        {
            Read(machine, 0x3F4).Should().Match(status => (status & 0xC0) == 0x80);
            Write(machine, 0x3F5, value);
            Tick(211);
        }

        Tick(hertz / 4);
        bus.Ram.Slice(0x3000, image.Length).ToArray().Should().Equal(image);
        Assert.AreEqual(expected, trace.ToString("X16"));

        void Tick(int count)
        {
            while (count-- != 0)
            {
                I80286Signals signals = bus.Signals;
                bus.StepClock(isHoldAcknowledged: (signals & I80286Signals.Hold) != 0, isShutDown: false);
                trace = (trace * 1_099_511_628_211) ^ (uint)signals;
                trace = (trace * 1_099_511_628_211) ^ bus.Interrupts.Requests;
                if (++clock % 997 == 0 || clock < 1_000)
                {
                    trace = (trace * 1_099_511_628_211) ^ Read(machine, 0x08);
                    trace = (trace * 1_099_511_628_211) ^ Read(machine, 0xD0);
                }
            }
        }
    }

    /// <summary>
    ///  Both DMA controller handles remain live after the board has gone idle.
    /// </summary>
    /// <param name="second">Whether to request the bus from the second controller.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void RetainedDmaControllersCanStartWork(bool second)
    {
        AtMachine machine = new(EmptyRoms, Options);
        AtBus bus = machine.Bus;
        Dma8237 controller = second ? bus.SecondDma : bus.Dma;
        Write(machine, 0xD6, 0xC0);
        Write(machine, 0xD4, 0);
        controller.Write(0x0B, 0x81);
        controller.Write(0x0A, 0x01);
        for (int clock = 0; clock < 109; clock++) { bus.StepClock(isHoldAcknowledged: false, isShutDown: false); }

        controller.Write(0x09, 0x05);
        for (int clock = 0; clock < 30; clock++) { bus.StepClock(isHoldAcknowledged: false, isShutDown: false); }
        bus.Signals.Should().HaveFlag(I80286Signals.Hold);
    }

    /// <summary>
    ///  The DMA READY pin follows the channel's wait states even before a controller is exposed.
    /// </summary>
    [TestMethod]
    public void DmaReadyFollowsTheIdleBoard()
    {
        AtMachine machine = new(EmptyRoms, Options with { Adapter = PcAdapter.Mda });
        AtBus bus = machine.Bus;
        for (int clock = 0; clock < 109; clock++) { bus.StepClock(isHoldAcknowledged: false, isShutDown: false); }
        Write(machine, 0x3B4, 0);
        bus.StepClock(isHoldAcknowledged: false, isShutDown: false);
        bus.Dma.Ready.Should().BeFalse();
    }

    /// <summary>
    ///  Matches the original AT's timer wiring through writes, gate changes, read-back and refresh.
    /// </summary>
    /// <param name="hertz">The processor's clock rate.</param>
    /// <param name="expected">The original trace hash.</param>
    [TestMethod]
    [DataRow(6_000_000, "0ED29DB03B355804")]
    [DataRow(8_000_000, "464F25D405D33091")]
    public void TimerMatchesTheOriginalClockTrace(int hertz, string expected)
    {
        AtMachine machine = new(EmptyRoms, Options with { ClockHertz = hertz });
        AtBus bus = machine.Bus;
        StartInterruptController(machine, 0x20, mask: 0);
        StartInterruptController(machine, 0xA0, mask: 0);
        Write(machine, 0x43, 0x34);
        Write(machine, 0x40, 0x39);
        Write(machine, 0x40, 0x01);
        Write(machine, 0x43, 0x54);
        Write(machine, 0x41, 18);
        Write(machine, 0x43, 0xB6);
        Write(machine, 0x42, 0x2F);
        Write(machine, 0x42, 0x00);

        ulong trace = 0;
        for (int clock = 0; clock < 15_007; clock++)
        {
            switch (clock)
            {
                case 107: Write(machine, 0x61, 0x03); break;
                case 3_087: Write(machine, 0x61, 0x02); break;
                case 5_119: Write(machine, 0x61, 0x03); break;
                case 8_107: Write(machine, 0x43, 0x90); break;
                case 8_113: Write(machine, 0x42, 17); break;
                case 9_029: Write(machine, 0x41, 0x11); break;
                case 11_017: Write(machine, 0x1F7, 0x90); break;
                case 14_981: Sample(Read(machine, 0x1F7)); break;
            }

            I80286Signals signals = bus.Signals;
            bus.StepClock(isHoldAcknowledged: (signals & I80286Signals.Hold) != 0, isShutDown: false);
            Sample((uint)signals);
            Sample(bus.PortB);
            Sample(bus.Interrupts.Requests);
            Sample(bus.SecondInterrupts.Requests);
            Sample(bus.Speaker.IsDriven ? 1u : 0);
            if (clock % 997 == 311)
            {
                Write(machine, 0x43, 0xCE);
                for (uint port = 0x40; port < 0x43; port++)
                {
                    Sample(Read(machine, port));
                    Sample(Read(machine, port));
                }
            }
        }

        Assert.AreEqual(expected, trace.ToString("X16"));

        void Sample(uint value) => trace = (trace * 1_099_511_628_211) ^ value;
    }

    /// <summary>
    ///  The timer's second output asks for a refresh every 15 µs, which turns port <c>61h</c>'s bit 4 over, and has the
    ///  bus for five clocks. The timer's third drives bit 5.
    /// </summary>
    [TestMethod]
    public void RefreshTakesTheBus()
    {
        AtMachine machine = new(EmptyRoms, Options);
        CheckRefresh(machine, clocks: 5);

        Write(machine, 0x43, 0x90);
        (Read(machine, 0x61) & 0x2F).Should().Be(0);
        Write(machine, 0x61, 0x01);
        Write(machine, 0x42, 5);
        machine.Run(1000);
        (Read(machine, 0x61) & 0x2F).Should().Be(0x21);
    }

    /// <summary>
    ///  A clone's refresh takes as long as an AT's at 8 MHz, which is more of its processor's clocks.
    /// </summary>
    /// <param name="hertz">The processor's clock.</param>
    /// <param name="clocks">The clocks of a refresh.</param>
    [TestMethod]
    [DataRow(12_000_000, 8)]
    [DataRow(16_000_000, 10)]
    [DataRow(20_000_000, 13)]
    [DataRow(25_000_000, 16)]
    public void AClonesRefreshKeepsTheChannelsTime(int hertz, int clocks) =>
        CheckRefresh(new(EmptyRoms, CloneOptions(hertz)), clocks);

    private static void CheckRefresh(AtMachine machine, int clocks)
    {
        Write(machine, 0x43, 0x54);
        Write(machine, 0x41, 18);
        machine.Run(1000);
        int refreshes = 0;
        int held = 0;
        bool last = (machine.Bus.PortB & 0x10) != 0;
        for (int clock = 0; clock < machine.ClockHertz / 100; clock++)
        {
            machine.StepCycle();
            if (machine.Processor.IsHoldAcknowledged) { held++; }
            bool toggle = (machine.Bus.PortB & 0x10) != 0;
            if (toggle != last) { refreshes++; }
            last = toggle;
        }

        // 10 ms at 1,193,182 Hz over 18.
        refreshes.Should().BeInRange(661, 665);
        held.Should().BeInRange((refreshes - 1) * clocks, (refreshes + 1) * clocks);
    }

    /// <summary>
    ///  The wait states: one for the board's memory, four for a byte of a port or where nothing answers, as on the
    ///  8-bit channel, and ten for a word there.
    /// </summary>
    /// <param name="code">The instruction, of real mode at address 0, with SI at the address and DX the port.</param>
    /// <param name="address">The address that SI has with DS.</param>
    /// <param name="clocks">The clocks of the bus cycle.</param>
    [TestMethod]
    [DataRow("8A04", 0x30000, 3)]
    [DataRow("8B04", 0x30000, 3)]
    [DataRow("8A04", 0xC0000, 6)]
    [DataRow("8B04", 0xC0000, 12)]
    [DataRow("EC", 0x0061, 6)]
    [DataRow("ED", 0x0278, 12)]
    [DataRow("ED", 0x01F0, 3)]
    public void WaitStates(string code, int address, int clocks) =>
        CheckWaitStates(new(EmptyRoms, Options), code, address, clocks);

    /// <summary>
    ///  A clone's board memory has one wait state too, and a cycle of its channel takes an 8 MHz AT's time: 750 ns for a
    ///  byte, 1,500 for a word, and 375 for a word of the fixed disk's data.
    /// </summary>
    /// <param name="hertz">The processor's clock.</param>
    /// <param name="code">The instruction, as for <see cref="WaitStates"/>.</param>
    /// <param name="address">The address that SI has with DS.</param>
    /// <param name="clocks">The clocks of the bus cycle.</param>
    [TestMethod]
    [DataRow(16_000_000, "8A04", 0x30000, 3)]
    [DataRow(16_000_000, "8B04", 0x30000, 3)]
    [DataRow(16_000_000, "8A04", 0xC0000, 12)]
    [DataRow(16_000_000, "8B04", 0xC0000, 24)]
    [DataRow(16_000_000, "EC", 0x0061, 12)]
    [DataRow(16_000_000, "ED", 0x0278, 24)]
    [DataRow(16_000_000, "ED", 0x01F0, 6)]
    [DataRow(12_000_000, "EC", 0x0061, 9)]
    [DataRow(20_000_000, "ED", 0x0278, 30)]
    [DataRow(25_000_000, "8B04", 0x30000, 3)]
    [DataRow(25_000_000, "EC", 0x0061, 19)]
    [DataRow(25_000_000, "ED", 0x0278, 38)]
    [DataRow(25_000_000, "ED", 0x01F0, 10)]
    public void AClonesChannelKeepsItsTime(int hertz, string code, int address, int clocks) =>
        CheckWaitStates(new(EmptyRoms, CloneOptions(hertz)), code, address, clocks);

    /// <summary>
    ///  A clone's channel is no faster than its processor, and no slower than the PC's.
    /// </summary>
    /// <param name="channel">The channel's clock.</param>
    [TestMethod]
    [DataRow(16_000_001)]
    [DataRow(4_000_000)]
    public void ImpossibleChannelsAreRefused(int channel)
    {
        AtOptions options = CloneOptions(16_000_000) with { ChannelClockHertz = channel };
        Action create = () => _ = new AtMachine(EmptyRoms, options);
        create.Should().Throw<ArgumentOutOfRangeException>();
    }

    private static void CheckWaitStates(AtMachine machine, string code, int address, int clocks)
    {
        byte[] bytes = Convert.FromHexString(code + "F4");
        Poke(machine, 0x500, bytes);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        bool isPort = (bytes[0] & 0xF0) == 0xE0;
        machine.Processor.Registers = machine.Processor.Registers with
        {
            CS = 0,
            IP = 0x500,
            DS = (ushort)(isPort ? 0 : address >> 4),
            SI = 0,
            DX = (ushort)address
        };

        int length = 0;
        for (int clock = 0; clock < 200 && !machine.Processor.IsHalted; clock++)
        {
            machine.StepCycle();
            if (machine.Processor.BusCycle is I80286BusCycle.MemoryRead or I80286BusCycle.IoRead) { length++; }
        }

        length.Should().Be(clocks);
    }

    /// <summary>
    ///  The machine's reset gets it out of a RESET that a program holds with the keyboard controller, and lets address
    ///  line 20 through.
    /// </summary>
    [TestMethod]
    public void ResetReachesKeyboardController()
    {
        AtMachine machine = new(EmptyRoms, Options);
        Write(machine, 0x64, 0xD1);
        machine.Run(6000);
        Write(machine, 0x60, 0x00);
        machine.Run(6000);
        (machine.Bus.Keyboard.IsResetting, machine.Bus.Keyboard.IsA20Enabled).Should().Be((true, false));
        machine.Reset();
        (machine.Bus.Keyboard.IsResetting, machine.Bus.Keyboard.IsA20Enabled).Should().Be((false, true));
        machine.Run(1000);
        machine.Processor.IsWaiting.Should().BeFalse();
    }

    /// <summary>
    ///  Reading the battery clock's register C takes interrupt 8 away at once, so that the clock's next tick can bring
    ///  another.
    /// </summary>
    [TestMethod]
    public void ClockInterruptEndsWithItsRead()
    {
        AtMachine machine = new(EmptyRoms, Options);
        Write(machine, 0x70, 0x0B);
        Write(machine, 0x71, 0x42);
        Write(machine, 0x70, 0x0C);
        Read(machine, 0x71);
        while (!machine.Bus.Clock.Interrupt) { machine.StepCycle(); }
        Write(machine, 0xA0, 0x0A);
        (Read(machine, 0xA0) & 1).Should().Be(1);
        Read(machine, 0x71);
        (Read(machine, 0xA0) & 1).Should().Be(0);
    }

    /// <summary>
    ///  Text waits while the keyboard tests itself after the power comes on.
    /// </summary>
    [TestMethod]
    public void TypingWaitsForTheKeyboard()
    {
        AtMachine machine = new(EmptyRoms, Options);
        ((IKeyboard)machine).Type('A').Should().BeTrue();
        machine.Run(6_000_000);
        machine.Bus.Typing.Pending.Should().Be(1);
        Write(machine, 0x64, 0xAE);
        machine.Run(3_000_000);
        machine.Bus.Typing.Pending.Should().Be(0);
        machine.Bus.Keyboard.Keyboard.Pending.Should().BePositive();
    }

    /// <summary>
    ///  A processor that shuts down is reset by the board and starts at the top of memory; so does one that the
    ///  keyboard controller's pulse resets. The rest of the board goes on.
    /// </summary>
    /// <param name="shutsDown">Whether it shuts down.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void ProcessorAloneIsReset(bool shutsDown)
    {
        // JMP $ at the reset address, and at 500h, LIDT of a table with no room and INT 3.
        byte[] even = new byte[AtRoms.HalfSize];
        byte[] odd = new byte[AtRoms.HalfSize];
        (even[0x7FF8], odd[0x7FF8]) = (0xEB, 0xFE);
        AtMachine machine = new(new(even, odd, new byte[PcRoms.CharacterSize]), Options);
        StartInterruptController(machine, 0x20, mask: 0x5A);
        byte[] code = shutsDown ? [0x0F, 0x01, 0x1E, 0x00, 0x06, 0xCC] : [0xEB, 0xFE];
        Poke(machine, 0x500, code);
        machine.Run(1000);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { CS = 0, IP = 0x500, DS = 0 };
        if (!shutsDown)
        {
            machine.Run(100);
            machine.Processor.Registers.CS.Should().Be(0);
            Write(machine, 0x64, 0xFE);
        }

        bool wasReset = false;
        for (int clock = 0; clock < 2000; clock++)
        {
            machine.StepCycle();
            wasReset |= (machine.Processor.Signals & I80286Signals.Reset) != 0;
        }

        wasReset.Should().BeTrue();
        ((ICpuDebugView)machine.Processor).ProgramCounter.Should().BeInRange(0xFFFFF0, 0xFFFFF2);
        Read(machine, 0x21).Should().Be(0x5A);
    }

    /// <summary>
    ///  IBM's BIOSes pass their tests and start PC DOS 3.30, with each adapter, at the clock's date.
    /// </summary>
    /// <param name="set">MAME's name for the ROM set.</param>
    /// <param name="even">The even addresses' ROM.</param>
    /// <param name="odd">The odd addresses'.</param>
    /// <param name="hertz">The processor's clock.</param>
    /// <param name="adapter">The display adapter.</param>
    [TestMethod]
    [DataRow("ibm5170", "6181028.u27", "6181029.u47", 6_000_000, PcAdapter.Cga)]
    [DataRow("ibm5170", "6181028.u27", "6181029.u47", 6_000_000, PcAdapter.Ega)]
    [DataRow("ibm5170", "6480090.u27", "6480091.u47", 6_000_000, PcAdapter.Cga)]
    [DataRow("ibm5170a", "62x0820.u27", "62x0821.u47", 8_000_000, PcAdapter.Ega)]
    [DataRow("ibm5170a", "62x0820.u27", "62x0821.u47", 8_000_000, PcAdapter.Mda)]
    public void DosStarts(string set, string even, string odd, int hertz, PcAdapter adapter)
    {
        AtMachine machine = new(Roms(set, even, odd, adapter), Options with { ClockHertz = hertz, Adapter = adapter });
        InsertDos(machine);
        RunUntil(machine, "Enter new date");
        Screen(machine).Should().Contain(line => line.StartsWith("Current date is Tue  3-04-1986", StringComparison.Ordinal));
    }

    /// <summary>
    ///  DOS formats a 1.2 MB diskette, and a 360 KB one in the same drive, whose heads step twice for each track, and
    ///  they have a file that is copied to them.
    /// </summary>
    /// <param name="command">What to type.</param>
    /// <param name="cylinders">The disk's cylinders.</param>
    /// <param name="sectors">Its sectors on a track.</param>
    /// <param name="size">The bytes that FORMAT says it has.</param>
    /// <param name="drive">Drive B. A 3½-inch one is a clone's with Retrocore's BIOS.</param>
    [TestMethod]
    [DataRow("format b:", 80, 15, "1213952", AtDriveKind.HighCapacity)]
    [DataRow("format b:/4", 40, 9, "362496", AtDriveKind.HighCapacity)]
    [DataRow("format b:", 80, 9, "730112", AtDriveKind.Inch35)]
    [DataRow("format b:", 80, 18, "1457664", AtDriveKind.Inch35HighDensity)]
    [DataRow("format b: /n:9 /t:80", 80, 9, "730112", AtDriveKind.Inch35HighDensity)]
    public void DosFormatsDiskettes(string command, int cylinders, int sectors, string size, AtDriveKind drive)
    {
        AtDriveKind[] drives = [AtDriveKind.HighCapacity, drive];
        bool isClone = drive != AtDriveKind.HighCapacity;
        AtMachine machine = new(
            isClone ? CloneRoms(isOwn: true) : Roms("ibm5170a", "62x0820.u27", "62x0821.u47"),
            (isClone ? CloneOptions(16_000_000) : Options with { ClockHertz = 8_000_000 }) with { Drives = drives });

        FloppyDisk disk = new();
        InsertDos(machine);
        machine.Bus.Diskettes.Slots[1].Insert(disk, "blank", "img");
        RunUntil(machine, "Enter new date");
        Type(machine, "\r");
        RunUntil(machine, "Enter new time");
        Type(machine, "\r");
        RunUntil(machine, "A>");
        Type(machine, command + "\r");
        RunUntil(machine, "and strike ENTER");
        Type(machine, "\r");
        RunUntil(machine, "Format another", seconds: 120);
        Screen(machine).Should().Contain(line => line.Contains(size + " bytes available", StringComparison.Ordinal));
        Type(machine, "n\rcopy mode.com b:\r");
        RunUntil(machine, "        1 File(s) copied");
        disk.Cylinders.Should().Be(cylinders);
        disk.Track(cylinders - 1, 1).Should().HaveCount(sectors);
    }

    /// <summary>
    ///  DOS's SYS and COPY put DOS on a fixed disk that Retrocore partitioned and formatted, and the machine starts from
    ///  it with no diskette: the BIOS runs Retrocore's master boot record, which starts the primary DOS partition.
    /// </summary>
    /// <param name="kilobytes">The disk's size, or 0 for the usual one on an AT. Others are a clone's.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(200_000)]
    public void DosStartsFromANewFixedDisk(int kilobytes)
    {
        bool isClone = kilobytes != 0;
        AtMachine machine = new(
            isClone ? CloneRoms(isOwn: true) : Roms("ibm5170a", "62x0820.u27", "62x0821.u47"),
            isClone
                ? CloneOptions(16_000_000) with { HasFixedDisksOfAnySize = true }
                : Options with { ClockHertz = 8_000_000 });

        AtFixedDisk drive = machine.Bus.FixedDisks.Drives[0];
        byte[] blank = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msdos-hd"), ".hda", kilobytes: kilobytes == 0 ? null : kilobytes);
        drive.Mount(new MemoryBlockDevice(blank, isReadOnly: false), "c.hda", "hda");
        InsertDos(machine);
        RunUntil(machine, "Enter new date");
        Type(machine, "\r");
        RunUntil(machine, "Enter new time");
        Type(machine, "\r");
        RunUntil(machine, "A>");
        Type(machine, "sys c:\r");
        RunUntil(machine, "System transferred", seconds: 60);
        Type(machine, "copy command.com c:\r");
        RunUntil(machine, "        1 File(s) copied", seconds: 60);

        machine.Bus.Diskettes.Slots[0].Eject();
        for (uint cell = 0; cell < 80 * 25; cell++) { Poke(machine, 0xB8000 + (cell * 2), (byte)' '); }
        Poke(machine, 0x472, 0x34, 0x12);
        machine.Reset();
        RunUntil(machine, "Enter new date");
        Type(machine, "\r");
        RunUntil(machine, "Enter new time");
        Type(machine, "\r");
        RunUntil(machine, "C>");

        // What DOS wrote reads as the disk's first volume.
        IBlockDevice disk = drive.Medium as IBlockDevice ?? throw new AssertFailedException("The drive is empty.");
        byte[] image = new byte[disk.BlockCount * 512];
        for (uint block = 0; block < disk.BlockCount; block++)
        {
            disk.ReadBlock(block, image.AsSpan((int)block * 512, 512));
        }

        MediaRecognizer.Read(image, ".hda").Single().Volumes[0].List().Select(file => file.Name).Should().Contain("COMMAND.COM");
    }

    /// <summary>
    ///  Without a disk, the SDK's build starts Cassette BASIC, which runs a command.
    /// </summary>
    [TestMethod]
    public void TheSdksBuildStartsCassetteBasic()
    {
        AtMachine machine = new(SdkRoms(3, PcAdapter.Cga), Options with { ClockHertz = 8_000_000 });
        Poke(machine, 0x472, 0x34, 0x12);
        machine.Bus.Keyboard.Keyboard.EndPowerOn();
        RunUntil(machine, "Version C1.10");
        RunUntil(machine, "Ok");
        Type(machine, "print 6*7\r");
        RunUntil(machine, " 42");
    }

    /// <summary>
    ///  Each of the SDK's BIOSes passes its tests, the memory's among them, and starts a disk.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="hertz">The processor's clock.</param>
    /// <param name="adapter">The display adapter.</param>
    [TestMethod]
    [DataRow(1, 6_000_000, PcAdapter.Cga)]
    [DataRow(1, 6_000_000, PcAdapter.Ega)]
    [DataRow(2, 6_000_000, PcAdapter.Cga)]
    [DataRow(3, 8_000_000, PcAdapter.Mda)]
    [DataRow(3, 8_000_000, PcAdapter.Ega)]
    public void TheSdksBiosStartsADisk(int version, int hertz, PcAdapter adapter)
    {
        AtMachine machine = new(
            SdkRoms(version, adapter),
            Options with { ClockHertz = hertz, Adapter = adapter, RamKilobytes = 512, ExtendedKilobytes = 512 });

        CheckStartsADisk(machine);
    }

    /// <summary>
    ///  A clone starts a disk with its BIOS at each of its speeds, and IBM's BIOS halts there after its test of the speed.
    /// </summary>
    /// <param name="hertz">The processor's clock.</param>
    [TestMethod]
    [DataRow(12_000_000)]
    [DataRow(16_000_000)]
    [DataRow(20_000_000)]
    [DataRow(25_000_000)]
    public void AClonesBiosStartsADisk(int hertz)
    {
        AtOptions options = CloneOptions(hertz) with { RamKilobytes = 512, ExtendedKilobytes = 512 };
        CheckStartsADisk(new(CloneRoms(isOwn: false), options));
        CheckStartsADisk(new(CloneRoms(isOwn: true), options), counts: false);

        AtMachine refused = new(SdkRoms(3, PcAdapter.Cga), options);
        refused.Run((ulong)hertz * 5);
        refused.Processor.IsHalted.Should().BeTrue();
        refused.Bus.Checkpoint.Should().Be(0x11, "the test of the speed is the BIOS's test 11h");
    }

    /// <summary>
    ///  A clone's BIOS waits as long as a drive's seek and a disk's turn take, at the fastest speed too, where IBM's counts
    ///  of loops end before the drive is done, and the clock ends its timed wait, and not a count of loops.
    /// </summary>
    /// <param name="hertz">The processor's clock.</param>
    /// <param name="isOwn">Whether the BIOS is Retrocore's own.</param>
    [TestMethod]
    [DataRow(12_000_000, false)]
    [DataRow(25_000_000, false)]
    [DataRow(12_000_000, true)]
    [DataRow(25_000_000, true)]
    public void AClonesBiosWaitsLongEnough(int hertz, bool isOwn)
    {
        AtMachine machine = new(CloneRoms(isOwn), CloneOptions(hertz));

        // The boot sector reads the first sector of cylinders 0 and 39 in turn with INT 13h, eight times, and keeps each
        // error at 610h. Then it waits 100,000 microseconds with INT 15h, function 86h, and writes 618h before and after.
        byte[] image = new byte[360 * 1024];
        string program = string.Concat(
            "31C08ED88EC0BB0080BE0000FB",
            "B90100F7C601007402B527BA0000B80102CD137302EB02B40088A410064683FE0875DD",
            "C606180601B80086B90100BAA086CD15C606180602EBFE");

        Convert.FromHexString(program).CopyTo(image, 0);

        image[510] = 0x55;
        image[511] = 0xAA;
        Insert(machine, image);
        Poke(machine, 0x618, 0);
        for (int step = 0; step < 600_000 && machine.Bus.Peek(0x618) != 1; step++)
        {
            machine.Run((ulong)hertz / 10_000);
        }


        machine.Bus.Peek(0x618).Should().BeInRange(1, 2, string.Join('\n', Screen(machine)));
        int tenths = 0;
        for (; tenths < 2000 && machine.Bus.Peek(0x618) != 2; tenths++) { machine.Run((ulong)hertz / 10_000); }
        Enumerable.Range(0x610, 8).Select(address => machine.Bus.Peek((uint)address)).Should().OnlyContain(error => error == 0);
        tenths.Should().BeInRange(980, 1010, "the BIOS waits for 103 of the clock's 1,024ths of a second, the first early");
    }

    /// <summary>
    ///  A clone's BIOS sets the time of day by the clock chip wherever in the chip's second it starts, though it may have
    ///  to wait a whole one for the update.
    /// </summary>
    /// <param name="isOwn">Whether the BIOS is Retrocore's own.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AClonesBiosSetsTheTimeOfDay(bool isOwn)
    {
        const int Hertz = 25_000_000;
        AtRoms roms = CloneRoms(isOwn);
        byte[] image = new byte[360 * 1024];
        Convert.FromHexString("31C08ED8C60609065AEBFE").CopyTo(image, 0);
        image[510] = 0x55;
        image[511] = 0xAA;
        for (int quarter = 0; quarter < 4; quarter++)
        {
            AtMachine machine = new(roms, CloneOptions(Hertz));
            machine.Run((ulong)Hertz / 4 * (ulong)quarter);
            machine.Reset();
            Insert(machine, image);
            Poke(machine, 0x609, 0);
            for (int step = 0; step < 600 && machine.Bus.Peek(0x609) != 0x5A; step++) { machine.Run(Hertz / 10); }
            machine.Bus.Peek(0x609).Should().Be(0x5A, string.Join('\n', Screen(machine)));

            // The clock starts at 05:06:07, and a day has 1,573,040 ticks.
            int ticks = machine.Bus.Peek(0x46C) | (machine.Bus.Peek(0x46D) << 8) | (machine.Bus.Peek(0x46E) << 16);
            double seconds = ticks * 86_400.0 / 1_573_040;
            seconds.Should().BeInRange((5 * 3600) + (6 * 60) + 7, (5 * 3600) + (6 * 60) + 67, $"it started {quarter} quarters into a second");
        }
    }

    /// <summary>
    ///  The services of Retrocore's own BIOS give what IBM's do, in the registers that IBM's <i>BIOS Interface Technical
    ///  Reference</i> says have a result.
    /// </summary>
    [TestMethod]
    public void RetrocoresBiosAnswersAsIbms()
    {
        // The interrupt, AX, BX, CX and DX, and what to compare: registers, AH (a) or AL (l) alone, carry (F) and zero (Z).
        (int[] Call, string Results)[] calls =
        [
            ([0x10, 0x0F00, 0, 0, 0], "AB"),
            ([0x10, 0x0200, 0, 0, 0x0510], ""),
            ([0x10, 0x0E41, 7, 0, 0], ""),
            ([0x10, 0x0300, 0, 0, 0], "CD"),
            ([0x10, 0x0200, 0, 0, 0x0510], ""),
            ([0x10, 0x0800, 0, 0, 0], "A"),
            ([0x10, 0x0601, 0x1E00, 0, 0x184F], ""),
            ([0x10, 0x0200, 0, 0, 0x184F], ""),
            ([0x10, 0x0800, 0, 0, 0], "A"),
            ([0x10, 0x0100, 0, 0x0407, 0], ""),
            ([0x10, 0x0300, 0, 0, 0], "CD"),

            // A character in the last place scrolls, and the new row has the attribute of the last one's first place.
            ([0x10, 0x0200, 0, 0, 0x184F], ""),
            ([0x10, 0x0941, 0x2F, 1, 0], ""),
            ([0x10, 0x0E42, 7, 0, 0], ""),
            ([0x10, 0x0300, 0, 0, 0], "CD"),
            ([0x10, 0x0800, 0, 0, 0], "A"),
            ([0x11, 0, 0, 0, 0], "A"),
            ([0x12, 0, 0, 0, 0], "A"),
            ([0x13, 0, 0, 0, 0], "aF"),
            ([0x13, 0x0203, 0x2000, 0x0102, 0x0100], "AF"),
            ([0x13, 0x0201, 0x2000, 0x0063, 0], "aF"),
            ([0x13, 0x0100, 0, 0, 0], "a"),
            ([0x13, 0x0900, 0, 0, 0], "aF"),
            ([0x13, 0x0800, 0, 0, 0], "BCDF"),
            ([0x13, 0x0800, 0, 0, 1], "BCDF"),
            ([0x13, 0x1500, 0, 0, 0], "aF"),
            ([0x13, 0x0800, 0, 0, 0x80], "aF"),
            ([0x13, 0x0201, 0x2000, 1, 0x80], "F"),
            ([0x15, 0x8800, 0, 0, 0], "A"),
            ([0x15, 0x8600, 0, 0, 5000], "F"),
            ([0x15, 0xC000, 0, 0, 0], "aF"),
            ([0x15, 0x2000, 0, 0, 0], "aF"),
            ([0x16, 0x0100, 0, 0, 0], "Z"),
            ([0x16, 0x0500, 0, 0x8500, 0], "l"),
            ([0x16, 0x0500, 0, 0x1E61, 0], "l"),
            ([0x16, 0x1100, 0, 0, 0], "AZ"),
            ([0x16, 0x0100, 0, 0, 0], "AZ"),
            ([0x16, 0x0000, 0, 0, 0], "A"),
            ([0x16, 0x0100, 0, 0, 0], "Z"),
            ([0x16, 0x0200, 0, 0, 0], "l"),
            ([0x17, 0x0200, 0, 0, 0], "a"),
            ([0x1A, 0x0200, 0, 0, 0], "F"),
            ([0x1A, 0x0400, 0, 0, 0], "CDF")
        ];

        // The program makes each call from the list after it.
        byte[] program = AssembleProgram("""
            CALLS = $9000
            RESULTS = $A000
            Next = $0600
            Result = $0602

            Start:
                mov  word [Next],CALLS
                mov  word [Result],RESULTS
            Each:
                mov  si,[Next]
                lodsw
                or   ax,ax
                jz   Done
                mov  [Call+1],al
                lodsw
                push ax
                lodsw
                mov  bx,ax
                lodsw
                mov  cx,ax
                lodsw
                mov  dx,ax
                mov  [Next],si
                pop  ax
            Call:
                int  0
                push ds
                push es
                push 0
                pop  ds
                push 0
                pop  es
                pushf
                mov  di,[Result]
                stosw
                mov  ax,bx
                stosw
                mov  ax,cx
                stosw
                mov  ax,dx
                stosw
                pop  ax
                stosw
                mov  [Result],di
                pop  es
                pop  ds
                jmps Each
            Done:
                mov  byte [$0609],$A5
            Stay:
                jmps Stay
            """);

        int[][] ours = Answers(isOwn: true);
        int[][] ibms = Answers(isOwn: false);
        for (int index = 0; index < calls.Length; index++)
        {
            (int[] call, string results) = calls[index];
            string name = $"{index}: INT {call[0]:X2}h with {string.Join(' ', call[1..].Select(value => value.ToString("X4")))}";
            foreach (char result in results)
            {
                Of(result, ours[index]).Should().Be(Of(result, ibms[index]), $"{result} of {name} is IBM's");
            }
        }

        static int Of(char result, int[] answer) => result switch
        {
            'a' => answer[0] >> 8,
            'l' => answer[0] & 0xFF,
            'F' => answer[4] & 0x01,
            'Z' => answer[4] & 0x40,
            _ => answer[result - 'A']
        };

        int[][] Answers(bool isOwn)
        {
            AtMachine machine = new(CloneRoms(isOwn), CloneOptions(16_000_000) with { ExtendedKilobytes = 512 });
            StartProgram(
                machine,
                [
                    .. program,
                    .. new byte[0x1000 - program.Length],
                    .. calls.SelectMany(each => each.Call).Append(0).SelectMany(value => BitConverter.GetBytes((ushort)value))
                ]);

            WaitFor(machine, 0xA5);
            return
            [
                .. Enumerable.Range(0, calls.Length).Select(call => Enumerable.Range(0, 5)
                    .Select(word => (uint)(0xA000 + (call * 10) + (word * 2)))
                    .Select(address => machine.Bus.Peek(address) | (machine.Bus.Peek(address + 1) << 8))
                    .ToArray())
            ];
        }
    }

    /// <summary>
    ///  Ctrl and Num Lock, held as they repeat, stop a program without filling its stack, and another key lets it go on.
    /// </summary>
    [TestMethod]
    public void RetrocoresBiosPausesOnce()
    {
        AtMachine machine = new(CloneRoms(isOwn: true), CloneOptions(16_000_000));
        StartProgram(machine, AssembleProgram("""
                mov  sp,$7000
            Count:
                inc  word [$0700]
                jmps Count
            """));

        AtKeyboard keyboard = machine.Bus.Keyboard.Keyboard;
        keyboard.SetKey((PcKey)0x1D, down: true);
        keyboard.SetKey(PcKey.NumLock, down: true);
        machine.Run(16_000_000 * 3);
        int count = Count();
        machine.Processor.Registers.SP.Should().BeInRange(0x6F80, 0x7000);
        keyboard.SetKey(PcKey.NumLock, down: false);
        keyboard.SetKey((PcKey)0x1D, down: false);
        machine.Run(16_000_000 / 2);
        Count().Should().Be(count, "the program waits");
        machine.Processor.Registers.SP.Should().BeInRange(0x6F80, 0x7000);

        Type(machine, "a");
        machine.Run(16_000_000 / 4);
        Count().Should().NotBe(count);

        int Count() => machine.Bus.Peek(0x700) | (machine.Bus.Peek(0x701) << 8);
    }

    /// <summary>
    ///  Port E0h takes the disks' waits out of Retrocore's BIOS's reads and writes, and the sectors are the same.
    /// </summary>
    [TestMethod]
    public void RetrocoresBiosReadsAtOnceWithTheShortcut()
    {
        byte[] sectors = new byte[615 * 4 * 17 * 512];
        new Random(286).NextBytes(sectors);
        long slow = Time(hasShortcut: false);
        long quick = Time(hasShortcut: true);
        slow.Should().BeGreaterThan(5000, "the heads move and the disks turn");
        quick.Should().BeLessThan(300);

        // The tenths of milliseconds that the program's transfers take.
        long Time(bool hasShortcut)
        {
            AtMachine machine = new(CloneRoms(isOwn: true), CloneOptions(16_000_000));
            machine.Bus.HasDiskShortcut = hasShortcut;
            byte[] image = [.. sectors];
            MemoryBlockDevice disk = new(image, isReadOnly: false);
            machine.Bus.FixedDisks.Drives[0].Mount(disk, "c.img", "img");

            // A track of the diskette, 17 sectors of the fixed disk across two of its tracks, and one written back elsewhere.
            StartProgram(machine, AssembleProgram("""
                    mov  sp,$7000
                    mov  byte [$0609],1
                    mov  bx,$2000
                    mov  ax,$0209
                    mov  cx,$1401
                    mov  dx,$0100
                    int  $13
                    mov  [$0700],ah
                    mov  bx,$4000
                    mov  ax,$0211
                    mov  cx,$6405
                    mov  dx,$0280
                    int  $13
                    or   [$0700],ah
                    mov  ax,$0301
                    mov  cx,$3203
                    mov  dx,$0180
                    int  $13
                    or   [$0700],ah
                    mov  byte [$0609],$A5
                Stay:
                    jmps Stay
                """));

            while (machine.Bus.Peek(0x609) != 1) { machine.Run(100); }
            long tenths = 0;
            for (; tenths < 50_000 && machine.Bus.Peek(0x609) != 0xA5; tenths++) { machine.Run(1600); }
            machine.Bus.Peek(0x609).Should().Be(0xA5);
            machine.Bus.Peek(0x700).Should().Be(0);
            machine.Bus.Diskettes.IsQuick.Should().BeFalse("only the BIOS's transfers take the shortcut");
            machine.Bus.FixedDisks.IsQuick.Should().BeFalse();
            int start = ((((100 * 4) + 2) * 17) + 4) * 512;
            Enumerable.Range(0, 17 * 512).Select(offset => machine.Bus.Peek(0x4000 + (uint)offset))
                .Should().Equal(sectors[start..(start + (17 * 512))]);

            byte[] written = new byte[512];
            disk.ReadBlock((((50 * 4) + 1) * 17) + 2, written);
            written.Should().Equal(sectors[start..(start + 512)]);

            // Each of the diskette's sectors begins with its number in the image.
            Enumerable.Range(0, 9).Select(sector => machine.Bus.Peek(0x2000 + (uint)(sector * 512)))
                .Should().Equal(Enumerable.Range(0, 9).Select(sector => (byte)((41 * 9) + sector)));

            return tenths;
        }
    }

    /// <summary>
    ///  Retrocore's BIOS reads and writes a fixed disk of any shape, across its tracks and cylinders, and of more heads than
    ///  the adapter's register can name by the sectors' numbers in the whole disk. It gives the disk's shape and size, and
    ///  refuses a sector or a head that isn't there.
    /// </summary>
    /// <param name="cylinders">The disk's cylinders.</param>
    /// <param name="heads">Its heads.</param>
    /// <param name="track">Its sectors on a track.</param>
    [TestMethod]
    [DataRow(40, 16, 63)]
    [DataRow(300, 7, 26)]
    [DataRow(306, 4, 17)]
    [DataRow(20, 32, 63)]
    [DataRow(3, 255, 63)]
    public void RetrocoresBiosTakesAnyFixedDisk(int cylinders, int heads, int track)
    {
        int blocks = cylinders * heads * track;
        byte[] sectors = new byte[blocks * 512];
        new Random(286).NextBytes(sectors);

        // One partition of all but the first track says the shape.
        PutPartition(sectors, heads, track, blocks - track);
        AtOptions options = CloneOptions(16_000_000) with { HasFixedDisksOfAnySize = true };
        AtMachine machine = new(CloneRoms(isOwn: true), options);

        // At its own speed too, where a move to a cylinder that isn't there must not take too long.
        machine.Bus.HasDiskShortcut = heads != 32;
        AtFixedDisk drive = machine.Bus.FixedDisks.Drives[0];
        MemoryBlockDevice disk = new([.. sectors], isReadOnly: false);
        drive.Mount(disk, "c.img", "img");
        (drive.Cylinders, drive.Heads, drive.Sectors).Should().Be((cylinders, heads, track));

        // Three sectors from the last one of cylinder 1's last track, one written back to the disk's last, a format of
        // cylinder 1's first track, and then what fails.
        string last = $"${((cylinders - 1) & 0xFF) << 8 | (((cylinders - 1) >> 2) & 0xC0) | track:X}";
        // The register of 16 heads has no place for a 17th, and takes it for the first.
        int missing = heads == 16 ? 0 : heads;
        StartProgram(machine, AssembleProgram($"""
                .macro Service order
                    int  $13
                    mov  [$0700 + order * 8],ah
                    mov  [$0702 + order * 8],cx
                    mov  [$0704 + order * 8],dx
                .endmacro
                mov  sp,$7000
                mov  bx,$2000
                mov  ax,$0203
                mov  cx,$0100 + {track}
                mov  dx,$0080 + {(heads - 1) * 256}
                Service 0
                mov  ax,$0301
                mov  cx,{last}
                mov  dx,$0080 + {(heads - 1) * 256}
                Service 1
                mov  ax,$0402
                mov  cx,1
                mov  dx,$0180
                Service 2
                mov  ah,$08
                mov  dx,$0080
                Service 3
                mov  ah,$15
                mov  dx,$0080
                Service 4
                mov  bx,$3000
                mov  ax,$0201
                mov  cx,{track + 1}
                mov  dx,$0080
                Service 5
                mov  ax,$0201
                mov  cx,1
                mov  dx,$0080 + {missing * 256}
                Service 6
                mov  ah,$0C
                mov  cx,$0200
                mov  dx,$0080
                Service 7
                mov  ax,$0201
                mov  cx,0
                mov  dx,$0080
                Service 8
                mov  byte [$0609],$A5
            Stay:
                jmps Stay
            """));

        WaitFor(machine, 0xA5);
        int start = ((((2 * heads) - 1) * track) + track - 1) * 512;
        Enumerable.Range(0, 3 * 512).Select(offset => machine.Bus.Peek(0x2000 + (uint)offset))
            .Should().Equal(sectors[start..(start + (3 * 512))]);

        byte[] written = new byte[512];
        disk.ReadBlock((uint)blocks - 1, written);
        written.Should().Equal(sectors[start..(start + 512)]);

        // The errors, and the answers of AH 8 and 15h, which leave the last cylinder out.
        Enumerable.Range(0, 9).Select(call => (int)machine.Bus.Peek(0x700 + (uint)(call * 8)))
            .Should().Equal(0, 0, 0, 0, 3, 4, heads == 16 ? 0 : 4, 0, 4);

        int top = cylinders - 2;
        Word(0x702 + (3 * 8)).Should().Be(((top & 0xFF) << 8) | ((top >> 2) & 0xC0) | track);
        Word(0x704 + (3 * 8)).Should().Be(((heads - 1) << 8) | 1);
        ((Word(0x702 + (4 * 8)) << 16) | Word(0x704 + (4 * 8))).Should().Be((cylinders - 1) * heads * track);

        int Word(int address) => machine.Bus.Peek((uint)address) | (machine.Bus.Peek((uint)address + 1) << 8);
    }

    /// <summary>
    ///  Retrocore's BIOS gives the 3½-inch drives' parameters, finds which diskette is in one, reads and writes it, and
    ///  formats each kind that the drive takes.
    /// </summary>
    /// <param name="kind">The drive.</param>
    /// <param name="sectors">The sectors on each of the diskette's tracks.</param>
    /// <param name="state">What the BIOS's variables then say of the diskette.</param>
    [TestMethod]
    [DataRow(AtDriveKind.Inch35, 9, 0x97)]
    [DataRow(AtDriveKind.Inch35HighDensity, 9, 0x97)]
    [DataRow(AtDriveKind.Inch35HighDensity, 18, 0x17)]
    public void RetrocoresBiosKnowsSmallDrives(AtDriveKind kind, int sectors, int state)
    {
        AtMachine machine = new(
            CloneRoms(isOwn: true),
            CloneOptions(16_000_000) with { Drives = [AtDriveKind.HighCapacity, kind] });

        machine.Bus.HasDiskShortcut = true;
        byte[] image = new byte[160 * sectors * 512];
        new Random(144).NextBytes(image);
        FloppyDisk disk = Trs80DiskImage.ReadPc(image, "img").Disk;
        machine.Bus.Diskettes.Slots[1].Insert(disk, "b.img", "img");
        bool isLarge = kind == AtDriveKind.Inch35HighDensity;
        StartProgram(machine, AssembleProgram($"""
                .macro Service order
                    int  $13
                    mov  [$0700 + order * 8],ah
                    mov  [$0702 + order * 8],cx
                    mov  [$0704 + order * 8],dx
                    mov  [$0706 + order * 8],bx
                .endmacro
                mov  sp,$7000
                mov  ah,$08
                mov  dl,1
                Service 0
                es
                mov  al,[di+4]
                mov  [$0750],al
                mov  ax,ds
                mov  es,ax

                ; Like DOS, have a table with the diskette's last sector. The BIOS has one of its own for 18.
                les  si,[$1E * 4]
                mov  di,$0760
                mov  cx,11
            Copy:
                es
                mov  al,[si]
                mov  [di],al
                inc  si
                inc  di
                loop Copy
                mov  byte [$0764],{sectors}
                mov  ax,ds
                mov  es,ax
                .if {sectors} != 18
                mov  word [$1E * 4],$0760
                mov  [$1E * 4 + 2],ax
                .endif
                mov  ah,$15
                mov  dl,1
                Service 1

                ; A new diskette is said once, and then it's known.
                mov  ax,$0201
                mov  bx,$2000
                mov  cx,$0001
                mov  dx,$0001
                Service 2
                mov  ax,$0200 + {sectors}
                mov  bx,$2000
                mov  cx,$4F01
                mov  dx,$0101
                Service 3
                mov  al,[$0491]
                mov  [$0751],al
                mov  ah,$16
                mov  dl,1
                Service 4
                mov  ah,$18
                mov  cx,$4F00 + {sectors}
                mov  dl,1
                Service 5
                es
                mov  al,[di+4]
                mov  [$0752],al
                mov  ah,$18
                mov  cx,$4F0F
                mov  dl,1
                Service 6
                mov  ax,$1704
                mov  dl,1
                Service 7
                mov  byte [$0609],$A5
            Stay:
                jmps Stay
            """));

        WaitFor(machine, 0xA5);
        int most = isLarge ? 18 : 9;
        (Results(0)[0] & 0xFF).Should().Be(0);
        Results(0)[1..].Should().Equal(0x4F00 | most, 0x0102, isLarge ? 4 : 3);
        machine.Bus.Peek(0x750).Should().Be((byte)most, "the drive's table is of its largest diskette");
        Enumerable.Range(1, 7).Select(call => Results(call)[0] & 0xFF).Should().Equal(2, 6, 0, 0, 0, 0x0C, 0);
        machine.Bus.Peek(0x751).Should().Be((byte)state);
        machine.Bus.Peek(0x752).Should().Be((byte)sectors);
        int start = ((79 * 2) + 1) * sectors * 512;
        Enumerable.Range(0, sectors * 512).Select(offset => machine.Bus.Peek(0x2000 + (uint)offset)).Should().Equal(image[start..]);

        int[] Results(int call) => [.. Enumerable.Range(0, 4).Select(word => Word((uint)(0x700 + (call * 8) + (word * 2))))];

        int Word(uint address) => machine.Bus.Peek(address) | (machine.Bus.Peek(address + 1) << 8);
    }

    /// <summary>
    ///  A write that goes on past cylinder 1,023, the last that the registers can name, fails there, and doesn't start again
    ///  at the disk's first sector.
    /// </summary>
    [TestMethod]
    public void AWriteEndsWithTheLastCylinder()
    {
        AtOptions options = CloneOptions(16_000_000) with { HasFixedDisksOfAnySize = true };
        AtMachine machine = new(CloneRoms(isOwn: true), options);
        machine.Bus.HasDiskShortcut = true;
        AtFixedDisk drive = machine.Bus.FixedDisks.Drives[0];
        MemoryBlockDevice disk = new(new byte[1024 * 16 * 63 * 512], isReadOnly: false);
        drive.Mount(disk, "c.img", "img");
        StartProgram(machine, AssembleProgram("""
                mov  sp,$7000
                mov  bx,$8000
                mov  ax,$0302
                mov  cx,$FFFF
                mov  dx,$0F80
                int  $13
                mov  [$0700],ah
                mov  byte [$0609],$A5
            Stay:
                jmps Stay
            """));

        WaitFor(machine, 0xA5);
        machine.Bus.Peek(0x700).Should().Be(4);
        byte[] sector = new byte[512];
        disk.ReadBlock(0, sector);
        sector.Should().AllBeEquivalentTo((byte)0);
        disk.ReadBlock((1024 * 16 * 63) - 1, sector);
        sector[0].Should().Be(0xBC, "the program's first byte");
    }

    // Puts an entry of one DOS partition, from the second track, in a disk's first sector.
    private static void PutPartition(byte[] disk, int heads, int track, int length)
    {
        Span<byte> entry = disk.AsSpan(0x1BE, 64);
        entry.Clear();
        int last = track + length - 1;
        int cylinder = last / (heads * track);
        entry[0] = 0x80;
        entry[1] = 1;
        entry[2] = 1;
        entry[4] = 6;
        entry[5] = (byte)(heads - 1);
        entry[6] = (byte)(((cylinder >> 2) & 0xC0) | track);
        entry[7] = (byte)cylinder;
        BitConverter.TryWriteBytes(entry[8..], track);
        BitConverter.TryWriteBytes(entry[12..], length);
        disk[510] = 0x55;
        disk[511] = 0xAA;
    }

    /// <summary>
    ///  With the shortcut, a read from a drive with no diskette fails as it does without, and the controller doesn't look
    ///  for the sector any faster, which would only cost the host time.
    /// </summary>
    [TestMethod]
    public void TheShortcutLeavesAnEmptyDriveAlone()
    {
        AtMachine machine = new(CloneRoms(isOwn: true), CloneOptions(16_000_000));
        machine.Bus.HasDiskShortcut = true;
        StartProgram(machine, AssembleProgram("""
                mov  sp,$7000
                mov  bx,$2000
                mov  ax,$0201
                mov  cx,$0001
                mov  dx,$0001
                int  $13
                mov  [$0700],ah
                mov  byte [$0609],$A5
            Stay:
                jmps Stay
            """));

        long start = machine.Bus.Diskettes.Drives.Controller.Time;
        WaitFor(machine, 0xA5);
        machine.Bus.Peek(0x700).Should().Be(0x80, "nothing answers");
        long seconds = (machine.Bus.Diskettes.Drives.Controller.Time - start) / PcTiming.ClockHertz;
        seconds.Should().BeInRange(1, 5);
    }

    /// <summary>
    ///  Ctrl, Alt and Del turn the locks and their lamps off, and let the screen be printed again when its printing was cut
    ///  short.
    /// </summary>
    [TestMethod]
    public void RetrocoresBiosForgetsAtARestart()
    {
        AtMachine machine = new(CloneRoms(isOwn: true), CloneOptions(16_000_000));
        StartProgram(machine, AssembleProgram("""
            Stay:
                jmps Stay
            """));

        AtKeyboard keyboard = machine.Bus.Keyboard.Keyboard;
        keyboard.SetKey(PcKey.CapsLock, down: true);
        machine.Run(16_000_000 / 10);
        keyboard.SetKey(PcKey.CapsLock, down: false);
        machine.Run(16_000_000 / 10);
        keyboard.Indicators.Should().Be(4);

        Poke(machine, 0x500, 1);
        Poke(machine, 0x609, 0, 0);
        foreach (int key in new[] { 0x1D, 0x38, 0x53 }) { keyboard.SetKey((PcKey)key, down: true); }
        WaitFor(machine, 0x5A);
        machine.Bus.Peek(0x500).Should().Be(0);
        keyboard.Indicators.Should().Be(0);
    }

    /// <summary>
    ///  INT 15h with AH 87h comes back through a reset of the processor, and writes only the caller's stack and the block,
    ///  and AH 89h gives the controllers the interrupts in BX.
    /// </summary>
    [TestMethod]
    public void RetrocoresBiosLeavesProtectedModeAndEntersIt()
    {
        AtMachine machine = new(CloneRoms(isOwn: true), CloneOptions(16_000_000) with { ExtendedKilobytes = 512 });
        StartProgram(machine, AssembleProgram("""
                ; The stack's offsets, in the segment 0, are the guard's.
                push $2000
                pop  ss
                mov  sp,$1100
                cld
                mov  di,$1000
                mov  cx,$80
                mov  ax,$5C5C
                rep
                stosw
                mov  si,Move
                mov  cx,8
                mov  ah,$87
                int  $15
                jc   Failed
                push 0
                pop  ss
                mov  sp,$7000
                mov  si,Tables
                mov  bx,$5068
                mov  ah,$89
                int  $15
                mov  byte [$0609],$A5
            Stay:
                jmps Stay
            Failed:
                mov  byte [$0609],$EE
                jmps Stay

            Move:
                .res 16
                .word $FFFF, $8000, $9300, 0
                .word $FFFF, $0000, $9310, 0
                .res 16

            Tables:
                .res 8
                .word $3F, Tables, 0, 0
                .word 0, 0, 0, 0
                .word $FFFF, 0, $9300, 0
                .word $FFFF, 0, $9300, 0
                .word $FFFF, 0, $9300, 0
                .word $FFFF, 0, $9B00, 0
                .res 8
            """));

        WaitFor(machine, 0xA5);
        Enumerable.Range(0x1000, 0x100).Should().OnlyContain(address => machine.Bus.Peek((uint)address) == 0x5C);
        Enumerable.Range(0, 16).Should().OnlyContain(
            index => machine.Bus.Peek(0x10_0000 + (uint)index) == machine.Bus.Peek(0x8000 + (uint)index));

        machine.Bus.Interrupts.Mask.Should().Be(0xFF);
        machine.Bus.Interrupts.Write(1, 0xFE);
        for (int step = 0; step < 1000 && (machine.Bus.Interrupts.Requests & 1) == 0; step++) { machine.Run(1000); }

        // The second of the processor's two cycles gets the interrupt.
        machine.Bus.Interrupts.Acknowledge();
        machine.Bus.Interrupts.Acknowledge().Should().Be(0x50, "the timer is its first line");
    }

    // A program for StartProgram.
    private static byte[] AssembleProgram(string text)
    {
        string source = Path.Join(Path.GetTempPath(), $"{Guid.NewGuid():N}.asm");
        File.WriteAllText(source, text);
        try
        {
            return PcSdkModules.Assemble(source, 0x8000, 0x1000, symbols: [], "I80286").Sections[0].Bytes.ToArray();
        }
        finally
        {
            File.Delete(source);
        }
    }

    // Starts a program at 8000h from a diskette, whose boot sector says that it runs and waits for the program.
    private static void StartProgram(AtMachine machine, byte[] program)
    {
        byte[] image = new byte[360 * 1024];
        for (int sector = 1; sector < image.Length / 512; sector++) { image[sector * 512] = (byte)sector; }
        Convert.FromHexString("31C08ED88EC0C60609065A803E0A060074F9EA00800000").CopyTo(image, 0);
        image[510] = 0x55;
        image[511] = 0xAA;
        Insert(machine, image);
        Poke(machine, 0x609, 0, 0);
        WaitFor(machine, 0x5A);
        Poke(machine, 0x8000, program);
        Poke(machine, 0x60A, 1);
    }

    private static void WaitFor(AtMachine machine, byte value)
    {
        for (int step = 0; step < 600 && machine.Bus.Peek(0x609) != value; step++)
        {
            machine.Run((ulong)machine.ClockHertz / 10);
        }

        machine.Bus.Peek(0x609).Should().Be(value, string.Join('\n', Screen(machine)));
    }

    // A clone's ROMs: Retrocore's own BIOS, or IBM's for any speed.
    private static AtRoms CloneRoms(bool isOwn)
    {
        string inputs = Path.Join(AppContext.BaseDirectory, "Inputs", "Pc");
        return isOwn
            ? PcSdkModules.BuildRetroClone(inputs, PcAdapter.Cga)
            : PcSdkModules.BuildAtClone(inputs, PcAdapter.Cga);
    }

    private static void CheckStartsADisk(AtMachine machine, bool counts = true)
    {
        // The version of 1984 takes the memory above the first megabyte for the next after 512K or 640K, and finds an error
        // where there is less, so the machine has 512K. The boot sector writes the memory above the first megabyte, from
        // INT 15h with AH 88h, to 600h: MOV AH,88h; INT 15h; MOV [600h],AX; MOV BYTE PTR [609h],5Ah; JMP $.
        byte[] image = new byte[360 * 1024];
        ReadOnlySpan<byte> program =
        [
            0x31, 0xC0, 0x8E, 0xD8, 0xB4, 0x88, 0xCD, 0x15, 0xA3, 0x00, 0x06, 0xC6, 0x06, 0x09, 0x06, 0x5A, 0xEB, 0xFE
        ];

        program.CopyTo(image);
        image[510] = 0x55;
        image[511] = 0xAA;
        Insert(machine, image);
        Poke(machine, 0x472, 0, 0);
        bool hasCounted = false;
        for (int step = 0; step < 900 && machine.Bus.Peek(0x609) != 0x5A; step++)
        {
            machine.Run((ulong)machine.ClockHertz / 10);
            hasCounted |= Screen(machine).Any(line => line.Contains("01024 KB OK", StringComparison.Ordinal));
        }

        machine.Bus.Peek(0x609).Should().Be(0x5A, string.Join('\n', Screen(machine)));
        (machine.Bus.Peek(0x600) | (machine.Bus.Peek(0x601) << 8)).Should().Be(512);
        hasCounted.Should().Be(counts, "the memory's test shows how far it is, and Retrocore's BIOS has none");
    }

    /// <summary>
    ///  The BIOS's joystick service, INT 15h with AH 84h, reads the positions and the buttons.
    /// </summary>
    [TestMethod]
    public void TheBiosReadsTheJoysticks()
    {
        AtMachine machine = new(
            Roms("ibm5170", "6480090.u27", "6480091.u47"),
            Options with { HasGameAdapter = true });

        if (machine.Game is not { } game) { throw new AssertFailedException("There is no adapter."); }
        game.Set(0, x: 0, y: 1, button1: true, button2: false);
        game.Set(1, x: 0.5f, y: 0, button1: false, button2: true);

        // The program is what the BIOS starts as a boot sector: MOV AX,8400h; MOV DX,1; INT 15h; the results to 600h;
        // the buttons with DX 0; JMP $.
        byte[] program =
        [
            0xFA, 0x31, 0xC0, 0x8E, 0xD8, 0xFB,
            0xB8, 0x00, 0x84, 0xBA, 0x01, 0x00, 0xCD, 0x15,
            0xA3, 0x00, 0x06, 0x89, 0x1E, 0x02, 0x06, 0x89, 0x0E, 0x04, 0x06, 0x89, 0x16, 0x06, 0x06,
            0xB8, 0x00, 0x84, 0xBA, 0x00, 0x00, 0xCD, 0x15, 0xA2, 0x08, 0x06,
            0xC6, 0x06, 0x09, 0x06, 0x5A, 0xEB, 0xFE
        ];

        byte[] image = new byte[360 * 1024];
        program.CopyTo(image, 0);
        image[510] = 0x55;
        image[511] = 0xAA;
        Insert(machine, image);
        for (int step = 0; step < 300 && machine.Bus.Peek(0x609) != 0x5A; step++) { machine.Run(600_000); }
        machine.Bus.Peek(0x609).Should().Be(0x5A, "the program ends");
        int[] values = [.. Enumerable.Range(0, 4).Select(
            index => machine.Bus.Peek((uint)(0x600 + (index * 2))) | (machine.Bus.Peek((uint)(0x601 + (index * 2))) << 8))];

        // The timer's counter falls by two in each of its clocks, and the BIOS divides by 16: 164.1 for all of the
        // potentiometer's 1100 µs, 3.6 for the rest of the one-shot's 24.2, and what its own reads of the timer take.
        values[0].Should().BeInRange(3, 8);
        (values[1] - values[0]).Should().BeInRange(162, 166);
        (values[2] - values[0]).Should().BeInRange(80, 84);
        values[3].Should().BeInRange(values[0] - 1, values[0] + 1);
        machine.Bus.Peek(0x608).Should().Be(0x60, "the first joystick's button 1 and the second's button 2 are 0");
    }

    /// <summary>
    ///  The BIOS finds the serial port, and DOS writes a file there.
    /// </summary>
    [TestMethod]
    public void DosWritesToTheSerialPort()
    {
        AtOptions options = Options with { HasSerialAdapter = true };
        AtMachine machine = new(Roms("ibm5170", "6480090.u27", "6480091.u47"), options);
        if (machine.Serial is not { } serial) { throw new AssertFailedException("There is no port."); }
        InsertDos(machine);
        RunUntil(machine, "Enter new date");
        Type(machine, "\r");
        RunUntil(machine, "Enter new time");
        Type(machine, "\r");
        RunUntil(machine, "A>");
        Type(machine, "echo To the far end > com1\r");
        machine.Run(6_000_000);
        System.Text.Encoding.ASCII.GetString(serial.Device.Held).Should().Be("To the far end \r\n");
    }

    private static AtOptions Options => new()
    {
        RamKilobytes = 256,
        Adapter = PcAdapter.Cga,
        StartTime = new(1986, 3, 4, 5, 6, 7)
    };

    /// <summary>
    ///  Gets the options of a 286 clone, whose channel runs at 8 MHz.
    /// </summary>
    /// <param name="hertz">The processor's clock.</param>
    /// <returns>The options.</returns>
    internal static AtOptions CloneOptions(int hertz) =>
        Options with { ClockHertz = hertz, ChannelClockHertz = 8_000_000 };

    private static AtRoms EmptyRoms =>
        new(new byte[AtRoms.HalfSize], new byte[AtRoms.HalfSize], new byte[PcRoms.CharacterSize]);

    private static AtRoms SdkRoms(int version, PcAdapter adapter) =>
        PcSdkModules.BuildAt(Path.Join(AppContext.BaseDirectory, "Inputs", "Pc"), version, adapter);

    // The dumps, or without them the SDK's build.
    private static AtRoms Roms(string set, string even, string odd, PcAdapter adapter = PcAdapter.Cga)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_ROMS");
        if (string.IsNullOrEmpty(folder))
        {
            return SdkRoms(even switch { "6181028.u27" => 1, "6480090.u27" => 2, _ => 3 }, adapter);
        }

        return new(Read(set, even), Read(set, odd), Read("cga", "5788005.u33"), Read("ega", "6277356.u44"));

        byte[] Read(string from, string file) => File.ReadAllBytes(Path.Join(folder, from, file));
    }

    // Puts PC DOS 3.30's first diskette in drive A.
    private static void InsertDos(AtMachine machine)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_MEDIA");
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive("RETROCORE_IBMPC_MEDIA isn't set."); }
        Insert(machine, File.ReadAllBytes(Path.Join(folder, "pcdos330-disk1.img")));
    }

    // Puts a 360K disk in drive A, and has the BIOS leave its memory test out.
    private static void Insert(AtMachine machine, byte[] image)
    {
        FloppyDisk disk = new();
        for (int index = 0; index < image.Length / 512; index++)
        {
            byte cylinder = (byte)(index / 18);
            byte side = (byte)(index / 9 % 2);
            byte[] data = image[(index * 512)..((index + 1) * 512)];
            disk.Add(cylinder, side, new(cylinder, side, (byte)((index % 9) + 1), data, doubleDensity: true));
        }

        machine.Bus.Diskettes.Slots[0].Insert(disk, "disk", "img");
        Poke(machine, 0x472, 0x34, 0x12);
        machine.Bus.Keyboard.Keyboard.EndPowerOn();
    }

    private static void StartInterruptController(AtMachine machine, uint port, byte mask)
    {
        foreach (byte value in new byte[] { 0x11, 0x08, 0x04, 0x01, mask })
        {
            Write(machine, port, value);
            port |= 1;
        }
    }

    private static void Poke(AtMachine machine, uint address, params ReadOnlySpan<byte> bytes)
    {
        foreach (byte value in bytes) { ((IMemoryInspection)machine).Poke(address++, value); }
    }

    private static void Type(AtMachine machine, string text)
    {
        IKeyboard keyboard = machine;
        foreach (char character in text) { keyboard.Type(character).Should().BeTrue(); }
        while (keyboard.Pending > 0) { machine.Run(10_000); }
    }

    private static void RunUntil(AtMachine machine, string start, int seconds = 60)
    {
        for (int step = 0; step < seconds * 10; step++)
        {
            if (Screen(machine).Any(line => line.StartsWith(start, StringComparison.Ordinal))) { return; }
            machine.Run((ulong)(((IMachineClock)machine).ReferenceHertz / 10));
        }

        Assert.Fail($"No line starts with \"{start}\":\n{string.Join('\n', Screen(machine))}");
    }

    private static string[] Screen(AtMachine machine) =>
    [
        .. Enumerable.Range(0, 25).Select(row => new string(
            [.. Enumerable.Range(0, 80).Select(column =>
                (char)machine.Bus.Peek(
                    (machine.Mda is null ? 0xB8000u : 0xB0000u) + (uint)(((row * 80) + column) * 2)))]))
    ];

    private static void CheckSum(AtMachine machine, byte last = 0x20)
    {
        int sum = 0;
        for (byte address = 0x10; address <= last; address++) { sum += Clock(machine, address); }
        ((Clock(machine, 0x2E) << 8) | Clock(machine, 0x2F)).Should().Be(sum);
    }

    private static byte Clock(AtMachine machine, byte address)
    {
        Write(machine, 0x70, address);
        return Read(machine, 0x71);
    }

    private static (int Value, uint Waits) ReadMemory(AtMachine machine, uint address, bool isWord = false)
    {
        BusResponse response = ((ISignaledBus<uint, ushort, I80286BusAccess>)machine.Bus)
            .Read(address, new(I80286BusCycle.MemoryRead, isWord, IsLocked: false), out ushort value);

        return (value, (uint)response.WaitClocks);
    }

    private static void WriteMemory(AtMachine machine, uint address, ushort value) =>
        ((ISignaledBus<uint, ushort, I80286BusAccess>)machine.Bus)
            .Write(address, new(I80286BusCycle.MemoryWrite, IsWord: true, IsLocked: false), value);

    private static byte Read(AtMachine machine, uint port)
    {
        ((ISignaledBus<uint, ushort, I80286BusAccess>)machine.Bus)
            .Read(port, new(I80286BusCycle.IoRead, IsWord: false, IsLocked: false), out ushort value);

        return (byte)value;
    }

    private static void Write(AtMachine machine, uint port, byte value) =>
        ((ISignaledBus<uint, ushort, I80286BusAccess>)machine.Bus)
            .Write(port, new(I80286BusCycle.IoWrite, IsWord: false, IsLocked: false), value);
}
