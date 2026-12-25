// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  The TI-99/4A console's bus as the documents give it: the memory map [3 A.3] [5 §16.5, §24.2], the 8-bit side's byte
///  cycles [3 A.6] and the schematic's decoding [8, sheets 2-4], numbered as in <c>docs/Ti99.md</c>, with what they
///  leave open taken as <see cref="Ti99Bus"/>'s remarks read it.
/// </summary>
[TestClass]
public class Ti99BusTests
{
    private static byte[] Rom()
    {
        byte[] rom = new byte[Ti99Bus.RomSize];
        for (int i = 0; i < rom.Length; i++)
        {
            rom[i] = (byte)(i * 5 + 1);
        }

        return rom;
    }

    private static Tmc0430 Grom(int number)
    {
        byte[] contents = new byte[Tmc0430.Size];
        for (int i = 0; i < contents.Length; i++)
        {
            contents[i] = (byte)(i + (number * 0x40));
        }

        return new(number, contents);
    }

    private static Ti99Bus Bus(params Tmc0430[] groms) =>
        new(Rom(), new Tms9918(Tms9918Model.Tms9918A), new Sn76489(), new Tms9901(), groms);

    private static (ushort Value, int Waits) Read(Ti99Bus bus, ushort address)
    {
        BusResponse response = bus.Read(address, Tms9900BusAccess.None, out ushort value);
        response.Ending.Should().Be(BusEnding.Acknowledged);
        return (value, response.WaitClocks);
    }

    private static int Write(Ti99Bus bus, ushort address, ushort value)
    {
        BusResponse response = bus.Write(address, Tms9900BusAccess.None, value);
        response.Ending.Should().Be(BusEnding.Acknowledged);
        return response.WaitClocks;
    }

    /// <summary>
    ///  The ROM and the scratchpad are on the processor's 16-bit data bus [8, sheet 2]: a word in one cycle, the even
    ///  byte the most significant, with no wait states. The ROM ignores writes.
    /// </summary>
    [TestMethod]
    public void RomAndScratchpadTakeNoWaitStates()
    {
        Ti99Bus bus = Bus();
        byte[] rom = Rom();
        Read(bus, 0x1FFE).Should().Be(((ushort)((rom[0x1FFE] << 8) | rom[0x1FFF]), 0));

        Write(bus, 0x0010, 0xBEEF).Should().Be(0);
        Read(bus, 0x0010).Value.Should().Be((ushort)((rom[0x10] << 8) | rom[0x11]));

        Write(bus, 0x8300, 0x1234).Should().Be(0);
        Read(bus, 0x8300).Should().Be(((ushort)0x1234, 0));
    }

    /// <summary>
    ///  The 256-byte RAM is decoded in <c>&gt;8000</c>-<c>&gt;83FF</c> by A8-A14 [8, sheets 2 and 4], so it repeats
    ///  at <c>&gt;8000</c>, <c>&gt;8100</c>, <c>&gt;8200</c> and <c>&gt;8300</c> [3 B.1.2].
    /// </summary>
    [TestMethod]
    public void ScratchpadRepeatsThroughItsKilobyte()
    {
        Ti99Bus bus = Bus();
        Write(bus, 0x83FE, 0xA55A);
        Read(bus, 0x80FE).Value.Should().Be(0xA55A);
        Read(bus, 0x81FE).Value.Should().Be(0xA55A);
        Read(bus, 0x82FE).Value.Should().Be(0xA55A);
        bus.Ram[0xFE].Should().Be(0xA5);
        bus.Ram[0xFF].Should().Be(0x5A);
    }

    /// <summary>
    ///  A word on the 8-bit side is two byte cycles, the odd byte first, with clock cycles 2-5 of the six as wait
    ///  states and the word taken at clock cycle 6 [3 A.6, Figure B]. Writes go in the same order.
    /// </summary>
    [TestMethod]
    public void ExpansionWordsAreTwoByteCyclesOddFirst()
    {
        Ti99Bus bus = Bus();
        Ti99RecordingPort port = new();
        bus.IoPort = port;
        port.Memory[0xA000] = 0x12;
        port.Memory[0xA001] = 0x34;

        Read(bus, 0xA000).Should().Be(((ushort)0x1234, Ti99Bus.MultiplexedWaitClocks));
        port.Cycles.Should().Equal("R A001", "R A000");

        port.Cycles.Clear();
        Write(bus, 0x2FFE, 0xCAFE).Should().Be(Ti99Bus.MultiplexedWaitClocks);
        port.Cycles.Should().Equal("W 2FFF FE", "W 2FFE CA");
        port.Memory[0x4000] = 0x77;
        Read(bus, 0x4000).Value.Should().Be(0x77FF, "a byte nothing drives reads as >FF");
    }

    /// <summary>
    ///  A console with the 32K modification has the memory expansion's RAM on the 16-bit side, without wait states
    ///  [47]: words move in one cycle, and the I/O port sees none, as <see cref="Ti99Bus"/>'s remarks read it. The
    ///  rest of the port's space is as it was.
    /// </summary>
    [TestMethod]
    public void TheConsolesOwnExpansionRamTakesNoWaitStates()
    {
        Ti99Bus bus = Bus();
        Ti99RecordingPort port = new();
        bus.IoPort = port;
        bus.ExpansionRam.IsEmpty.Should().BeTrue();
        bus.AddExpansionRam();

        foreach (ushort address in (ushort[])[0x2000, 0x3FFE, 0xA000, 0xFFFE])
        {
            Write(bus, address, (ushort)(address ^ 0x1234)).Should().Be(0);
        }

        foreach (ushort address in (ushort[])[0x2000, 0x3FFE, 0xA000, 0xFFFE])
        {
            ushort value = (ushort)(address ^ 0x1234);
            Read(bus, address).Should().Be((value, 0));
            bus.Peek(address).Should().Be((byte)(value >> 8));
            bus.Peek((ushort)(address + 1)).Should().Be((byte)value);
        }

        bus.ExpansionRam[0x2000].Should().Be(0xA0 ^ 0x12, ">A000 follows the 8 KB at >2000, as in the card");
        port.Cycles.Should().BeEmpty();

        port.Memory[0x4000] = 0x77;
        Read(bus, 0x4000).Should().Be(((ushort)0x77FF, Ti99Bus.MultiplexedWaitClocks));
        port.Cycles.Should().Equal("R 4001", "R 4000");
    }

    /// <summary>
    ///  <c>&gt;6000</c>-<c>&gt;7FFF</c> is the cartridge's, selected on the cartridge port by ROMG [8, sheet 4], and is
    ///  not decoded on the I/O port [3 B.1.2.2]; its words are byte cycles too [3 A.6], and its writes reach the
    ///  cartridge, as Extended BASIC's paging needs [3 B.1.6.1].
    /// </summary>
    [TestMethod]
    public void CartridgeSpaceIsTheCartridgesAlone()
    {
        Ti99Bus bus = Bus();
        Ti99RecordingPort port = new();
        Ti99RecordingCartridge cartridge = new();
        bus.IoPort = port;
        bus.Cartridge = cartridge;
        cartridge.Memory[0x7000] = 0xAB;
        cartridge.Memory[0x7001] = 0xCD;

        Read(bus, 0x7000).Should().Be(((ushort)0xABCD, Ti99Bus.MultiplexedWaitClocks));
        Write(bus, 0x6000, 0x0102).Should().Be(Ti99Bus.MultiplexedWaitClocks);
        cartridge.Cycles.Should().Equal("R 7001", "R 7000", "W 6001 02", "W 6000 01");
        port.Cycles.Should().BeEmpty();

        bus.Cartridge = null;
        Read(bus, 0x6000).Value.Should().Be(0xFFFF);
    }

    /// <summary>
    ///  The video display processor's ports [5 §24.2.2] [3 A.3]: data read at <c>&gt;8800</c>, status at
    ///  <c>&gt;8802</c>, data written at <c>&gt;8C00</c>, the address at <c>&gt;8C02</c>, A14 being its MODE line and
    ///  each port answering through its kilobyte [8, sheet 4]. The VDP's cycles take the wait states of every cycle
    ///  off the ROM and the RAM [8, sheet 2], and its byte is the word's most significant.
    /// </summary>
    [TestMethod]
    public void VideoPortsAreDecodedByA14ThroughTheirKilobyte()
    {
        Ti99Bus bus = Bus();
        Write(bus, 0x8C02, 0x2000).Should().Be(Ti99Bus.MultiplexedWaitClocks);
        Write(bus, 0x8FFE, 0x4100);
        bus.Video.Address.Should().Be(0x0120);
        Write(bus, 0x8C00, 0x5AFF);
        Write(bus, 0x8DFC, 0xA5FF);
        bus.Video.Memory[0x0120].Should().Be(0x5A);
        bus.Video.Memory[0x0121].Should().Be(0xA5);

        Write(bus, 0x8C02, 0x2000);
        Write(bus, 0x8C02, 0x0100);
        Read(bus, 0x8800).Should().Be(((ushort)0x5AFF, Ti99Bus.MultiplexedWaitClocks));
        Read(bus, 0x8BFC).Value.Should().Be(0xA5FF);
        int status = bus.Video.Status;
        Read(bus, 0x8802).Value.Should().Be((ushort)((status << 8) | 0xFF));
    }

    /// <summary>
    ///  U505 is enabled only when A5 is low or DBIN is, so reads in the write-only blocks (<c>&gt;8400</c>,
    ///  <c>&gt;8C00</c>, <c>&gt;9400</c>, <c>&gt;9C00</c>) select nothing [8, sheet 4], and the read the processor
    ///  makes before each write [3 B.1.2.1] leaves the VDP's and the GROMs' addresses as they are.
    /// </summary>
    [TestMethod]
    public void ReadsOfWriteOnlyBlocksSelectNothing()
    {
        Tmc0430 grom = Grom(0);
        Ti99Bus bus = Bus(grom);
        Ti99RecordingPort port = new();
        bus.IoPort = port;
        Write(bus, 0x8C02, 0x3400);
        Write(bus, 0x9C02, 0x1200);

        Read(bus, 0x8C02).Value.Should().Be(0xFFFF);
        Read(bus, 0x8C00).Value.Should().Be(0xFFFF);
        Read(bus, 0x9C02).Value.Should().Be(0xFFFF);
        Read(bus, 0x8400).Value.Should().Be(0xFFFF);
        Read(bus, 0x9400).Value.Should().Be(0xFFFF);
        port.Cycles.Should().BeEmpty();

        Write(bus, 0x8C02, 0x4000);
        bus.Video.Address.Should().Be(0x0034, "the control port's first byte is still waiting for its second");
        Write(bus, 0x9C02, 0x3400);
        grom.Address.Should().Be(0x1235, "the address is >1234, and the GROM has read ahead");
    }

    /// <summary>
    ///  The GROMs [5 §16.5]: the address written high byte first at <c>&gt;9C02</c>, data read at <c>&gt;9800</c>
    ///  and the address read back at <c>&gt;9802</c>; GS covers the whole <c>&gt;9800</c>-<c>&gt;9FFF</c>, with A14
    ///  as M0 and DBIN as M1 [8, sheet 4] [10]. Every GROM sees every access, and the one the address names gives the
    ///  data (<see cref="Tmc0430"/>).
    /// </summary>
    [TestMethod]
    public void GromsAreReachedThroughTheirPorts()
    {
        Tmc0430 grom0 = Grom(0);
        Tmc0430 grom1 = Grom(1);
        Ti99Bus bus = Bus(grom0, grom1);

        Write(bus, 0x9C02, 0x2000).Should().Be(Ti99Bus.MultiplexedWaitClocks);
        Write(bus, 0x9C02, 0x1000);
        Read(bus, 0x9800).Should().Be(((ushort)((0x10 + 0x40) << 8 | 0xFF), Ti99Bus.MultiplexedWaitClocks));
        Read(bus, 0x9BFC).Value.Should().Be((ushort)((0x11 + 0x40) << 8 | 0xFF));
        grom0.Address.Should().Be(0x2013);

        Read(bus, 0x9802).Value.Should().Be(0x20FF);
        Read(bus, 0x9802).Value.Should().Be(0x13FF);
    }

    /// <summary>
    ///  DBIN, not A5, gives a GROM access its direction [8, sheet 4], so a write at <c>&gt;9800</c> is a data write
    ///  and one at <c>&gt;9802</c> an address write, as at <c>&gt;9C00</c> and <c>&gt;9C02</c>.
    /// </summary>
    [TestMethod]
    public void GromWritesAtTheReadAddressesAreWrites()
    {
        Tmc0430 grom = Grom(0);
        Ti99Bus bus = Bus(grom);
        Write(bus, 0x9802, 0x0100);
        Write(bus, 0x9802, 0x2300);
        grom.Address.Should().Be(0x0124);
        Write(bus, 0x9800, 0x0000);
        grom.Address.Should().Be(0x0125);
    }

    /// <summary>
    ///  The sound chip at <c>&gt;8400</c> [5 §20] takes the word's most significant byte, U505 being enabled only on
    ///  the even byte's cycle [8, sheet 4]; its READY joins the processor's [8, sheet 4] for the 32 of its clocks it
    ///  takes to load the byte [12].
    /// </summary>
    [TestMethod]
    public void SoundTakesTheEvenByteAndHoldsReady()
    {
        Ti99Bus bus = Bus();
        Write(bus, 0x87FE, 0x9580).Should().Be(Ti99Bus.MultiplexedWaitClocks + Ti99Bus.SoundReadyClocks);
        bus.Sound.Attenuation(0).Should().Be(5);
        Ti99Bus.SoundReadyClocks.Should().Be((int)Math.Ceiling(32 * 3_000_000.0 / 3_579_545));
    }

    /// <summary>
    ///  The speech module is read at <c>&gt;9000</c> and written at <c>&gt;9400</c> [3 A.3] [5 §22.1.2], through
    ///  SBE on the I/O port, which DBIN gives its direction [8, sheet 4].
    /// </summary>
    [TestMethod]
    public void SpeechIsTheIoPortsSbe()
    {
        Ti99Bus bus = Bus();
        Ti99RecordingPort port = new() { Speech = 0x60 };
        bus.IoPort = port;

        Read(bus, 0x9000).Value.Should().Be(0x60FF);
        Write(bus, 0x9400, 0x5000);
        Write(bus, 0x93FE, 0x4100);
        port.Cycles.Should().Equal("R speech", "W speech 50", "W speech 41");

        bus.IoPort = null;
        Read(bus, 0x9000).Value.Should().Be(0xFFFF);
    }

    /// <summary>
    ///  The 9901's chip enable is A3-A5 low and its select lines are A10-A14 [8, sheet 3], so its 32 bits repeat
    ///  through the CRU's <c>&gt;0000</c>-<c>&gt;03FE</c> [3 D.3.2]; the I/O port sees every CRU write and answers the
    ///  reads above, from <c>&gt;1000</c> for the peripherals [3 A.4, D.3.2].
    /// </summary>
    [TestMethod]
    public void TheCruReaches9901AndThePort()
    {
        Ti99Bus bus = Bus();
        Ti99RecordingPort port = new();
        bus.IoPort = port;

        bus.WriteCru(0x0003, value: true);
        bus.WriteCru(0x01E0 + 16, value: true);
        bus.Psi.OutputPorts.Should().Be(1);
        bus.Psi.ReadBit(16).Should().BeTrue();
        bus.ReadCru(0x0010).Should().BeTrue();

        bus.WriteCru(0x0880, value: true);
        port.Cycles.Should().Equal("C 003 1", "C 1F0 1", "C 880 1");

        port.Cycles.Clear();
        bus.ReadCru(0x0880).Should().BeTrue();
        bus.ReadCru(0x0200).Should().BeFalse();
        port.Cycles.Should().Equal("Q 880", "Q 200");

        bus.IoPort = null;
        bus.ReadCru(0x0880).Should().BeFalse("an undriven CRUIN reads 0");
    }

    /// <summary>
    ///  The 9901's select lines see memory cycles' A10-A14 too, so after a memory cycle selecting a bit above 15 a
    ///  decrement in the clocks counted next updates its clock read register, and it stays in clock mode [2 §2.5].
    /// </summary>
    [TestMethod]
    public void MemoryCyclesReachThe9901SelectLines()
    {
        Ti99Bus bus = Bus();
        bus.WriteCru(0, value: true);
        for (ushort bit = 1; bit <= 14; bit++) { bus.WriteCru(bit, value: true); }
        bus.Psi.Advance(Tms9901.ClocksPerDecrement);
        Read(bus, 0x8300);
        bus.ReadCru(1).Should().BeFalse("A10-A14 select bit 0, and the read register holds");
        bus.ReadCru(2).Should().BeFalse();
        Read(bus, 0x8320);
        bus.Psi.Advance(Tms9901.ClocksPerDecrement);
        bus.Psi.IsClockMode.Should().BeTrue();
        bus.ReadCru(1).Should().BeTrue("A10-A14 select bit 16, and the clock counted from >3FFE to >3FFD");
        bus.ReadCru(2).Should().BeFalse();
    }

    /// <summary>
    ///  Run by the processor: a <c>MOVB</c> to the VDP's address port reads before it writes [3 B.1.2.1], both cycles
    ///  starting the wait-state generator [8, sheet 2], so it takes 2 × <see cref="Ti99Bus.MultiplexedWaitClocks"/>
    ///  more than the same <c>MOVB</c> to the scratchpad [1 §3.6].
    /// </summary>
    [TestMethod]
    public void ProcessorChargesTheWaitStates()
    {
        // At >0000: the RESET vector (WP >8300, PC >0004), then LI R0,>4000; MOVB R0,@>8C02; MOVB R0,@>8320.
        ushort[] program = [0x8300, 0x0004, 0x0200, 0x4000, 0xD800, 0x8C02, 0xD800, 0x8320];
        byte[] rom = new byte[Ti99Bus.RomSize];
        for (int i = 0; i < program.Length; i++)
        {
            rom[2 * i] = (byte)(program[i] >> 8);
            rom[(2 * i) + 1] = (byte)program[i];
        }

        Ti99Bus bus = new(rom, new Tms9918(Tms9918Model.Tms9918A), new Sn76489(), new Tms9901(), []);
        Tms9900Processor<Ti99Bus> processor = new(bus);
        processor.Step();
        processor.Step();

        ulong before = processor.Clocks;
        processor.Step();
        ulong toVideo = processor.Clocks - before;
        before = processor.Clocks;
        processor.Step();
        ulong toScratchpad = processor.Clocks - before;

        (toVideo - toScratchpad).Should().Be(2 * Ti99Bus.MultiplexedWaitClocks);
        bus.Ram[0x20].Should().Be(0x40);
    }

    /// <summary>
    ///  GROM address and data reads and writes allocate zero managed bytes whether <see cref="Ti99Bus.Groms"/> is
    ///  assigned an array or a non-array <see cref="IReadOnlyList{T}"/>.
    /// </summary>
    [TestMethod]
    public void GromAccessesAllocateNothingAcrossArrayAndList()
    {
        Tmc0430 grom0 = Grom(0);
        Tmc0430 grom1 = Grom(1);
        Ti99Bus bus = Bus(grom0, grom1);

        void AccessGroms()
        {
            _ = bus.Write(0x9C02, Tms9900BusAccess.None, 0x2000);
            _ = bus.Write(0x9C02, Tms9900BusAccess.None, 0x1000);
            _ = bus.Write(0x9800, Tms9900BusAccess.None, 0x0000);
            _ = bus.Read(0x9800, Tms9900BusAccess.None, out _);
            _ = bus.Read(0x9802, Tms9900BusAccess.None, out _);
            _ = bus.Read(0x9802, Tms9900BusAccess.None, out _);
        }

        AccessGroms();
        Allocations.During(AccessGroms).Should().Be(0);

        List<Tmc0430> list = [grom0];
        bus.Groms = list;
        Write(bus, 0x9C02, 0x2000);
        Write(bus, 0x9C02, 0x1000);
        Read(bus, 0x9800).Value.Should().Be(0xFFFF, "GROM 1 is not on the bus");

        bus.Groms = [.. list, grom1];
        Write(bus, 0x9C02, 0x2000);
        Write(bus, 0x9C02, 0x1000);
        Read(bus, 0x9800).Value.Should().Be((ushort)(((0x10 + 0x40) << 8) | 0xFF));

        AccessGroms();
        Allocations.During(AccessGroms).Should().Be(0);
    }
}
