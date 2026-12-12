// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines.Lisa;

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
    ///  on the keyboard VIA's PB4, DSKDIAG reads on the parallel VIA's PB6, and DIS shuts the 68000 out with a bus
    ///  error.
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
        bus.Read(0xFC_C000, s_lower, out _).Should().Be(BusResponse.BusError);
        bus.Write(0xFC_C000, s_lower, 0).Should().Be(BusResponse.BusError);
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
        Action wrongSize = () => _ = new LisaBus(rom, LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, new byte[2048]);
        wrongSize.Should().Throw<ArgumentException>().WithParameterName("floppyRom");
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
        LisaBus bus = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, floppyRom);
        bus.Mmu.WriteOrigin(126, 0);
        bus.Mmu.WriteLimit(126, 0x900);
        bus.Mmu.IsSetup = false;
        return bus;
    }
}
