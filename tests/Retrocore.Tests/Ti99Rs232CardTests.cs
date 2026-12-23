// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  TI's RS232 card (<see cref="Ti99Rs232Card"/>): its DSR ROM and parallel port, its CRU bits at <c>&gt;1300</c>
///  with the 9902s at <c>&gt;1340</c> and <c>&gt;1380</c>, and INTA [4 §5], with a made-up DSR ROM as no dumps are in
///  the repository.
/// </summary>
[TestClass]
public class Ti99Rs232CardTests
{
    // The card's first CRU bit address (>1300 / 2), and its 9902s' (>1340 / 2, >1380 / 2).
    private const ushort Bit = Ti99Rs232Card.FirstCruBase >> 1;
    private const ushort FirstUart = (Ti99Rs232Card.FirstCruBase + 0x40) >> 1;
    private const ushort SecondUart = (Ti99Rs232Card.FirstCruBase + 0x80) >> 1;

    private static byte[] Rom()
    {
        byte[] rom = new byte[Ti99Rs232Card.DsrRomSize];
        for (int i = 0; i < rom.Length; i++)
        {
            rom[i] = (byte)(i * 5);
        }

        rom[0] = 0xAA;
        return rom;
    }

    // LDCR: writes count bits of value, least significant first, from the first bit address.
    private static void Ldcr(Ti99PeripheralCard card, ushort first, int value, int count)
    {
        for (int bit = 0; bit < count; bit++)
        {
            card.WriteCru((ushort)(first + bit), ((value >> bit) & 1) != 0);
        }
    }

    // STCR: reads count bits from the first bit address into a value, least significant first.
    private static int Stcr(Ti99PeripheralCard card, ushort first, int count)
    {
        int value = 0;
        for (int bit = 0; bit < count; bit++)
        {
            value |= card.ReadCru((ushort)(first + bit)) == true ? 1 << bit : 0;
        }

        return value;
    }

    // A 9902 reset and set up for 8 data bits, one stop bit and no parity, at a rate count of 1.
    private static void SetUp(Ti99PeripheralCard card, ushort uart)
    {
        card.WriteCru((ushort)(uart + 31), value: true);
        Ldcr(card, uart, 0x83, 8);
        Ldcr(card, uart, 0x80, 8);
        Ldcr(card, uart, 0x001, 12);
    }

    /// <summary>
    ///  The 4 KB DSR ROM answers <c>&gt;4000</c>-<c>&gt;4FFF</c> while bit 0 is set, and the parallel port the upper
    ///  half: a write latches its data, which reads back while it is an output, and an input with nothing on it reads
    ///  <c>&gt;FF</c> [4 §5.8-5.9].
    /// </summary>
    [TestMethod]
    public void TheRomAndTheParallelPort()
    {
        Ti99Rs232Card card = new(Rom());
        card.ReadMemory(0x4000).Should().BeNull("the DSR ROM is off");
        card.WriteCru(Bit, value: true);
        card.ReadMemory(0x4000).Should().Be(0xAA);
        card.ReadMemory(0x4FFF).Should().Be(Rom()[0xFFF]);
        card.KindAt(0x4FFF).Should().Be(MemoryKind.Rom);
        card.KindAt(0x5000).Should().Be(MemoryKind.Io);

        card.WriteMemory(0x5000, 0x3C);
        card.ParallelData.Should().Be(0x3C);
        card.ReadMemory(0x5FFF).Should().Be(0x3C, "the port answers any address in the upper half");
        card.WriteCru(Bit + 1, value: true);
        card.IsParallelInput.Should().BeTrue();
        card.ReadCru(Bit + 1).Should().BeTrue("the direction's sense");
        card.ReadMemory(0x5000).Should().Be(0xFF);
        card.WriteMemory(0x5000, 0x5A);
        card.ParallelData.Should().Be(0x5A, "a write latches whatever the direction");
        card.WriteCru(Bit + 1, value: false);
        card.ReadMemory(0x5000).Should().Be(0x5A, "the latch drives the port again as an output");

        card.WriteCru(Bit, value: false);
        card.ReadMemory(0x5000).Should().BeNull();
        card.WriteMemory(0x5000, 0x11);
        card.ParallelData.Should().Be(0x5A, "the port isn't there while the DSR is off");
        Action wrong = () => _ = new Ti99Rs232Card(new byte[0x2000]);
        wrong.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The card's own output bits read back as their senses: the flag (4), the CTS outputs (5, 6) and the LED (7)
    ///  [4 §5.10.4, §5.12].
    /// </summary>
    [TestMethod]
    public void TheCardsBitsReadBack()
    {
        Ti99Rs232Card card = new(Rom());
        foreach (int bit in new[] { 4, 5, 6, 7 })
        {
            card.ReadCru((ushort)(Bit + bit)).Should().BeFalse();
            card.WriteCru((ushort)(Bit + bit), value: true);
            card.ReadCru((ushort)(Bit + bit)).Should().BeTrue();
        }

        card.IsLedOn.Should().BeTrue();
        card.ReadCru(Bit + 0).Should().BeFalse("input bit 0 is spare, grounded");
        card.ReadCru(Bit + 2).Should().BeTrue("HANDSHAKE IN is open");
        card.ReadCru(Bit + 3).Should().BeTrue("so is the spare input");
        card.ReadCru(Bit + 8).Should().BeNull("the model answers the card's own bits at 0-7 only");
        card.ReadCru(Bit + 0x1F).Should().BeNull();
        card.ReadCru(Bit + 0x7F).Should().BeNull("the model answers nothing at the block's last bit");
        card.ReadCru(Bit + 0x80).Should().BeNull("the next block is another card's");
    }

    /// <summary>
    ///  Each 9902 answers its own 32 bits: one set up and given a character sends it to its port's device, and the
    ///  other keeps its load flags; characters from the far end reach the receiver, and either 9902's INT is INTA
    ///  [4 §5.10.1, §5.11].
    /// </summary>
    [TestMethod]
    public void TheUartsAnswerTheirBits()
    {
        Ti99Rs232Card card = new(Rom());
        SetUp(card, SecondUart);
        card.ReadCru(SecondUart + 30).Should().BeFalse("the second 9902's load flags are clear");
        card.ReadCru(FirstUart + 30).Should().BeTrue("the first 9902 is untouched");

        List<byte> sent = [];
        Ti99SerialPort port = card.Ports[1];
        port.Transmitted = sent.Add;
        card.WriteCru(SecondUart + 16, value: true);
        Ldcr(card, SecondUart, 'T', 8);
        card.Advance(10 * 2 * 3);
        sent.Should().Equal((byte)'T');
        port.Device.Held.ToArray().Should().Equal((byte)'T');
        card.Ports[0].Device.Held.ToArray().Should().BeEmpty();

        card.Interrupt.Should().BeFalse();
        card.WriteCru(SecondUart + 18, value: true);
        port.Sender.Send("OK"u8);
        card.Advance(1);
        card.Interrupt.Should().BeTrue("the receiver's interrupt is INTA");
        Stcr(card, SecondUart, 8).Should().Be('O');
        port.Sender.Pending.Should().Be(1, "the next character waits for the buffer to be read");

        card.Advance(port.CyclesPerCharacter * 4L);
        Stcr(card, SecondUart, 8).Should().Be('O', "RBRL is still set");
        card.WriteCru(SecondUart + 18, value: true);
        card.Advance(1);
        Stcr(card, SecondUart, 8).Should().Be('K');
        port.Sender.Pending.Should().Be(0);
    }

    /// <summary>
    ///  INTA reaches the console as EXTINT, the 9901's INT1 [3 A.5] [4 §3.3, §5.11].
    /// </summary>
    [TestMethod]
    public void IntaIsTheConsolesExternalInterrupt()
    {
        Ti99Console console = new(Ti99ConsoleTests.Rom(), []);
        Ti99Rs232Card card = new(Rom());
        console.Bus.IoPort = new Ti99ExpansionBox(card);
        console.Bus.Psi.WriteBit(1, value: true);
        SetUp(card, FirstUart);
        card.WriteCru(FirstUart + 19, value: true);
        console.Step();
        console.ExternalInterrupt.Should().BeTrue("XBRE with XBIENB interrupts");
        console.Bus.Psi.InterruptLevel.Should().Be(1);

        card.WriteCru(FirstUart + 19, value: false);
        console.Step();
        console.ExternalInterrupt.Should().BeFalse();
    }

    /// <summary>
    ///  Attaching a box brings its INTA to EXTINT at once and its RS232 ports to the devices, and taking it off clears
    ///  EXTINT and takes the ports away [4 §3.3].
    /// </summary>
    [TestMethod]
    public void AttachingTheBoxBringsItsInta()
    {
        Ti99Machine machine = new(
            new Ti99Roms(new byte[Ti99Bus.RomSize], new byte[Ti99Roms.ConsoleGroms * Tmc0430.Size]));

        Ti99Rs232Card card = new(Rom());
        SetUp(card, FirstUart);
        card.WriteCru(FirstUart + 19, value: true);
        card.Interrupt.Should().BeTrue();
        machine.Attach(new Ti99ExpansionBox(card));
        machine.Console.ExternalInterrupt.Should().BeTrue();
        machine.Rs232Cards.Should().Equal(card);
        machine.Devices.Select(device => device.Id).Should().Equal("cs1", "cs2", "rs232-1", "rs232-2");
        machine.Attach(box: null);
        machine.Console.ExternalInterrupt.Should().BeFalse();
        machine.Rs232Cards.Should().BeEmpty();
        machine.Devices.Select(device => device.Id).Should().Equal("cs1", "cs2");
    }

    /// <summary>
    ///  Power-on, the console's only reset, clears the card's output bits, as RESET clears their latch (sheet 1, U12),
    ///  and resets both 9902s with DSCH clear [4 §5.10.1].
    /// </summary>
    [TestMethod]
    public void PowerOnResetsTheCard()
    {
        Ti99Rs232Card card = new(Rom(), second: true);
        card.CruBase.Should().Be(Ti99Rs232Card.SecondCruBase);
        card.Ports.Select(port => port.Device.Id).Should().Equal("rs232-3", "rs232-4");
        ushort bit = Ti99Rs232Card.SecondCruBase >> 1;
        ushort first = (Ti99Rs232Card.SecondCruBase + 0x40) >> 1;
        ushort second = (Ti99Rs232Card.SecondCruBase + 0x80) >> 1;
        card.ReadCru((ushort)(first + 29)).Should().BeFalse("DSCH starts clear");
        SetUp(card, first);
        SetUp(card, second);
        for (int output = 0; output < 8; output++)
        {
            card.WriteCru((ushort)(bit + output), value: true);
        }

        card.WriteMemory(0x5000, 0x77);
        card.ParallelData.Should().Be(0x77);
        card.PowerOn();
        card.ParallelData.Should().Be(0, "power-on clears the parallel port's latch");
        card.IsDsrSelected.Should().BeFalse();
        card.IsParallelInput.Should().BeFalse();
        card.ParallelStrobe.Should().BeFalse();
        card.ParallelSpare.Should().BeFalse();
        card.IsLedOn.Should().BeFalse();
        foreach (int output in new[] { 4, 5, 6 })
        {
            card.ReadCru((ushort)(bit + output)).Should().BeFalse();
        }

        card.ReadCru((ushort)(first + 30)).Should().BeTrue("RESET sets the load flags");
        card.ReadCru((ushort)(second + 30)).Should().BeTrue();
        card.ReadCru((ushort)(second + 29)).Should().BeFalse();
    }

    /// <summary>
    ///  A port's character time is the 9902's at its receive rate, in processor clocks, the 9902's φ.
    /// </summary>
    [TestMethod]
    public void APortsCharacterTimeIsTheUarts()
    {
        Ti99Rs232Card card = new(Rom());
        SetUp(card, FirstUart);
        Tms9902 uart = card.Ports[0].Uart;
        card.Ports[0].CyclesPerCharacter.Should().Be((int)uart.ClocksPerCharacter);
        uart.ClocksPerCharacter.Should().Be(10L * 2 * 3);
    }
}
