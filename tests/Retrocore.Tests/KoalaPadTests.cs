// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The KoalaPad on the machines Koala and Radio Shack sold one for, against the KoalaPad Touch Tablet Owner's Manual
///  (version two), the KoalaWare Instant Programmer's Guide (Atari Version) and the TRS-80 Touch Pad Owner's Manual.
/// </summary>
[TestClass]
public sealed class KoalaPadTests
{
    /// <summary>
    ///  The Apple II's pad is paddles 0 and 1 and push buttons 0, the left, and 1, the right. Lifted, both paddles read
    ///  under 10, which no place on the pad does.
    /// </summary>
    [TestMethod]
    public void AppleIIReadsThePadAsPaddles()
    {
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(Pad());
        ((bool?)target.DeviceState()["koalaPad"]).Should().BeTrue();
        target.Hardware().Single(row => row.Id == "gamePort").Value.Should().Be("KoalaPad");
        CheckGamePort(target, target.Machine.Bus.GamePort);

        // Retrocore Desktop starts the game controllers itself, and must not take the port from the pad.
        target.ReadControllers();
        target.Machine.Bus.GamePort.Paddle(0).Should().Be(6);
    }

    /// <summary>
    ///  The Apple IIgs has the Apple II's game port.
    /// </summary>
    [TestMethod]
    public void AppleIIgsReadsThePadAsPaddles()
    {
        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(Pad());
        ((bool?)target.DeviceState()["koalaPad"]).Should().BeTrue();
        CheckGamePort(target, target.Machine.Bus.MegaII.GamePort);
    }

    /// <summary>
    ///  The manual's programs for the 64 and the 128's own registers: 54297 and 54298, through the SID, which the kernal
    ///  leaves reading control port 1. The buttons are the joystick's left and right.
    /// </summary>
    [TestMethod]
    public void C64And128ReadThePadInPort1()
    {
        using (C64DebugTarget c64 = C64DebugTarget.Launch(Pad()))
        {
            c64.Machine.Run(3_000_000);
            Peek().Should().Be((6, 6));
            Touch(c64, 1, 0, left: true);
            c64.Machine.Run(20_000);
            Peek().Should().Be((255, 10));
            (c64.Machine.Bus.Cia1.PortBInput & 0x1F).Should().Be(0b1_1011);

            // Port 1 has no joystick for the keys to push, and the game controller has port 2.
            c64.Requests["retro/joystick"](new() { ["port"] = 1, ["up"] = true });
            c64.ApplyControllers([new("Pad", 0, 0, ControllerButtons.Up), new("Pad", 0, 0, ControllerButtons.Down)]);
            c64.Machine.Run(20_000);
            (c64.Machine.Bus.Cia1.PortBInput & 0x1F).Should().Be(0b1_1011);
            c64.Machine.Bus.Joystick2.Should().Be(CommodoreJoystick.Up);

            (byte X, byte Y) Peek() => (c64.Machine.Bus.Peek(54297), c64.Machine.Bus.Peek(54298));
        }

        using C128DebugTarget c128 = C128DebugTarget.Launch(Pad());
        c128.Machine.Run(3_000_000);
        (c128.Machine.Bus.Sid.Peek(0x19), c128.Machine.Bus.Sid.Peek(0x1A)).Should().Be(((byte)6, (byte)6));
        Touch(c128, 0, 1, right: true);
        c128.Machine.Run(20_000);
        (c128.Machine.Bus.Sid.Peek(0x19), c128.Machine.Bus.Sid.Peek(0x1A)).Should().Be(((byte)10, (byte)255));
        (c128.Machine.Bus.Cia1.PortBInput & 0x1F).Should().Be(0b1_0111);
    }

    /// <summary>
    ///  The manual's program for the VIC-20: 36872 and 36873. The buttons are the joystick's left and right.
    /// </summary>
    [TestMethod]
    public void Vic20ReadsThePad()
    {
        using Vic20DebugTarget target = Vic20DebugTarget.Launch(Pad());
        (target.Machine.Bus.Peek(36872), target.Machine.Bus.Peek(36873)).Should().Be(((byte)6, (byte)6));
        Touch(target, 0, 1, left: true, right: true);
        (target.Machine.Bus.Peek(36872), target.Machine.Bus.Peek(36873)).Should().Be(((byte)10, (byte)255));
        target.Machine.Bus.Joystick.Should().Be(CommodoreJoystick.Left | CommodoreJoystick.Right);
        target.Requests["retro/joystick"](new() { ["port"] = 1, ["up"] = true });
        target.Machine.Bus.Joystick.Should().Be(CommodoreJoystick.Left | CommodoreJoystick.Right);
    }

    /// <summary>
    ///  The guide's facts for the Atari, through the OS: up to 228 on each axis, under 4 but not 0 with the pad not
    ///  touched, and <c>STICK(0)</c> 11 for the button that is <c>PTRIG(0)</c>, the left, 7 for the other and 3 for both.
    /// </summary>
    [TestMethod]
    public void AtariReadsThePadAsPaddles()
    {
        using AtariDebugTarget target = AtariDebugTarget.Launch(Pad());
        AtariMachineTests.RunToReady(target.Machine);
        Read().Should().Be((3, 3, 15));
        Touch(target, 1, 0, left: true);
        Read().Should().Be((228, 4, 11));
        Touch(target, 0, 1, left: false, right: true);
        Read().Should().Be((4, 228, 7));
        Touch(target, 0, 1, left: true, right: true);
        target.Controllers.ApplyControllers([new("Pad", 0, 0, ControllerButtons.Down)]);
        target.Requests["retro/joystick"](new() { ["port"] = 1, ["fire"] = true });
        Read().Should().Be((4, 228, 3));
        target.Machine.Bus.Gtia.Triggers.Should().Be(0);
        target.Machine.Bus.Peek(0x0279).Should().Be(13, "the game controller is port 2's joystick");

        // PADDL0, PADDL1 and STICK0.
        (int X, int Y, int Stick) Read()
        {
            for (int frame = 0; frame < 4; frame++)
            {
                target.Machine.RunFrame();
            }

            return (target.Machine.Bus.Peek(0x0270), target.Machine.Bus.Peek(0x0271), target.Machine.Bus.Peek(0x0278));
        }
    }

    /// <summary>
    ///  The TRS-80 Touch Pad is the Color Computer's right joystick, 0 to 63 each way, both its buttons that joystick's;
    ///  the game controller has the left one.
    /// </summary>
    [TestMethod]
    public void ColorComputerReadsThePadAsTheRightJoystick()
    {
        using CocoDebugTarget target = CocoDebugTarget.Launch(Pad());
        Machines.Coco.CocoJoysticks joysticks = target.Machine.Bus.Joysticks;
        (joysticks.Axis(0), joysticks.Axis(1), joysticks.Axis(2)).Should().Be((1, 1, 32));
        Touch(target, 1, 0, right: true);
        (joysticks.Axis(0), joysticks.Axis(1), joysticks.Buttons).Should().Be((63, 2, 1));
        Touch(target, 0.5, 0.5, left: true, right: false);
        (joysticks.Axis(0), joysticks.Axis(1), joysticks.Buttons).Should().Be((33, 33, 1));
        Touch(target, 0.5, 0.5, left: false);
        joysticks.Buttons.Should().Be(0);
        target.Hardware().Single(row => row.Id == "koalaPad").Value.Should().Be("TRS-80 Touch Pad");
    }

    /// <summary>
    ///  A port with something else in it is no joystick's: the game controllers go to the others in turn.
    /// </summary>
    [TestMethod]
    public void ControllersSkipATakenPort()
    {
        JoystickPosition?[] ports = new JoystickPosition?[3];
        using JoystickPorts joysticks = new(count: 2, first: 1, (port, stick) => ports[port] = stick) { TakenPort = 1 };
        joysticks.Request(new() { ["port"] = 1, ["up"] = true });
        joysticks.Apply([new("Pad", 0, 0, ControllerButtons.South), new("Pad", 0, 0, ControllerButtons.None)]);
        ports[1].Should().BeNull();
        ports[2]?.Fire.Should().BeTrue();
    }

    /// <summary>
    ///  Without the pad the request says so and does nothing, and a launch takes no other controller.
    /// </summary>
    [TestMethod]
    public void WithoutThePadNothingHappens()
    {
        using C64DebugTarget target = C64DebugTarget.Launch(new() { ["roms"] = "sdk", ["controllers"] = false });
        ((bool?)target.DeviceState()["koalaPad"]).Should().BeFalse();
        JsonObject answer = target.Requests["retro/koalaPad"](new() { ["x"] = 0.5, ["y"] = 0.5, ["left"] = true });
        ((bool?)answer["koalaPad"]).Should().BeFalse();
        target.Machine.Bus.Paddles.Should().Equal(255, 255, 255, 255);
        target.Machine.Bus.Joystick1.Should().Be(CommodoreJoystick.None);

        JsonObject args = Pad();
        args["controllerType"] = "paddles";
        Action wrong = () => C64DebugTarget.Launch(args).Dispose();
        wrong.Should().Throw<ArgumentException>().WithMessage("controllerType must be joystick, koalaPad, mouse1351 or mouse1351Joystick.");
    }

    /// <summary>
    ///  Retrocore Desktop offers the pad on each machine that had one, and gives the port to it.
    /// </summary>
    [TestMethod]
    public void TheDesktopOffersThePad()
    {
        MachineCatalog.Machines
            .Where(machine => machine.Choices.Any(choice =>
                choice.Option == "controllerType" && choice.Values.Any(value => value.Value is "koalaPad")))
            .Select(machine => machine.Id)
            .Should().BeEquivalentTo(
            [
                "apple2-iie-enhanced", "apple2-iie", "apple2-iic", "apple2-iic-plus", "apple2-iiplus", "apple2-ii", "apple2gs", "apple2gs-rom03",
                "coco1", "coco2", "coco3", "vic20", "c64", "c128",
                "atari800", "atari400", "atari1200xl", "atari600xl", "atari800xl", "atari65xe", "atari130xe"
            ]);

        CatalogMachine vic20 = MachineCatalog.Machines.First(machine => machine.Id == "vic20");
        JsonObject configuration = MachineCatalog.Configuration(vic20);
        configuration["controllerType"] = "koalaPad";
        using MachineHost host = new(configuration, saved: null);
        host.HasKoalaPad.Should().BeTrue();
        host.HasMouseButton(2).Should().BeTrue();
        host.HasMouseButton(1).Should().BeFalse();
        host.HasKeyJoystick.Should().BeFalse("the pad has the only port");
        FieldInfo? field = typeof(MachineHost).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic);
        Vic20DebugTarget target = (field?.GetValue(host) as Vic20DebugTarget) ?? throw new AssertFailedException("No VIC-20 target.");
        host.TouchPad((0, 1), left: true);
        target.Machine.Bus.Peek(36873).Should().Be(255);
        host.TouchPad(place: null, left: false);
        target.Machine.Bus.Peek(36873).Should().Be(6);
    }

    /// <summary>
    ///  Where the pad leaves a port, the Desktop's keys are that one's joystick.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DataRow("c64")]
    [DataRow("c128")]
    [DataRow("atari800xl")]
    [DataRow("coco2")]
    public void TheKeysAreTheOtherPortsJoystick(string id)
    {
        CatalogMachine machine = MachineCatalog.Machines.First(machine => machine.Id == id);
        JsonObject configuration = MachineCatalog.Configuration(machine);
        configuration["controllerType"] = "koalaPad";
        using MachineHost host = new(configuration, saved: null);
        host.KeyJoystickPorts.Should().Equal(2);
    }

    /// <summary>
    ///  A machine that is off still says that the pad is in the port.
    /// </summary>
    [TestMethod]
    public void AnOffMachineShowsThePad()
    {
        using Apple2DebugTarget apple2 = Apple2DebugTarget.Launch(Pad());
        Off(apple2, "gamePort").Should().Be("KoalaPad");
        using C64DebugTarget c64 = C64DebugTarget.Launch(Pad());
        Off(c64, "joysticks").Should().Be("KoalaPad in port 1; controllers, read while it runs");

        static string Off(IDebugTarget target, string id) =>
            OffMachine.Off(target.Devices.Hardware(), []).Single(row => row.Id == id).Value;
    }

    private static void CheckGamePort(IDebugTarget target, Apple2GamePort port)
    {
        State().Should().Be((6, 6, false, false));
        port.Paddle(2).Should().Be(255, "nothing is on the other paddles");
        Touch(target, 0, 1, left: true);
        State().Should().Be((10, 255, true, false));
        Touch(target, 1, 0.5, left: false, right: true);
        State().Should().Be((255, 132, false, true));
        target.Devices.Requests["retro/koalaPad"](new() { ["lifted"] = true });
        State().Should().Be((6, 6, false, true), "the buttons are apart from the stylus");

        (byte, byte, bool, bool) State() => (port.Paddle(0), port.Paddle(1), port.Button(0), port.Button(1));
    }

    private static void Touch(IDebugTarget target, double x, double y, bool? left = null, bool? right = null)
    {
        JsonObject args = new() { ["x"] = x, ["y"] = y };
        if (left is { } first) { args["left"] = first; }
        if (right is { } second) { args["right"] = second; }
        ((bool?)target.Devices.Requests["retro/koalaPad"](args)["koalaPad"]).Should().BeTrue();
    }

    // A launch with the pad, on the SDK's ROMs, with no game controllers read.
    private static JsonObject Pad() => new()
    {
        ["roms"] = "sdk",
        ["controllers"] = false,
        ["controllerType"] = "koalaPad"
    };
}
