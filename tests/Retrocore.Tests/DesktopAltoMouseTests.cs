// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Reflection;
using System.Text.Json.Nodes;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop moves the Alto's mouse by steps and presses its three buttons, through its debug target's
///  <c>alto/mouse</c>.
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

        AltoDebugTarget target = (typeof(MachineHost).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
            ?.GetValue(host) as AltoDebugTarget) ?? throw new AssertFailedException("No Alto target.");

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
}
