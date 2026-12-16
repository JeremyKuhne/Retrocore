// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Media.Tpdd;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The Model 100's hardware, driven by small 8085 programs in place of its ROM: the clock's 256 Hz RST 7.5, the
///  keyboard matrix, the option ROM's switch, the LCD's ports, RAM sizes, and the power-off bit.
/// </summary>
[TestClass]
public sealed class Trs80Model100MachineTests
{
    // Makes the 81C55's ports A and B outputs, as the ROM does.
    private const string Setup = """
        .cpu I8085
                .org 0
                lxi sp,$0000
                mvi a,$03
                out $B8
        """;

    /// <summary>
    ///  Commanding the clock's TP to 256 Hz through port A and STB, and unmasking RST 7.5, gives 256 interrupts a
    ///  second.
    /// </summary>
    [TestMethod]
    public void ClockDrivesRestartSevenFive()
    {
        Trs80Model100Machine machine = Build($"""
            {Setup}
                    jmp Start
                    .org $003C
                    push h
                    lhld $F000
                    inx h
                    shld $F000
                    pop h
                    ei
                    ret
            Start:  mvi a,$05
                    out $B9
                    mvi a,$04
                    out $E0
                    xra a
                    out $E0
                    mvi a,$1B
                    sim
                    ei
            Loop:   jmp Loop
            """);

        machine.RunSeconds(0.01);
        machine.Bus.Clock.TimingPulseHertz.Should().Be(256);
        int start = Word(machine, 0xF000);
        machine.RunSeconds(1);
        (Word(machine, 0xF000) - start).Should().BeInRange(255, 257);
    }

    /// <summary>
    ///  A key pulls its row low in port $E8's read (the ROM's port of $E0-$EF) while its column is strobed low,
    ///  column 8 from port B bit 0. Port B keeps bit 4 low, which would turn the power off.
    /// </summary>
    [TestMethod]
    public void KeyboardReadsTheStrobedColumns()
    {
        Trs80Model100Machine machine = Build($"""
            {Setup}
                    mvi a,$FE
                    out $B9
                    mvi a,$EF
                    out $BA
                    in $E8
                    sta $F000
                    mvi a,$FF
                    out $B9
                    mvi a,$EE
                    out $BA
                    in $E8
                    sta $F001
                    mvi a,$FD
                    out $B9
                    mvi a,$EF
                    out $BA
                    in $E8
                    sta $F002
                    hlt
            """);

        machine.Keyboard.Set(Trs80Model100Key.Z, pressed: true);
        machine.Keyboard.Set(Trs80Model100Key.M, pressed: true);
        machine.Keyboard.Set(Trs80Model100Key.Shift, pressed: true);
        machine.Keyboard.Set(Trs80Model100Key.Break, pressed: true);
        RunToHalt(machine);
        machine.Bus.Peek(0xF000).Should().Be(0xBE, "Z is row 0 and M row 6 of column 0");
        machine.Bus.Peek(0xF001).Should().Be(0x7E, "SHIFT is row 0 and BREAK row 7 of column 8");
        machine.Bus.Peek(0xF002).Should().Be(0xFF, "nothing is down in column 1");
    }

    /// <summary>
    ///  The Model 100's own keys type from the debugger's codes: 28-31 the arrows, 128 F1, 139 PAUSE and 140 BREAK,
    ///  which is PAUSE/BREAK with SHIFT; 8 is DEL and 1 CTRL with A.
    /// </summary>
    [TestMethod]
    public void TypedCodesPressTheirKeys()
    {
        Trs80Model100Machine machine = Build($"{Setup}\n        hlt");
        (byte Code, Trs80Model100Key Key, Trs80Model100Key? Modifier)[] cases =
        [
            (28, Trs80Model100Key.Right, null),
            (29, Trs80Model100Key.Left, null),
            (30, Trs80Model100Key.Up, null),
            (31, Trs80Model100Key.Down, null),
            (128, Trs80Model100Key.F1, null),
            (139, Trs80Model100Key.Break, null),
            (140, Trs80Model100Key.Break, Trs80Model100Key.Shift),
            (8, Trs80Model100Key.Delete, null),
            (1, Trs80Model100Key.A, Trs80Model100Key.Control)
        ];

        // GRPH, CODE and NUM are held with the next key, with its SHIFT too.
        machine.Keyboard.Type(141).Should().BeTrue();
        machine.Keyboard.Type((byte)'P').Should().BeTrue();
        machine.RunSeconds(0.03);
        machine.Keyboard.IsPressed(Trs80Model100Key.Graph).Should().BeTrue();
        machine.Keyboard.IsPressed(Trs80Model100Key.Shift).Should().BeTrue();
        machine.Keyboard.IsPressed(Trs80Model100Key.P).Should().BeTrue();
        while (machine.Keyboard.IsTyping) { machine.Run(10_000); }
        machine.Keyboard.IsPressed(Trs80Model100Key.Graph).Should().BeFalse();
        machine.Keyboard.IsPressed(Trs80Model100Key.Shift).Should().BeFalse();
        machine.RunSeconds(0.06);
        machine.Keyboard.Type(142).Should().BeTrue();
        machine.Keyboard.Type(143).Should().BeTrue();
        machine.Keyboard.Type((byte)'j').Should().BeTrue();
        machine.RunSeconds(0.03);
        machine.Keyboard.IsPressed(Trs80Model100Key.Code).Should().BeTrue();
        machine.Keyboard.IsPressed(Trs80Model100Key.Num).Should().BeTrue();
        machine.Keyboard.IsPressed(Trs80Model100Key.J).Should().BeTrue();
        while (machine.Keyboard.IsTyping) { machine.Run(10_000); }
        machine.RunSeconds(0.06);

        // A code that is no key, or a reset, forgets a GRPH typed for the next key.
        machine.Keyboard.Type(141).Should().BeTrue();
        machine.Keyboard.Type(200).Should().BeFalse();
        machine.Keyboard.Type((byte)'a').Should().BeTrue();
        machine.RunSeconds(0.03);
        machine.Keyboard.IsPressed(Trs80Model100Key.A).Should().BeTrue();
        machine.Keyboard.IsPressed(Trs80Model100Key.Graph).Should().BeFalse("the rejected code forgot it");
        while (machine.Keyboard.IsTyping) { machine.Run(10_000); }
        machine.RunSeconds(0.06);
        machine.Keyboard.Type(141).Should().BeTrue();
        machine.Reset();
        machine.Keyboard.Type((byte)'a').Should().BeTrue();
        machine.RunSeconds(0.03);
        machine.Keyboard.IsPressed(Trs80Model100Key.Graph).Should().BeFalse("the reset forgot it");
        while (machine.Keyboard.IsTyping) { machine.Run(10_000); }
        machine.RunSeconds(0.06);
        ((IKeyboard)machine).MaximumCode.Should().Be(143);
        ((IKeyboard)machine).Type(143).Should().BeTrue("the host's keyboard takes NUM");
        machine.Keyboard.Type((byte)'a');
        while (machine.Keyboard.IsTyping) { machine.Run(10_000); }
        machine.RunSeconds(0.06);

        foreach ((byte code, Trs80Model100Key key, Trs80Model100Key? modifier) in cases)
        {
            machine.Keyboard.Type(code).Should().BeTrue();

            // Within a modifier's 20 ms lead, the modifier alone is down; past it, the key too.
            machine.RunSeconds(0.01);
            if (modifier is { } held)
            {
                machine.Keyboard.IsPressed(held).Should().BeTrue();
                machine.Keyboard.IsPressed(key).Should().BeFalse("the modifier goes down first");
            }

            machine.RunSeconds(0.02);
            machine.Keyboard.IsPressed(key).Should().BeTrue($"code {code} presses {key}");
            machine.Keyboard.IsPressed(Trs80Model100Key.Shift).Should().Be(modifier == Trs80Model100Key.Shift);
            machine.Keyboard.IsPressed(Trs80Model100Key.Control).Should().Be(modifier == Trs80Model100Key.Control);
            while (machine.Keyboard.IsTyping) { machine.Run(10_000); }

            // The release before the next key.
            machine.RunSeconds(0.06);
        }

        machine.Keyboard.Type(144).Should().BeFalse("144 is no key");
    }

    /// <summary>
    ///  Port $E0 bit 0 puts the option ROM over $0000-$7FFF, for code running in RAM; with the socket empty the
    ///  addresses read $FF.
    /// </summary>
    [TestMethod]
    public void PortE0SwitchesTheOptionRom()
    {
        const string Program = $"""
            {Setup}
                    jmp $F100
                    .org $0100
                    .byte $55
            """;

        byte[] stub =
        [
            0x3E, 0x01, 0xD3, 0xE0,     // MVI A,1 ; OUT $E0
            0x3A, 0x00, 0x01,           // LDA $0100
            0x32, 0x00, 0xF0,           // STA $F000
            0xAF, 0xD3, 0xE0,           // XRA A ; OUT $E0
            0x3A, 0x00, 0x01,           // LDA $0100
            0x32, 0x01, 0xF0,           // STA $F001
            0x76                        // HLT
        ];

        byte[] option = new byte[0x2000];
        option[0x100] = 0xAA;
        foreach (byte[]? optionRom in new[] { option, null })
        {
            Trs80Model100Machine machine = Build(Program, optionRom);
            for (int index = 0; index < stub.Length; index++)
            {
                machine.Bus.Write((ushort)(0xF100 + index), stub[index]);
            }

            RunToHalt(machine);
            machine.Bus.Peek(0xF000).Should().Be(optionRom is null ? (byte)0xFF : (byte)0xAA);
            machine.Bus.Peek(0xF001).Should().Be(0x55);
            machine.Bus.OptionRomSelected.Should().BeFalse();
        }
    }

    /// <summary>
    ///  The LCD drivers whose selects are high take instructions at $FE and data at $FF; reading them back takes a
    ///  dummy read first, and selected drivers' reads are ORed.
    /// </summary>
    [TestMethod]
    public void LcdThroughItsPorts()
    {
        Trs80Model100Machine machine = Build($"""
            {Setup}
                    mvi a,$08
                    out $B9
                    mvi a,$02
                    out $BA
                    mvi a,$39
                    out $FE
                    mvi a,$05
                    out $FE
                    mvi a,$81
                    out $FF
                    mvi a,$05
                    out $FE
                    in $FF
                    in $FF
                    sta $F000
                    in $FE
                    sta $F001
                    hlt
            """);

        RunToHalt(machine);
        machine.Lcd[3][0, 5].Should().Be(0x81);
        machine.Lcd[9][0, 5].Should().Be(0x81);
        machine.Lcd[2][0, 5].Should().Be(0);
        machine.Bus.Peek(0xF000).Should().Be(0x81);
        machine.Bus.Peek(0xF001).Should().Be(0x40, "both drivers are on and counting up");
        machine.Lcd.Dot(3 * 50 + 5, 0).Should().BeTrue();
        machine.Lcd.Dot(4 * 50 + 5, 39).Should().BeTrue("driver 9 is the bottom row's rightmost");
    }

    /// <summary>
    ///  RAM fills down from $FFFF; below it, addresses read $FF and lose writes.
    /// </summary>
    [TestMethod]
    public void RamFillsDownFromTheTop()
    {
        foreach (int kilobytes in new[] { 8, 16, 24, 32 })
        {
            Trs80Model100Machine machine = Build($"{Setup}\n        hlt", ramKilobytes: kilobytes);
            ushort start = (ushort)(0x10000 - kilobytes * 1024);
            machine.Bus.RamStart.Should().Be(start);
            machine.Bus.Write(start, 0x12);
            machine.Bus.Read(start).Should().Be(0x12);
            machine.Bus.Area(start).Should().Be(Trs80Model100MemoryArea.Ram);
            if (kilobytes < 32)
            {
                machine.Bus.Write((ushort)(start - 1), 0x12);
                machine.Bus.Read((ushort)(start - 1)).Should().Be(0xFF);
                machine.Bus.Area((ushort)(start - 1)).Should().Be(Trs80Model100MemoryArea.None);
            }
        }
    }

    /// <summary>
    ///  Port B bit 4 turns the power off: the CPU stops; the power switch restarts it at 0 with RAM kept.
    /// </summary>
    [TestMethod]
    public void PortBTurnsThePowerOff()
    {
        Trs80Model100Machine machine = Build($"""
            {Setup}
                    mvi a,$77
                    sta $F000
                    mvi a,$10
                    out $BA
            Spin:   jmp Spin
            """);

        for (int cycle = 0; cycle < 10_000 && !machine.IsPoweredOff; cycle++) { machine.StepCycle(); }
        machine.IsPoweredOff.Should().BeTrue();
        ulong cycles = machine.Processor.CycleCount;
        machine.Run(1000);
        machine.Processor.CycleCount.Should().Be(cycles, "the CPU has no power");
        ((IMachine)machine).StepInstruction(32).Stop.Should().Be(Cpu.StepStop.Waiting);

        machine.PowerOn();
        machine.IsPoweredOff.Should().BeFalse();
        machine.Processor.Registers.PC.Should().Be(0);
        machine.Bus.Peek(0xF000).Should().Be(0x77);
    }

    /// <summary>
    ///  The UART's status shows its transmit buffer empty, no errors and no carrier, with RP, +5V and power good high,
    ///  and ports no device answers read $FF.
    /// </summary>
    [TestMethod]
    public void UartStatusAndUnusedPorts()
    {
        Trs80Model100Machine machine = Build($"{Setup}\n        hlt");
        machine.Bus.PeekPort(0xD8).Should().Be(0xF0);
        machine.Bus.PeekPort(0x80).Should().Be(0xFF);
        machine.Bus.PeekPort(0x00).Should().Be(0xFF);
        machine.Processor.Variant.Should().Be(I8080Variant.I8085);
        ((IMachine)machine).Id.Should().Be("trs80-model100");
    }

    /// <summary>
    ///  The printer takes the byte on the 81C55's port A as port $E0 bit 1 rises, and nothing as it stays set or falls.
    /// </summary>
    [TestMethod]
    public void PrinterTakesPortAOnTheStrobe()
    {
        Trs80Model100Bus bus = Build($"{Setup}\n        hlt").Bus;
        bus.Out(0xB8, 0x03);
        bus.Out(0xB9, (byte)'A');
        bus.Out(0xE8, 0x02);
        bus.Out(0xE8, 0x02);
        bus.Out(0xB9, (byte)'B');
        bus.Out(0xE8, 0x00);
        bus.Out(0xE8, 0x02);
        bus.Printer.Held.ToArray().Should().Equal((byte)'A', (byte)'B');
    }

    /// <summary>
    ///  The host's characters wait while the UART is on the modem or RTS is off, then a character's time after RTS,
    ///  at the timer's rate; DR drives RST 6.5 until a read of $C8, which a peek does not do.
    /// </summary>
    [TestMethod]
    public void SerialReceivesOnceRtsIsAsserted()
    {
        Trs80Model100Machine machine = Build($"{Setup}\n        hlt");
        Trs80Model100Bus bus = machine.Bus;
        StartSerial(bus);
        bus.Out(0xBA, 0xED);
        bus.Serial.CyclesPerCharacter.Should().Be(1280, "10 bits of 16 clocks of a count of 8");
        bus.Serial.Sender.Send("HI"u8);
        machine.Run(5000);
        bus.Serial.Uart.HasData.Should().BeFalse("the modem has no line");

        bus.Out(0xBA, 0x25);
        machine.Run(1279);
        bus.Serial.Uart.HasData.Should().BeFalse("the far end waits a character's time after RTS");
        machine.Run(1);
        bus.Serial.Uart.HasData.Should().BeTrue();
        machine.StepCycle();
        (machine.Processor.Signals & I8080Signals.Restart65).Should().NotBe(0);
        bus.PeekPort(0xC8).Should().Be((byte)'H');
        bus.Serial.Uart.HasData.Should().BeTrue("a peek leaves DR");
        bus.In(0xC8).Should().Be((byte)'H');
        machine.StepCycle();
        (machine.Processor.Signals & I8080Signals.Restart65).Should().Be(0);
        machine.Run(1280);
        bus.In(0xC8).Should().Be((byte)'I');
    }

    /// <summary>
    ///  What the UART sends on the modem is lost; on the RS-232 connector it goes to the serial port's output a
    ///  character's time later, while the status shows the transmit buffer full until the shift register takes it.
    /// </summary>
    [TestMethod]
    public void SerialSendsOnTheConnectorOnly()
    {
        Trs80Model100Machine machine = Build($"{Setup}\n        hlt");
        Trs80Model100Bus bus = machine.Bus;
        StartSerial(bus);
        bus.Out(0xBA, 0xED);
        bus.Out(0xC8, (byte)'X');
        machine.Run(2000);
        bus.Serial.Device.Held.Length.Should().Be(0, "the modem has no line");

        bus.Out(0xBA, 0x25);
        bus.Out(0xC8, (byte)'Y');
        bus.PeekPort(0xD8).Should().Be(0xE0, "the transmit buffer is full");
        machine.Run(16);
        bus.PeekPort(0xD8).Should().Be(0xF0);
        machine.Run(1300);
        bus.Serial.Device.Held.ToArray().Should().Equal((byte)'Y');
    }

    /// <summary>
    ///  A state captured in the middle of a character restores it there: the rest of it goes out again, to the host's
    ///  output, which the state does not keep.
    /// </summary>
    [TestMethod]
    public void SerialRestoresInTheMiddleOfACharacter()
    {
        Trs80Model100Machine machine = Build($"{Setup}\n        hlt");
        Trs80Model100Bus bus = machine.Bus;
        StartSerial(bus);
        bus.Out(0xBA, 0x25);
        bus.Out(0xC8, (byte)'Z');
        machine.Run(600);
        MachineState state = machine.Capture();
        machine.Run(1000);
        bus.Serial.Device.Held.ToArray().Should().Equal((byte)'Z');
        machine.Restore(state);
        machine.Run(600);
        bus.Serial.Device.Held.ToArray().Should().Equal((byte)'Z');
        machine.Run(400);
        bus.Serial.Device.Held.ToArray().Should().Equal((byte)'Z', (byte)'Z');
    }

    /// <summary>
    ///  The timer's output going high as the timer stops is not a clock: a character one clock from its end stays on
    ///  the line.
    /// </summary>
    [TestMethod]
    public void StoppingTheTimerDoesNotClockTheUart()
    {
        // How many cycles a character takes to go, from the write.
        Trs80Model100Machine first = Build($"{Setup}\n        hlt");
        StartSerial(first.Bus);
        first.Bus.Out(0xBA, 0x25);
        first.Bus.Out(0xC8, (byte)'S');
        int cycles = 0;
        while (first.Bus.Serial.Device.Held.Length == 0)
        {
            first.StepCycle();
            cycles++;
        }

        // Stopped while the output is low before the last clock, the timer leaves the character unsent.
        Trs80Model100Machine machine = Build($"{Setup}\n        hlt");
        Trs80Model100Bus bus = machine.Bus;
        StartSerial(bus);
        bus.Out(0xBA, 0x25);
        bus.Out(0xC8, (byte)'S');
        machine.Run((ulong)(cycles - 2));
        bus.Pio.TimerOutput.Should().BeFalse();
        bus.Out(0xB8, 0x43);
        machine.Run(100);
        bus.Serial.Device.Held.Length.Should().Be(0);
    }

    /// <summary>
    ///  A restored state keeps how long the RS-232 line has been ready, so the host's character arrives a character's
    ///  time after RTS whatever ran after the capture.
    /// </summary>
    [TestMethod]
    public void SerialRestoresTheLinesReadiness()
    {
        Trs80Model100Machine machine = Build($"{Setup}\n        hlt");
        Trs80Model100Bus bus = machine.Bus;
        StartSerial(bus);
        bus.Out(0xBA, 0x25);
        machine.Run(600);
        MachineState state = machine.Capture();
        machine.Run(1000);
        machine.Restore(state);
        bus.Serial.Sender.Send("Q"u8);
        machine.Run(679);
        bus.Serial.Uart.HasData.Should().BeFalse("the line has been ready for 1279 cycles");
        machine.Run(1);
        bus.Serial.Uart.ReceiveData.Should().Be((byte)'Q');
    }

    /// <summary>
    ///  The far end holds the host's characters from the machine's XOFF until its XON, as a terminal with XON/XOFF flow
    ///  control does, and forgets an XOFF when the line closes or the timer stops.
    /// </summary>
    [TestMethod]
    public void SerialHoldsAfterXoff()
    {
        Trs80Model100Machine machine = Build($"{Setup}\n        hlt");
        Trs80Model100Bus bus = machine.Bus;
        StartSerial(bus);
        bus.Out(0xBA, 0x25);
        bus.Out(0xC8, 0x13);
        machine.Run(1400);
        bus.Serial.Sender.Send("W"u8);
        machine.Run(5000);
        bus.Serial.Uart.HasData.Should().BeFalse("XOFF holds the far end");

        bus.Out(0xC8, 0x11);
        machine.Run(1400);
        bus.Serial.Uart.ReceiveData.Should().Be((byte)'W');
        bus.Serial.Device.Held.ToArray().Should().Equal(0x13, 0x11);

        // Closing the line forgets an XOFF, so the next to open it is not held: port B $A5 is $25 with bit 7 set, RTS
        // off. The W is read first, so the UART can take the V.
        _ = bus.In(0xC8);
        bus.Out(0xC8, 0x13);
        machine.Run(1400);
        bus.Serial.Sender.Send("V"u8);
        machine.Run(2800);
        bus.Serial.Uart.HasData.Should().BeFalse("the second XOFF holds the far end");
        bus.Out(0xBA, 0xA5);
        machine.Run(10);
        bus.Out(0xBA, 0x25);
        machine.Run(1300);
        bus.Serial.Uart.ReceiveData.Should().Be((byte)'V');

        // So does stopping the timer, which a reset does too.
        _ = bus.In(0xC8);
        bus.Out(0xC8, 0x13);
        machine.Run(1400);
        bus.Serial.Sender.Send("U"u8);
        machine.Run(2800);
        bus.Serial.Uart.HasData.Should().BeFalse("the third XOFF holds the far end");
        bus.Out(0xB8, 0x43);
        machine.Run(10);
        bus.Out(0xB8, 0xC3);
        machine.Run(1300);
        bus.Serial.Uart.ReceiveData.Should().Be((byte)'U');
    }

    /// <summary>
    ///  The Portable Disk Drive is on the line while it holds a disk: its cable asserts CTS and DSR, it takes what the
    ///  UART sends, XON and XOFF among it as data, and its answers come at the line's rate whether or not they are read,
    ///  so one not read is overrun.
    /// </summary>
    [TestMethod]
    public void DiskDriveIsOnTheLine()
    {
        Trs80Model100Machine machine = Build($"{Setup}\n        hlt");
        Trs80Model100Bus bus = machine.Bus;
        StartSerial(bus);
        bus.Out(0xBA, 0x25);
        (bus.In(0xBB) & 0x30).Should().Be(0x30, "nothing asserts CTS or DSR");
        bus.Serial.DiskDrive.Connected.Should().BeFalse();

        bus.Serial.DiskDrive.Insert(TpddDisk.Create(TpddModel.Tpdd1), "blank");
        (bus.In(0xBB) & 0x30).Should().Be(0, "the drive's cable asserts both");
        machine.Devices.Should().Contain(bus.Serial.DiskDrive);

        // A stray XOFF, then the status request: the line is not held, and the drive answers.
        SendToLine(machine, [0x13, .. "ZZ"u8, 0x07, 0x00, 0xF8]);
        bus.Serial.Stopped.Should().BeFalse("the drive's line carries binary");
        List<byte> answer = [];
        for (int i = 0; i < 20_000 && answer.Count < 4; i++)
        {
            machine.Run(10);
            if (bus.Serial.Uart.HasData) { answer.Add(bus.In(0xC8)); }
        }

        answer.Should().Equal(0x12, 0x01, 0x00, 0xEC);

        // Unread, the answer's first bytes are overrun by its last.
        SendToLine(machine, [.. "ZZ"u8, 0x07, 0x00, 0xF8]);
        machine.Run(1280 * 8);
        bus.Serial.Uart.HasData.Should().BeTrue();
        bus.In(0xC8).Should().Be(0xEC);
        (bus.Serial.Uart.Status & Uart6402.OverrunError).Should().NotBe(0);
        bus.Serial.Uart.HasData.Should().BeFalse();

        // The machine's state keeps the drive's: a request half taken is taken again after a restore.
        SendToLine(machine, [.. "ZZ"u8, 0x07]);
        MachineState state = machine.Capture();
        SendToLine(machine, [0x00, 0xF8]);
        machine.Run(1280 * 8);
        bus.In(0xC8).Should().Be(0xEC);
        machine.Restore(state);
        SendToLine(machine, [0x00, 0xF8]);
        machine.Run(1280 * 8);
        bus.Serial.Uart.HasData.Should().BeTrue("the restored drive finished the request");
        bus.In(0xC8).Should().Be(0xEC);

        // Ejected, the drive is unplugged: what the UART sends is the host's again, and CTS and DSR drop.
        bus.Serial.DiskDrive.Eject().Should().NotBeNull();
        (bus.In(0xBB) & 0x30).Should().Be(0x30);
        SendToLine(machine, [0x13]);
        bus.Serial.Stopped.Should().BeTrue("XOFF is flow control again");
    }

    /// <summary>
    ///  The drive's answers follow the line: the state keeps those not yet delivered; the UART on the modem, the timer
    ///  stopped or a change of disk loses them, and a state is not restored onto another disk; and while the drive is
    ///  plugged in the host's characters wait and the modem drops CTS and DSR.
    /// </summary>
    [TestMethod]
    public void DiskDriveAnswersFollowTheLine()
    {
        Trs80Model100Machine machine = Build($"{Setup}\n        hlt");
        Trs80Model100Bus bus = machine.Bus;
        StartSerial(bus);
        bus.Out(0xBA, 0x25);
        machine.Run(1280 * 2);
        bus.Serial.CanReceive.Should().BeTrue("the host may send while the drive is unplugged");
        bus.Serial.DiskDrive.Insert(TpddDisk.Create(TpddModel.Tpdd1), "blank");
        bus.Serial.CanReceive.Should().BeFalse("the drive has the connector");

        // Captured with the answer queued, the state delivers the same answer again.
        byte[] request = [.. "ZZ"u8, 0x07, 0x00, 0xF8];
        SendToLine(machine, request[..^1]);
        while ((bus.Serial.Uart.Status & Uart6402.TransmitBufferEmpty) == 0) { machine.Run(10); }
        bus.Out(0xC8, request[^1]);
        for (int i = 0; i < 1_000 && bus.Serial.FromDriveQueue.Length == 0; i++) { machine.Run(10); }
        bus.Serial.FromDriveQueue.Should().NotBeEmpty();
        bus.In(0xC8).Should().Be(0x12, "the line delivers the first at once");
        MachineState state = machine.Capture();
        ReadAnswer(machine).Should().Equal(0x01, 0x00, 0xEC);
        machine.Restore(state);
        ReadAnswer(machine).Should().Equal(0x01, 0x00, 0xEC);

        // So does the UART on the modem, which also drops CTS and DSR.
        machine.Restore(state);
        bus.Out(0xBA, 0x2D);
        (bus.In(0xBB) & 0x30).Should().Be(0x30, "the UART on the modem is off the drive's cable");
        machine.Run(1280 * 8);
        bus.Out(0xBA, 0x25);
        (bus.In(0xBB) & 0x30).Should().Be(0);
        ReadAnswer(machine).Should().BeEmpty();

        // And the timer stopped.
        machine.Restore(state);
        bus.Out(0xB8, 0x43);
        machine.Run(1280 * 8);
        StartSerial(bus);
        ReadAnswer(machine).Should().BeEmpty();

        // A change of disk loses what is queued, and the state captured with the other disk is not restored onto it.
        machine.Restore(state);
        bus.Serial.DiskDrive.Eject();
        bus.Serial.DiskDrive.Insert(TpddDisk.Create(TpddModel.Tpdd1), "blank");
        ReadAnswer(machine).Should().BeEmpty();
        Action restore = () => machine.Restore(state);
        restore.Should().Throw<InvalidOperationException>().WithMessage("*TPDD*changed*");
    }

    // Reads what arrives at the UART until the line has been quiet for eight characters' time.
    private static List<byte> ReadAnswer(Trs80Model100Machine machine)
    {
        List<byte> answer = [];
        for (int quiet = 0; quiet < 1280 * 8; quiet += 10)
        {
            machine.Run(10);
            if (machine.Bus.Serial.Uart.HasData)
            {
                answer.Add(machine.Bus.In(0xC8));
                quiet = 0;
            }
        }

        return answer;
    }

    /// <summary>
    ///  Sends bytes through the UART as a program does, each when the transmit buffer is empty, and runs until the last
    ///  has left.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="bytes">The bytes.</param>
    private static void SendToLine(Trs80Model100Machine machine, byte[] bytes)
    {
        foreach (byte value in bytes)
        {
            while ((machine.Bus.Serial.Uart.Status & Uart6402.TransmitBufferEmpty) == 0) { machine.Run(10); }
            machine.Bus.Out(0xC8, value);
        }

        machine.Run(1280 * 2);
    }

    // Ports A and B as outputs, the timer at a count of 8 (19,200 baud) and the UART at 8N1.
    private static void StartSerial(Trs80Model100Bus bus)
    {
        bus.Out(0xB8, 0x03);
        bus.Out(0xBC, 8);
        bus.Out(0xBD, 0x40);
        bus.Out(0xB8, 0xC3);
        bus.Out(0xD8, 0x1C);
    }

    private static Trs80Model100Machine Build(string source, byte[]? option = null, int ramKilobytes = 32)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(source, "model100.asm"),
            new AssemblyOptions(I8080Isa.Name8085, 0, 0x8000));

        result.Diagnostics.Should().BeEmpty();
        byte[] rom = new byte[Trs80Model100Roms.RomSize];
        foreach (AssemblySection section in result.Sections)
        {
            section.Bytes.Span.CopyTo(rom.AsSpan(section.Origin));
        }

        return new(
            new Trs80Model100Configuration { RamKilobytes = ramKilobytes, StartTime = new DateTime(2026, 11, 26) },
            new Trs80Model100Roms(rom, option));
    }

    private static void RunToHalt(Trs80Model100Machine machine)
    {
        for (int cycle = 0; cycle < 1_000_000 && !machine.Processor.IsWaiting; cycle++) { machine.StepCycle(); }
        machine.Processor.IsWaiting.Should().BeTrue("the program reached its HLT");
    }

    private static int Word(Trs80Model100Machine machine, ushort address) =>
        machine.Bus.Peek(address) | (machine.Bus.Peek((ushort)(address + 1)) << 8);
}
