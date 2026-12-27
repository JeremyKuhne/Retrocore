// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Lisa;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa's floppy disk controller: its shared RAM as the 68000 sees it, its latches, and its clock.
/// </summary>
[TestClass]
public class LisaFloppyTests
{
    private static readonly M68000BusAccess s_word = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Word);
    private static readonly M68000BusAccess s_lower = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Lower);
    private static readonly M68000BusAccess s_upper = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Upper);

    /// <summary>
    ///  The 68000 sees the shared RAM a byte at each odd address from <c>$C001</c>, on the low byte; the high byte
    ///  reads <c>$FF</c>. Past <c>$C7FF</c> is a bus error.
    /// </summary>
    [TestMethod]
    public void SharedRamIsOnTheLowByte()
    {
        LisaBus bus = MappedBus(Program());
        bus.Floppy.Ram[0].Should().Be(0xFF, "the RAM starts as MAME's does");
        bus.Write(0xFC_C000, s_lower, 0x12).Should().Be(BusResponse.Acknowledged);
        bus.Write(0xFC_C7FE, s_word, 0x5634).Should().Be(BusResponse.Acknowledged);
        bus.Floppy.Ram[0].Should().Be(0x12);
        bus.Floppy.Ram[0x3FF].Should().Be(0x34);

        bus.Read(0xFC_C7FE, s_word, out ushort value).Should().Be(BusResponse.Acknowledged);
        value.Should().Be(0xFF34);
        bus.Write(0xFC_C002, s_upper, 0x7700).Should().Be(BusResponse.Acknowledged);
        bus.Floppy.Ram[1].Should().Be(0xFF, "the high byte reaches nothing");
        bus.Read(0xFC_C800, s_word, out _).Should().Be(BusResponse.BusError);
    }

    /// <summary>
    ///  The 6504 sets a latch by touching its address, the level in bit 0: FDIR requests a level 1 interrupt and reads
    ///  on the keyboard VIA's PB4, DSKDIAG reads on the parallel VIA's PB6, and DIS shuts the 68000 out: a cycle
    ///  that finds it set for longer than the bus timer allows ends with a bus error.
    /// </summary>
    [TestMethod]
    public void LatchesSignalThe68000()
    {
        byte[] code =
        [
            0x8D, 0x1F, 0x04,       // STA $041F: FDIR
            0x8D, 0x1D, 0x04,       // STA $041D: DSKDIAG
            0xAD, 0x19, 0x04        // LDA $0419: DIS
        ];

        LisaBus bus = MappedBus(Program(code));
        bus.Floppy.Latches.Should().Be(0);
        (bus.KeyboardVia.PortBInput & 0x10).Should().Be(0);
        bus.InterruptLevel.Should().Be(0);

        bus.RunTo(100);
        bus.Floppy.InterruptRequest.Should().BeTrue();
        bus.Floppy.IsDisabled.Should().BeTrue();
        bus.Floppy.Latches.Should().Be(0xD000);
        (bus.KeyboardVia.PortBInput & 0x10).Should().Be(0x10);
        (bus.ParallelVia.PortBInput & 0x40).Should().Be(0x40);
        bus.InterruptLevel.Should().Be(1);
        bus.Read(0xFC_C000, s_lower, out _).Should().Be(new BusResponse(BusEnding.BusError, LisaBus.BusTimeoutClocks));
        bus.Write(0xFC_C000, s_lower, 0).Ending.Should().Be(BusEnding.BusError);
        bus.Floppy.Ram[0].Should().Be(0xFF, "the write reached nothing");
    }

    /// <summary>
    ///  A cycle that finds DIS set waits, the controller running on, and completes when the 6504 clears it.
    /// </summary>
    [TestMethod]
    public void DisHoldsTheCycleUntilItClears()
    {
        byte[] code =
        [
            0x8D, 0x19, 0x04,       // STA $0419: DIS
            0xEA, 0xEA, 0xEA, 0xEA, 0xEA, 0xEA, 0xEA, 0xEA, 0xEA, 0xEA,
            0x8D, 0x18, 0x04        // STA $0418: DIS off
        ];

        LisaBus bus = MappedBus(Program(code));
        bus.Floppy.Ram[0] = 0x5A;
        bus.RunTo(40);
        bus.Floppy.IsDisabled.Should().BeTrue();

        BusResponse response = bus.Read(0xFC_C000, s_lower, out ushort value);
        response.Ending.Should().Be(BusEnding.Acknowledged);
        int wait = response.WaitClocks;
        wait.Should().BeInRange(20, LisaBus.BusTimeoutClocks - 1, "the rest of the NOPs and the store take ~50 clocks");
        value.Should().Be(0xFF5A);
        bus.Floppy.IsDisabled.Should().BeFalse();
        bus.Write(0xFC_C000, s_lower, 0x12).Ending.Should().Be(BusEnding.Acknowledged);
        bus.Floppy.Ram[0].Should().Be(0x12);
    }

    /// <summary>
    ///  The 6504 runs at 2 MHz: 15,625 cycles in 39,795 68000 clocks.
    /// </summary>
    [TestMethod]
    public void ClockIsTwoMegahertz()
    {
        LisaBus bus = MappedBus(Program());
        bus.RunTo(39_794);
        bus.Floppy.Cycles.Should().Be(15_624);
        bus.RunTo(39_795);
        bus.Floppy.Cycles.Should().Be(15_625);
    }

    /// <summary>
    ///  The program ROM must be 4K.
    /// </summary>
    [TestMethod]
    public void RomMustBe4K()
    {
        byte[] rom = new byte[LisaBus.BootRomSize];
        Action wrongSize = () => _ = new LisaBus(rom, LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, new byte[2048], LisaVideoProms.IdleFloppyState);
        wrongSize.Should().Throw<ArgumentException>().WithParameterName("floppyRom");
    }

    /// <summary>
    ///  The disk state machine's PROM must be 256 bytes.
    /// </summary>
    [TestMethod]
    public void StatePromMustBe256Bytes()
    {
        byte[] rom = new byte[LisaBus.BootRomSize];
        Action wrongSize = () => _ = new LisaBus(rom, LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, new byte[512]);
        wrongSize.Should().Throw<ArgumentException>().WithParameterName("floppyStateProm");
    }

    /// <summary>
    ///  The drive sees PH0-PH3 as CA0-CA2 and LSTRB, and HDS inverted as SEL, only while latch 9 enables it; latch 11
    ///  shifts PH0 into the speed byte.
    /// </summary>
    [TestMethod]
    public void LatchesDriveTheDrive()
    {
        byte[] code =
        [
            0x8D, 0x09, 0x04,   // STA $0409    HDS: SEL low
            0x8D, 0x03, 0x04,   // STA $0403    CA1: motor on (register 2) while the drive is off
            0x8D, 0x07, 0x04,   // STA $0407    LSTRB
            0x8D, 0x06, 0x04,   // STA $0406
            0x8D, 0x13, 0x04,   // STA $0413    enable it
            0x8D, 0x07, 0x04,   // STA $0407    LSTRB: motor on
            0x8D, 0x06, 0x04,   // STA $0406
            0x8D, 0x01, 0x04,   // STA $0401    PH0 = 1
            0x8D, 0x17, 0x04,   // STA $0417    clock it into the speed byte
            0x8D, 0x16, 0x04,   // STA $0416
            0x8D, 0x00, 0x04,   // STA $0400    PH0 = 0
            0x8D, 0x17, 0x04,   // STA $0417
            0x8D, 0x16, 0x04,   // STA $0416
        ];

        LisaBus bus = MappedBus(Program(code));
        bus.Floppy.Drive.Insert(DiskCopyImage.Create("Blank", new byte[409_600], [], formatByte: 2));
        RunTo(bus, 0x100C);
        bus.Floppy.Drive.IsMotorOn.Should().BeFalse("the drive was not enabled");
        RunTo(bus, 0x1000 + code.Length);

        bus.Floppy.Drive.IsMotorOn.Should().BeTrue();
        (bus.Floppy.SpeedCode & 3).Should().Be(0b10);
        bus.Floppy.Drive.Sense.Should().BeFalse("register 2 reads 0 while the motor runs");
        bus.Floppy.Drive.Track.Should().Be(0);
    }

    /// <summary>
    ///  A changed sense input reaches the data latch on the next PROM clock even after the latch has filled.
    /// </summary>
    [TestMethod]
    public void SenseChangesReachASettledLatch()
    {
        byte[] prom = LisaRoms.Chip(LisaRoms.FloppyStateProm);
        LisaFloppyController floppy = new(Program(), prom, new Via6522(), new Via6522());
        LisaFloppyBus registers = floppy.Processor.Bus;
        registers.Write(0x0413, 0); // Enable the drive.
        registers.Write(0x040D, 0); // Select sense mode; SEL is high, so register 8 reads "empty."
        for (int i = 0; i < 8; i++)
        {
            floppy.Step();
        }

        floppy.DataLatch.Should().Be(0xFF);
        registers.Write(0x0409, 0); // SEL low picks register 0, which reads "stepping outward."
        floppy.Step();
        floppy.DataLatch.Should().Be(0x3F, "two low sense bits enter on the next 6504 cycle");
        registers.Write(0x0408, 0);
        floppy.Step();
        floppy.DataLatch.Should().Be(0xCF, "two high sense bits enter when SEL goes back high");
    }

    // Runs the 6504 until it fetches the instruction at an address.
    private static void RunTo(LisaBus bus, int address)
    {
        for (int i = 0; i < 1_000; i++)
        {
            bus.Floppy.Step();
            if (bus.Floppy.Processor.FetchedOpcode && bus.Floppy.Processor.LastCycle.Address == address)
            {
                return;
            }
        }

        Assert.Fail($"The 6504 didn't reach ${address:X4}.");
    }

    // A ROM that runs the given code from $1000, then loops.
    private static byte[] Program(params byte[] code)
    {
        byte[] rom = new byte[LisaFloppyController.RomSize];
        code.CopyTo(rom, 0);
        int loop = 0x1000 + code.Length;
        rom[code.Length] = 0x4C;
        rom[code.Length + 1] = (byte)loop;
        rom[code.Length + 2] = (byte)(loop >> 8);
        rom[0xFFD] = 0x10;
        return rom;
    }

    private static LisaBus MappedBus(byte[] floppyRom)
    {
        LisaBus bus = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, floppyRom, LisaVideoProms.IdleFloppyState);
        bus.Mmu.WriteOrigin(126, 0);
        bus.Mmu.WriteLimit(126, 0x900);
        bus.Mmu.IsSetup = false;
        return bus;
    }
}
