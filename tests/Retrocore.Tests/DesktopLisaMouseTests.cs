// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Reflection;
using System.Text.Json.Nodes;
using Retrocore.Desktop;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop moves the Lisa's mouse by steps, through its debug target's <c>lisa/mouse</c>, where an Apple II's
///  mouse card is put at a place.
/// </summary>
[TestClass]
public sealed class DesktopLisaMouseTests
{
    /// <summary>
    ///  The Lisa has a mouse that steps, whose steps and button reach the machine's mouse; an Apple II has none.
    /// </summary>
    [TestMethod]
    public void TheLisasMouseSteps()
    {
        string folder = LisaDebugTargetTests.RomFolder();
        try
        {
            using MachineHost host = new(new JsonObject { ["machine"] = "lisa", ["romDirectory"] = folder });
            host.HasSteppingMouse.Should().BeTrue();
            host.SteppingMouseButtons.Should().Be(1);
            host.MouseSlot.Should().Be(0, "the Lisa has no mouse card");

            LisaDebugTarget target = (typeof(MachineHost).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
                ?.GetValue(host) as LisaDebugTarget) ?? throw new AssertFailedException("No Lisa target.");

            host.StepMouse(3, -2, pressed: true);
            target.Machine.Mouse.PendingRight.Should().Be(3);
            target.Machine.Mouse.PendingDown.Should().Be(-2);
            target.Machine.Mouse.ButtonPressed.Should().BeTrue();

            host.StepMouse(-1, 0);
            target.Machine.Mouse.PendingRight.Should().Be(2, "steps add to those still to move");
            target.Machine.Mouse.ButtonPressed.Should().BeTrue("a move without a button leaves it");
            host.StepMouse(0, 0, pressed: false);
            target.Machine.Mouse.ButtonPressed.Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        using MachineHost apple = new(new JsonObject { ["machine"] = "apple2" });
        apple.HasSteppingMouse.Should().BeFalse("an Apple II's mouse card is put at a place");
    }

    /// <summary>
    ///  Cached mouse slot, sound modes, and refresh snapshots reflect card changes made through hardware actions.
    /// </summary>
    [TestMethod]
    public void HardwareChangesRefreshCachedMouseAndSoundModes()
    {
        using MachineHost host = new(new JsonObject { ["machine"] = "apple2" });
        host.MouseSlot.Should().Be(0);
        host.SoundModes.Should().Equal("off", "speaker");

        host.HardwareAction("slot4", "addMouse", []).Should().BeNull();
        host.MouseSlot.Should().Be(4);

        host.HardwareAction("slot4", "removeCard", []).Should().BeNull();
        host.MouseSlot.Should().Be(0);

        host.HardwareAction("slot4", "addMockingboard", []).Should().BeNull();
        host.SoundModes.Should().Equal("off", "speaker", "mockingboard");

        JsonObject saved = host.Capture();
        host.HardwareAction("slot4", "removeCard", []).Should().BeNull();
        host.SoundModes.Should().Equal("off", "speaker");

        host.Restore(saved).Should().BeEmpty();
        host.SoundModes.Should().Equal("off", "speaker", "mockingboard");

        MachineHostSnapshot snapshot = host.SnapshotRefresh(includeBasic: true);
        snapshot.Hardware.Should().BeEquivalentTo(host.Hardware());
        snapshot.Devices.Should().BeEquivalentTo(host.DeviceStates());
    }
}
