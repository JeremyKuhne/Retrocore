// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh SE's Apple Desktop Bus transceiver with Apple's firmware, against the protocol of the <em>Freeport
///  Prototype Developer Manual</em> (Apple, July 1986) and the bus's times in the <em>Guide to the Macintosh Family
///  Hardware</em>, with a VIA driven as the ROM's ADB Manager drives it.
/// </summary>
[TestClass]
public class AdbTransceiverTests
{
    private const byte ShiftRegister = 10;
    private const byte AuxiliaryControl = 11;
    private const byte InterruptFlags = 13;
    private const byte ShiftInterrupt = 0x04;
    private const byte ShiftIn = 0x0C;
    private const byte ShiftOut = 0x1C;
    private const byte TalkKeyboard = 0x2C;
    private const byte TalkMouse = 0x3C;
    private const byte TalkMouseStatus = 0x3F;
    private const byte ListenMouseStatus = 0x3B;
    private const int Idle = 3;

    // The longest a transaction takes: a command and eight bytes of data are under 10 ms.
    private const ulong Patience = MacintoshMachine.ClocksPerSecond / 50;

    // What the 68000 takes from the shift register's interrupt to its next access of the VIA.
    private const ulong InterruptTime = 200;

    private readonly CycleClock _viaClock = new();
    private ulong _clock;

    /// <summary>
    ///  A Talk of the mouse's register 0 gives its two bytes in states 1 and 2, the interrupt line high at the end of
    ///  each, and low at the end of the next state.
    /// </summary>
    [TestMethod]
    public void TalkGivesTheMousesMoves()
    {
        (AdbTransceiver transceiver, Via6522 via) = Start();
        transceiver.Mouse.Move(5, -3);
        transceiver.Mouse.Button = true;

        Send(transceiver, via, TalkMouse, state: 0).Should().BeTrue("the interrupt line is high");
        Receive(transceiver, via, state: 1).Should().Be((0x7D, true));
        Receive(transceiver, via, state: 2).Should().Be((0x85, true));
        Receive(transceiver, via, state: 1).InterruptIsHigh.Should().BeFalse("there is no more data");
    }

    /// <summary>
    ///  A Talk that no device answers has the interrupt line low at the end of state 1.
    /// </summary>
    [TestMethod]
    public void TalkTimesOut()
    {
        (AdbTransceiver transceiver, Via6522 via) = Start();
        Send(transceiver, via, TalkMouse, state: 0);
        Receive(transceiver, via, state: 1).InterruptIsHigh.Should().BeFalse();
    }

    /// <summary>
    ///  A device with data asks for service during another's command, which has the interrupt line low at the end of
    ///  the first state 2.
    /// </summary>
    [TestMethod]
    public void ServiceRequestInterrupts()
    {
        (AdbTransceiver transceiver, Via6522 via) = Start();
        transceiver.Mouse.Move(1, 0);
        transceiver.Keyboard.SetKey(AdbKeyboard.Space, down: true);
        Send(transceiver, via, TalkKeyboard, state: 0);
        Receive(transceiver, via, state: 1).Should().Be((AdbKeyboard.Space, true));
        Receive(transceiver, via, state: 2).Should().Be((0xFF, false));
    }

    /// <summary>
    ///  A Listen sends a device two bytes: register 3's move the mouse to another address, where it answers.
    /// </summary>
    [TestMethod]
    public void ListenMovesTheMouse()
    {
        (AdbTransceiver transceiver, Via6522 via) = Start();
        Send(transceiver, via, ListenMouseStatus, state: 0);
        Send(transceiver, via, 0x09, state: 1);
        Send(transceiver, via, 0xFE, state: 2);
        SetState(transceiver, Idle);
        Run(transceiver, Patience);
        transceiver.Mouse.Address.Should().Be(9);

        Send(transceiver, via, 0x9F, state: 0);
        (byte high, bool interruptIsHigh) = Receive(transceiver, via, state: 1);
        (high & 0xF0).Should().Be(0x60);
        interruptIsHigh.Should().BeTrue();
        Receive(transceiver, via, state: 2).Value.Should().Be(1, "the mouse's handler");
    }

    /// <summary>
    ///  While idle, the transceiver repeats the last Talk about every 10 ms, where the prototype's manual says 16.7,
    ///  and gives the VIA the command once a device answers; the data then come without another command.
    /// </summary>
    [TestMethod]
    public void IdleRepeatsTheLastTalk()
    {
        (AdbTransceiver transceiver, Via6522 via) = Start();
        Send(transceiver, via, TalkMouse, state: 0);
        Receive(transceiver, via, state: 1);
        BeginReceive(transceiver, via, Idle);

        ulong first = Attention(transceiver);
        ulong period = Attention(transceiver) - first;
        (period * 1000.0 / MacintoshMachine.ClocksPerSecond).Should().BeApproximately(10.2, 0.2);
        HasShifted(via).Should().BeFalse("no device has data");

        transceiver.Mouse.Move(-2, 1);
        Finish(transceiver, via, 2 * Patience);
        via.Read(ShiftRegister).Should().Be(TalkMouse);
        Receive(transceiver, via, state: 1).Value.Should().Be(0x81);
        Receive(transceiver, via, state: 2).Value.Should().Be(0xFE);
    }

    /// <summary>
    ///  The bus's signals have its times: an attention of 800 microseconds, and bits of 100 whose low part is 35 for a
    ///  1 and 65 for a 0.
    /// </summary>
    [TestMethod]
    public void BusHasItsTimes()
    {
        (AdbTransceiver transceiver, Via6522 via) = Start();
        List<(double Low, double High)> cells = [];
        Send(transceiver, via, TalkMouseStatus, state: 0);
        BeginReceive(transceiver, via, state: 1);
        Time(transceiver, line: true);
        while (cells.Count < 10)
        {
            double low = Time(transceiver, line: false);
            cells.Add((low, Time(transceiver, line: true)));
        }

        cells[0].Low.Should().BeApproximately(800, 30, "the attention");
        cells[0].High.Should().BeApproximately(65, 5, "the sync");
        for (int bit = 0; bit < 8; bit++)
        {
            bool isOne = (TalkMouseStatus & (0x80 >> bit)) != 0;
            (double low, double high) = cells[bit + 1];
            low.Should().BeApproximately(isOne ? 35 : 65, 5);
            (low + high).Should().BeApproximately(100, 5);
        }

        cells[9].Low.Should().BeApproximately(65, 5, "the stop bit");
    }

    /// <summary>
    ///  The pins, on a program that shows them: the state is on RA0 and RA1 and the bus on RA3, and RB4 low is the
    ///  interrupt. The ROM must be 1K.
    /// </summary>
    [TestMethod]
    public void PinsAreWired()
    {
        // MOVLW $FB; MOVWF 5; MOVF 5,W; MOVWF $10; MOVLW $EF; MOVWF 6; GOTO 6.
        byte[] rom = new byte[AdbTransceiver.FirmwareSize];
        ushort[] program = [0xCFB, 0x025, 0x205, 0x030, 0xCEF, 0x026, 0xA06];
        for (int i = 0; i < program.Length; i++) { (rom[2 * i], rom[(2 * i) + 1]) = Split(program[i]); }
        (rom[0x3FE], rom[0x3FF]) = Split(0xA00);

        AdbTransceiver transceiver = new(new Via6522(_viaClock), rom) { State = 1 };
        transceiver.Bus.HostPullsLow.Should().BeTrue("the latches are high at reset, and RA2's transistor inverts");
        Run(transceiver, 1000);
        transceiver.Chip.File[0x10].Should().Be(0x09);
        transceiver.Bus.HostPullsLow.Should().BeFalse();
        transceiver.InterruptRequested.Should().BeTrue();

        Action wrongSize = () => _ = new AdbTransceiver(new Via6522(_viaClock), new byte[0x200]);
        wrongSize.Should().Throw<ArgumentException>();

        static (byte Low, byte High) Split(ushort word) => ((byte)word, (byte)(word >> 8));
    }

    private (AdbTransceiver Transceiver, Via6522 Via) Start()
    {
        Via6522 via = new(_viaClock);
        AdbTransceiver transceiver = new(via, MacRoms.LoadTransceiverOrSkip());

        // The devices take the line, low from power-up, for a moment.
        Run(transceiver, MacintoshMachine.ClocksPerSecond / 100);
        return (transceiver, via);
    }

    private static void SetState(AdbTransceiver transceiver, int state) => transceiver.State = state;

    private static void BeginSend(AdbTransceiver transceiver, Via6522 via, byte value, int state)
    {
        via.Write(AuxiliaryControl, ShiftOut);
        via.Write(ShiftRegister, value);
        SetState(transceiver, state);
    }

    // Sends a byte in a state, and gives whether the interrupt line is high at its end.
    private bool Send(AdbTransceiver transceiver, Via6522 via, byte value, int state)
    {
        BeginSend(transceiver, via, value, state);
        return Finish(transceiver, via, Patience);
    }

    private static void BeginReceive(AdbTransceiver transceiver, Via6522 via, int state)
    {
        via.Write(AuxiliaryControl, ShiftIn);
        via.Read(ShiftRegister);
        SetState(transceiver, state);
    }

    private (byte Value, bool InterruptIsHigh) Receive(AdbTransceiver transceiver, Via6522 via, int state)
    {
        BeginReceive(transceiver, via, state);
        bool interruptIsHigh = Finish(transceiver, via, Patience);
        return (via.Read(ShiftRegister), interruptIsHigh);
    }

    private static bool HasShifted(Via6522 via) => (via.Peek(InterruptFlags) & ShiftInterrupt) != 0;

    private bool Finish(AdbTransceiver transceiver, Via6522 via, ulong patience)
    {
        ulong end = _clock + patience;
        while (!HasShifted(via))
        {
            _clock.Should().BeLessThan(end, "the transceiver clocks the byte");
            Run(transceiver, 1);
        }

        // The VIA has the last bit as the clock falls, before the transceiver raises it again.
        Run(transceiver, InterruptTime);
        return !transceiver.InterruptRequested;
    }

    // Runs a number of the VIA's cycles.
    private void Run(AdbTransceiver transceiver, ulong clocks)
    {
        for (ulong end = _clock + clocks; _clock < end;)
        {
            _clock += MacBus.ClocksPerViaCycle;
            _viaClock.Advance();
            transceiver.RunTo(_clock);
        }
    }

    // Runs while the bus's line is at a level, and gives the microseconds.
    private double Time(AdbTransceiver transceiver, bool line)
    {
        ulong start = _clock;
        while (transceiver.Bus.Line == line && _clock - start < Patience) { Run(transceiver, 1); }
        return (_clock - start) * 1e6 / MacintoshMachine.ClocksPerSecond;
    }

    // Runs to the end of the next attention, and gives the clock.
    private ulong Attention(AdbTransceiver transceiver)
    {
        ulong end = _clock + (3 * Patience);
        while (Time(transceiver, line: false) < 500)
        {
            Time(transceiver, line: true);
            _clock.Should().BeLessThan(end, "the transceiver polls the bus");
        }

        return _clock;
    }
}
