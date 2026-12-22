// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh 128K's and 512K's serial ports: their lines on the serial controller, and Apple's ROM's serial driver
///  sending and receiving through them, run by a program in a disk's boot blocks.
/// </summary>
[TestClass]
public class MacSerialPortsTests
{
    private const uint ReadControlB = 0x9F_FFF8;
    private const uint ReadControlA = 0x9F_FFFA;
    private const uint WriteControlB = 0xBF_FFF9;
    private const uint WriteControlA = 0xBF_FFFB;
    private const uint WriteDataB = 0xBF_FFFD;
    private const uint ViaPortA = 0xEF_FFFE;

    /// <summary>
    ///  Port A is the modem port and B the printer port. A ready device leaves CTS off, and one that isn't asserts it;
    ///  DCD is the mouse's either way.
    /// </summary>
    [TestMethod]
    public void HandshakeIsNotInverted()
    {
        ClassicMacBus bus = new(new byte[MacModel.Mac128K.RomSize], MacModel.Mac128K.RamSize);
        bus.ModemPort.Device.Id.Should().Be("serialA");
        bus.PrinterPort.Device.Id.Should().Be("serialB");
        const int Lines = Scc8530.CarrierDetect | Scc8530.ClearToSend;
        int carrier = Read(bus, ReadControlA) & Lines;
        carrier.Should().Be(Scc8530.CarrierDetect);

        bus.ModemPort.FarEndReady = false;
        (Read(bus, ReadControlA) & Lines).Should().Be(Lines);
        (Read(bus, ReadControlB) & Lines).Should().Be(Scc8530.CarrierDetect, "the printer port's device is ready");
        bus.PrinterPort.FarEndReady = false;
        bus.ModemPort.FarEndReady = true;
        (Read(bus, ReadControlA) & Lines).Should().Be(Scc8530.CarrierDetect);
        (Read(bus, ReadControlB) & Lines).Should().Be(Lines);

        bus.Mouse.Move(right: 1, down: 0);
        bus.RunTo(1);
        bus.RunTo(MacMouse.StepClocks);
        (Read(bus, ReadControlA) & Lines).Should().Be(0, "the mouse has moved X1");
    }

    /// <summary>
    ///  Either channel's W/REQ output pulls the VIA's PA7 low while it requests a character: on receive while the
    ///  receiver holds one, and on transmit while the buffer is empty. A port sends only while RTS is on.
    /// </summary>
    [TestMethod]
    public void RequestsPullPa7Low()
    {
        ClassicMacBus bus = new(new byte[MacModel.Mac128K.RomSize], MacModel.Mac128K.RamSize);
        (Read(bus, ViaPortA) & 0x80).Should().Be(0x80);
        WriteRegister(bus, WriteControlA, register: 3, value: 0xC1);
        WriteRegister(bus, WriteControlA, register: 1, value: 0xA0);
        bus.ModemPort.Sender.Send("a"u8);
        bus.RunTo(100);
        (Read(bus, ViaPortA) & 0x80).Should().Be(0x80, "a wait isn't a request");
        WriteRegister(bus, WriteControlA, register: 1, value: 0xE0);
        (Read(bus, ViaPortA) & 0x80).Should().Be(0);
        bus.Peek(ViaPortA).Should().Be((byte)(Read(bus, ViaPortA)));
        Read(bus, ReadControlA + 4).Should().Be((byte)'a');
        (Read(bus, ViaPortA) & 0x80).Should().Be(0x80);

        // The printer port, at a character's time long enough to hold a second in the buffer.
        foreach ((int register, byte value) in (ReadOnlySpan<(int, byte)>)
            [(4, 0x4C), (11, 0x50), (12, 10), (13, 0), (14, 0x01), (5, 0x6A)])
        {
            WriteRegister(bus, WriteControlB, register, value);
        }

        WriteRegister(bus, WriteControlB, register: 1, value: 0xC0);
        (Read(bus, ViaPortA) & 0x80).Should().Be(0);
        ClassicMacBusTests.WriteByte(bus, WriteDataB, (byte)'b');
        (Read(bus, ViaPortA) & 0x80).Should().Be(0, "it moved to the shift register");
        ClassicMacBusTests.WriteByte(bus, WriteDataB, (byte)'c');
        (Read(bus, ViaPortA) & 0x80).Should().Be(0x80);
        bus.RunTo(MacintoshMachine.ClocksPerSecond / 500);
        (Read(bus, ViaPortA) & 0x80).Should().Be(0);
        bus.RunTo(MacintoshMachine.ClocksPerSecond / 100);
        bus.PrinterPort.Device.Held.ToArray().Should().Equal("bc"u8.ToArray());

        // With RTS off, the port's line driver is off, too.
        WriteRegister(bus, WriteControlB, register: 5, value: 0x68);
        ClassicMacBusTests.WriteByte(bus, WriteDataB, (byte)'d');
        bus.RunTo(MacintoshMachine.ClocksPerSecond / 50);
        bus.PrinterPort.Device.Held.ToArray().Should().Equal("bc"u8.ToArray());

        // With auto enables, and CTS on, the controller keeps RTS on until what it holds is sent.
        bus.PrinterPort.FarEndReady = false;
        WriteRegister(bus, WriteControlB, register: 3, value: 0x20);
        WriteRegister(bus, WriteControlB, register: 5, value: 0x6A);
        ClassicMacBusTests.WriteByte(bus, WriteDataB, (byte)'e');
        ClassicMacBusTests.WriteByte(bus, WriteDataB, (byte)'f');
        WriteRegister(bus, WriteControlB, register: 5, value: 0x68);
        bus.PrinterPort.RequestToSend.Should().BeTrue();
        bus.RunTo(3 * MacintoshMachine.ClocksPerSecond / 100);
        bus.PrinterPort.Device.Held.ToArray().Should().Equal("bcef"u8.ToArray());
        bus.PrinterPort.RequestToSend.Should().BeFalse();

        // With nothing to send, it goes off at once, and with auto enables off then, even while a character is sent.
        WriteRegister(bus, WriteControlB, register: 5, value: 0x6A);
        WriteRegister(bus, WriteControlB, register: 5, value: 0x68);
        bus.PrinterPort.RequestToSend.Should().BeFalse();
        WriteRegister(bus, WriteControlB, register: 3, value: 0);
        WriteRegister(bus, WriteControlB, register: 5, value: 0x6A);
        ClassicMacBusTests.WriteByte(bus, WriteDataB, (byte)'g');
        WriteRegister(bus, WriteControlB, register: 5, value: 0x68);
        bus.PrinterPort.RequestToSend.Should().BeFalse();
        WriteRegister(bus, WriteControlB, register: 3, value: 0x20);
        bus.PrinterPort.RequestToSend.Should().BeFalse("the bit was cleared without auto enables");

        // In the synchronous modes RTS follows the bit.
        WriteRegister(bus, WriteControlB, register: 5, value: 0x6A);
        WriteRegister(bus, WriteControlB, register: 5, value: 0x68);
        bus.PrinterPort.RequestToSend.Should().BeTrue();
        WriteRegister(bus, WriteControlB, register: 4, value: 0x40);
        bus.PrinterPort.RequestToSend.Should().BeFalse();
    }

    /// <summary>
    ///  The ROM's serial driver sends a program's text at its 9600 baud setting, reads what the host sends, and
    ///  with its CTS handshake on holds its output while the far end isn't ready.
    /// </summary>
    /// <param name="isPrinter">Whether it is the printer port, else the modem port.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void RomsDriverUsesThePorts(bool isPrinter)
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.Mac128K);
        machine.Bus.Drives.Internal.Insert(BootDisk(isPrinter));
        SccSerialPort port = isPrinter ? machine.Bus.PrinterPort : machine.Bus.ModemPort;
        SccSerialPort other = isPrinter ? machine.Bus.ModemPort : machine.Bus.PrinterPort;
        machine.RunTo(8 * MacintoshMachine.ClocksPerSecond);
        Held(port).Should().Be("HELLO");

        // 9,562.5 baud: 10 bits of 32 * 12 of the 3.672 MHz clock's.
        port.CyclesPerCharacter.Should().Be(8192);
        port.Sender.Send("ab"u8);
        RunFor(machine, milliseconds: 100);
        Held(port).Should().Be("HELLObc", "the program adds 1 to each character");

        // The ROM compares the status with the last interrupt's, which starts as $FF, so it takes the first change for
        // the end of a break. The mouse's are those: X1 is on the modem port's channel, Y1 on the printer's.
        machine.Bus.Mouse.Move(right: 1, down: 1);
        RunFor(machine, milliseconds: 10);
        port.FarEndReady = false;
        port.Sender.Send("x"u8);
        RunFor(machine, milliseconds: 100);
        port.Sender.Pending.Should().Be(0);
        Held(port).Should().Be("HELLObc", "the driver holds its output");
        port.FarEndReady = true;
        RunFor(machine, milliseconds: 100);
        Held(port).Should().Be("HELLObcy");
        Held(other).Should().BeEmpty();
    }

    // A disk whose boot blocks, which the ROM reads and jumps into at 2, open the port's drivers, set them to 9600 baud
    // with 8 data bits and a stop bit (SerReset) and to the CTS handshake (SerHShake), and answer each character.
    private static DiskCopyImage BootDisk(bool isPrinter)
    {
        (int input, int output) = isPrinter ? (-8, -9) : (-6, -7);
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource($"""
                    .cpu M68000
                    .org 0
                    .dbyt $4C4B
                    LEA [Block,PC],A0
                    LEA [OutName,PC],A1
                    MOVE.L A1,[$12,A0]
                    .dbyt $A000              ; _Open
                    LEA [InName,PC],A1
                    MOVE.L A1,[$12,A0]
                    .dbyt $A000
                    MOVE.W #{output & 0xFFFF},[$18,A0]
                    MOVE.W #8,[$1A,A0]
                    MOVE.W #$6C0A,[$1C,A0]
                    .dbyt $A004              ; _Control
                    MOVE.W #10,[$1A,A0]
                    MOVE.L #$00010000,[$1C,A0]
                    CLR.L [$20,A0]
                    .dbyt $A004
                    LEA [Text,PC],A1
                    MOVE.L A1,[$20,A0]
                    MOVE.L #5,[$24,A0]
                    .dbyt $A003              ; _Write
                    LEA [Character,PC],A1
                    MOVE.L A1,[$20,A0]
                    MOVE.L #1,[$24,A0]
            Next:   MOVE.W #{input & 0xFFFF},[$18,A0]
                    .dbyt $A002              ; _Read
                    ADDQ.B #1,[A1]
                    MOVE.W #{output & 0xFFFF},[$18,A0]
                    .dbyt $A003
                    BRA Next
            OutName: .byte 5, ".{(isPrinter ? 'B' : 'A')}Out"
            InName: .byte 4, ".{(isPrinter ? 'B' : 'A')}In", 0
            Text:   .byte "HELLO", 0
            Character: .byte 0, 0
            Block:  .res 80
            """),
            new AssemblyOptions(M68000Isa.Name, 0, 1024));

        result.Diagnostics.Should().BeEmpty();
        byte[] data = new byte[DiskCopyImage.SectorsPerSide * DiskCopyImage.SectorSize];
        result.Sections[0].Bytes.Span.CopyTo(data);
        return DiskCopyImage.Create("Serial", data, [], formatByte: 0x02);
    }

    private static string Held(SccSerialPort port) => System.Text.Encoding.ASCII.GetString(port.Device.Held.ToArray());

    private static void RunFor(MacintoshMachine machine, int milliseconds) =>
        machine.Run((ulong)milliseconds * MacintoshMachine.ClocksPerSecond / 1000);

    private static byte Read(ClassicMacBus bus, uint address)
    {
        M68000BusAccess access = M68000BusAccess.ForByte(M68000FunctionCode.SupervisorData, address);
        bus.Read(address & ~1u, access, out ushort value);
        return (byte)((address & 1) == 0 ? value >> 8 : value);
    }

    private static void WriteRegister(ClassicMacBus bus, uint control, int register, byte value)
    {
        ClassicMacBusTests.WriteByte(bus, control, (byte)register);
        ClassicMacBusTests.WriteByte(bus, control, value);
    }
}
