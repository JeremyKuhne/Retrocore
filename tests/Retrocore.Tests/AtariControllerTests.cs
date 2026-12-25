// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Atari's controller ports, against the Hardware Manual (II.30-II.32, III.19-III.24) and the OS manual's appendix
///  L: joysticks, paddles and the light pen, read by the OS, and driven by game controllers, the display's keys and its
///  pointer.
/// </summary>
[TestClass]
public sealed class AtariControllerTests
{
    // The first pixel of a normal-width screen in the frame: colour clock 48, two pixels a clock from clock $22, and
    // its first line: scan line 32, from line 8.
    private const int ScreenLeft = (48 - AtariTiming.FirstVisibleClock) * 2;
    private const int ScreenTop = 32 - AtariTiming.FirstDisplayLine;

    /// <summary>
    ///  A paddle port with nothing in it counts to its limit, 228, and a paddle reads where it is turned; its trigger is
    ///  the port's left or right switch.
    /// </summary>
    [TestMethod]
    public void PaddlesReadThroughTheOs()
    {
        AtariMachine machine = AtariMachineTests.Machine(basic: 'C');
        AtariMachineTests.RunToReady(machine);
        machine.Bus.Peek(0x0270).Should().Be(228, "PADDL0 with no paddle");
        machine.Bus.SetPaddle(0, 1);
        machine.Bus.SetPaddle(3, 100);
        machine.Bus.SetPaddle(6, 228);
        machine.Bus.SetJoystick(1, 8);
        for (int frame = 0; frame < 4; frame++) { machine.RunFrame(); }
        machine.Bus.Peek(0x0270).Should().Be(1, "PADDL0, all the way clockwise");
        machine.Bus.Peek(0x0273).Should().Be(100, "PADDL3");
        machine.Bus.Peek(0x0276).Should().Be(228, "PADDL6, all the way counterclockwise");
        machine.Bus.Peek(0x027E).Should().Be(1, "PTRIG2");
        machine.Bus.Peek(0x027F).Should().Be(0, "PTRIG3, port 2's right switch");
        machine.Bus.SetPaddle(3, value: null);
        for (int frame = 0; frame < 4; frame++) { machine.RunFrame(); }
        machine.Bus.Peek(0x0273).Should().Be(228);

        Action wrong = () => machine.Bus.SetPaddle(0, 229);
        wrong.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Over the lit screen, the pen's place is appendix L's codes at the left edge and the top, 67 and 16, and goes on
    ///  one a colour clock across and one for two lines down.
    /// </summary>
    /// <param name="column">The pen's column on a screen of 160.</param>
    /// <param name="line">Its line on a screen of 192.</param>
    /// <param name="horizontal"><c>PENH</c>.</param>
    /// <param name="vertical"><c>PENV</c>.</param>
    [TestMethod]
    [DataRow(0, 0, 67, 16)]
    [DataRow(100, 50, 167, 41)]
    [DataRow(159, 190, 226, 111)]
    public void LightPenReadsTheScreensCodes(int column, int line, int horizontal, int vertical)
    {
        AtariMachine machine = AtariMachineTests.Machine(basic: 'C');
        AtariMachineTests.RunToReady(machine);
        machine.Bus.SetLightPen(0, (ScreenLeft + (column * 2), ScreenTop + line));

        // The rest of this frame, a whole one, and the next one's vertical blank, in which the OS copies the registers.
        for (int frame = 0; frame < 3; frame++) { machine.RunFrame(); }
        machine.Bus.Read(0xD40C).Should().Be((byte)horizontal, "PENH");
        machine.Bus.Read(0xD40D).Should().Be((byte)vertical, "PENV");
        machine.Bus.Peek(0x0234).Should().Be((byte)horizontal, "the OS's LPENH");
        machine.Bus.Peek(0x0235).Should().Be((byte)vertical, "the OS's LPENV");
    }

    /// <summary>
    ///  Past colour clock 227 the pen's place goes back to 0, in the next line; over the black border the pen sees
    ///  nothing, and lifted it does nothing.
    /// </summary>
    [TestMethod]
    public void LightPenWrapsAndNeedsLight()
    {
        AtariMachine machine = AtariMachineTests.Machine(basic: 'C');
        AtariMachineTests.RunToReady(machine);
        int right = (215 - AtariTiming.FirstVisibleClock) * 2;
        machine.Bus.SetLightPen(0, (right, ScreenTop + 11));
        machine.RunFrame();
        machine.RunFrame();
        machine.Bus.Read(0xD40D).Should().Be(0xFF, "the border is black");

        // POKE 712,14: a white border, which the OS copies to COLBK in the vertical blank.
        machine.Bus.Poke(0x02C8, 14);
        machine.RunFrame();
        machine.RunFrame();
        machine.RunFrame();
        machine.Bus.Read(0xD40C).Should().Be(215 + 19 - 228);
        machine.Bus.Read(0xD40D).Should().Be((32 + 11 + 1) / 2, "the pulse comes in the next line");

        machine.Bus.SetLightPen(0, place: null);
        machine.Bus.Poke(0x02C8, 0);
        machine.RunFrame();
        machine.Bus.Read(0xD40C).Should().Be(215 + 19 - 228, "lifted, the last place stays");
    }

    /// <summary>
    ///  Any trigger line pulled low latches the beam's place, a joystick's button's too, and only as it goes down.
    /// </summary>
    [TestMethod]
    public void TriggerLatchesThePenRegisters()
    {
        AtariMachine machine = AtariMachineTests.Machine();
        machine.RunFrame();
        machine.Run((ulong)((20 * AtariTiming.CyclesPerLine) + 40));
        int line = machine.Antic.Line;
        int cycle = machine.Antic.Cycle;
        machine.Bus.SetTrigger(2, held: true);
        machine.Run(1);
        machine.Antic.PenHorizontal.Should().Be((byte)(cycle * 2));
        machine.Antic.PenVertical.Should().Be((byte)(line / 2));
        machine.Run(5000);
        machine.Bus.SetTrigger(2, held: false);
        machine.Run(1);
        machine.Antic.PenVertical.Should().Be((byte)(line / 2), "holding it and letting go latch nothing");
    }

    /// <summary>
    ///  Joysticks: the first game controller is port 1's and so on to port 4, and the display's keys add to a port's.
    /// </summary>
    [TestMethod]
    public void GameControllersAreJoysticks()
    {
        using AtariDebugTarget target = Launch();
        AtariBus bus = target.Machine.Bus;
        Func<JsonObject, JsonObject> joystick = target.Requests["retro/joystick"];
        JsonObject state = joystick(new() { ["port"] = 1, ["up"] = true });
        ((string?)state["port1"]).Should().Be("up");
        ((string?)state["port4"]).Should().Be("centred");

        target.Controllers.ApplyControllers(
        [
            new("Pad", 32767, 0, ControllerButtons.South),
            new("Pad", 0, 0, ControllerButtons.Down),
            new("Pad", 0, -32768, ControllerButtons.None),
            new("Pad", -32768, 0, ControllerButtons.North),
            new("Pad", -32768, 0, ControllerButtons.North)
        ]);

        bus.Pia.PortAInput.Should().Be(0b1101_0110, "port 1 right and the keys' up, and port 2 down");
        bus.Pia.PortBInput.Should().Be(0b1011_1110, "port 3 up and port 4 left");
        bus.Gtia.Triggers.Should().Be(0b1001);

        target.Controllers.ApplyControllers([]);
        bus.Pia.PortAInput.Should().Be(0b1111_1110, "the keys still hold theirs");
        joystick(new() { ["port"] = 4, ["fire"] = true });
        bus.Gtia.Triggers.Should().Be(0b1000);

        Action wrong = () => joystick(new() { ["port"] = 5 });
        wrong.Should().Throw<ArgumentException>().WithMessage("port must be 1 to 4.");
    }

    /// <summary>
    ///  Paddles: a game controller's sticks turn its port's pair, 228 at the left to 1 at the right, and its buttons are
    ///  their triggers.
    /// </summary>
    [TestMethod]
    public void GameControllersArePaddles()
    {
        using AtariDebugTarget target = Launch(("controllerType", "paddles"));
        target.Controllers.ApplyControllers(
        [
            new("Pad", -32768, 0, ControllerButtons.South, RightX: 32767),
            new("Pad", 0, 0, ControllerButtons.RightShoulder)
        ]);

        target.Controllers.Paddles.Should().Equal(228, 1, 115, 115, null, null, null, null);
        target.Machine.Bus.Pia.PortAInput.Should().Be(0b0111_1011, "port 1's left trigger and port 2's right");
        target.Machine.Bus.Gtia.Triggers.Should().Be(0, "a paddle has no joystick trigger");
        target.Controllers.ApplyControllers([]);
        target.Controllers.Paddles.Should().Equal(new int?[8]);
    }

    /// <summary>
    ///  The light pen: <c>atari/pen</c> puts it at a place in the picture and holds its button, port 1's up switch, and
    ///  the first game controller is port 2's joystick. Without <c>controllerType</c> the request does nothing.
    /// </summary>
    [TestMethod]
    public void PointerIsTheLightPen()
    {
        using AtariDebugTarget target = Launch(("controllerType", "lightPen"));
        ((bool?)target.DeviceState()["lightPen"]).Should().BeTrue();
        AtariMachineTests.RunToReady(target.Machine);
        Func<JsonObject, JsonObject> pen = target.Requests["atari/pen"];
        ((bool?)pen(new() { ["x"] = 0.5, ["y"] = 0.5, ["pressed"] = true })["lightPen"]).Should().BeTrue();
        target.Controllers.ApplyControllers([new("Pad", 0, 0, ControllerButtons.Left)]);
        target.Machine.Bus.Pia.PortAInput.Should().Be(0b1011_1110);
        target.Machine.RunFrame();
        target.Machine.RunFrame();
        target.Machine.Antic.PenHorizontal.Should().Be((byte)(AtariTiming.FirstVisibleClock + (187 / 2) + 19));
        target.Machine.Antic.PenVertical.Should().Be((8 + 119) / 2);
        pen(new() { ["lifted"] = true, ["pressed"] = false });
        target.Machine.Bus.Pia.PortAInput.Should().Be(0b1011_1111);

        using AtariDebugTarget joysticks = Launch();
        ((bool?)joysticks.DeviceState()["lightPen"]).Should().BeFalse();
        pen = joysticks.Requests["atari/pen"];
        ((bool?)pen(new() { ["pressed"] = true })["lightPen"]).Should().BeFalse();
        joysticks.Machine.Bus.Pia.PortAInput.Should().Be(0xFF);

        Action wrong = () => Launch(("controllerType", "mouse")).Dispose();
        wrong.Should().Throw<ArgumentException>().WithMessage("controllerType must be joystick, paddles, lightPen or koalaPad.");
    }

    /// <summary>
    ///  A machine that is off says what its ports hold, and that game controllers are read once it runs.
    /// </summary>
    /// <param name="text">The row's value from the machine.</param>
    /// <param name="off">The value with the machine off.</param>
    [TestMethod]
    [DataRow("Paddles: controllers off", "Paddles: controllers, read while it runs")]
    [DataRow("controllers off", null)]
    public void OffRowKeepsThePortsType(string text, string? off) =>
        AtariControllerInput.OffText(text).Should().Be(off);

    // An Atari 800 on the SDK's ROMs, with no game controllers read.
    private static AtariDebugTarget Launch(params ReadOnlySpan<(string Name, string Value)> options)
    {
        JsonObject args = new() { ["roms"] = "sdk", ["controllers"] = false };
        foreach ((string name, string value) in options) { args[name] = value; }
        return AtariDebugTarget.Launch(args);
    }
}
