// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Msx;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The CX5M's music keyboard on the Desktop, which the host's keys play while that is on.
/// </summary>
[TestClass]
public sealed class DesktopCx5mTests
{
    /// <summary>
    ///  The keys type until they are turned to the music keyboard, and then play it by their place.
    /// </summary>
    [TestMethod]
    public void KeysPlayTheMusicKeyboard()
    {
        string folder = MsxDebugTargetTests.RomFolder();
        try
        {
            MsxDebugTargetTests.WriteCx5mRoms(folder);
            using MachineHost host = Host(folder, fmUnit: true);
            host.HoldsKeys.Should().BeTrue();
            HeldKeys held = new(key => host.HoldKey(key.Code, key.Down));
            held.Press(PhysicalKey.Z, host.KeyMapName).Should().BeFalse("it types");
            held.Press(PhysicalKey.CapsLock, host.KeyMapName).Should().BeFalse();
            held.ToggleMusic();
            held.PlaysMusic.Should().BeTrue();
            MsxMusicKeyboard keyboard = Keyboard(host);
            foreach ((PhysicalKey key, int note) in ((PhysicalKey, int)[])
                [
                    (PhysicalKey.Z, 12), (PhysicalKey.J, 22), (PhysicalKey.Slash, 28),
                    (PhysicalKey.Q, 24), (PhysicalKey.Digit2, 25), (PhysicalKey.BracketRight, 43)
                ])
            {
                held.Press(key, host.KeyMapName).Should().BeTrue();
                keyboard.IsDown(note).Should().BeTrue();
                held.Release(key).Should().BeTrue();
                keyboard.IsDown(note).Should().BeFalse();
            }

            held.Press(PhysicalKey.Comma, host.KeyMapName);
            held.Press(PhysicalKey.Q, host.KeyMapName);
            held.Release(PhysicalKey.Comma);
            keyboard.IsDown(24).Should().BeTrue("the other key for middle C is still down");
            held.ToggleMusic();
            keyboard.IsDown(24).Should().BeFalse();
            held.Press(PhysicalKey.Q, host.KeyMapName).Should().BeFalse();

            using MachineHost bare = Host(folder, fmUnit: false);
            bare.HoldsKeys.Should().BeFalse("there is no music keyboard");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static MachineHost Host(string folder, bool fmUnit) => new(new JsonObject
    {
        ["machine"] = "msx",
        ["model"] = "cx5m",
        ["romDirectory"] = folder,
        ["fmUnit"] = fmUnit
    });

    private static MsxMusicKeyboard Keyboard(MachineHost host) =>
        (typeof(MachineHost).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
            ?.GetValue(host) as MsxDebugTarget)?.Machine.Bus.FmUnit?.Keyboard
                ?? throw new AssertFailedException("No music keyboard.");
}
