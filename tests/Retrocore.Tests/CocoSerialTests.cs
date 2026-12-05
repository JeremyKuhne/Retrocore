// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6809;
using Retrocore.Debug;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coco;
using System.Text.Json.Nodes;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The Color Computer's serial I/O port, bit by bit on PIA 1, and the RS-232 Pak's 6551.
/// </summary>
[TestClass]
public class CocoSerialTests
{
    // Where the test programs run, and where they store what they read.
    private const ushort ProgramOrigin = 0x3000;
    private const ushort Buffer = 0x3100;

    /// <summary>
    ///  <c>PRINT #-2</c> sends to the serial printer at the rate in <c>LPTBTD</c>: 600 baud from power on, or 1200 with
    ///  41 poked into it. Each bit of the character lasts a bit time, as a printer at that rate reads it. Color BASIC
    ///  1.0 sends seven data bits and later versions eight.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="color">Color BASIC's version, for a CoCo 1 or 2.</param>
    /// <param name="extended">Extended Color BASIC's version, or 0.</param>
    /// <param name="baud">The rate: 600 as BASIC starts, or 1200.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco1, 10, 0, 600, DisplayName = "Color BASIC 1.0 at 600 baud")]
    [DataRow(CocoModel.Coco2, 12, 11, 600, DisplayName = "Extended Color BASIC at 600 baud")]
    [DataRow(CocoModel.Coco2, 12, 11, 1200, DisplayName = "Extended Color BASIC at 1200 baud")]
    [DataRow(CocoModel.Coco3, 0, 0, 600, DisplayName = "Super Extended Color BASIC at 600 baud")]
    [DataRow(CocoModel.Coco3, 0, 0, 1200, DisplayName = "Super Extended Color BASIC at 1200 baud")]
    public void PrintGoesToThePrinterAtItsBaudRate(CocoModel model, int color, int extended, int baud)
    {
        CocoMachine machine = Boot(model, color, extended);
        CocoSerialPort port = machine.Bus.SerialPort;
        port.BaudRate = baud;
        List<byte> sent = [];
        port.Transmitted = sent.Add;
        if (baud == 1200) { CocoMachineTests.Type(machine, "POKE 149,0:POKE 150,41\r"); }

        string command = "PRINT #-2,\"UU\"\r";
        foreach (char character in command) { machine.Bus.Keyboard.Type((byte)character); }

        // Each edge PA1 makes while the line prints.
        List<ulong> edges = [];
        bool level = true;
        ulong end = machine.Bus.TimeUnits + (ulong)(3 * CocoTiming.TimeRate.Hertz);
        while (machine.Bus.TimeUnits < end)
        {
            machine.StepCycle();
            bool output = (machine.Bus.Pia1.PortAOutput & 0x02) != 0;
            if (output != level)
            {
                level = output;
                edges.Add(machine.Bus.TimeUnits);
            }
        }

        // Color BASIC 1.0 sends seven data bits, so a receiver of eight takes its stop bit as bit 7.
        byte[] expected = [.. "UU\r"u8.ToArray().Select(value => (byte)(color == 10 ? value | 0x80 : value))];
        sent.Should().Equal(expected);
        port.Device.Held.ToArray().Should().Equal(sent);
        port.FramingErrors.Should().Be(0);

        // A "U" ($55) changes at every bit from its start bit to its last data bit: nine edges a bit time apart.
        double bit = CocoTiming.TimeRate.Hertz / baud;
        List<double> widths = [];
        for (int index = 1; index < edges.Count; index++)
        {
            double width = edges[index] - edges[index - 1];
            if (width < 1.5 * bit) { widths.Add(width); }
        }

        widths.Count.Should().BeGreaterThanOrEqualTo(16);
        widths.Average().Should().BeApproximately(bit, bit * 0.03, "BASIC times each bit for the baud rate");
        widths.Min().Should().BeGreaterThan(bit * 0.9);
        widths.Max().Should().BeLessThan(bit * 1.1);
    }

    /// <summary>
    ///  A line's cable carries characters to PB0 at the port's baud rate, and a short 6809 loop that waits for each
    ///  start bit and samples the middle of each data bit reads them. On a CoCo 3 each start bit also raises the
    ///  GIME's serial interrupt.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="baud">The rate.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2, 600)]
    [DataRow(CocoModel.Coco2, 1200)]
    [DataRow(CocoModel.Coco3, 600)]
    [DataRow(CocoModel.Coco3, 1200)]
    public void LineInputReadsInA6809Loop(CocoModel model, int baud)
    {
        CocoMachine machine = Boot(model, 12, 11);
        CocoSerialPort port = machine.Bus.SerialPort;
        port.Cable = CocoSerialCable.Line;
        port.BaudRate = baud;
        port.Input.Should().BeTrue("a line idles at a mark");

        // The loop's own instructions take 34 cycles a bit, and 8 cycles a turn of the delay; the first sample waits a
        // bit and a half after the start bit is seen, less the 27 cycles from that read to the first sample's.
        double cyclesPerBit = CocoTiming.ClockHertz / baud;
        int turns = (int)Math.Round((cyclesPerBit - 34) / 8);
        int firstTurns = (int)Math.Round(((1.5 * cyclesPerBit) - 27) / 8);
        Load(machine, $"""
                    ORCC #$50
                    LDU #${Buffer:X4}
            Wait:   LDA $FF22               ; PB0, the serial input
                    LSRA
                    BCS Wait                ; idle at a mark
                    LDX #{firstTurns}
                    BSR Delay               ; to the middle of bit 0
                    LDB #8
            Bit:    LDA $FF22
                    LSRA
                    ROR Value               ; bits come low first
                    LDX #{turns}
                    BSR Delay
                    DECB
                    BNE Bit
                    LDA Value
                    STA ,U+
                    BRA Wait
            Delay:  LEAX -1,X
                    BNE Delay
                    RTS
            Value:  .byte 0
            """);

        if (machine.Bus.Gime is not null) { machine.Bus.Write(0xFF92, CocoGime.SerialInterrupt); }

        byte[] message = [.. "Hi!"u8, 0x00, 0xFF, 0xA5];
        CocoSerialPort line = port;
        line.CanReceive.Should().BeTrue();
        foreach (byte value in message) { line.Receive(value); }
        line.CanReceive.Should().BeFalse("the characters wait their turn on the line");

        machine.Run((ulong)(message.Length + 2) * (ulong)line.CyclesPerCharacter);
        line.CanReceive.Should().BeTrue();
        Received(machine, message.Length).Should().Equal(message);

        if (machine.Bus.Gime is { } coco3)
        {
            (coco3.PendingIrq & CocoGime.SerialInterrupt).Should().NotBe(0, "the start bits fell");
        }
    }

    /// <summary>
    ///  A printer's cable holds PB0 low, the printer ready, and drops what is sent to it.
    /// </summary>
    [TestMethod]
    public void PrinterCableReadsReady()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        CocoSerialPort port = machine.Bus.SerialPort;
        port.Cable.Should().Be(CocoSerialCable.Printer);
        port.CanReceive.Should().BeFalse();
        port.Receive(0x41);
        machine.Run(4000);
        port.Input.Should().BeFalse();
        (machine.Bus.Pia1.PortBInput & 0x01).Should().Be(0);

        // Nothing was kept to send once a line is connected.
        port.Cable = CocoSerialCable.Line;
        port.CanReceive.Should().BeTrue();
        machine.Run((ulong)port.CyclesPerCharacter);
        port.Input.Should().BeTrue();
    }

    /// <summary>
    ///  A 6809 program sends a message through the RS-232 Pak's ACIA, waiting on TDRE, and reads each character back
    ///  through a loopback, waiting on RDRF; the round trip takes the characters' time at the programmed rate.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="romPack">Whether a ROM pack that starts itself is in the cartridge slot too.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2, false)]
    [DataRow(CocoModel.Coco3, false)]
    [DataRow(CocoModel.Coco2, true)]
    public void Rs232PakRoundTrip(CocoModel model, bool romPack)
    {
        CocoMachine machine = Boot(model, 12, 11);
        CocoRs232Pak pak = new();
        machine.Bus.Rs232Pak = pak;
        machine.Devices.Should().Contain(pak.Device);
        List<byte> sent = [];
        pak.Transmitted = value =>
        {
            sent.Add(value);
            pak.Receive(value);
        };

        byte[] message = "CoCo RS-232"u8.ToArray();
        for (int index = 0; index < message.Length; index++)
        {
            machine.Bus.Write((ushort)(0x3200 + index), message[index]);
        }

        // 1200 baud, 8 data bits, 1 stop bit; DTR on, no receive interrupt, the transmitter on.
        Load(machine, $"""
                    ORCC #$50
                    LDA #$18
                    STA $FF6B
                    LDA #$0B
                    STA $FF6A
                    LDX #$3200
                    LDU #${Buffer:X4}
                    LDB #{message.Length}
            Send:   LDA $FF69
                    BITA #$10               ; TDRE
                    BEQ Send
                    LDA ,X+
                    STA $FF68
            Take:   LDA $FF69
                    BITA #$08               ; RDRF
                    BEQ Take
                    LDA $FF68
                    STA ,U+
                    DECB
                    BNE Send
                    INC $3300               ; done
            Done:   BRA Done
            """);

        machine.Bus.Write(0x3300, 0);
        if (romPack) { machine.Bus.Cartridge = new([0x12], autostart: true); }
        ulong start = machine.Bus.TimeUnits;
        double character = 10 / 1200.0;
        ulong limit = start + (ulong)(2 * message.Length * character * CocoTiming.TimeRate.Hertz);
        while (machine.Bus.Peek(0x3300) == 0 && machine.Bus.TimeUnits < limit) { machine.StepCycle(); }

        // Each character waits for the last to come back, so the time is the characters' time on the line, and a
        // little more for the loop.
        double seconds = (machine.Bus.TimeUnits - start) / CocoTiming.TimeRate.Hertz;
        seconds.Should().BeInRange(message.Length * character, message.Length * character * 1.05);
        sent.Should().Equal(message);
        Received(machine, message.Length).Should().Equal(message);
        pak.Device.Held.ToArray().Should().Equal(message);
    }

    /// <summary>
    ///  The pak's pull-up holds CART high and its interrupt pulls it low: PIA 1's CB1 flags it on the falling edge the
    ///  pak's ROM sets, and on a CoCo 3 the GIME's cartridge interrupt is raised. Reading the status lets it go.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void Rs232PakInterruptsOnCart(CocoModel model)
    {
        CocoRs232Pak pak = new();
        CocoMachine machine = Boot(model, 12, 11, pak);
        machine.Bus.Pia1.CB1.Should().BeTrue("the pak's pull-up holds CART high");
        machine.Bus.Write(0xFF23, 0x34);
        machine.Bus.Read(0xFF22);
        if (machine.Bus.Gime is not null) { machine.Bus.Write(0xFF92, CocoGime.CartridgeInterrupt); }

        machine.Bus.Write(0xFF6B, 0x18);
        machine.Bus.Write(0xFF6A, 0x09);
        machine.Bus.Read(0xFF69).Should().Be(Acia6551.TransmitEmpty);
        (machine.Bus.Pia1.ControlB & 0x80).Should().Be(0);

        pak.Receive(0x41);
        machine.Run(4);
        machine.Bus.Pia1.CB1.Should().BeFalse("the ACIA's IRQ pulls CART low");
        (machine.Bus.Pia1.ControlB & 0x80).Should().NotBe(0, "CART fell");
        if (machine.Bus.Gime is { } gime) { (gime.PendingIrq & CocoGime.CartridgeInterrupt).Should().NotBe(0); }

        (machine.Bus.Read(0xFF69) & Acia6551.InterruptRequest).Should().NotBe(0);
        machine.Bus.Read(0xFF68).Should().Be(0x41);
        machine.Run(4);
        pak.Acia.Interrupt.Should().BeFalse();
        machine.Bus.Pia1.CB1.Should().BeTrue("CART rose back");
    }

    /// <summary>
    ///  RESET while the pak interrupts lets CART rise after PIA 1 resets, on the falling edge it resets to, so CB1's
    ///  flag is clear and Color BASIC takes no FIRQ to a ROM pack that is not there.
    /// </summary>
    [TestMethod]
    public void ResetWhileThePakInterruptsSetsNoFlag()
    {
        CocoRs232Pak pak = new();
        CocoMachine machine = Boot(CocoModel.Coco2, 12, 11, pak);
        machine.Bus.Write(0xFF6B, 0x18);
        machine.Bus.Write(0xFF6A, 0x09);
        pak.Receive(0x41);
        machine.Run(4);
        machine.Bus.Pia1.CB1.Should().BeFalse();

        machine.Reset();
        machine.Run(4);
        machine.Bus.Pia1.CB1.Should().BeTrue();
        (machine.Bus.Pia1.ControlB & 0x80).Should().Be(0);
        machine.Run((ulong)(2 * CocoTiming.ClockHertz));
        CocoMachineTests.Screen(machine).Should().Contain("OK", "BASIC warm started rather than jumping to $C000");
    }

    /// <summary>
    ///  With the pack taken out, the pak drives CART from where the pack left it: an idle pak's pull-up holds it high,
    ///  and an interrupting one pulls it low, raising the GIME's cartridge interrupt on a CoCo 3 only then. Taken out
    ///  too, the pak leaves CART low.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="interrupting">Whether the pak interrupts as the pack comes out.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2, false)]
    [DataRow(CocoModel.Coco2, true)]
    [DataRow(CocoModel.Coco3, false)]
    [DataRow(CocoModel.Coco3, true)]
    public void PakDrivesCartOnceAPackIsTakenOut(CocoModel model, bool interrupting)
    {
        CocoMachine machine = model == CocoModel.Coco3
            ? CocoMachineTests.Create(model, 0, 0, 128)
            : CocoMachineTests.Create(model, 12, 11, 64);

        CocoRs232Pak pak = new();
        machine.Bus.Rs232Pak = pak;
        machine.Bus.Cartridge = new([0x12], autostart: true);
        machine.Bus.Write(0xFF6B, 0x18);
        machine.Bus.Write(0xFF6A, 0x09);
        if (interrupting) { pak.Receive(0x41); }

        // On a cycle where the pack leaves CART high, so that an interrupting pak's fall shows.
        for (int cycle = 0; cycle < 8 && machine.Bus.Pia1.CB1 != interrupting; cycle++) { machine.StepCycle(); }
        machine.Bus.Pia1.CB1.Should().Be(interrupting);
        if (machine.Bus.Gime is not null)
        {
            // The pack's own rises are acknowledged, so only the pak's fall can raise it again.
            machine.Bus.Write(0xFF92, 0);
            machine.Bus.Write(0xFF92, CocoGime.CartridgeInterrupt);
        }

        machine.Bus.Cartridge = null;
        machine.StepCycle();
        machine.Bus.Pia1.CB1.Should().Be(!interrupting);
        if (machine.Bus.Gime is { } coco3)
        {
            (coco3.PendingIrq & CocoGime.CartridgeInterrupt).Should().Be(
                interrupting ? CocoGime.CartridgeInterrupt : 0,
                interrupting ? "CART fell with the pak's interrupt" : "an idle pak's pull-up raises nothing");
        }

        // Taken out, the pak leaves CART low.
        machine.Bus.Rs232Pak = null;
        machine.StepCycle();
        machine.Bus.Pia1.CB1.Should().BeFalse();
    }

    /// <summary>
    ///  With no pak, taking a pack out leaves CART where the pack left it, as before there was a pak to drive it.
    /// </summary>
    [TestMethod]
    public void PackTakenOutWithNoPakLeavesCart()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        machine.Bus.Cartridge = new([0x12], autostart: true);
        for (int cycle = 0; cycle < 8 && !machine.Bus.Pia1.CB1; cycle++) { machine.StepCycle(); }
        machine.Bus.Pia1.CB1.Should().BeTrue();
        machine.Bus.Cartridge = null;
        machine.Run(4);
        machine.Bus.Pia1.CB1.Should().BeTrue();
    }

    /// <summary>
    ///  A pak fitted after a pack left CART high holds it there with its pull-up, so its first interrupt is a fall that
    ///  sets CB1's flag on the falling edge the pak's ROM sets.
    /// </summary>
    [TestMethod]
    public void PakFittedLaterSeesItsFirstInterrupt()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        machine.Bus.Cartridge = new([0x12], autostart: true);
        for (int cycle = 0; cycle < 8 && !machine.Bus.Pia1.CB1; cycle++) { machine.StepCycle(); }
        machine.Bus.Cartridge = null;
        machine.Bus.Write(0xFF23, 0x34);
        machine.Bus.Read(0xFF22);

        CocoRs232Pak pak = new();
        machine.Bus.Rs232Pak = pak;
        machine.StepCycle();
        machine.Bus.Pia1.CB1.Should().BeTrue();
        (machine.Bus.Pia1.ControlB & 0x80).Should().Be(0);
        machine.Bus.Write(0xFF6B, 0x18);
        machine.Bus.Write(0xFF6A, 0x09);
        pak.Receive(0x41);
        machine.StepCycle();
        (machine.Bus.Pia1.ControlB & 0x80).Should().NotBe(0, "CART fell");
    }

    /// <summary>
    ///  A pak fitted while Color BASIC runs lifts CART with its pull-up, a rise that sets CB1's flag on the rising edge
    ///  BASIC sets, as plugging in a cartridge would; that flag is what sends BASIC's FIRQ handler to <c>$C000</c>.
    /// </summary>
    [TestMethod]
    public void PakFittedWhileBasicRunsRaisesCart()
    {
        CocoMachine machine = Boot(CocoModel.Coco2, 12, 11);
        machine.Bus.Pia1.CB1.Should().BeFalse();
        (machine.Bus.Pia1.ControlB & 0x02).Should().NotBe(0, "BASIC sets CB1 for the rising edge");
        (machine.Bus.Pia1.ControlB & 0x80).Should().Be(0);
        machine.Bus.Rs232Pak = new();
        machine.StepCycle();
        machine.Bus.Pia1.CB1.Should().BeTrue();
        (machine.Bus.Pia1.ControlB & 0x80).Should().NotBe(0, "the rise set CB1's flag");
    }

    /// <summary>
    ///  The pak's registers decode at <c>$FF68-$FF6B</c> only, and only when it is fitted; the RESET button resets it.
    /// </summary>
    [TestMethod]
    public void Rs232PakDecodesItsRegisters()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        byte floating = machine.Bus.Peek(0xFF6B);
        machine.Bus.Rs232Pak = new();
        machine.Bus.Write(0xFF6B, 0x1E);
        machine.Bus.Peek(0xFF6B).Should().Be(0x1E);
        machine.Bus.Peek(0xFF6F).Should().Be(floating);
        machine.Bus.Area(0xFF68).Should().Be(CocoMemoryArea.Io);
        machine.Reset();
        machine.Bus.Peek(0xFF6B).Should().Be(0);
        machine.Bus.Rs232Pak = null;
        machine.Bus.Peek(0xFF6B).Should().Be(floating);
    }

    /// <summary>
    ///  The launch's serialCable, serialBaud and rs232Pak options set up the ports, which the hardware row and the
    ///  devices show; bad values are refused.
    /// </summary>
    [TestMethod]
    public void LaunchOptionsSetUpTheSerialPorts()
    {
        CocoDebugTarget target = CocoDebugTarget.Launch(new()
        {
            ["serialCable"] = "line",
            ["serialBaud"] = 1200,
            ["rs232Pak"] = true
        });

        CocoBus bus = target.Machine.Bus;
        bus.SerialPort.Cable.Should().Be(CocoSerialCable.Line);
        bus.SerialPort.BaudRate.Should().Be(1200);
        bus.Rs232Pak.Should().NotBeNull();
        HardwareRow serial = target.Hardware().Single(row => row.Id == "serial");
        serial.Value.Should().Be("Serial I/O to a line at 1200 baud, RS-232 Pak with its ROM");
        serial.Devices.Should().Equal("serial", "rs232");
        target.Devices.Select(device => device.Id).Should().Contain(["serial", "rs232"]);

        CocoDebugTarget plain = CocoDebugTarget.Launch([]);
        plain.Machine.Bus.SerialPort.Cable.Should().Be(CocoSerialCable.Printer);
        plain.Machine.Bus.SerialPort.BaudRate.Should().Be(600);
        plain.Machine.Bus.Rs232Pak.Should().BeNull();

        JsonObject modem = new() { ["serialCable"] = "modem" };
        JsonObject fast = new() { ["serialBaud"] = 20_000 };
        FluentActions.Invoking(() => CocoDebugTarget.Launch(modem)).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => CocoDebugTarget.Launch(fast)).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The pak's 4 KB ROM answers the whole cartridge window, repeating, but only when no ROM pack or disk controller
    ///  has the slot; without it the pak's ACIA still works and the window is empty.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void Rs232PakRomHasTheSlotWhenNothingElseDoes(CocoModel model)
    {
        // The CoCo 3 is looked at as it comes out of reset, with the cartridge's ROM in the upper 16 KB, before BASIC
        // moves to RAM.
        CocoMachine machine = model == CocoModel.Coco3
            ? CocoMachineTests.Create(model, 0, 0, 128)
            : Boot(model, 12, 11);

        byte floating = machine.Bus.Peek(0xC000);
        machine.Bus.Area(0xC000).Should().Be(CocoMemoryArea.None);

        // Without its ROM, the pak leaves the window empty.
        machine.Bus.Rs232Pak = new();
        machine.Bus.Peek(0xC000).Should().Be(floating);
        machine.Bus.Area(0xC000).Should().Be(CocoMemoryArea.None);

        byte[] rom = new byte[CocoRs232Pak.RomSize];
        for (int index = 0; index < rom.Length; index++) { rom[index] = (byte)(index * 7 + (index >> 8)); }
        CocoRs232Pak pak = new(rom);
        pak.Rom.Should().BeOfType<CocoCartridge>().Which.Autostart.Should().BeFalse();
        machine.Bus.Rs232Pak = pak;
        foreach (ushort address in (ushort[])[0xC000, 0xC123, 0xCFFF, 0xD000, 0xDABC, 0xE456, 0xFEFF])
        {
            machine.Bus.Peek(address).Should().Be(rom[address & 0x0FFF], $"${address:X4} repeats the ROM");
        }

        machine.Bus.Area(0xC000).Should().Be(CocoMemoryArea.Cartridge);

        // A disk controller has the slot before it, and a ROM pack before both.
        CocoDiskController disk = new(CocoTestRoms.DiskBasic());
        machine.Bus.DiskController = disk;
        machine.Bus.Peek(0xC000).Should().Be((byte)'D');
        machine.Bus.Peek(0xC001).Should().Be((byte)'K');
        machine.Bus.Cartridge = new([0x12, 0x34], autostart: false);
        machine.Bus.Peek(0xC001).Should().Be(0x34);
        machine.Bus.Cartridge = null;
        machine.Bus.DiskController = null;
        machine.Bus.Peek(0xC001).Should().Be(rom[1]);

        // Its ACIA is there as before.
        machine.Bus.Write(0xFF6B, 0x1E);
        machine.Bus.Peek(0xFF6B).Should().Be(0x1E);

        FluentActions.Invoking(() => new CocoRs232Pak(new byte[0x800])).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The pak's ROM, the dump when it is there and otherwise built from <c>Rs232Pak.asm</c>: <c>EXEC &amp;HC000</c>
    ///  brings up the Protocol Menu, as the manual says; BREAK starts the terminal at its defaults (300 baud, 8 bits,
    ///  no parity, half duplex), which sends what is typed through the ACIA and shows what comes back.
    /// </summary>
    [TestMethod]
    public void Rs232PakTerminalRunsFromItsRom()
    {
        CocoDebugTarget target = CocoDebugTarget.Launch(new()
        {
            ["model"] = "coco2",
            ["rs232Pak"] = true
        });

        CocoMachine machine = target.Machine;
        CocoRs232Pak pak = machine.Bus.Rs232Pak.Should().BeOfType<CocoRs232Pak>().Subject;
        pak.Rom.Should().BeOfType<CocoCartridge>().Which.Bytes.ToArray().Should().Equal(CocoTestRoms.Rs232Pak());
        target.Hardware().Single(row => row.Id == "serial").Value.Should().EndWith("RS-232 Pak with its ROM");
        target.Hardware().Single(row => row.Id == "cartridge").Value.Should().Be("RS-232 Pak's terminal ROM, 4 KB");

        // Beside a disk controller, Disk BASIC has the slot.
        CocoDebugTarget disk = CocoDebugTarget.Launch(new()
        {
            ["model"] = "coco2",
            ["rs232Pak"] = true,
            ["diskController"] = true
        });

        string diskSerial = disk.Hardware().Single(row => row.Id == "serial").Value;
        diskSerial.Should().EndWith("RS-232 Pak (its ROM not in the slot)");
        disk.Hardware().Single(row => row.Id == "cartridge").Value.Should().Be("disk controller");
        disk.Machine.Bus.Peek(0xC000).Should().Be((byte)'D');

        // It does not start itself: BASIC comes up.
        machine.Run((ulong)(3 * CocoTiming.ClockHertz));
        CocoMachineTests.Screen(machine).Should().Contain("OK").And.NotContain("PROGRAM PAK");

        CocoMachineTests.Type(machine, "EXEC &HC000\r");
        machine.Run((ulong)CocoTiming.ClockHertz);
        string menu = CocoMachineTests.Screen(machine);
        menu.Should().Contain("PROGRAM PAK").And.Contain("BAUD RATE: 300").And.Contain("WORD LENGTH: 8 BITS");

        List<byte> sent = [];
        pak.Transmitted = sent.Add;
        CocoMachineTests.Type(machine, "\u001b");
        machine.Run((ulong)CocoTiming.ClockHertz);
        pak.Acia.Peek(0xFF6B).Should().NotBe(0, "the terminal has set the ACIA's format and rate");

        CocoMachineTests.Type(machine, "HELLO");
        machine.Run((ulong)CocoTiming.ClockHertz);
        System.Text.Encoding.ASCII.GetString([.. sent.Select(value => (byte)(value & 0x7F))]).Should().Be("HELLO");

        foreach (byte value in "WORLD"u8)
        {
            ulong limit = machine.Processor.CycleCount + (ulong)CocoTiming.ClockHertz;
            while (!pak.CanReceive && machine.Processor.CycleCount < limit) { machine.Run(100); }
            pak.Receive(value);
            machine.Run((ulong)(50 * CocoTiming.CyclesPerMillisecond));
        }

        machine.Run((ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain("WORLD");
    }

    /// <summary>
    ///  A ROM directory without the pak's dump still fits its ROM, built from <c>Rs232Pak.asm</c>, beside the BASIC
    ///  dumps there.
    /// </summary>
    [TestMethod]
    public void Rs232PakRomIsBuiltWhenItsDumpIsMissing()
    {
        string directory = Path.Join(Path.GetTempPath(), $"coco-roms-{Guid.NewGuid():N}");
        Directory.CreateDirectory(directory);
        try
        {
            CocoRoms roms = CocoTestRoms.Load(CocoModel.Coco2);
            File.WriteAllBytes(Path.Join(directory, "bas12.rom"), roms.ColorBasic.ToArray());
            File.WriteAllBytes(Path.Join(directory, "extbas11.rom"), roms.ExtendedBasic.ToArray());
            CocoDebugTarget target = CocoDebugTarget.Launch(new()
            {
                ["romDirectory"] = directory,
                ["rs232Pak"] = true
            });

            CocoRs232Pak pak = target.Machine.Bus.Rs232Pak.Should().BeOfType<CocoRs232Pak>().Subject;
            byte[] built = CocoSdkModules.AssembleRs232Pak(
                Path.Join(AppContext.BaseDirectory, "Inputs", "Coco", "Rs232Pak.asm")).Sections[0].Bytes.ToArray();

            pak.Rom.Should().BeOfType<CocoCartridge>().Which.Bytes.ToArray().Should().Equal(built);
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  The debugger maps the pak's ROM, when it is in the slot, to <c>Rs232Pak.asm</c>: its routines resolve by name
    ///  and its code shows its source. With the disk controller in the slot, it does not.
    /// </summary>
    [TestMethod]
    public void Rs232PakRomDebugsAgainstItsSource()
    {
        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Coco");
        CocoDebugTarget target = CocoDebugTarget.Launch(new() { ["rs232Pak"] = true });
        DebugInfo debug = new();
        target.AddSdkModules(debug, roms);
        debug.Resolve("InterruptHandler", target).Should().Be(0xC003);
        DebugPosition position = debug.Position(target, 0xC003).Should().BeOfType<DebugPosition>().Subject;
        position.Chain[^1].Path.Should().EndWith("Rs232Pak.asm");

        CocoDebugTarget disk = CocoDebugTarget.Launch(new() { ["rs232Pak"] = true, ["diskController"] = true });
        DebugInfo diskDebug = new();
        disk.AddSdkModules(diskDebug, roms);
        DebugPosition? diskPosition = diskDebug.Position(disk, 0xC003);
        (diskPosition?.Chain ?? []).Should()
            .NotContain(line => line.Path.EndsWith("Rs232Pak.asm", StringComparison.Ordinal));
    }

    /// <summary>
    ///  With CB1 set for the falling edge, as the pak's ROM sets it, the ACIA's interrupt takes the FIRQ as it starts,
    ///  while the character it received is still waiting: the handler reads it.
    /// </summary>
    [TestMethod]
    public void Rs232PakFirqComesAsItsInterruptStarts()
    {
        CocoRs232Pak pak = new();
        CocoMachine machine = Boot(CocoModel.Coco2, 12, 11, pak);

        // The handler counts FIRQs and keeps what it reads; the program waits with FIRQ on.
        Load(machine, $"""
                    ORCC #$50
                    LDA #$7E                ; JMP Handler from FIRQ's vector
                    STA $010F
                    LDX #Handler
                    STX $0110
                    CLR $3300
                    LDA #$35                ; CB1's interrupt on, on the falling edge
                    STA $FF23
                    LDA $FF22
                    LDA #$1F                ; 19200 baud, 8 bits, 1 stop bit
                    STA $FF6B
                    LDA #$09                ; DTR on, the receiver's interrupt on
                    STA $FF6A
                    ANDCC #$BF
            Wait:   BRA Wait
            Handler:
                    PSHS A
                    LDA $FF69               ; the status lets the interrupt go
                    LDA $FF68
                    STA $3301
                    INC $3300
                    LDA $FF22               ; CB1's flag
                    PULS A
                    RTI
            """);

        machine.Run(200);
        machine.Bus.Peek(0x3300).Should().Be(0);
        pak.Receive(0x5A);
        machine.Run(200);
        machine.Bus.Peek(0x3300).Should().Be(1, "the FIRQ came as CART fell");
        machine.Bus.Peek(0x3301).Should().Be(0x5A);
        pak.Acia.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  The terminal at 19200 baud keeps every character of a burst arriving at the line's rate: each interrupt takes
    ///  the FIRQ as it starts, rather than waiting for the terminal's next SWI.
    /// </summary>
    [TestMethod]
    public void Rs232PakTerminalKeepsABurstAt19200Baud()
    {
        CocoDebugTarget target = CocoDebugTarget.Launch(new() { ["model"] = "coco2", ["rs232Pak"] = true });
        CocoMachine machine = target.Machine;
        CocoRs232Pak pak = machine.Bus.Rs232Pak.Should().BeOfType<CocoRs232Pak>().Subject;
        machine.Run((ulong)(3 * CocoTiming.ClockHertz));
        CocoMachineTests.Type(machine, "EXEC &HC000\r");
        machine.Run((ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Type(machine, "BBBBBB");
        machine.Run((ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain("BAUD RATE: 19200");
        CocoMachineTests.Type(machine, "\u001b");
        machine.Run((ulong)CocoTiming.ClockHertz);

        const string Burst = "THE QUICK BROWN FOX JUMPS OVER";
        foreach (char character in Burst)
        {
            pak.Receive((byte)character);
            machine.Run((ulong)pak.CyclesPerCharacter);
        }

        machine.Run((ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain(Burst);
    }

    /// <summary>
    ///  What the host sends into the pak, queued all at once, reaches its terminal whole, none lost to an overrun, at
    ///  the terminal's slowest rate and its fastest.
    /// </summary>
    /// <param name="presses">How many times B is pressed at the Protocol Menu: 0 for 300 baud, 6 for 19200.</param>
    /// <param name="baud">The rate the menu then shows.</param>
    [TestMethod]
    [DataRow(0, "300")]
    [DataRow(6, "19200")]
    public void Rs232PakTerminalTakesWhatTheHostSends(int presses, string baud)
    {
        CocoDebugTarget target = CocoDebugTarget.Launch(new() { ["model"] = "coco2", ["rs232Pak"] = true });
        CocoMachine machine = target.Machine;
        CocoRs232Pak pak = machine.Bus.Rs232Pak.Should().BeOfType<CocoRs232Pak>().Subject;
        pak.Device.Input.Should().BeSameAs(pak.Sender);
        machine.Run((ulong)(3 * CocoTiming.ClockHertz));
        CocoMachineTests.Type(machine, "EXEC &HC000\r");
        machine.Run((ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Type(machine, new string('B', presses));
        machine.Run((ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain($"BAUD RATE: {baud}");
        CocoMachineTests.Type(machine, "\u001b");
        machine.Run((ulong)CocoTiming.ClockHertz);

        const string Message = "THE QUICK BROWN FOX\rJUMPS OVER THE LAZY DOG\r";
        pak.Sender.Send(System.Text.Encoding.ASCII.GetBytes(Message));
        pak.Sender.Pending.Should().Be(Message.Length);
        machine.Run((ulong)(Message.Length + 2) * (ulong)pak.CyclesPerCharacter + (ulong)CocoTiming.ClockHertz);
        pak.Sender.Pending.Should().Be(0);
        CocoMachineTests.Screen(machine).Should().Contain("THE QUICK BROWN FOX").And.Contain("JUMPS OVER THE LAZY DOG");
    }

    /// <summary>
    ///  What the host sends into the serial I/O port on a line's cable goes at its baud rate, one character after
    ///  another, for a 6809 loop to read; it is the port itself that takes it.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void LineInputTakesWhatTheHostSends(CocoModel model)
    {
        CocoMachine machine = Boot(model, 12, 11);
        CocoSerialPort port = machine.Bus.SerialPort;
        port.Device.Input.Should().BeSameAs(port);
        port.Refusal.Should().NotBeNull("a printer's cable carries no data");
        FluentActions.Invoking(() => port.Send("A"u8)).Should().Throw<InvalidOperationException>();
        port.Cable = CocoSerialCable.Line;
        port.Refusal.Should().BeNull();

        double cyclesPerBit = CocoTiming.ClockHertz / port.BaudRate;
        int turns = (int)Math.Round((cyclesPerBit - 34) / 8);
        int firstTurns = (int)Math.Round(((1.5 * cyclesPerBit) - 27) / 8);
        Load(machine, $"""
                    ORCC #$50
                    LDU #${Buffer:X4}
            Wait:   LDA $FF22
                    LSRA
                    BCS Wait
                    LDX #{firstTurns}
                    BSR Delay
                    LDB #8
            Bit:    LDA $FF22
                    LSRA
                    ROR Value
                    LDX #{turns}
                    BSR Delay
                    DECB
                    BNE Bit
                    LDA Value
                    STA ,U+
                    BRA Wait
            Delay:  LEAX -1,X
                    BNE Delay
                    RTS
            Value:  .byte 0
            """);

        byte[] message = [.. "From the host\r"u8];
        port.Send(message);
        port.Pending.Should().Be(message.Length);
        machine.Run((ulong)(message.Length + 2) * (ulong)port.CyclesPerCharacter);
        port.Pending.Should().Be(0);
        Received(machine, message.Length).Should().Equal(message);

        // Clearing forgets what waits.
        port.Send("XYZ"u8);
        port.Clear();
        port.Pending.Should().Be(0);
    }

    // Boots BASIC, with the RS-232 Pak fitted from power on when one is given, as a launch fits it.
    private static CocoMachine Boot(CocoModel model, int color, int extended, CocoRs232Pak? pak = null)
    {
        CocoMachine machine = model == CocoModel.Coco3
            ? CocoMachineTests.Create(model, 0, 0, 128)
            : CocoMachineTests.Create(model, color, extended, model == CocoModel.Coco1 ? 16 : 64);

        machine.Bus.Rs232Pak = pak;

        machine.Run((ulong)(3 * CocoTiming.ClockHertz));
        CocoMachineTests.Screen(machine).Should().Contain("OK");
        return machine;
    }

    // What a test program stored at the buffer.
    private static byte[] Received(CocoMachine machine, int count) =>
        [.. Enumerable.Range(0, count).Select(index => machine.Bus.Peek((ushort)(Buffer + index)))];

    // Assembles a program at $3000, puts it in RAM and jumps there between instructions.
    private static void Load(CocoMachine machine, string source)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(source, "serial.asm"),
            new AssemblyOptions(M6809Isa.Name, origin: ProgramOrigin, imageSize: 0x100));

        result.Diagnostics.Should().BeEmpty();
        ReadOnlySpan<byte> code = result.Sections[0].Bytes.Span;
        for (int index = 0; index < code.Length; index++)
        {
            machine.Bus.Write((ushort)(ProgramOrigin + index), code[index]);
        }

        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { PC = ProgramOrigin, CC = 0x50 };
    }
}
