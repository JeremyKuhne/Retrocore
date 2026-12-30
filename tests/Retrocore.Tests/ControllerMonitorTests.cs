// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Input;
using Retrocore.Machines.Devices;
using SDL3;
using System.Collections.Concurrent;

namespace Retrocore.Tests;

/// <summary>
///  Tests reading game controllers for several at once, as a machine and the buttons that leave a launcher's game do.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class ControllerMonitorTests
{
    private static readonly TimeSpan s_limit = TimeSpan.FromSeconds(30);

    /// <summary>
    ///  Each monitor is told of a controller that connects and of what is pressed on it, one started later too, and one
    ///  that was let go of is told nothing more while the other still is.
    /// </summary>
    [TestMethod]
    public void EveryMonitorSeesTheControllers()
    {
        BlockingCollection<bool> first = [];
        BlockingCollection<bool> second = [];
        using ControllerMonitor machine = new(states => first.Add(LeaveButtons.Held(states)));
        if (!first.TryTake(out bool held, s_limit)) { Assert.Inconclusive($"SDL is not here: {machine.Error}"); }
        held.Should().BeFalse();

        SDL.VirtualJoystickDesc pad = new();
        SDL.InitInterface(ref pad);
        pad.Type = SDL.JoystickType.Gamepad;
        pad.NAxes = (ushort)SDL.GamepadAxis.Count;
        pad.NButtons = (ushort)SDL.GamepadButton.Count;
        uint id = SDL.AttachVirtualJoystick(in pad);
        if (id == 0) { Assert.Inconclusive($"SDL makes no virtual controller: {SDL.GetError()}"); }
        IntPtr joystick = SDL.OpenJoystick(id);
        try
        {
            ControllerMonitor leaving = new(states => second.Add(LeaveButtons.Held(states)));
            try
            {
                second.TryTake(out held, s_limit).Should().BeTrue("one that starts later is told of the controllers as they are");
                Press(SDL.GamepadButton.Back, down: true);
                Press(SDL.GamepadButton.Start, down: true);
                Until(first, held: true);
                Until(second, held: true);
                Press(SDL.GamepadButton.Back, down: false);
                Until(first, held: false);
                Until(second, held: false);
            }
            finally
            {
                leaving.Dispose();
            }

            while (second.TryTake(out _)) { }
            Press(SDL.GamepadButton.Back, down: true);
            Until(first, held: true);
            second.Should().BeEmpty();
        }
        finally
        {
            SDL.CloseJoystick(joystick);
            SDL.DetachVirtualJoystick(id);
        }

        void Press(SDL.GamepadButton button, bool down) =>
            SDL.SetJoystickVirtualButton(joystick, (int)button, down).Should().BeTrue(SDL.GetError());

        static void Until(BlockingCollection<bool> told, bool held)
        {
            using CancellationTokenSource limit = new(s_limit);
            while (told.Take(limit.Token) != held) { }
        }
    }

    /// <summary>
    ///  Back and Start leave a game only when both are down on the same controller.
    /// </summary>
    [TestMethod]
    public void BackAndStartOfOneControllerLeave()
    {
        LeaveButtons.Held([Pad(ControllerButtons.Back | ControllerButtons.Start | ControllerButtons.South)]).Should().BeTrue();
        LeaveButtons.Held([Pad(ControllerButtons.Back), Pad(ControllerButtons.Start)]).Should().BeFalse();
        LeaveButtons.Held([]).Should().BeFalse();

        static ControllerState Pad(ControllerButtons buttons) => new("Pad", 0, 0, buttons, 0, 0);
    }
}
