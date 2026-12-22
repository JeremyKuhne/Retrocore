// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Retrocore.Cpu.W65C816;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop holds the Apple IIgs's keys and moves its mouse through its debug target's requests.
/// </summary>
[TestClass]
public sealed class DesktopApple2gsTests
{
    /// <summary>
    ///  A key and the mouse reach the machine's: a movement's dots are two for a step while the screen shows 320 dots
    ///  or text, an odd one waiting for the next, and one with 640.
    /// </summary>
    [TestMethod]
    public void KeysAndTheMouseReachTheMachine()
    {
        string folder = Apple2gsDebugTargetTests.RomFolder();
        try
        {
            JsonObject configuration = new()
            {
                ["machine"] = "apple2gs",
                ["romDirectory"] = folder,
                ["controllers"] = false
            };

            using MachineHost host = new(configuration);
            host.HoldsKeys.Should().BeTrue();
            host.SteppingMouseButtons.Should().Be(1);
            Apple2gsDebugTarget target = (typeof(MachineHost).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
                ?.GetValue(host) as Apple2gsDebugTarget) ?? throw new AssertFailedException("No Apple IIgs target.");

            AdbKeyboard keyboard = target.Machine.Keyboard ?? throw new AssertFailedException("No keyboard.");
            AdbMouse mouse = target.Machine.Mouse ?? throw new AssertFailedException("No mouse.");
            host.HoldKey(AdbKeyboard.Command, down: true);
            keyboard.IsDown(AdbKeyboard.Command).Should().BeTrue();
            target.Requests["apple2gs/key"](new JsonObject { ["releaseAll"] = true });
            keyboard.IsDown(AdbKeyboard.Command).Should().BeFalse();

            host.StepMouse(5, -2, pressed: true);
            mouse.Pending.Should().Be((2, -2));
            mouse.Button.Should().BeTrue();
            host.StepMouse(1, 0);
            mouse.Pending.Should().Be((3, -2), "the dot left over makes a step");
            mouse.Button.Should().BeTrue("a move leaves the button");

            // Super Hi-Res, whose lines' control bytes choose 640 dots.
            target.Machine.Bus.Write(0xE0_C029, W65C816BusAccess.Data, 0x80);
            target.Machine.Bus.MegaII.Ram.Slice(0x1_9D00, 200).Fill(0x80);
            host.StepMouse(5, 0, pressed: false);
            mouse.Pending.Should().Be((8, -2));
            mouse.Button.Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        using MachineHost apple = new(new JsonObject { ["machine"] = "apple2" });
        apple.HoldsKeys.Should().BeFalse("an Apple II's keys are typed");
    }

    /// <summary>
    ///  A key goes down once while either of the host's keys for it, or a latch, holds it; Caps Lock turns over with
    ///  each press; and losing the keyboard lets go of the keys held but not of the latched ones.
    /// </summary>
    [TestMethod]
    public void HeldKeysGoDownAndUpOnce()
    {
        List<(byte, bool)> sent = [];
        HeldKeys keys = new(sent.Add);
        keys.Press(PhysicalKey.ShiftLeft, "apple2gs").Should().BeTrue();
        keys.Press(PhysicalKey.ShiftLeft, "apple2gs").Should().BeTrue("a repeat is the key's too");
        keys.Press(PhysicalKey.ShiftRight, "apple2gs");
        keys.Release(PhysicalKey.ShiftLeft).Should().BeTrue();
        Sent().Should().BeEquivalentTo([(AdbKeyboard.Shift, true)]);
        keys.Release(PhysicalKey.ShiftRight);
        Sent().Should().Equal((AdbKeyboard.Shift, false));
        keys.Press(PhysicalKey.F5, "apple2gs").Should().BeFalse("the Apple IIgs has no F5");
        keys.Release(PhysicalKey.F5).Should().BeFalse();

        keys.ToggleLatch(AdbKeyboard.Command);
        keys.Press(PhysicalKey.AltLeft, "apple2gs");
        keys.Press(PhysicalKey.CapsLock, "apple2gs");
        keys.Press(PhysicalKey.CapsLock, "apple2gs").Should().BeTrue("held down, it stays as it is");
        keys.Release(PhysicalKey.CapsLock);
        keys.Press(PhysicalKey.Q, "apple2gs");
        Sent().Should().Equal((AdbKeyboard.Command, true), (AdbKeyboard.CapsLock, true), ((byte)0x0C, true));
        keys.ReleaseAll();
        Sent().Should().Equal(((byte)0x0C, false));
        keys.IsDown(AdbKeyboard.Command).Should().BeTrue("it is latched");
        keys.Press(PhysicalKey.CapsLock, "apple2gs");
        keys.ToggleLatch(AdbKeyboard.Command);
        Sent().Should().Equal((AdbKeyboard.CapsLock, false), (AdbKeyboard.Command, false));

        (byte, bool)[] Sent()
        {
            (byte, bool)[] all = [.. sent];
            sent.Clear();
            return all;
        }
    }
}
