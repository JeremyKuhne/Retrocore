// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The 8251 USART, against Intel's data sheets.
/// </summary>
[TestClass]
public class Usart8251Tests
{
    // 16 clocks a bit, 8 data bits, no parity, 1 stop bit.
    private const byte EightNoneOne = 0x4E;

    // Transmit and receive enable, DTR and RTS.
    private const byte Enable = 0x27;

    private static Usart8251 Ready(Usart8251Model model = Usart8251Model.I8251A, byte mode = EightNoneOne)
    {
        Usart8251 usart = new(model);
        usart.Write(1, mode);
        usart.Write(1, Enable);
        return usart;
    }

    private static void Run(Usart8251 usart, int cycles)
    {
        for (int cycle = 0; cycle < cycles; cycle++) { usart.Tick(); }
    }

    /// <summary>
    ///  A character's time follows from the mode's clock factor, length, parity and stop bits.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="clocks">The transmit clocks a character takes.</param>
    [TestMethod]
    [DataRow((byte)0x4E, 160)]
    [DataRow((byte)0xCE, 176)]
    [DataRow((byte)0x8E, 168)]
    [DataRow((byte)0xFA, 176)]
    [DataRow((byte)0x4F, 640)]
    [DataRow((byte)0x4D, 10)]
    [DataRow((byte)0x42, 112)]
    [DataRow((byte)0x0C, 8)]
    [DataRow((byte)0x1C, 9)]
    public void TheModeSetsTheCharacterTime(byte mode, int clocks)
    {
        Usart8251 usart = Ready(mode: mode);
        usart.CyclesPerCharacter.Should().Be(clocks);
        usart.CyclesPerClock = 13;
        usart.CyclesPerCharacter.Should().Be(clocks * 13);
    }

    /// <summary>
    ///  Control bytes go to the mode, then commands; synchronous modes take one or two sync characters between.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="syncCharacters">The sync characters that follow the mode.</param>
    [TestMethod]
    [DataRow((byte)0x4E, 0)]
    [DataRow((byte)0x8C, 1)]
    [DataRow((byte)0x0C, 2)]
    public void SyncCharactersComeBetweenTheModeAndTheCommand(byte mode, int syncCharacters)
    {
        Usart8251 usart = new();
        usart.Write(1, mode);
        for (int i = 0; i < syncCharacters; i++)
        {
            usart.Write(1, Enable);
            usart.Command.Should().Be(0);
        }

        usart.Write(1, Enable);
        usart.Mode.Should().Be(mode);
        usart.Command.Should().Be(Enable);
        usart.DataTerminalReady.Should().BeTrue();
        usart.RequestToSend.Should().BeTrue();
    }

    /// <summary>
    ///  The data sheet's worst-case setup, three zeros and an internal reset, reaches the mode from any state.
    /// </summary>
    /// <param name="written">The zeros written before.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void ThreeZerosAndAResetReachTheMode(int written)
    {
        Usart8251 usart = new();
        for (int i = 0; i < written; i++) { usart.Write(1, 0); }
        for (int i = 0; i < 3; i++) { usart.Write(1, 0); }
        usart.Write(1, 0x40);
        usart.Write(1, EightNoneOne);
        usart.Write(1, Enable);
        usart.Mode.Should().Be(EightNoneOne);
        usart.Command.Should().Be(Enable);
    }

    /// <summary>
    ///  A character moves to the idle shift register, which frees the buffer, and leaves after its time; a second
    ///  waits for it, and TxE comes when both have gone.
    /// </summary>
    [TestMethod]
    public void TransmitIsDoubleBuffered()
    {
        Usart8251 usart = Ready();
        List<byte> sent = [];
        usart.Transmitted = sent.Add;
        usart.Status.Should().Be(Usart8251.TransmitReadyBit | Usart8251.TransmitEmptyBit);
        usart.Write(0, 0x41);
        usart.Status.Should().Be(0);
        usart.Tick();
        usart.Status.Should().Be(Usart8251.TransmitReadyBit);
        usart.Write(0, 0x42);
        Run(usart, 159);
        sent.Should().BeEmpty();
        usart.Tick();
        sent.Should().Equal(0x41);
        usart.Status.Should().Be(Usart8251.TransmitReadyBit);
        Run(usart, 160);
        sent.Should().Equal(0x41, 0x42);
        usart.Status.Should().Be(Usart8251.TransmitReadyBit | Usart8251.TransmitEmptyBit);
    }

    /// <summary>
    ///  With the transmitter disabled, the 8251's TxRDY status bit is low as its pin is; the 8251A's shows the buffer.
    /// </summary>
    /// <param name="model">The version of the chip.</param>
    /// <param name="status">The status expected.</param>
    [TestMethod]
    [DataRow(Usart8251Model.I8251, (byte)0x04)]
    [DataRow(Usart8251Model.I8251A, (byte)0x05)]
    public void StatusWhileDisabled(Usart8251Model model, byte status)
    {
        Usart8251 usart = Ready(model);
        usart.Write(1, 0);
        usart.Status.Should().Be(status);
        usart.TransmitReady.Should().BeFalse();

        usart.Write(1, Enable);
        usart.ClearToSend = false;
        usart.Status.Should().Be(status);
        usart.TransmitReady.Should().BeFalse();
    }

    /// <summary>
    ///  A character that could go out before the transmitter is disabled still does on the 8251A, and waits on the 8251.
    /// </summary>
    /// <param name="model">The version of the chip.</param>
    /// <param name="expected">What is expected.</param>
    [TestMethod]
    [DataRow(Usart8251Model.I8251, 1)]
    [DataRow(Usart8251Model.I8251A, 2)]
    public void DisablingTheTransmitter(Usart8251Model model, int expected)
    {
        Usart8251 usart = Ready(model);
        List<byte> sent = [];
        usart.Transmitted = sent.Add;
        usart.Write(0, 0x41);
        usart.Tick();
        usart.Write(0, 0x42);
        usart.Write(1, 0);
        Run(usart, 1000);
        sent.Should().HaveCount(expected);

        usart.Write(1, Enable);
        Run(usart, 1000);
        sent.Should().Equal(0x41, 0x42);
    }

    /// <summary>
    ///  A character written while the transmitter is disabled waits for it, and lowers TxE only on the 8251.
    /// </summary>
    /// <param name="model">The version of the chip.</param>
    /// <param name="empty">Whether TxE is high.</param>
    [TestMethod]
    [DataRow(Usart8251Model.I8251, false)]
    [DataRow(Usart8251Model.I8251A, true)]
    public void WritingWhileDisabled(Usart8251Model model, bool empty)
    {
        Usart8251 usart = Ready(model);
        List<byte> sent = [];
        usart.Transmitted = sent.Add;
        usart.Write(1, 0);
        usart.Write(0, 0x41);
        Run(usart, 1000);
        sent.Should().BeEmpty();
        usart.TransmitEmpty.Should().Be(empty);
        usart.Write(1, Enable);
        usart.TransmitEmpty.Should().BeFalse();
        Run(usart, 1000);
        sent.Should().Equal(0x41);
    }

    /// <summary>
    ///  CTS holds the transmitter, and a break loses what leaves during it.
    /// </summary>
    [TestMethod]
    public void ClearToSendAndBreak()
    {
        Usart8251 usart = Ready();
        List<byte> sent = [];
        usart.Transmitted = sent.Add;
        usart.ClearToSend = false;
        usart.Write(0, 0x41);
        Run(usart, 1000);
        sent.Should().BeEmpty();
        usart.ClearToSend = true;
        Run(usart, 1000);
        sent.Should().Equal(0x41);

        usart.Write(1, Enable | 0x08);
        usart.Break.Should().BeTrue();
        usart.Write(0, 0x42);
        Run(usart, 1000);
        sent.Should().Equal(0x41);
    }

    /// <summary>
    ///  A new character replaces one not read, and the overrun flag stays until an error reset command.
    /// </summary>
    [TestMethod]
    public void AnOverrunLosesTheOlderCharacter()
    {
        Usart8251 usart = Ready();
        usart.CanReceive.Should().BeTrue();
        usart.Receive(0x41);
        usart.CanReceive.Should().BeFalse();
        usart.Receive(0x42);
        (usart.Status & (Usart8251.ReceiveReadyBit | Usart8251.OverrunBit)).Should().Be(0x12);
        usart.Peek(0).Should().Be(0x42);
        usart.Read(0).Should().Be(0x42);
        (usart.Status & (Usart8251.ReceiveReadyBit | Usart8251.OverrunBit)).Should().Be(0x10);
        usart.Write(1, Enable | 0x10);
        (usart.Status & Usart8251.OverrunBit).Should().Be(0);
    }

    /// <summary>
    ///  A disabled receiver holds RxRDY reset and takes nothing.
    /// </summary>
    [TestMethod]
    public void ADisabledReceiverTakesNothing()
    {
        Usart8251 usart = Ready();
        usart.Receive(0x41);
        usart.ReceiveReady.Should().BeTrue();
        usart.Write(1, 0x01);
        usart.ReceiveReady.Should().BeFalse();
        usart.CanReceive.Should().BeFalse();
        usart.Receive(0x42);
        usart.Write(1, Enable);
        usart.ReceiveReady.Should().BeFalse();
    }

    /// <summary>
    ///  Characters shorter than 8 bits have zeros above them.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="expected">What is expected.</param>
    [TestMethod]
    [DataRow((byte)0x42, (byte)0x1F)]
    [DataRow((byte)0x46, (byte)0x3F)]
    [DataRow((byte)0x4A, (byte)0x7F)]
    [DataRow((byte)0x4E, (byte)0xFF)]
    public void TheCharacterLengthMasksData(byte mode, byte expected)
    {
        Usart8251 usart = Ready(mode: mode);
        byte sent = 0;
        usart.Transmitted = value => sent = value;
        usart.Receive(0xFF);
        usart.Read(0).Should().Be(expected);
        usart.Write(0, 0xFF);
        Run(usart, 1000);
        sent.Should().Be(expected);
    }

    /// <summary>
    ///  A reset drops the characters and errors, turns the outputs off and waits for a mode; DSR follows its input.
    /// </summary>
    /// <param name="command">Whether the reset is the command, rather than the input.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AResetStartsOver(bool command)
    {
        Usart8251 usart = Ready();
        List<byte> sent = [];
        usart.Transmitted = sent.Add;
        usart.DataSetReady = true;
        usart.Receive((byte)'1');
        usart.Receive((byte)'2');
        usart.Write(0, 0x41);
        usart.Tick();
        if (command) { usart.Write(1, 0x40); }
        else { usart.Reset(); }

        Run(usart, 1000);
        sent.Should().BeEmpty();
        usart.Status.Should().Be(0x85);
        usart.RequestToSend.Should().BeFalse();
        usart.DataTerminalReady.Should().BeFalse();
        usart.Write(1, EightNoneOne);
        usart.Mode.Should().Be(EightNoneOne);
        usart.Command.Should().Be(0);
    }
}
