// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using System.Reflection;
using System.Text.Json.Nodes;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop moves the Lisa's, the Macintosh's and the Atari ST's mice by steps, through their debug targets'
///  <c>lisa/mouse</c>, <c>mac/mouse</c> and <c>atarist/mouse</c>, where an Apple II's mouse card is put at a place.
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
    ///  The Macintosh's mouse steps as the Lisa's does, and Ctrl with a letter types Command with it.
    /// </summary>
    [TestMethod]
    public void MacintoshMouseStepsAndCtrlIsCommand()
    {
        string folder = MacDebugTargetTests.RomFolder();
        try
        {
            using MachineHost host = new(new JsonObject { ["machine"] = "mac128k", ["romDirectory"] = folder });
            host.SteppingMouseButtons.Should().Be(1);
            MacDebugTarget target = (typeof(MachineHost).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
                ?.GetValue(host) as MacDebugTarget) ?? throw new AssertFailedException("No Macintosh target.");

            host.StepMouse(3, -2, pressed: true);
            MacMouse mouse = target.Machine.Bus.Mouse;
            (mouse.PendingRight, mouse.PendingDown, mouse.ButtonPressed).Should().Be((3L, -2L, true));

            host.HoldsKeys.Should().BeTrue();
            host.HoldKey(AdbKeyboard.Option, down: true);
            target.Machine.Bus.Keyboard.IsDown(MacKey.Option).Should().BeTrue();
            host.HoldKey(AdbKeyboard.Option, down: false);
            target.Machine.Bus.Keyboard.IsDown(MacKey.Option).Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        KeyMap.Code("mac128k", Key.Q, KeyModifiers.Control).Should().Be(MacKeyboard.CommandA + 16);
        KeyMap.Code("mac512k", Key.Enter, KeyModifiers.None).Should().Be(13);
        KeyMap.Code("macplus", Key.Enter, KeyModifiers.None).Should().Be(13);
        KeyMap.Code("macplus", Key.Left, KeyModifiers.None).Should().Be(28);
        KeyMap.Code("macplus", Key.Escape, KeyModifiers.None).Should().BeNull();
        KeyMap.Code("macse", Key.Escape, KeyModifiers.None).Should().Be(27);
        KeyMap.Code("macse", Key.Q, KeyModifiers.Control).Should().Be(MacKeyboard.CommandA + 16);
        KeyMap.Code("mac512k", Key.Left, KeyModifiers.None).Should().BeNull("its keyboard has no arrows");
        KeyMap.Code("lisa", Key.Q, KeyModifiers.Control).Should().Be(17);
    }

    /// <summary>
    ///  The host's keys hold the Macintosh's by their place, those that each model has.
    /// </summary>
    [TestMethod]
    public void MacintoshKeysAreHeld()
    {
        Held("mac128k", PhysicalKey.ControlLeft).Should().Be(MacKey.Command);
        Held("macplus", PhysicalKey.ControlRight).Should().Be(MacKey.Command);
        Held("macse", PhysicalKey.ControlLeft).Should().Be(MacKey.Command);
        Held("macse", PhysicalKey.ControlRight).Should().Be(MacKey.Control);
        foreach (string machine in (ReadOnlySpan<string>)["mac128k", "mac512k", "macplus", "macse"])
        {
            bool keypad = machine is "macplus" or "macse";
            Held(machine, PhysicalKey.AltLeft).Should().Be(MacKey.Option);
            Held(machine, PhysicalKey.AltRight).Should().Be(MacKey.Option);
            Held(machine, PhysicalKey.Q).Should().Be(MacKey.Q);
            Held(machine, PhysicalKey.Backquote).Should().Be(MacKey.Grave);
            Held(machine, PhysicalKey.Enter).Should().Be(MacKey.Return);
            Held(machine, PhysicalKey.ArrowUp).Should().Be(keypad ? MacKey.KeypadUp : null);
            Held(machine, PhysicalKey.NumPadEnter).Should().Be(keypad ? MacKey.KeypadEnter : null);
            Held(machine, PhysicalKey.NumPadAdd).Should().Be(keypad ? MacKey.KeypadPlus : null);
            Held(machine, PhysicalKey.Escape).Should().Be(machine == "macse" ? MacKey.Escape : null);
        }

        static MacKey? Held(string machine, PhysicalKey key)
        {
            List<(byte Code, bool Down)> sent = [];
            return new HeldKeys(sent.Add).Press(key, machine) ? MacKeyboard.FromAdbCode(sent[0].Code) : null;
        }
    }

    /// <summary>
    ///  The Atari ST's mouse steps once for two dots of its color picture, has a left and a right button, and the
    ///  host's keys hold the ST's by their place, Caps Lock too.
    /// </summary>
    [TestMethod]
    public void AtariStMouseStepsAndKeysAreHeld()
    {
        string folder = StDebugTargetTests.RomFolder();
        try
        {
            using MachineHost host = new(new JsonObject { ["machine"] = "atarist", ["romDirectory"] = folder });
            host.SteppingMouseButtons.Should().Be(2);
            ((int[])[0, 1, 2, 3]).Select(host.HasMouseButton).Should().Equal(true, false, true, false);
            host.HasKeyJoystick.Should().BeTrue();
            StKeyboard keyboard = ((typeof(MachineHost).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
                ?.GetValue(host) as StDebugTarget) ?? throw new AssertFailedException("No Atari ST target."))
                .Machine.Bus.Keyboard;

            host.StepMouse(3, -1, pressed: true);
            (keyboard.PendingRight, keyboard.PendingDown).Should().Be((1, 0), "a dot of low resolution is two of the picture's");
            host.StepMouse(1, -1);
            (keyboard.PendingRight, keyboard.PendingDown).Should().Be((2, -1), "what was left of a step counts");
            keyboard.MouseButtons.Should().Be((true, false));
            host.StepMouse(0, 0, pressed: true, button: 2);
            host.StepMouse(0, 0, pressed: false);
            keyboard.MouseButtons.Should().Be((false, true));

            host.HoldsKeys.Should().BeTrue();
            host.HoldKey((byte)StKey.Alternate, down: true);
            keyboard.IsDown(StKey.Alternate).Should().BeTrue();
            host.HoldKey((byte)StKey.Alternate, down: false);
            keyboard.IsDown(StKey.Alternate).Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        List<(byte Code, bool Down)> sent = [];
        HeldKeys held = new(sent.Add);
        foreach ((PhysicalKey key, StKey st) in (ReadOnlySpan<(PhysicalKey, StKey)>)
        [
            (PhysicalKey.Q, StKey.Q),
            (PhysicalKey.Digit0, StKey.D0),
            (PhysicalKey.ShiftRight, StKey.RightShift),
            (PhysicalKey.AltRight, StKey.Alternate),
            (PhysicalKey.CapsLock, StKey.CapsLock),
            (PhysicalKey.F10, StKey.F10),
            (PhysicalKey.PageUp, StKey.Help),
            (PhysicalKey.PageDown, StKey.Undo),
            (PhysicalKey.NumPadEnter, StKey.KeypadEnter)
        ])
        {
            held.Press(key, "atarist").Should().BeTrue();
            held.Press(key, "atarist").Should().BeTrue("the host's repeats hold nothing more");
            held.Release(key).Should().BeTrue();
            sent.Should().Equal(((byte)st, true), ((byte)st, false));
            sent.Clear();
        }

        held.Press(PhysicalKey.F11, "atarist").Should().BeFalse();
    }

    /// <summary>
    ///  A Macintosh's second disk plugs its external drive in, and leaves with it.
    /// </summary>
    [TestMethod]
    public void MacintoshExternalDriveTakesItsDisk()
    {
        JsonObject two = new() { ["machine"] = "mac128k", ["disks"] = new JsonArray("a.dc42", "b.dc42") };
        MachineChoice drive = (MachineCatalog.Find(two) ?? throw new AssertFailedException("No Macintosh."))
            .Choices.Single(choice => choice.Option == "externalDrive");

        MachineCatalog.Value(drive, two).Should().Be(expected: true);
        JsonObject one = MachineCatalog.WithSetting(two, drive, value: false);
        one.ToJsonString().Should().Be(new JsonObject
        {
            ["machine"] = "mac128k",
            ["disks"] = new JsonArray("a.dc42")
        }.ToJsonString());

        MachineCatalog.Value(drive, one).Should().Be(expected: false);
        MachineCatalog.WithSetting(one, drive, value: true)["externalDrive"]?.GetValue<bool>().Should().BeTrue();
    }

    /// <summary>
    ///  The Macintosh SE's third disk puts in its upper drive, and stays there when the external one's leaves.
    /// </summary>
    [TestMethod]
    public void MacintoshSEUpperDriveTakesItsDisk()
    {
        JsonObject three = new() { ["machine"] = "macse", ["disks"] = new JsonArray("a.img", "b.img", "c.img") };
        CatalogMachine machine = MachineCatalog.Find(three) ?? throw new AssertFailedException("No Macintosh SE.");
        MachineChoice[] choices = [.. machine.Choices];
        MachineChoice external = choices.Single(choice => choice.Option == "externalDrive");
        MachineChoice upper = choices.Single(choice => choice.Option == "upperDrive");
        MachineCatalog.Value(external, three).Should().Be(expected: true);
        MachineCatalog.Value(upper, three).Should().Be(expected: true);

        JsonObject two = MachineCatalog.WithSetting(three, external, value: false);
        two["disks"]?.ToJsonString().Should().Be("""["a.img",null,"c.img"]""");
        MachineCatalog.Value(external, two).Should().Be(expected: false);
        MachineCatalog.Value(upper, two).Should().Be(expected: true);

        JsonObject one = MachineCatalog.WithSetting(three, upper, value: false);
        one["disks"]?.ToJsonString().Should().Be("""["a.img","b.img"]""");
        MachineCatalog.Value(upper, one).Should().Be(expected: false);
    }

    /// <summary>
    ///  A drive or a printer's card added to an open machine changes what the Speed panel is built from, so its row
    ///  appears, and goes again with the card.
    /// </summary>
    /// <param name="action">The action that adds the card.</param>
    /// <param name="isDisk">Whether the card has a disk drive, rather than something that prints.</param>
    [TestMethod]
    [DataRow("addDiskII", true)]
    [DataRow("addSuperSerialImageWriter", false)]
    public void CardsAddedToAnOpenMachineChangeTheSpeedPanel(string action, bool isDisk)
    {
        using MachineHost host = new(new JsonObject { ["machine"] = "apple2" });
        bool Has() => isDisk ? host.HasMedia(tape: false) : host.HasPrintOrSerial;
        string before = MachineControls.Offers(host, hasBeam: true);
        Has().Should().BeFalse();

        host.HardwareAction("slot5", action, new JsonObject { ["sectors"] = 16 }).Should().BeNull();
        Has().Should().BeTrue();
        MachineControls.Offers(host, hasBeam: true).Should().NotBe(before);

        host.HardwareAction("slot5", "removeCard", []).Should().BeNull();
        Has().Should().BeFalse();
        MachineControls.Offers(host, hasBeam: true).Should().Be(before);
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
