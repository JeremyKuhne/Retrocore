// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.AtariST;

namespace Retrocore.Tests;

/// <summary>
///  The Atari ST's keyboard: its map of characters, and its firmware's reports of the keys, the mouse and the
///  joysticks over the serial line, as <em>Intelligent Keyboard Protocol</em> (Atari, 26 February 1985) has them.
/// </summary>
[TestClass]
public class StKeyboardTests
{
    private const uint Control = 0xFF_FC00;
    private const uint Data = 0xFF_FC02;

    /// <summary>
    ///  The characters of a United States keyboard, with Shift where they need it.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <param name="key">Its key.</param>
    /// <param name="shift">Whether it needs Shift.</param>
    [TestMethod]
    [DataRow('a', StKey.A, false)]
    [DataRow('Z', StKey.Z, true)]
    [DataRow('1', StKey.D1, false)]
    [DataRow(')', StKey.D0, true)]
    [DataRow('~', StKey.Backquote, true)]
    [DataRow('\\', StKey.Backslash, false)]
    [DataRow('/', StKey.Slash, false)]
    [DataRow(' ', StKey.Space, false)]
    [DataRow('\r', StKey.Return, false)]
    [DataRow('\b', StKey.Backspace, false)]
    [DataRow('\u001b', StKey.Escape, false)]
    [DataRow('\u007f', StKey.Delete, false)]
    public void Characters(char character, StKey key, bool shift)
    {
        StKeyboard.TryMap(character, out StKey mapped, out bool shifted).Should().BeTrue();
        (mapped, shifted).Should().Be((key, shift));
    }

    /// <summary>
    ///  Every key is in the matrix, and every printable character has a key.
    /// </summary>
    [TestMethod]
    public void EveryKeyIsWired()
    {
        StKeyboard keyboard = StBoard.Create().Keyboard;
        foreach (StKey key in Enum.GetValues<StKey>())
        {
            keyboard.SetKey(key, down: true);
            keyboard.IsDown(key).Should().BeTrue();
        }

        keyboard.ReleaseAll();
        keyboard.IsDown(StKey.A).Should().BeFalse();
        for (char character = ' '; character < 127; character++) { keyboard.Type(character).Should().BeTrue(); }
        keyboard.Type(0).Should().BeFalse();
        keyboard.Type('\n').Should().BeFalse();
        Action press = () => keyboard.SetKey((StKey)0x37, down: true);
        press.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Atari's firmware answers a reset with <c>$F1</c> and sends each key's scan code as it goes down and, with bit 7
    ///  set, as it comes up.
    /// </summary>
    [TestMethod]
    public void FirmwareSendsScanCodes()
    {
        StBus bus = StartFirmware();
        foreach (StKey key in Enum.GetValues<StKey>())
        {
            bus.Keyboard.SetKey(key, down: true);
            Received(bus, 1).Should().Equal((byte)key);
            bus.Keyboard.SetKey(key, down: false);
            Received(bus, 1).Should().Equal((byte)((int)key | 0x80));
        }
    }

    /// <summary>
    ///  The mouse's steps come in relative reports, whose header has the left button on bit 1 and the right one on
    ///  bit 0. The firmware leaves out the step at which a wheel changes its direction.
    /// </summary>
    [TestMethod]
    public void FirmwareCountsTheMouse()
    {
        StBus bus = StartFirmware();
        bus.Keyboard.SetMouseButtons(left: true, right: false);
        Received(bus, 3).Should().Equal(0xFA, 0, 0);
        bus.Keyboard.SetMouseButtons(left: false, right: true);
        Received(bus, 3).Should().Equal(0xF9, 0, 0);
        bus.Keyboard.SetMouseButtons(left: false, right: false);
        Received(bus, 3).Should().Equal(0xF8, 0, 0);
        Moved(bus, 5, 5);
        Moved(bus, 30, 20).Should().Be((30, 20));
        Moved(bus, -31, -21).Should().Be((-30, -20));
        Moved(bus, -30, -20).Should().Be((-30, -20));
    }

    /// <summary>
    ///  Told to report the joysticks (<c>$14</c>), the firmware sends each one's directions and fire button.
    /// </summary>
    [TestMethod]
    public void FirmwareReportsJoysticks()
    {
        StBus bus = StartFirmware();
        Send(bus, 0x14);
        Received(bus, 1).Should().BeEmpty();
        bus.Keyboard.Joystick1 = StJoystick.Up | StJoystick.Right;
        Received(bus, 2).Should().Equal(0xFF, 0x09);
        bus.Keyboard.Joystick1 = StJoystick.Fire;
        byte[] fire = [.. Received(bus, 2), .. Received(bus, 2)];
        fire[^2..].Should().Equal(0xFF, 0x80);
        bus.Keyboard.Joystick1 = StJoystick.None;
        Received(bus, 2).Should().Equal(0xFF, 0x00);
        bus.Keyboard.Joystick0 = StJoystick.Down | StJoystick.Left;
        Received(bus, 2).Should().Equal(0xFE, 0x06);
    }

    // Moves the mouse and adds up the reports.
    private static (int X, int Y) Moved(StBus bus, int right, int down)
    {
        bus.Keyboard.MoveMouse(right, down);
        int x = 0;
        int y = 0;
        for (byte[] report = Received(bus, 3); report.Length == 3; report = Received(bus, 3))
        {
            report[0].Should().Be(0xF8);
            x += (sbyte)report[1];
            y += (sbyte)report[2];
        }

        return (x, y);
    }

    // The board with Atari's firmware, past its tests at power-up and its answer to a reset, and its 6850 as TOS
    // sets it.
    private static StBus StartFirmware()
    {
        StBus bus = new(StModel.St, StBoard.Rom(), StRoms.LoadOrSkip("st/keyboard.u1"));
        bus.WriteByte(Control, 0x03);
        bus.WriteByte(Control, 0x96);
        bus.RunTo(StMachine.ClocksPerSecond);
        Received(bus, 1);
        Send(bus, 0x80);
        Send(bus, 0x01);
        ulong sent = bus.Glue.NextSlot;
        while ((bus.ReadByte(Control) & 1) == 0 && bus.Glue.NextSlot < sent + StMachine.ClocksPerSecond)
        {
            bus.RunTo(bus.Glue.NextSlot + 1024);
        }

        Received(bus, 1).Should().Equal(0xF1);
        return bus;
    }

    // Sends a byte once the 6850 has room for it.
    private static void Send(StBus bus, byte value)
    {
        for (int i = 0; i < 1000 && (bus.ReadByte(Control) & 2) == 0; i++) { bus.RunTo(bus.Glue.NextSlot + 16); }
        (bus.ReadByte(Control) & 2).Should().Be(2);
        bus.WriteByte(Data, value);
        bus.RunTo(bus.Glue.NextSlot + 1024);
    }

    // Reads bytes from the keyboard, each within a fifth of a second.
    private static byte[] Received(StBus bus, int count)
    {
        List<byte> received = [];
        ulong clock = bus.Glue.NextSlot;
        for (ulong end = clock + (StMachine.ClocksPerSecond / 5); clock < end && received.Count < count; clock += 64)
        {
            bus.RunTo(clock);
            if ((bus.ReadByte(Control) & 1) == 0) { continue; }
            received.Add((byte)bus.ReadByte(Data));
            end = clock + (StMachine.ClocksPerSecond / 5);
        }

        return [.. received];
    }
}
