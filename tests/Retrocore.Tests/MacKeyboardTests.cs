// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh's serial keyboard and keypad on the VIA, talked to as the ROM does: a command shifted out by the
///  keyboard's clock, then the answer shifted in.
/// </summary>
[TestClass]
public class MacKeyboardTests
{
    private const byte Inquiry = 0x10;
    private const byte Instant = 0x14;
    private const byte Model = 0x16;
    private const byte Test = 0x36;
    private const byte Null = 0x7B;

    // The VIA's registers and its shift register's modes and flag.
    private const byte ShiftRegister = 10;
    private const byte AuxiliaryControl = 11;
    private const byte InterruptFlags = 13;
    private const byte ShiftOut = 0x1C;
    private const byte ShiftIn = 0x0C;
    private const byte ShiftDone = 0x04;

    private const double Millisecond = MacintoshMachine.ClocksPerSecond / 1000.0;

    private MacBus _bus = new(MacModel.Mac128K, new byte[MacModel.Mac128K.RomSize]);
    private ulong _clock;

    private MacKeyboard Keyboard => _bus.Keyboard;

    /// <summary>
    ///  Key transitions are answered in order, a release with bit 7 set, then Nulls.
    /// </summary>
    [TestMethod]
    public void InstantAnswersTransitionsInOrder()
    {
        Ask(Instant).Should().Be(Null);
        Keyboard.Press(MacKey.Shift).Should().BeTrue();
        Keyboard.Press(MacKey.A).Should().BeTrue();
        Keyboard.Press(MacKey.A).Should().BeTrue("it is down already");
        Keyboard.Release(MacKey.A);
        Keyboard.Release(MacKey.B);
        Keyboard.IsDown(MacKey.Shift).Should().BeTrue();
        Keyboard.IsDown(MacKey.A).Should().BeFalse();
        Ask(Instant).Should().Be(0x71);
        Ask(Inquiry).Should().Be(0x01);
        Ask(Instant).Should().Be(0x81);
        Ask(Instant).Should().Be(Null);
        Keyboard.Press((MacKey)0x02).Should().BeFalse("no key sends an even byte");
    }

    /// <summary>
    ///  An Inquiry with nothing to report waits a quarter of a second for a key, and is answered as soon as one moves.
    /// </summary>
    [TestMethod]
    public void InquiryWaitsForAKey()
    {
        ulong start = _clock;
        Ask(Inquiry).Should().Be(Null);
        ((_clock - start) / Millisecond).Should().BeInRange(250, 262);

        start = _clock;
        Ask(Inquiry, () => Keyboard.Press(MacKey.Y)).Should().Be(0x21);
        ((_clock - start) / Millisecond).Should().BeLessThan(20);
    }

    /// <summary>
    ///  Model Number and Test give the U.S. keyboard's and the keypad's answers. Model Number also resets the keyboard:
    ///  what waits to be reported is forgotten, and the keys that are down are reported again.
    /// </summary>
    [TestMethod]
    public void ModelNumberResetsTheKeyboard()
    {
        Ask(Test).Should().Be(0x7D);
        Keyboard.Press(MacKey.CapsLock);
        Keyboard.Press(MacKey.A);
        Keyboard.Release(MacKey.A);
        Ask(Model).Should().Be(0x03);
        Ask(Instant).Should().Be(0x73);
        Ask(Instant).Should().Be(Null);

        Keyboard.HasKeypad = true;
        Ask(Model).Should().Be(0x13);
    }

    /// <summary>
    ///  A keypad's transition is announced to an Inquiry, ahead of the keyboard's, and given to the Instant after it.
    /// </summary>
    [TestMethod]
    public void KeypadAnswersInquiryFirst()
    {
        Keyboard.Press(MacKey.Keypad5).Should().BeFalse("there is no keypad");
        Keyboard.HasKeypad = true;
        Keyboard.Press(MacKey.A);
        Keyboard.Press(MacKey.Keypad5).Should().BeTrue();
        Ask(Inquiry).Should().Be(0x79);
        Ask(Instant).Should().Be(0x2F);
        Ask(Inquiry).Should().Be(0x01);
        Keyboard.Release(MacKey.Keypad5);
        Ask(Inquiry).Should().Be(0x79);
        Ask(Instant).Should().Be(0xAF);

        Keyboard.Press(MacKey.Keypad5);
        Keyboard.HasKeypad = false;
        Keyboard.IsDown(MacKey.Keypad5).Should().BeFalse();
        Ask(Instant).Should().Be(Null, "it is unplugged");
    }

    /// <summary>
    ///  The Plus's keyboard announces its keypad's and arrow keys' transitions, in order with the others, and gives its
    ///  own model number. The separate keypad doesn't go on it.
    /// </summary>
    [TestMethod]
    public void PlusKeyboardHasItsKeypad()
    {
        UsePlus();
        Ask(Model).Should().Be(0x0B);
        Keyboard.Press(MacKey.A).Should().BeTrue();
        Keyboard.Press(MacKey.KeypadLeft).Should().BeTrue();
        Keyboard.Release(MacKey.A);
        Keyboard.Release(MacKey.KeypadLeft);
        Ask(Inquiry).Should().Be(0x01);
        Ask(Inquiry).Should().Be(0x79);
        Ask(Instant).Should().Be(0x0D);
        Ask(Inquiry).Should().Be(0x81);
        Ask(Inquiry).Should().Be(0x79);
        Ask(Instant).Should().Be(0x8D);
        Ask(Instant).Should().Be(Null);

        Keyboard.Press(MacKey.Enter).Should().BeFalse("its one Enter is the keypad's");
        Type("\u0003").Should().Equal(0x79, 0x19, 0x79, 0x99);

        Keyboard.HasBuiltInKeypad.Should().BeTrue();
        Keyboard.HasKeypad.Should().BeFalse();
        Action plugIn = () => Keyboard.HasKeypad = true;
        plugIn.Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  The Plus's keyboard adds Shift to its keypad's keys that are Shift with an arrow key, as Apple's firmware
    ///  does in MAME: each line has the keys that move, in capitals as they go down, and the bytes that follow.
    /// </summary>
    /// <param name="moves">The keys: P the keypad's plus, T its asterisk, S Shift, L the left arrow and A.</param>
    /// <param name="expected">The bytes that Instants get, in hexadecimal.</param>
    [TestMethod]
    [DataRow("PTpt", "71790D 717905 F1798D F17985")]
    [DataRow("PTtp", "71790D 717905 F17985 F1798D")]
    [DataRow("PSps", "71790D F171 798D F1")]
    [DataRow("PSsp", "71790D F171 F1 F1798D")]
    [DataRow("SPsp", "71 71790D F1 F1798D")]
    [DataRow("PLlp", "71790D F1790D 798D F1798D")]
    [DataRow("LPpl", "790D 71790D F1798D 798D")]
    [DataRow("PAap", "71790D F101 81 F1798D")]
    [DataRow("SPTtps", "71 71790D 717905 7985 798D F1")]
    public void PlusKeyboardAddsShift(string moves, string expected)
    {
        UsePlus();
        foreach (char move in moves)
        {
            MacKey key = char.ToUpperInvariant(move) switch
            {
                'P' => MacKey.KeypadPlus,
                'T' => MacKey.KeypadMultiply,
                'S' => MacKey.Shift,
                'L' => MacKey.KeypadLeft,
                _ => MacKey.A
            };

            if (char.IsUpper(move)) { Keyboard.Press(key).Should().BeTrue(); }
            else { Keyboard.Release(key); }
        }

        Drain().Should().Equal(Convert.FromHexString(expected.Replace(" ", "", StringComparison.Ordinal)));
    }

    /// <summary>
    ///  The keypad keys that only the Plus has, and the arrow keys as characters, are refused by a keyboard without
    ///  them.
    /// </summary>
    [TestMethod]
    public void ArrowsNeedAKeypad()
    {
        Keyboard.Type(0x1C).Should().BeFalse("there is no keypad");
        Keyboard.HasKeypad = true;
        Keyboard.Press(MacKey.KeypadPlus).Should().BeFalse("the separate keypad has it as Shift with an arrow");
        Keyboard.Type(0x1C).Should().BeTrue();
        Keyboard.HasKeypad = false;
        Type("a").Should().Equal(0x01, 0x81);

        UsePlus();
        Keyboard.Press(MacKey.KeypadDivide).Should().BeTrue();
        Keyboard.Press(MacKey.KeypadEquals).Should().BeTrue();
        Drain().Should().Equal(0x71, 0x79, 0x1B, 0x71, 0x79, 0x11);
        Keyboard.ReleaseAll();
        Drain();
        Type("\u001C\u001D\u001E\u001F").Should().Equal(
            0x79, 0x0D, 0x79, 0x8D,
            0x79, 0x05, 0x79, 0x85,
            0x79, 0x1B, 0x79, 0x9B,
            0x79, 0x11, 0x79, 0x91);
    }

    /// <summary>
    ///  A command the keyboard doesn't know gets no answer; it takes another a quarter of a second later.
    /// </summary>
    [TestMethod]
    public void UnknownCommandIsNotAnswered()
    {
        Send(0x20);
        ulong start = _clock;
        Turn();
        Wait(milliseconds: 200).Should().BeFalse();
        _bus.Via.Read(ShiftRegister);
        Ask(Test).Should().Be(0x7D);
        ((_clock - start) / Millisecond).Should().BeInRange(250, 262);
    }

    /// <summary>
    ///  With the data left low after a command, there is no answer: the keyboard clocks in another in time.
    /// </summary>
    [TestMethod]
    public void DataLeftLowAsksForAnotherCommand()
    {
        Send(Test);
        ulong start = _clock;
        _bus.Via.Write(ShiftRegister, Model);
        Wait(milliseconds: 300).Should().BeTrue("the keyboard clocked the command in");
        ((_clock - start) / Millisecond).Should().BeInRange(250, 256);
        Turn();
        Wait(milliseconds: 20).Should().BeTrue();
        _bus.Via.Read(ShiftRegister).Should().Be(0x03);
    }

    /// <summary>
    ///  The clock's cycles are 400 µs for a command, 180 of them low, and 330 µs for an answer, 160 of them low.
    /// </summary>
    [TestMethod]
    public void ClockKeepsItsTimes()
    {
        List<(double Time, bool Level)> edges = [];
        _bus.Via.Write(AuxiliaryControl, ShiftOut);
        _bus.Via.Write(ShiftRegister, Test);
        Watch(edges, 16);
        Turn();
        Watch(edges, 32);
        for (int i = 0; i < 31; i++)
        {
            edges[i].Level.Should().Be((i & 1) != 0);
            if (i == 15) { continue; }
            double expected = i < 16 ? (i & 1) == 0 ? 180 : 220 : (i & 1) == 0 ? 160 : 170;
            (edges[i + 1].Time - edges[i].Time).Should().BeApproximately(expected, 3);
        }

        _bus.Via.Read(ShiftRegister).Should().Be(0x7D);
    }

    /// <summary>
    ///  Typing holds each key for its time, with Shift for the characters that need it.
    /// </summary>
    [TestMethod]
    public void TypingPressesKeys()
    {
        IReadOnlyList<byte> bytes = Type("aA?\r");
        bytes.Should().Equal(
            0x01, 0x81,
            0x71, 0x01, 0x81, 0xF1,
            0x71, 0x59, 0xD9, 0xF1,
            0x49, 0xC9);

        // Command with Q.
        Type("\u0091").Should().Equal(0x6F, 0x19, 0x99, 0xEF);

        Keyboard.Press(MacKey.B);
        Type("bc").Should().Equal(0x17, 0x11, 0x91);
        Keyboard.IsDown(MacKey.B).Should().BeTrue("typing doesn't release it");
        Keyboard.Release(MacKey.B);
        Ask(Instant).Should().Be(0x97);

        // A small letter lifts Caps Lock, which goes down again, unless it was let go meanwhile.
        Keyboard.Press(MacKey.CapsLock);
        Type("aB").Should().Equal(0x73, 0xF3, 0x01, 0x81, 0x73, 0x71, 0x17, 0x97, 0xF1);
        Keyboard.Type('a');
        for (int i = 0; i < 60 && !Keyboard.IsDown(MacKey.A); i++) { RunFor(milliseconds: 1); }
        Keyboard.Release(MacKey.CapsLock);
        RunFor(milliseconds: 100);
        Keyboard.IsDown(MacKey.CapsLock).Should().BeFalse();
        Drain().Should().Equal(0xF3, 0x01, 0x81);

        // As a character without Shift lifts a held one.
        Keyboard.Press(MacKey.Shift);
        Type("-_").Should().Equal(0x71, 0xF1, 0x37, 0xB7, 0x71, 0x37, 0xB7);
        Keyboard.Release(MacKey.Shift);
        Ask(Instant).Should().Be(0xF1);

        // Pressing the reset switch lets go of a typed key, not of one held.
        Keyboard.Press(MacKey.CapsLock);
        Keyboard.Type('a');
        Keyboard.Type('b');
        for (int i = 0; i < 60 && !Keyboard.IsDown(MacKey.A); i++) { RunFor(milliseconds: 1); }
        Keyboard.StopTyping();
        Keyboard.Pending.Should().Be(0);
        (Keyboard.IsDown(MacKey.A), Keyboard.IsDown(MacKey.CapsLock)).Should().Be((false, true));
        Keyboard.Release(MacKey.CapsLock);

        // Pressed while typing holds them, a key and Shift stay down too.
        Keyboard.Type('B');
        for (int i = 0; i < 60 && !Keyboard.IsDown(MacKey.B); i++) { RunFor(milliseconds: 1); }
        Keyboard.IsDown(MacKey.B).Should().BeTrue("typing holds it");
        Keyboard.Press(MacKey.B);
        Keyboard.Press(MacKey.Shift);
        RunFor(milliseconds: 100);
        Keyboard.Pending.Should().Be(0);
        Keyboard.IsDown(MacKey.B).Should().BeTrue();
        Keyboard.IsDown(MacKey.Shift).Should().BeTrue();
        Keyboard.ReleaseAll();

        Keyboard.Type('é').Should().BeFalse();
        Keyboard.Type(0x1B).Should().BeFalse("the keyboard has no Escape");
        Keyboard.Pending.Should().Be(0);

        Keyboard.Type('x');
        for (int i = 0; i < 60 && !Keyboard.IsDown(MacKey.X); i++) { RunFor(milliseconds: 1); }
        Keyboard.IsDown(MacKey.X).Should().BeTrue();
        RunFor(milliseconds: 45);
        Keyboard.IsDown(MacKey.X).Should().BeTrue("its time is 50 ms");
        RunFor(milliseconds: 10);
        Keyboard.IsDown(MacKey.X).Should().BeFalse();

        Keyboard.Type('x');
        for (int i = 0; i < 60 && !Keyboard.IsDown(MacKey.X); i++) { RunFor(milliseconds: 1); }
        Keyboard.IsDown(MacKey.X).Should().BeTrue();
        Keyboard.ReleaseAll();
        Keyboard.IsDown(MacKey.X).Should().BeFalse();
        Keyboard.Pending.Should().Be(0);
    }

    /// <summary>
    ///  Every printable ASCII character has a key, each key's two characters different.
    /// </summary>
    [TestMethod]
    public void EveryCharacterHasItsKey()
    {
        HashSet<(MacKey, bool)> used = [];
        for (int code = ' '; code < 127; code++)
        {
            MacKeyboard.TryMap(code, out MacKey key, out bool shift).Should().BeTrue();
            Enum.IsDefined(key).Should().BeTrue();
            used.Add((key, shift)).Should().BeTrue($"{(char)code} has its own key");
        }

        MacKeyboard.TryMap('"', out MacKey quote, out bool shifted).Should().BeTrue();
        (quote, shifted).Should().Be((MacKey.Quote, true));
        MacKeyboard.TryMap('0', out MacKey zero, out _).Should().BeTrue();
        zero.Should().Be(MacKey.D0);
    }

    // Types text and gives the bytes Instants get until it is done.
    private List<byte> Type(string text)
    {
        foreach (char character in text) { Keyboard.Type(character).Should().BeTrue(); }
        List<byte> bytes = [];
        while (Keyboard.Pending > 0) { bytes.Add(Ask(Instant)); }

        // The last release may have come after the last answer.
        bytes.AddRange(Drain());
        bytes.RemoveAll(value => value == Null);
        return bytes;
    }

    // Gives the bytes that wait.
    private List<byte> Drain()
    {
        List<byte> bytes = [];
        for (byte value = Ask(Instant); value != Null; value = Ask(Instant)) { bytes.Add(value); }
        return bytes;
    }

    private void UsePlus()
    {
        _bus = new(MacModel.MacPlus, new byte[MacModel.MacPlus.RomSize]);
        _clock = 0;
    }

    private byte Ask(byte command, Action? meanwhile = null)
    {
        Send(command);
        Turn();
        if (meanwhile is not null)
        {
            RunFor(milliseconds: 5);
            meanwhile();
        }

        Wait(milliseconds: 300).Should().BeTrue("the keyboard answers");
        byte answer = _bus.Via.Read(ShiftRegister);

        // The ROM leaves the line alone until it has seen to the answer.
        _bus.Via.Write(AuxiliaryControl, 0);
        RunFor(milliseconds: 1);
        return answer;
    }

    // Has the keyboard clock a command out of the VIA.
    private void Send(byte command)
    {
        _bus.Via.Write(AuxiliaryControl, ShiftOut);
        _bus.Via.Write(ShiftRegister, command);
        Wait(milliseconds: 300).Should().BeTrue("the keyboard clocks the command in");
    }

    // Turns the data around, after the clock's last rise.
    private void Turn()
    {
        RunFor(milliseconds: 0.25);
        _bus.Via.Write(AuxiliaryControl, ShiftIn);
        _bus.Via.Read(ShiftRegister);
    }

    private void Watch(List<(double Time, bool Level)> edges, int count)
    {
        bool level = _bus.Via.CB1;
        while (edges.Count < count)
        {
            RunFor(milliseconds: 0.001);
            if (_bus.Via.CB1 == level) { continue; }
            level = !level;
            edges.Add((_clock * 1000 / Millisecond, level));
        }
    }

    private bool Wait(int milliseconds)
    {
        ulong end = _clock + (ulong)(milliseconds * Millisecond);
        while (_clock < end)
        {
            if ((_bus.Via.Peek(InterruptFlags) & ShiftDone) != 0) { return true; }
            RunFor(milliseconds: 0.002);
        }

        return false;
    }

    // Runs the board on in steps of eight clocks, about a bus cycle.
    private void RunFor(double milliseconds)
    {
        ulong end = _clock + (ulong)(milliseconds * Millisecond);
        do
        {
            _clock += 8;
            _bus.RunTo(_clock);
        }
        while (_clock < end);
    }
}
