// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using System.Security.Cryptography;
using Retrocore.Cpu.Z80;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The FS-A1ST's board, without its ROMs: two processors that take turns, the R800's waits, the ROMs' copies in RAM,
///  the system timer, the PCM converter, the PAUSE key and the disk interface's banks.
/// </summary>
[TestClass]
public class FsA1stMachineTests
{
    // Register 6 of the system IC: the Z80, the R800 with the ROMs, and with their copies in RAM.
    private const byte Z80Mode = 0x60;
    private const byte R800RomMode = 0x40;
    private const byte R800RamMode = 0x00;

    // Where the ROMs are in the 4 MB, and the first byte of each.
    private const int Bios = 0x5_0000;
    private const int Disk = 0x6_0000;
    private const int SubRom = 0x7_0000;
    private const int KanjiDriver = 0x7_4000;
    private const int Music = 0x7_C000;

    private const string IdleClocks = "63F3A0652D4EE7EEEB23F5E1AA2CD6DBF2605F01589EACCF8100A477E3F72870";
    private const string SilentPcm = "F984A4DDD8F80FE203269B6C2765695192B1EF93BF269A1FBE128BFC09F8CCB1";
    private const string BlankFrame = "6464FCD97434FFE953F1FBE3FB60A21381CD023123A41F605A7BB21FA4471E19";

    /// <summary>
    ///  Board clocks recorded on the original eager board (51755fcba). Each case starts from the idle machine, with only
    ///  the named event enabled.
    /// </summary>
    /// <param name="input">The input to give the idle board.</param>
    /// <param name="clocks">The old board's clock trace hash.</param>
    /// <param name="pcm">The old board's PCM hash.</param>
    /// <param name="pixels">The old board's scanned frame hash.</param>
    [TestMethod]
    [DataRow("printer", "3CF5018FE0760D0203BDEBBA922C701D162B3ED702AD19C60DF0BC7F876B8AAE", SilentPcm, BlankFrame)]
    [DataRow("typing", "9BB6EA88CCD8280DFDCC032D0CAF08E61AB499B04EEC22FDB73B8FDC1B65EDAE", SilentPcm, BlankFrame)]
    [DataRow("music", IdleClocks, "51BC38265574BF2D1E8DB9743DBA806D161DB619191C70B636390893C49CF9C0", BlankFrame)]
    [DataRow("rhythm", IdleClocks, "079E7398FCC02B1FB9350C1462E313EE29F25C85F02C569992BAEBAC07BB92F2", BlankFrame)]
    [DataRow("psg", IdleClocks, "B9A16C8A80C2C0CE47F39102E513B46B81372445DD496E71EE1EE94EBA305388", BlankFrame)]
    [DataRow("pcm", "81615EB8F1EE882ECC13142B17F65A4387AEAC745F951D4322D68FB81A08B980",
        "CE5E4170BA46DD81BB9EB02E80A45D9CE5B1AD2549FFD38B45FD42BAEE8FB374", BlankFrame)]
    [DataRow("video", "0B1D85AAC7CB2504CF866F0890A547FF6E3C70D29F004D1F2FE4CDCF33D427AF", SilentPcm,
        "DDA1C98FC9553F15D7CDECDDBB1C15894ED401F88A935987443CCDC8CDE45EA4")]
    [DataRow("disk", "31107B3896699C04A45506AFDFC0E90A6EDAFFB31F610FBB5E1A7E55FA89254D", SilentPcm, BlankFrame)]
    [DataRow("switch", "36878DB10D8BBBF81A943706EF580A3A92260D39FBCA25875956AA2A37DCC333",
        "9621E4F4E318F070233AFAC260F51CEA95178FB95032C29725AC794E47E619AB", BlankFrame)]
    public void IdleBoardTrace(string input, string clocks, string pcm, string pixels)
    {
        byte[] firmware = Firmware();
        firmware[Bios] = 0x76; // HALT
        MsxMachine machine = Machine(firmware);
        MsxBus bus = machine.Bus;
        V9938 video = bus.V9938 ?? throw new AssertFailedException("No V9958.");
        MsxS1990 system = bus.SystemIc ?? throw new AssertFailedException("No S1990.");
        MsxTc8566DiskInterface disks = bus.DiskInterface as MsxTc8566DiskInterface ?? throw new AssertFailedException();
        CollectingAudioSink sink = new();
        bus.Audio.Sink = sink;
        bus.Out(0xA5, 0x03);
        video.WriteRegister(0, 0x06);
        video.WriteRegister(1, 0x60);
        video.WriteRegister(40, 0x30);
        video.WriteRegister(42, 0x30);
        video.WriteRegister(44, 0xB6);
        bus.Out(0xAB, 0x82);
        bus.Out(0xAA, 0x10);
        Select(bus, 0b11_11_11_00);
        bus.Write(0xFFFF, 0b00_00_10_00);
        if (input == "rhythm")
        {
            // The hi-hat uses the cymbal's phase even if the cymbal was never keyed.
            Opll(0x18, 0xAD);
            Opll(0x28, 0x0B);
            Opll(0x38, 0x70);
        }

        if (input == "disk")
        {
            bus.Write(0x7FF2, 0x14);
            bus.Write(0x7FF5, 0x03);
            bus.Write(0x7FF5, 0xF0);
            bus.Write(0x7FF5, 0);
        }

        machine.Run((ulong)(2 * video.CyclesPerFrame) + 171);
        bus.In(0x99);

        switch (input)
        {
            case "printer":
                bus.Out(0x91, 0x41);
                bus.Out(0x90, 0);
                break;
            case "typing":
                bus.Typing.Type('A');
                break;
            case "music":
                Opll(0x10, 0x80);
                Opll(0x30, 0x10);
                Opll(0x20, 0x17);
                break;
            case "rhythm":
                Opll(0x0E, 0x21);
                break;
            case "psg":
                bus.Out(0xA0, 8);
                bus.Out(0xA1, 15);
                break;
            case "pcm":
                bus.Out(0xA4, 0xE0);
                break;
            case "video":
                video.WriteRegister(46, 0xC0);
                break;
            case "disk":
                bus.Write(0x7FF5, 0x0F);
                bus.Write(0x7FF5, 0);
                bus.Write(0x7FF5, 1);
                break;
            case "switch":
                SetMode(bus, R800RomMode);
                break;
            default:
                throw new AssertFailedException(input);
        }

        byte[] trace = new byte[video.CyclesPerFrame * 8];
        for (int index = 0; index < trace.Length; index += 8)
        {
            trace[index] = (byte)(video.IsCommandRunning ? 1 : 0);
            trace[index + 1] = (byte)(bus.InterruptRequest ? 1 : 0);
            trace[index + 2] = (byte)bus.PrinterPort.Lines;
            trace[index + 3] = bus.Keyboard.Read(2);
            trace[index + 4] = system.Level;
            trace[index + 5] = bus.In(0xA4);
            trace[index + 6] = disks.Peek(0x7FF4);
            trace[index + 7] = (byte)machine.Processor.Model;
            machine.StepCycle();
        }

        bus.Audio.Flush();
        byte[] frame = new byte[video.Width * video.Height * 4];
        video.Render(frame, scanned: true);
        Hash(trace).Should().Be(clocks);
        Hash(MemoryMarshal.AsBytes(sink.Samples)).Should().Be(pcm);
        Hash(frame).Should().Be(pixels);

        void Opll(byte register, byte value)
        {
            bus.Out(0x7C, register);
            bus.Out(0x7D, value);
        }

        static string Hash(ReadOnlySpan<byte> bytes) => Convert.ToHexString(SHA256.HashData(bytes));
    }

    /// <summary>
    ///  Paced host queries leave the floppy asleep; a retained chip handle still sees the live controller clock.
    /// </summary>
    [TestMethod]
    public void PacedFloppyInspectionDoesNotSettleTheController()
    {
        MsxMachine machine = Machine(Firmware());
        MsxTc8566DiskInterface disks = BusDisk(machine);
        using MsxDebugTarget target = new(machine);
        machine.Run(40_000);
        long settled = disks.SettledClock;
        for (int slice = 0; slice < 20; slice++)
        {
            machine.Run(100);
            target.Accelerated.Should().BeFalse();
            FloppyDrive drive = disks.Drives[0];
            drive.Activity.Should().Be(DeviceActivity.Idle);
            _ = drive.Head;
            _ = drive.Media;
            disks.SettledClock.Should().Be(settled);
        }

        Upd765 controller = disks.Chip.Controller;
        controller.Time.Should().Be(42_000);
        machine.Run(7);
        controller.Time.Should().Be(42_007);
    }

    /// <summary>
    ///  The controller wakes for a commanded seek even if the host only polls drive status.
    /// </summary>
    [TestMethod]
    public void SeekFinishesWithoutRegisterPolling()
    {
        MsxMachine machine = Machine(Firmware());
        MsxTc8566DiskInterface disks = BusDisk(machine);
        machine.Run(40_000);
        FloppyDrive drive = disks.Drives[0];
        drive.Insert(StDiskFormat.Read(new byte[720 * 1024]), "Blank", "dsk");
        disks.Write(0x7FF2, 0x14);
        foreach (byte value in (ReadOnlySpan<byte>)[0x03, 0xF0, 0x00, 0x0F, 0x00, 0x01])
        {
            disks.Write(0x7FF5, value);
        }

        drive.Activity.Should().Be(DeviceActivity.Seeking);
        machine.Run(20_000);
        drive.Activity.Should().Be(DeviceActivity.Idle);
    }

    private static MsxTc8566DiskInterface BusDisk(MsxMachine machine) =>
        machine.Bus.DiskInterface as MsxTc8566DiskInterface ?? throw new AssertFailedException();

    /// <summary>
    ///  The 4 MB have each ROM, shown in the FS-A1WX's slots, and the disk interface's has four banks.
    /// </summary>
    [TestMethod]
    public void RomsAreInTheirSlots()
    {
        byte[] firmware = Firmware();
        firmware[Bios + 0x4000] = 0x12;
        firmware[SubRom] = 0x22;
        firmware[KanjiDriver] = 0x33;
        firmware[KanjiDriver + 0x4000] = 0x34;
        firmware[Music] = 0x44;
        for (int bank = 0; bank < 4; bank++) { firmware[Disk + (bank * 0x4000)] = (byte)(0x50 + bank); }
        MsxMachine machine = Machine(firmware);
        MsxBus bus = machine.Bus;
        bus.Read(0x4000).Should().Be(0x12);
        bus.Write(0xFFFF, 0b00_00_10_00);
        bus.Read(0x4000).Should().Be(0x44);
        Select(bus, 0b11_11_11_11);
        bus.Write(0xFFFF, 0b00_01_01_01);
        bus.Read(0x0000).Should().Be(0x22);
        bus.Read(0x4000).Should().Be(0x33);
        bus.Read(0x8000).Should().Be(0x34);
        bus.Write(0xFFFF, 0b00_00_10_00);
        for (int bank = 3; bank >= 0; bank--)
        {
            bus.Write(0x7FF0, (byte)bank);
            bus.Read(0x4000).Should().Be((byte)(0x50 + bank));
            bus.Read(0x7FF0).Should().Be((byte)bank);
        }

        bus.Write(0x7FF0, 3);
        machine.Reset();
        machine.Bus.DiskInterface?.Read(0x4000).Should().Be(0x50);
        bus.In(0xF4).Should().Be(0, "the BIOS takes bits 7 and 5 there for a start that wasn't a reset");
        bus.In(0x40).Should().Be(0xFF);
        bus.Out(0x40, 0x08);
        bus.In(0x40).Should().Be(0xFF, "Panasonic's own ports aren't there");
    }

    /// <summary>
    ///  The banks of the built-in programs have a ninth bit while the control byte says so.
    /// </summary>
    [TestMethod]
    public void FirmwareBanksHaveNineBits()
    {
        byte[] firmware = Firmware();
        firmware[0x7F * 0x2000] = 0x7F;
        firmware[0x17F * 0x2000] = 0x17;
        MsxFirmware programs = new(firmware);
        programs.Write(0x6800, 0x7F);
        programs.Write(0x7FF8, 0x04);
        programs.Read(0x7FF8).Should().Be(0x04);
        programs.Read(0x4000).Should().Be(0x7F);
        programs.Write(0x7FF9, 0x10);
        programs.Read(0x4000).Should().Be(0x17);
        programs.Write(0x6000, 0x7F);
        programs.Read(0x0000).Should().Be(0x7F, "its own bit is 0");
        programs.Write(0x7FF8, 0x01);
        programs.Read(0x0000).Should().Be(0x17);
        programs.Read(0x4000).Should().Be(0x7F);

        programs.Write(0x7FF9, 0);
        programs.Write(0x6800, 0x81);
        programs.Write(0x4000, 0x55);
        programs.Ram[0x2000].Should().Be(0x55);
        programs.Write(0x7000, 0x83);
        programs.Read(0x8000).Should().Be(0, "that is the ROM");
    }

    /// <summary>
    ///  In the mode that has the ROMs in RAM, segments 12 to 15 are read in their places and take no write.
    /// </summary>
    [TestMethod]
    public void RamStandsInForRoms()
    {
        MsxMachine machine = Machine(Firmware());
        MsxBus bus = machine.Bus;
        ShowRam(bus);
        for (int segment = 11; segment < 16; segment++)
        {
            bus.Out(0xFE, (byte)(0x30 | segment));
            bus.Write(0x8001, (byte)(0xA0 + segment));
        }

        SetMode(bus, R800RamMode);
        IMemoryInspection memory = machine;
        memory.CanPoke(0x8001).Should().BeFalse();
        bus.Write(0x8001, 0);
        bus.Read(0x8001).Should().Be(0xAF);
        bus.Out(0xFE, 0x0B);
        memory.CanPoke(0x8001).Should().BeTrue();
        bus.Write(0x8001, 0x77);
        bus.Read(0x8001).Should().Be(0x77, "segment 11 is still RAM");

        Select(bus, 0b11_11_00_00);
        bus.Read(0x0001).Should().Be(0xAC);
        bus.Read(0x4001).Should().Be(0xAD);
        Select(bus, 0b11_11_11_11);
        bus.Write(0xFFFF, 0b00_01_01_01);
        bus.Read(0x0001).Should().Be(0xAE);
        bus.Read(0x4001).Should().Be(0xAF);
        bus.Read(0x8001).Should().Be(0, "the driver's second half is only in the ROM");

        SetMode(bus, R800RomMode);
        bus.Read(0x0001).Should().Be(0);
        bus.Write(0xFFFF, 0);
        bus.Out(0xFE, 0x0F);
        bus.Write(0x8001, 0x78);
        bus.Read(0x8001).Should().Be(0x78);
    }

    /// <summary>
    ///  The processor sees each slot, segment and mode change before the next read, including at the page edges.
    /// </summary>
    [TestMethod]
    public void ReadsFollowMappingChanges()
    {
        Random random = new(0x1990);
        byte[] firmware = Firmware();
        random.NextBytes(firmware);
        MsxMachine machine = Machine(firmware);
        MsxBus bus = machine.Bus;
        random.NextBytes(bus.Ram);
        const int Changes = 4096;
        byte[] reads = new byte[Changes * 4 * 5];
        int index = 0;
        for (int step = 0; step < Changes; step++)
        {
            byte value = (byte)random.Next(256);
            switch (step % 8)
            {
                case 0:
                    Select(bus, value);
                    break;
                case 1:
                    bus.Write(0xFFFF, value);
                    break;
                case 2:
                    bus.Out((ushort)(0xFC + random.Next(4)), value);
                    break;
                case 3:
                    SetMode(bus, value);
                    break;
                case 4:
                    bus.Out(0xAB, value);
                    break;
                case 5:
                    bus.Ppi.PortAInput = value;
                    break;
                case 6:
                    bus.Ppi.Write(0, value);
                    break;
                case 7 when (step & 0xFF) == 7:
                    machine.Reset();
                    break;
            }

            for (int page = 0; page < 4; page++)
            {
                foreach (int offset in (ReadOnlySpan<int>)[0, 0x0100, 0x3FEF, 0x3FF0, 0x3FFF])
                {
                    ushort address = (ushort)((page << 14) + offset);
                    reads[index++] = bus.Read(address);
                }
            }
        }

        // Recorded with the original slot decoder at 51755fcba.
        Convert.ToHexString(SHA256.HashData(reads)).Should().Be("9EA23F088D6946FBDEA10E0AAC3521F65A75AE51C7E0289C48A4FF8AE9C5930B");
    }

    /// <summary>
    ///  A processor that chooses the other stops there, and goes on from there when it is chosen again; the R800's first
    ///  turn starts at 0, as after a reset.
    /// </summary>
    [TestMethod]
    public void ProcessorsTakeTurns()
    {
        byte[] firmware = Firmware();

        // LD A,6: OUT ($E4),A: IN A,($F4): OR A: JR NZ to the R800's part; LD A,1: OUT ($F4),A; LD A,$40: OUT ($E5),A:
        // LD B,$11: JR to LD A,$40; and the R800's LD A,$60: OUT ($E5),A: LD B,$22: HALT.
        byte[] start = Convert.FromHexString("3E06D3E4DBF4B7200C3E01D3F43E40D3E5061118F83E60D3E5062276");
        start.CopyTo(firmware.AsSpan(Bios));
        MsxMachine machine = Machine(firmware);
        machine.Processor.Model.Should().Be(Z80Model.Z80);
        RunUntil(machine, Z80Model.R800);
        machine.Processor.Registers.PC.Should().Be(0);
        ((IMachine)machine).Cpu.Should().BeSameAs(machine.Processor);
        RunUntil(machine, Z80Model.Z80);
        machine.Processor.Registers.PC.Should().Be(0x11);
        machine.LastCycle.Operation.Should().Be(BusOperation.IoWrite, "the R800 chose it with that");
        RunUntil(machine, Z80Model.R800);
        machine.Processor.Registers.PC.Should().Be(0x19);
        machine.Processor.Registers.B.Should().NotBe(0x11, "that is the Z80's");
        machine.StepInstruction();
        machine.Processor.Registers.B.Should().Be(0x22);
        machine.StepInstruction();
        machine.StepInstruction().Stop.Should().Be(StepStop.Waiting);

        machine.Reset();
        machine.Processor.Model.Should().Be(Z80Model.Z80);
        machine.Processor.Registers.PC.Should().Be(0);
    }

    /// <summary>
    ///  An interrupt that ends the R800's <c>HALT</c> takes as long by instructions as by clocks.
    /// </summary>
    [TestMethod]
    public void HaltEndsAlikeByInstructions()
    {
        // LD A,6: OUT ($E4),A: IN A,($F4): OR A: JR NZ to the R800's part; LD A,1: OUT ($F4),A; LD A,$40: OUT ($E5),A;
        // and the R800's IM 1: EI: HALT.
        byte[] firmware = Firmware();
        Convert.FromHexString("3E06D3E4DBF4B720083E01D3F43E40D3E5ED56FB76").CopyTo(firmware.AsSpan(Bios));
        ulong clocks = Start(instructions: false);
        Start(instructions: true).Should().Be(clocks);

        ulong Start(bool instructions)
        {
            MsxMachine machine = Machine(firmware);
            foreach (byte value in (ReadOnlySpan<byte>)[0x60, 0x81]) { machine.Bus.Out(0x99, value); }
            RunUntil(machine, Z80Model.R800);
            IMachineClock clock = machine;
            for (int step = 0; step < 1_000_000; step++)
            {
                if (machine.Processor.Registers.PC == 0x38) { return clock.Ticks; }
                if (!instructions || machine.StepInstruction().Stop == StepStop.Waiting) { machine.StepCycle(); }
            }

            throw new AssertFailedException("No interrupt came.");
        }
    }

    /// <summary>
    ///  The machine's time counts the R800's clocks, two for each of the Z80's, and the board runs at the same rate for
    ///  both.
    /// </summary>
    [TestMethod]
    public void TimeIsTheSameForBoth()
    {
        MsxMachine machine = Machine(Firmware());
        IMachineClock clock = machine;
        clock.TicksPerSecond.Hertz.Should().Be(7_159_090);
        clock.CyclesWithin(100, 1000).Should().Be(50);
        MsxBus bus = machine.Bus;
        bus.Out(0xE6, 0);
        machine.Run(14 * 300);
        clock.Ticks.Should().Be(2 * 14 * 300);
        Timer(bus).Should().Be(300);
        SetMode(bus, R800RomMode);
        RunUntil(machine, Z80Model.R800);
        while ((clock.Ticks % 28) != 0) { machine.StepCycle(); }
        clock.CyclesWithin(100, 1000).Should().Be(100);
        ulong before = clock.Ticks;
        bus.Out(0xE6, 0);
        machine.Run(28 * 300);
        clock.Ticks.Should().Be(before + (28 * 300));
        Timer(bus).Should().Be(300);
    }

    /// <summary>
    ///  The R800 waits for another 256 bytes of the RAM, for the ROM, for a cartridge and for a port, as the documents
    ///  have it.
    /// </summary>
    /// <param name="opcode">The instruction.</param>
    /// <param name="address">HL.</param>
    /// <param name="clocks">How long it takes.</param>
    /// <param name="what">What it does.</param>
    [TestMethod]
    [DataRow(0x00, 0xD000, 1, "NOP, in the last access's page")]
    [DataRow(0x7E, 0xD080, 2, "LD A,(HL), in it too")]
    [DataRow(0x7E, 0xD180, 3, "another page of the RAM")]
    [DataRow(0x7E, 0x0180, 4, "the ROM")]
    [DataRow(0x7E, 0x4180, 5, "a cartridge slot")]
    [DataRow(0xE5, 0xD000, 5, "PUSH HL, with its stack in another page")]
    public void R800Waits(int opcode, int address, int clocks, string what)
    {
        MsxMachine machine = R800InRam([(byte)opcode]);
        Time(machine, (ushort)address).Should().Be((ulong)clocks, what);
    }

    /// <summary>
    ///  The V9958 is given 8 µs between the R800's accesses, another port only its own waits, and the RAM is
    ///  refreshed every 31 µs.
    /// </summary>
    [TestMethod]
    public void R800WaitsForVideoAndRefresh()
    {
        // IN A,($99), twice, and IN A,($A8), twice.
        MsxMachine machine = R800InRam([0xDB, 0x99, 0xDB, 0x99, 0xDB, 0xA8, 0xDB, 0xA8]);
        Time(machine, 0).Should().Be(6);
        Next(machine).Should().Be(58);
        Next(machine).Should().Be(6);
        Next(machine).Should().Be(6);

        // JR to itself: 3 clocks, and two more in every 222.
        machine = R800InRam([0x18, 0xFE]);
        IMachineClock clock = machine;
        machine.Run(222);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        ulong start = clock.Ticks;
        for (int turn = 0; turn < 2200; turn++) { machine.StepInstruction(); }
        (clock.Ticks - start).Should().BeInRange(6600 + 58, 6600 + 62);
    }

    /// <summary>
    ///  The system timer goes up every 14 of the Z80's clocks, and a write clears it.
    /// </summary>
    [TestMethod]
    public void TimerCounts()
    {
        MsxMachine machine = Machine(Firmware());
        MsxBus bus = machine.Bus;
        machine.Run(14 * 0x1234);
        Timer(bus).Should().Be(0x1234);
        bus.Out(0xE7, 0);
        Timer(bus).Should().Be(0x1234);
        bus.Out(0xE6, 0x55);
        Timer(bus).Should().Be(0);
        machine.Run(14);
        Timer(bus).Should().Be(1);
    }

    /// <summary>
    ///  Board reset and port deselection leave the RTC running on the same crystal edge.
    /// </summary>
    [TestMethod]
    public void ClockKeepsItsCrystalPhaseThroughReset()
    {
        MsxMachine machine = Machine(Firmware());
        MsxBus bus = machine.Bus;
        Rp5c01 clock = bus.Clock ?? throw new AssertFailedException("No clock.");
        machine.Run(50);
        clock.SetTime(new(1990, 1, 1, 0, 0, 0, DateTimeKind.Unspecified), 1980);
        machine.Run(13);
        machine.Reset();
        machine.Run(MsxTiming.ClockHertz - 64);
        clock.Read(0).Should().Be(0);
        machine.StepCycle();
        clock.Read(0).Should().Be(1);
        bus.Out(0xF5, 0x80);
        bus.Out(0xB4, 0);
        bus.In(0xB5).Should().Be(0xF1);
    }

    /// <summary>
    ///  With the double buffer a level goes out when the count goes up, which the write clears; without it, at once.
    /// </summary>
    [TestMethod]
    public void PcmPlays()
    {
        MsxMachine machine = Machine(Firmware());
        MsxBus bus = machine.Bus;
        MsxS1990 system = machine.Bus.SystemIc ?? throw new AssertFailedException();
        system.Level.Should().Be(MsxS1990.Silence);
        bus.Out(0xA4, 0xFF);
        system.Level.Should().Be(0xFF);
        machine.Run(2 * 227);
        bus.In(0xA4).Should().Be(2);
        bus.Out(0xA4, 0x80);
        bus.In(0xA4).Should().Be(2);

        bus.Out(0xA5, 0x03);
        bus.In(0xA5).Should().Be(0x83, "silence is below or at silence");
        machine.Run(100);
        bus.Out(0xA4, 0x10);
        bus.In(0xA4).Should().Be(0);
        system.Level.Should().Be(0x80);
        machine.Run(126);
        system.Level.Should().Be(0x80);
        machine.Run(1);
        system.Level.Should().Be(0x10);
        bus.In(0xA4).Should().Be(1);
        machine.Run(3 * 227);
        bus.In(0xA4).Should().Be(0);
        system.Level.Should().Be(0x10);
    }

    /// <summary>
    ///  A sample is found by comparing it with the converter's level: here one of the level itself, held.
    /// </summary>
    [TestMethod]
    public void PcmCompares()
    {
        MsxBus bus = Machine(Firmware()).Bus;
        bus.Out(0xA5, 0x04);
        bus.Out(0xA4, 0x5A);
        bus.Out(0xA5, 0x14);
        Record(bus).Should().Be(0x5A);
        bus.In(0xA5).Should().Be(0x14, "the level is above it");

        // The microphone, and ground, are silent.
        bus.Out(0xA5, 0x0C);
        bus.Out(0xA5, 0x1C);
        Record(bus).Should().Be(MsxS1990.Silence);
        bus.Out(0xA5, 0x00);
        Record(bus).Should().Be(MsxS1990.Silence);

        // Successive approximation, as the Datapack's program does it, and then one above.
        static byte Record(MsxBus bus)
        {
            int level = 0;
            for (int bit = 0x80; bit != 0; bit >>= 1)
            {
                bus.Out(0xA4, (byte)(level | bit));
                if ((bus.In(0xA5) & 0x80) != 0) { level |= bit; }
            }

            bus.Out(0xA4, (byte)(level + 1));
            return (byte)level;
        }
    }

    /// <summary>
    ///  Nothing is heard until a program turns the sound on, and then the converter's swing is two thirds of the
    ///  sound chip's.
    /// </summary>
    [TestMethod]
    public void PcmIsHeard()
    {
        MsxMachine machine = Machine(Firmware());
        MsxBus bus = machine.Bus;
        Swing(machine).Should().Be(0);
        bus.Out(0xA5, 0x02);
        Swing(machine).Should().BeApproximately(2f / 3, 0.03f);
        bus.Out(0xA5, 0x0A);
        Swing(machine).Should().BeApproximately(0, 0.02f, "the filter has the microphone");
        bus.Out(0xA5, 0x02);
        bus.Out(0xA7, 0x02);
        MsxS1990 system = bus.SystemIc ?? throw new AssertFailedException();
        system.IsPaused = true;
        Swing(machine).Should().BeApproximately(0, 0.02f);

        static float Swing(MsxMachine machine)
        {
            machine.Bus.Out(0xA4, 0);
            machine.Run(5000);
            CollectingAudioSink sink = new();
            machine.Bus.Audio.Sink = sink;
            for (int half = 0; half < 200; half++)
            {
                machine.Bus.Out(0xA4, (byte)((half & 1) == 0 ? 0xFF : 0));
                machine.Run(500);
            }

            machine.Bus.Audio.Flush();
            machine.Bus.Audio.Sink = null;
            float lowest = 0;
            float highest = 0;
            foreach (float sample in sink.Samples[(sink.Samples.Length / 2)..])
            {
                lowest = Math.Min(lowest, sample);
                highest = Math.Max(highest, sample);
            }

            return highest - lowest;
        }
    }

    /// <summary>
    ///  PAUSE holds the Z80 where port <c>$A7</c> lets it, while the rest of the machine goes on, and never the R800,
    ///  whose program reads the key.
    /// </summary>
    [TestMethod]
    public void PauseHoldsTheZ80()
    {
        MsxMachine machine = Machine(Firmware());
        MsxBus bus = machine.Bus;
        MsxS1990 system = bus.SystemIc ?? throw new AssertFailedException();
        system.IsPaused = true;
        bus.In(0xA7).Should().Be(1);
        Advances(machine).Should().BeTrue("the port hasn't let it");
        system.PauseLight.Should().BeFalse();
        bus.Out(0xA7, 0x02);
        Advances(machine).Should().BeFalse();
        system.PauseLight.Should().BeTrue();
        Timer(bus).Should().BeGreaterThan(200);
        system.IsPaused = false;
        bus.In(0xA7).Should().Be(0);
        Advances(machine).Should().BeTrue();
        system.PauseLight.Should().BeFalse();

        SetMode(bus, R800RomMode);
        RunUntil(machine, Z80Model.R800);
        bus.Out(0xA7, 0x80);
        system.IsPaused = true;
        Advances(machine).Should().BeTrue();
        system.TurboLight.Should().BeTrue();
        system.PauseLight.Should().BeFalse();
        bus.Out(0xA7, 0x82);
        Advances(machine).Should().BeTrue("only the Z80 is held");
        system.PauseLight.Should().BeFalse();
        bus.Out(0xA7, 0x81);
        system.PauseLight.Should().BeTrue();

        static bool Advances(MsxMachine machine)
        {
            machine.Run(10);
            int before = machine.Processor.Registers.PC;
            machine.Run(2000);
            return machine.Processor.Registers.PC != before;
        }
    }

    /// <summary>
    ///  The front switch is register 5's bit 6, and register 6 reads back.
    /// </summary>
    [TestMethod]
    public void SystemRegistersRead()
    {
        MsxBus bus = Machine(Firmware()).Bus;
        MsxS1990 system = bus.SystemIc ?? throw new AssertFailedException();
        bus.Out(0xE4, 5);
        bus.In(0xE5).Should().Be(0);
        system.ProgramSwitch = true;
        bus.In(0xE5).Should().Be(0x40);
        bus.Out(0xE5, 0);
        system.IsR800Selected.Should().BeFalse("that was register 5");
        bus.Out(0xE4, 6);
        bus.In(0xE5).Should().Be(Z80Mode);
        bus.Out(0xE5, 0xFF);
        bus.In(0xE5).Should().Be(Z80Mode);
        bus.Out(0xE4, 7);
        bus.In(0xE5).Should().Be(0);
    }

    /// <summary>
    ///  The disk interface's registers start at <c>$7FF2</c>, and <c>$7FF1</c> has the drive's change line, which a step
    ///  with a disk in clears.
    /// </summary>
    [TestMethod]
    public void DiskInterfaceTellsOfAChange()
    {
        MsxTc8566DiskInterface disks = new(new byte[MsxTc8566DiskInterface.StRomSize]);
        disks.Write(0x7FF2, 0x14);
        disks.Control.Should().Be(0x14);
        disks.Read(0x7FF1).Should().Be(0x03, "no disk has been in");
        disks.Chip.Insert(0, StDiskFormat.Read(new byte[720 * 1024]));
        disks.Read(0xBFF1).Should().Be(0x03);
        Seek(disks, 2);
        disks.Read(0x7FF1).Should().Be(0x13);
        disks.Peek(0x7FF1).Should().Be(0x13);
        disks.Chip.Insert(0, StDiskFormat.Read(new byte[720 * 1024]));
        disks.Read(0x7FF1).Should().Be(0x03);
        disks.Read(0x7FF6).Should().Be(0);
        disks.Answers(0x8000).Should().BeFalse();

        static void Seek(MsxTc8566DiskInterface disks, byte cylinder)
        {
            foreach (byte value in (ReadOnlySpan<byte>)[0x03, 0xDF, 0x03, 0x0F, 0x00, cylinder])
            {
                while ((disks.Peek(0x7FF4) & 0xC0) != 0x80) { disks.Tick(); }
                disks.Write(0x7FF5, value);
            }

            for (int cycles = 0; cycles < MsxTiming.ClockHertz / 10; cycles++) { disks.Tick(); }
        }
    }

    /// <summary>
    ///  There is no cassette port, whose input reads 1, and the keyboard is the FS-A1WX's.
    /// </summary>
    [TestMethod]
    public void HasNoCassette()
    {
        MsxMachine machine = Machine(Firmware());
        MsxBus bus = machine.Bus;
        bus.HasCassette.Should().BeFalse();
        machine.Devices.Should().NotContain(bus.CassetteDrive);
        bus.Out(0xA0, 14);
        (bus.In(0xA2) & 0xC0).Should().Be(0xC0);
        bus.Keyboard.IsJapanese.Should().BeTrue();
        bus.Keyboard.Has(MsxKey.Execute).Should().BeTrue();
        bus.Ram.Length.Should().Be(256 * 1024);
    }

    /// <summary>
    ///  The ROMs have their sizes, and the machine needs its own.
    /// </summary>
    [TestMethod]
    public void RomsHaveTheirSizes()
    {
        Action firmware = () => MsxRoms.CreateFsA1st(new byte[MsxFirmware.RomSize], new byte[MsxKanjiRom.Size]);
        firmware.Should().Throw<ArgumentException>().WithMessage("*4 MB*");
        Action kanji = () => MsxRoms.CreateFsA1st(Firmware(), new byte[16]);
        kanji.Should().Throw<ArgumentException>().WithMessage("The Kanji ROM is*");
        Action plain = () => MsxMachine.CreateFsA1st(new(new byte[MsxRoms.BiosSize]));
        plain.Should().Throw<ArgumentException>().WithMessage("*own ROMs*");
    }

    private static byte[] Firmware() => new byte[MsxFirmware.StRomSize];

    private static MsxMachine Machine(byte[] firmware) =>
        MsxMachine.CreateFsA1st(MsxRoms.CreateFsA1st(firmware, new byte[MsxKanjiRom.Size]));

    // A machine whose R800 is about to run a NOP at $D000 and then the code, with the ROM in page 0, a cartridge's
    // slot in page 1 and RAM above.
    private static MsxMachine R800InRam(ReadOnlySpan<byte> code)
    {
        MsxMachine machine = Machine(Firmware());
        ShowRam(machine.Bus);
        code.CopyTo(machine.Bus.Ram[0x1001..]);
        SetMode(machine.Bus, R800RomMode);
        RunUntil(machine, Z80Model.R800);
        machine.StepInstruction();
        Select(machine.Bus, 0b11_11_01_00);
        machine.Processor.Registers = machine.Processor.Registers with { PC = 0xD000, SP = 0xE080 };
        return machine;
    }

    // The clocks of the code's first instruction with HL pointing somewhere, after the NOP, which reaches the code's
    // page.
    private static ulong Time(MsxMachine machine, ushort address)
    {
        machine.Processor.Registers = machine.Processor.Registers with { HL = address };
        machine.StepInstruction();
        return Next(machine);
    }

    private static ulong Next(MsxMachine machine)
    {
        IMachineClock clock = machine;
        ulong before = clock.Ticks;
        machine.StepInstruction();
        return clock.Ticks - before;
    }

    private static void RunUntil(MsxMachine machine, Z80Model model)
    {
        for (int count = 0; machine.Processor.Model != model; count++)
        {
            count.Should().BeLessThan(1000);
            machine.StepInstruction();
        }
    }

    private static int Timer(MsxBus bus) => bus.In(0xE6) | (bus.In(0xE7) << 8);

    private static void SetMode(MsxBus bus, byte mode)
    {
        bus.Out(0xE4, 6);
        bus.Out(0xE5, mode);
    }

    // Selects each page's slot, on port A of the 8255 as the BIOS sets it up.
    private static void Select(MsxBus bus, byte slots)
    {
        bus.Out(0xAB, 0x82);
        bus.Out(0xA8, slots);
    }

    // Shows the RAM's first segments in every page of slot 3, and that slot in pages 2 and 3.
    private static void ShowRam(MsxBus bus)
    {
        Select(bus, 0b11_11_00_00);
        for (int page = 0; page < 4; page++) { bus.Out((ushort)(0xFC + page), (byte)(3 - page)); }
    }
}
