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
    ///  Running several keyboard cycles at a stable ACIA level agrees with running one cycle at a time.
    /// </summary>
    [TestMethod]
    public void RunMatchesSingleCycles()
    {
        StBus batch = StBoard.Create();
        StBus single = StBoard.Create();
        foreach (StBus bus in new[] { batch, single })
        {
            bus.KeyboardAcia.Write(0, 0x96);
            bus.KeyboardAcia.Write(1, 0x80);
            bus.Keyboard.Type('A');
            bus.Keyboard.MoveMouse(5, -3);
        }

        for (int tick = 0; tick < 800; tick++)
        {
            batch.KeyboardAcia.ClockTransmit();
            single.KeyboardAcia.ClockTransmit();
            batch.Keyboard.Run(16);
            for (int cycle = 0; cycle < 16; cycle++) { single.Keyboard.Run(1); }
            Assert.AreEqual(single.Keyboard.Sends, batch.Keyboard.Sends);
        }

        batch.Keyboard.Run(80_123);
        for (int cycle = 0; cycle < 80_123; cycle++) { single.Keyboard.Run(1); }
        Assert.AreEqual(single.Keyboard.Processor.CycleCount, batch.Keyboard.Processor.CycleCount);
        Assert.AreEqual(single.Keyboard.Processor.Registers, batch.Keyboard.Processor.Registers);
        Assert.IsTrue(single.Keyboard.Processor.Ram.SequenceEqual(batch.Keyboard.Processor.Ram));
        Assert.AreEqual(single.Keyboard.Pending, batch.Keyboard.Pending);
        Assert.AreEqual(single.Keyboard.PendingRight, batch.Keyboard.PendingRight);
        Assert.AreEqual(single.Keyboard.PendingDown, batch.Keyboard.PendingDown);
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

    /// <summary>
    ///  An inquiry gets the command that sets what it asks about, and its parameters, in eight bytes.
    /// </summary>
    [TestMethod]
    public void FirmwareTellsItsModes()
    {
        StBus bus = StartFirmware();
        Ask(0x88).Should().Equal(0xF6, 0x08, 0, 0, 0, 0, 0, 0);
        Ask(0x8B).Should().Equal(0xF6, 0x0B, 1, 1, 0, 0, 0, 0);
        Ask(0x94).Should().Equal(0xF6, 0x14, 0, 0, 0, 0, 0, 0);
        SendAll(bus, 0x0A, 5, 7);
        Ask(0x88).Should().Equal(0xF6, 0x0A, 5, 7, 0, 0, 0, 0);
        SendAll(bus, 0x12);
        Ask(0x92).Should().Equal(0xF6, 0x12, 0, 0, 0, 0, 0, 0);

        byte[] Ask(byte inquiry)
        {
            Send(bus, inquiry);
            return Received(bus, 9);
        }
    }

    /// <summary>
    ///  The clock goes over the ends of a second, a day, a month and a year, with a leap day each fourth year. A byte
    ///  with a letter among its digits leaves its part of the time alone.
    /// </summary>
    /// <param name="set">The time to set, in hexadecimal.</param>
    /// <param name="next">The time a second later.</param>
    [TestMethod]
    [DataRow("870228235959", "870301000000")]
    [DataRow("880228235959", "880229000000")]
    [DataRow("880229235959", "880301000000")]
    [DataRow("920228235959", "920229000000")]
    [DataRow("900430235959", "900501000000")]
    [DataRow("991231235959", "000101000000")]
    [DataRow("FFFFFF1234F1", "870605123401")]
    public void FirmwareKeepsTheTime(string set, string next)
    {
        StBus bus = StartFirmware();
        SendAll(bus, [0x1B, .. Convert.FromHexString("870605040300")]);
        SendAll(bus, [0x1B, .. Convert.FromHexString(set)]);
        bus.RunTo(bus.Glue.NextSlot + (StMachine.ClocksPerSecond * 21UL / 20));
        Send(bus, 0x1C);
        Received(bus, 7).Should().Equal([0xFC, .. Convert.FromHexString(next)]);
    }

    /// <summary>
    ///  Each step moves the mouse's position by the scale, where Atari's document has the scale as the steps for one.
    ///  Choosing to keep the position doesn't reset it, where the document says it does.
    /// </summary>
    [TestMethod]
    public void FirmwareKeepsTheMousesPosition()
    {
        StBus bus = StartFirmware();
        SendAll(bus, 0x09, 0x01, 0x40, 0x00, 0xC8);
        SendAll(bus, 0x0C, 2, 3);
        bus.Keyboard.MoveMouse(21, 11);
        Received(bus, 1).Should().BeEmpty();
        byte[] moved = Position();
        moved[0].Should().Be(0xF7);
        int across = (moved[2] << 8) | moved[3];
        int down = (moved[4] << 8) | moved[5];
        across.Should().BeInRange(40, 42);
        down.Should().BeInRange(30, 33);
        SendAll(bus, 0x09, 0x01, 0x40, 0x00, 0xC8);
        Position()[2..].Should().Equal(moved[2..]);
        SendAll(bus, 0x0E, 0, 0x01, 0x30, 0x00, 0x05);
        Position()[2..].Should().Equal(0x01, 0x30, 0x00, 0x05);
        bus.Keyboard.MoveMouse(20, -20);
        Received(bus, 1).Should().BeEmpty();
        Position()[2..].Should().Equal(0x01, 0x40, 0x00, 0x00);

        byte[] Position()
        {
            Send(bus, 0x0D);
            return Received(bus, 6);
        }
    }

    /// <summary>
    ///  The firmware loads and reads its own memory. It takes the byte that follows a load as the second of a command
    ///  whose first is the last byte loaded: here <c>$07</c>, which sets what the mouse's buttons do.
    /// </summary>
    [TestMethod]
    public void FirmwareTakesTheLastLoadedByteAsACommand()
    {
        StBus bus = StartFirmware();
        SendAll(bus, 0x20, 0x00, 0xB0, 2, 6, 7);
        Send(bus, 0x8B);
        Received(bus, 1).Should().BeEmpty("it was the parameter of $07");
        Send(bus, 0x8B);
        Received(bus, 8).Should().Equal(0xF6, 0x0B, 6, 7, 0, 0, 0, 0);
        foreach (byte value in (byte[])[0x21, 0x00, 0xB0]) { Send(bus, value); }
        Received(bus, 8).Should().Equal(0xF6, 0x20, 6, 7, 1, 1, 0x8B, 0);
    }

    /// <summary>
    ///  After a reset command whose second byte is wrong, the firmware runs the next command at its first byte, with
    ///  parameters that earlier commands left.
    /// </summary>
    [TestMethod]
    public void FirmwareMisreadsTheCommandAfterARefusedReset()
    {
        StBus bus = StartFirmware();
        SendAll(bus, 0x0B, 3, 4);
        SendAll(bus, 0x80, 0x02);
        SendAll(bus, 0x0B, 5, 6);
        Send(bus, 0x8B);
        Received(bus, 8).Should().Equal(0xF6, 0x0B, 2, 4, 0, 0, 0, 0);
    }

    /// <summary>
    ///  A load of memory leaves out the bytes of 0, and stores those after them too early.
    /// </summary>
    [TestMethod]
    public void FirmwareLoadsNoZeros()
    {
        StBus bus = StartFirmware();
        SendAll(bus, 0x20, 0x00, 0xB0, 3, 6, 0, 7);
        bus.RunTo(bus.Glue.NextSlot + (StMachine.ClocksPerSecond / 5));
        Send(bus, 0x8B);
        Received(bus, 8).Should().Equal(0xF6, 0x0B, 6, 7, 0, 0, 0, 0);
    }

    /// <summary>
    ///  After a load of no bytes the firmware answers nothing more, until a break resets it.
    /// </summary>
    [TestMethod]
    public void FirmwareStopsAfterALoadOfNothing()
    {
        StBus bus = StartFirmware();
        SendAll(bus, 0x20, 0x00, 0xB0, 0);
        for (int i = 0; i < 10; i++) { Send(bus, 0x8B); }
        Received(bus, 1).Should().BeEmpty();
        bus.WriteByte(Control, 0xF6);
        bus.RunTo(bus.Glue.NextSlot + (StMachine.ClocksPerSecond / 2));
        bus.WriteByte(Control, 0x96);
        Received(bus, 1).Should().Equal(0xF1);
    }

    /// <summary>
    ///  A mouse that goes a step back and a step on again moves on by one each time.
    /// </summary>
    [TestMethod]
    public void FirmwareCountsATremblingMouse()
    {
        StBus bus = StartFirmware();
        Moved(bus, 5, 5);
        for (int i = 0; i < 3; i++)
        {
            Moved(bus, -1, -1).Should().Be((0, 0));
            Moved(bus, 1, 1).Should().Be((1, 1));
        }
    }

    /// <summary>
    ///  Told to watch the fire button (<c>$18</c>), the firmware sends its samples, and the keys still too.
    /// </summary>
    [TestMethod]
    public void FirmwareReportsKeysWhileItWatchesTheFireButton()
    {
        StBus bus = StartFirmware();
        Send(bus, 0x18);
        Received(bus, 20).Should().Equal(new byte[20]);
        bus.Keyboard.SetKey(StKey.Space, down: true);
        Received(bus, 100).Should().ContainSingle(value => value == 0x39);
        bus.Keyboard.SetKey(StKey.Space, down: false);
        bus.Keyboard.Joystick1 = StJoystick.Fire;
        Received(bus, 100)[^20..].Should().OnlyContain(value => value == 0xFF);
    }

    private static void SendAll(StBus bus, params ReadOnlySpan<byte> values)
    {
        foreach (byte value in values) { Send(bus, value); }
        bus.RunTo(bus.Glue.NextSlot + (StMachine.ClocksPerSecond / 100));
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
        StBus bus = new(StModel.St, StBoard.Rom(), StRoms.Keyboard);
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

        // The firmware notes the switches and starts to follow them after it has answered.
        bus.RunTo(bus.Glue.NextSlot + (StMachine.ClocksPerSecond / 100));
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
