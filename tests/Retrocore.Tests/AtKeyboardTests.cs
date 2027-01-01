// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  The AT's keyboard and the 8042 that it is connected to, against the AT's Technical Reference.
/// </summary>
[TestClass]
public class AtKeyboardTests
{
    private const int Clock = 1_000_000;
    private const int Millisecond = Clock / 1000;

    /// <summary>
    ///  The controller's self-test passes, its input port shows the jumpers, and the keyboard's power-on test ends in
    ///  <c>AAh</c>.
    /// </summary>
    [TestMethod]
    public void SelfTests()
    {
        AtKeyboardController controller = new(Clock) { Jumpers = 0x50 };
        controller.Write(isCommand: true, 0xAA);
        Until(controller, 160);
        controller.Read(isStatus: false).Should().Be(0x55);
        Command(controller, 0xAB).Should().Be(0x00);
        Command(controller, 0xC0).Should().Be(0xDF);
        controller.IsLocked = true;
        Command(controller, 0xC0).Should().Be(0x5F);
        controller.IsLocked = false;
        controller.Write(isCommand: true, 0xAE);
        Await(controller, 1300).Should().Be(0xAA);
    }

    /// <summary>
    ///  The self-test's answer isn't there yet when the BIOS, once the command is taken, throws away what waits for it. A
    ///  reset ends the test.
    /// </summary>
    [TestMethod]
    public void TheSelfTestTakesItsTime()
    {
        AtKeyboardController controller = new(Clock);
        controller.Write(isCommand: true, 0xAA);
        for (int clock = 0; clock < 140 * Millisecond; clock++) { controller.Clock(); }
        controller.Read(isStatus: true).Should().Be(0x08, "the command has been read, and nothing has come");
        controller.Reset();
        for (int clock = 0; clock < 200 * Millisecond; clock++) { controller.Clock(); }
        (controller.Read(isStatus: true) & 0x01).Should().Be(0);
    }

    /// <summary>
    ///  A keyboard that had its power before the machine started takes keys at once, and has nothing to say.
    /// </summary>
    [TestMethod]
    public void AKeyboardWithPowerIsReady()
    {
        AtKeyboard keyboard = new(Millisecond);
        keyboard.TakesKeys.Should().BeFalse();
        keyboard.EndPowerOn();
        keyboard.TakesKeys.Should().BeTrue();
        for (int clock = 0; clock < 2000 * Millisecond; clock++) { keyboard.Clock(isInhibited: false); }
        keyboard.Pending.Should().Be(0);
    }

    /// <summary>
    ///  A key sends the first PC's codes with the translation on, and the keyboard's own with it off, <c>F0h</c> before
    ///  the one for a key that comes up.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="code">The keyboard's code for it.</param>
    [TestMethod]
    [DataRow(PcKey.Escape, 0x76)]
    [DataRow(PcKey.A, 0x1C)]
    [DataRow(PcKey.F7, 0x83)]
    [DataRow(PcKey.LeftShift, 0x12)]
    [DataRow(PcKey.KeypadPeriod, 0x71)]
    [DataRow(AtKeyboardController.SystemRequest, 0x84)]
    public void KeysSendCodes(PcKey key, int code)
    {
        AtKeyboardController controller = Create(translate: true);
        controller.Interrupt.Should().BeFalse();
        controller.Keyboard.SetKey(key, down: true);
        Until(controller, 3);
        controller.Interrupt.Should().BeTrue();
        controller.Read(isStatus: false).Should().Be((byte)key);
        controller.Interrupt.Should().BeFalse();
        controller.Keyboard.SetKey(key, down: false);
        Await(controller, 5).Should().Be((byte)((int)key | 0x80));

        controller = Create(translate: false);
        controller.Keyboard.SetKey(key, down: true);
        Await(controller, 3).Should().Be((byte)code);
        controller.Keyboard.SetKey(key, down: false);
        Await(controller, 3).Should().Be(0xF0);
        Await(controller, 3).Should().Be((byte)code);
    }

    /// <summary>
    ///  Every key of the first PC's keyboard is there, and no two send the same.
    /// </summary>
    [TestMethod]
    public void EveryKeyHasItsCode()
    {
        AtKeyboardController controller = Create(translate: true);
        foreach (PcKey key in Enum.GetValues<PcKey>().Where(key => key <= PcKey.KeypadPeriod))
        {
            controller.Keyboard.SetKey(key, down: true);
            Await(controller, 3).Should().Be((byte)key);
            controller.Keyboard.SetKey(key, down: false);
            Await(controller, 5).Should().Be((byte)((int)key | 0x80));
        }
    }

    /// <summary>
    ///  The keys that only the PC XT's 101-key keyboard has do nothing, also when they are held.
    /// </summary>
    [TestMethod]
    public void NewerKeysDoNothing()
    {
        AtKeyboardController controller = Create(translate: true);
        foreach (PcKey key in Enum.GetValues<PcKey>().Where(key => key > PcKey.KeypadPeriod))
        {
            controller.Keyboard.SetKey(key, down: true);
            controller.Keyboard.IsDown(key).Should().BeFalse();
        }

        Run(controller, 600);
        controller.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  A key that is held repeats after half a second, ten times a second, or as the machine asks.
    /// </summary>
    [TestMethod]
    public void KeysRepeat()
    {
        AtKeyboardController controller = Create(translate: true);
        controller.Keyboard.SetKey(PcKey.A, down: true);
        Await(controller, 3).Should().Be(0x1E);
        Count(controller, 495).Should().Be(0);
        Count(controller, 1005).Should().BeInRange(10, 11);

        Send(controller, 0xF3);
        Send(controller, 0x00);
        controller.Keyboard.SetKey(PcKey.A, down: false);
        Count(controller, 10);
        controller.Keyboard.SetKey(PcKey.A, down: true);
        Count(controller, 5).Should().Be(1);
        Count(controller, 240).Should().Be(0);
        Count(controller, 1000).Should().BeInRange(29, 31);
    }

    /// <summary>
    ///  The keyboard answers its commands, and takes none while it tests itself: the controller gives up and says so.
    /// </summary>
    [TestMethod]
    public void KeyboardCommands()
    {
        AtKeyboardController controller = Create(translate: true);
        Send(controller, 0xED);
        Send(controller, 0x06);
        controller.Keyboard.Indicators.Should().Be(6);
        Ask(controller, 0xEE).Should().Be(0xEE);
        Ask(controller, 0xFE).Should().Be(0xEE);
        Ask(controller, 0x10).Should().Be(0xFE);

        // Without scanning, keys do nothing.
        Send(controller, 0xF5);
        controller.Keyboard.SetKey(PcKey.A, down: true);
        Count(controller, 20).Should().Be(0);
        Send(controller, 0xF4);
        controller.Keyboard.SetKey(PcKey.A, down: false);
        Await(controller, 5).Should().Be(0x9E);

        Send(controller, 0xFF);
        controller.Keyboard.Indicators.Should().Be(0);
        controller.Write(isCommand: false, 0xEE);
        Until(controller, 20);
        (controller.Peek(isStatus: true) & 0x20).Should().NotBe(0);
        controller.Read(isStatus: false).Should().Be(0xFE);
        Await(controller, 760).Should().Be(0xAA);
    }

    /// <summary>
    ///  A command that waits for its parameter stops the scanning. Another command in the parameter's place starts it
    ///  again after the lights', and after the rate's only Enable does here.
    /// </summary>
    [TestMethod]
    public void ParametersStopScanning()
    {
        AtKeyboardController controller = Create(translate: true);
        Send(controller, 0xED);
        controller.Keyboard.SetKey(PcKey.A, down: true);
        Count(controller, 20).Should().Be(0);
        Ask(controller, 0xEE).Should().Be(0xEE);
        controller.Keyboard.SetKey(PcKey.B, down: true);
        Await(controller, 5).Should().Be((byte)PcKey.B);

        Send(controller, 0xED);
        Send(controller, 0x00);
        controller.Keyboard.SetKey(PcKey.B, down: false);
        Await(controller, 5).Should().Be((byte)PcKey.B | 0x80);

        Send(controller, 0xF3);
        Ask(controller, 0xEE).Should().Be(0xEE);
        controller.Keyboard.SetKey(PcKey.C, down: true);
        Count(controller, 20).Should().Be(0);
        Send(controller, 0xF4);
        controller.Keyboard.SetKey(PcKey.D, down: true);
        Await(controller, 5).Should().Be((byte)PcKey.D);
    }

    /// <summary>
    ///  Keys do nothing from the keyboard's Reset command to the end of its test, and a second byte for the keyboard
    ///  waits in the input buffer until the first has gone, and takes the place of its answer.
    /// </summary>
    [TestMethod]
    public void BytesForTheKeyboardWait()
    {
        AtKeyboardController controller = Create(translate: true);
        controller.Write(isCommand: false, 0xED);
        Run(controller, 1);
        controller.Write(isCommand: false, 0x07);
        Until(controller, 5);
        controller.Read(isStatus: false).Should().Be(0xFA);
        controller.Keyboard.Indicators.Should().Be(7);

        controller.Write(isCommand: false, 0xFF);
        for (int clock = 0; clock < 5 * Millisecond && controller.Keyboard.Pending == 0; clock++)
        {
            controller.Clock();
        }

        controller.Keyboard.SetKey(PcKey.A, down: true);
        Await(controller, 5).Should().Be(0xFA);
        Await(controller, 760).Should().Be(0xAA);
        Count(controller, 1000).Should().Be(0);
    }

    /// <summary>
    ///  A command between a release's two codes leaves it a release, unless it empties the keyboard's buffer.
    /// </summary>
    [TestMethod]
    public void CommandsLeaveReleasesWhole()
    {
        AtKeyboardController controller = Create(translate: true);
        foreach (bool clears in new[] { false, true })
        {
            controller.Keyboard.SetKey(PcKey.A, down: true);
            Await(controller, 5).Should().Be(0x1E);
            controller.Keyboard.SetKey(PcKey.A, down: false);
            while (controller.Keyboard.Pending == 2) { controller.Clock(); }
            Ask(controller, clears ? (byte)0xF4 : (byte)0xEE).Should().Be(clears ? (byte)0xFA : (byte)0xEE);
            controller.Keyboard.SetKey(PcKey.B, down: true);
            if (!clears) { Await(controller, 5).Should().Be(0x9E); }
            Await(controller, 5).Should().Be((byte)PcKey.B);
            controller.Keyboard.SetKey(PcKey.B, down: false);
            Await(controller, 5).Should().Be((byte)PcKey.B | 0x80);
        }
    }

    /// <summary>
    ///  The keyboard holds sixteen codes while the machine doesn't read, and then one that says it had no room.
    /// </summary>
    [TestMethod]
    public void BufferOverruns()
    {
        AtKeyboardController controller = Create(translate: false);
        controller.Write(isCommand: true, 0xAD);
        Run(controller, 1);
        PcKey[] keys = [.. Enum.GetValues<PcKey>().Take(20)];
        foreach (PcKey key in keys) { controller.Keyboard.SetKey(key, down: true); }
        controller.Keyboard.Pending.Should().Be(17);
        controller.Write(isCommand: true, 0xAE);
        for (int index = 0; index < 16; index++) { Await(controller, 3).Should().NotBe(0); }
        Await(controller, 3).Should().Be(0);
        Count(controller, 10).Should().Be(0);
    }

    /// <summary>
    ///  The lock on the machine's front stops the keys and not the keyboard's answers, unless the command byte
    ///  overrides it, and the status shows it with the next byte.
    /// </summary>
    [TestMethod]
    public void LockStopsKeys()
    {
        AtKeyboardController controller = Create(translate: true);
        controller.IsLocked = true;
        controller.Keyboard.SetKey(PcKey.A, down: true);
        Count(controller, 10).Should().Be(0);
        controller.Write(isCommand: false, 0xEE);
        Until(controller, 5);
        (controller.Peek(isStatus: true) & 0x10).Should().Be(0);
        controller.Read(isStatus: false).Should().Be(0xEE);

        SetCommandByte(controller, 0x49);
        controller.Keyboard.SetKey(PcKey.A, down: false);
        Await(controller, 5).Should().Be(0x9E);
    }

    /// <summary>
    ///  The output port has the processor's RESET and address line 20, and commands from <c>F0h</c> up pulse its bits
    ///  for 6 µs.
    /// </summary>
    [TestMethod]
    public void OutputPort()
    {
        AtKeyboardController controller = Create(translate: true);
        controller.IsA20Enabled.Should().BeTrue();
        controller.Write(isCommand: true, 0xD1);
        Run(controller, 1);
        controller.Write(isCommand: false, 0xDD);
        Run(controller, 1);
        controller.IsA20Enabled.Should().BeFalse();
        controller.IsResetting.Should().BeFalse();
        (Command(controller, 0xD0) & 0x03).Should().Be(1);

        controller.Write(isCommand: true, 0xFE);
        int start = 0;
        while (!controller.IsResetting && start < Millisecond)
        {
            controller.Clock();
            start++;
        }

        int length = 0;
        while (controller.IsResetting && length < Millisecond)
        {
            controller.Clock();
            length++;
        }

        length.Should().Be(6);
        controller.IsA20Enabled.Should().BeFalse();
    }

    // A controller whose keyboard has finished its test, with the interrupt on.
    private static AtKeyboardController Create(bool translate)
    {
        AtKeyboardController controller = new(Clock);
        SetCommandByte(controller, (byte)(translate ? 0x41 : 0x01));
        Await(controller, 1300);
        return controller;
    }

    private static void SetCommandByte(AtKeyboardController controller, byte value)
    {
        controller.Write(isCommand: true, 0x60);
        Run(controller, 1);
        controller.Write(isCommand: false, value);
        Run(controller, 1);
    }

    private static byte Command(AtKeyboardController controller, byte command)
    {
        controller.Write(isCommand: true, command);
        return Await(controller, 1);
    }

    private static byte Ask(AtKeyboardController controller, byte value)
    {
        controller.Write(isCommand: false, value);
        return Await(controller, 5);
    }

    private static void Send(AtKeyboardController controller, byte value) => Ask(controller, value).Should().Be(0xFA);

    private static byte Await(AtKeyboardController controller, int milliseconds)
    {
        Until(controller, milliseconds);
        return controller.Read(isStatus: false);
    }

    private static void Until(AtKeyboardController controller, int milliseconds)
    {
        for (int clock = 0; clock < milliseconds * Millisecond; clock++)
        {
            if ((controller.Peek(isStatus: true) & 1) != 0) { return; }
            controller.Clock();
        }

        Assert.Fail($"No byte came in {milliseconds} ms.");
    }

    private static int Count(AtKeyboardController controller, int milliseconds)
    {
        int count = 0;
        for (int clock = 0; clock < milliseconds * Millisecond; clock++)
        {
            controller.Clock();
            if ((controller.Peek(isStatus: true) & 1) == 0) { continue; }
            controller.Read(isStatus: false);
            count++;
        }

        return count;
    }

    private static void Run(AtKeyboardController controller, int milliseconds)
    {
        for (int clock = 0; clock < milliseconds * Millisecond; clock++) { controller.Clock(); }
    }
}
