// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Reflection;
using System.Text.Json.Nodes;
using Avalonia.Input;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop moves the Alto's mouse by steps and presses its three buttons, and holds its keyset's keys,
///  through its debug target's <c>alto/mouse</c> and <c>alto/keyset</c>.
/// </summary>
[TestClass]
public sealed class DesktopAltoMouseTests
{
    /// <summary>
    ///  The Alto's mouse steps and has three buttons, left to right red, yellow and blue, each pressed and let go
    ///  apart; the Lisa's has one.
    /// </summary>
    [TestMethod]
    public void TheAltosMouseStepsWithThreeButtons()
    {
        using MachineHost host = new(new JsonObject { ["machine"] = "alto" });
        host.HasSteppingMouse.Should().BeTrue();
        host.SteppingMouseButtons.Should().Be(3);
        host.MouseSlot.Should().Be(0, "the Alto has no mouse card");

        AltoDebugTarget target = Target(host);
        host.StepMouse(3, -2, pressed: true, button: 2);
        target.Machine.Mouse.PendingMotion.Should().Be((3, -2));
        target.Machine.Mouse.Buttons.Should().Be(AltoMouseButtons.Blue);

        host.StepMouse(0, 0, pressed: true, button: 1);
        host.StepMouse(-1, 0);
        target.Machine.Mouse.PendingMotion.Should().Be((2, -2), "steps add to those still to move");
        target.Machine.Mouse.Buttons.Should().Be(AltoMouseButtons.Yellow | AltoMouseButtons.Blue, "a move leaves the buttons");

        host.StepMouse(0, 0, pressed: false, button: 2);
        target.Machine.Mouse.Buttons.Should().Be(AltoMouseButtons.Yellow);
    }

    /// <summary>
    ///  Home and the arrows hold the keyset's keys, left to right, while they are down; the other keys are typed.
    /// </summary>
    [TestMethod]
    public void HomeAndTheArrowsAreTheKeyset()
    {
        using MachineHost host = new(new JsonObject { ["machine"] = "alto" });
        host.HoldsKeys.Should().BeTrue();
        AltoMouse mouse = Target(host).Machine.Mouse;
        HeldKeys held = new(key => host.HoldKey(key.Code, key.Down));
        PhysicalKey[] keys =
        [
            PhysicalKey.Home, PhysicalKey.ArrowLeft, PhysicalKey.ArrowUp, PhysicalKey.ArrowRight, PhysicalKey.ArrowDown
        ];

        for (int i = 0; i < keys.Length; i++)
        {
            held.Press(keys[i], host.KeyMapName).Should().BeTrue();
            mouse.IsKeysetDown(i).Should().BeTrue();
        }

        held.Release(PhysicalKey.ArrowUp).Should().BeTrue();
        mouse.IsKeysetDown(2).Should().BeFalse();
        mouse.IsKeysetDown(3).Should().BeTrue();
        held.ReleaseAll();
        Enumerable.Range(0, keys.Length).Any(mouse.IsKeysetDown).Should().BeFalse();

        held.Press(PhysicalKey.A, host.KeyMapName).Should().BeFalse();
        held.Press(PhysicalKey.CapsLock, host.KeyMapName).Should().BeFalse();
    }

    private static AltoDebugTarget Target(MachineHost host) =>
        (typeof(MachineHost).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
            ?.GetValue(host) as AltoDebugTarget) ?? throw new AssertFailedException("No Alto target.");
}
