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

    private readonly ClassicMacBus _bus = new(new byte[MacModel.Mac128K.RomSize], MacModel.Mac128K.RamSize);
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
        do
        {
            bytes.Add(Ask(Instant));
        }
        while (bytes[^1] != Null);

        bytes.RemoveAll(value => value == Null);
        return bytes;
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
