// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The joysticks of the VIC-20, the 128, the Color Computers and the BBC Micro, as the display's keys and game
///  controllers hold them.
/// </summary>
[TestClass]
public sealed class JoystickPortsTests
{
    /// <summary>
    ///  Keys push an axis all the way, a controller as far as its stick goes, and letting go of both centers it.
    /// </summary>
    [TestMethod]
    public void KeysAndControllersMoveAPortTogether()
    {
        JoystickPosition[] ports = new JoystickPosition[3];
        using JoystickPorts joysticks = new(count: 2, first: 2, (port, stick) => ports[port] = stick);
        JsonObject state = joysticks.Request(new() { ["port"] = 1, ["up"] = true, ["fire"] = true });
        state["port1"]?.GetValue<string>().Should().Be("up, fire");
        ports[1].Should().Be(new JoystickPosition(X: 128, Y: 0, Fire: true, Second: false));

        joysticks.Apply([new("Pad", 16384, 0, ControllerButtons.East), new("Pad", 0, 32767, ControllerButtons.None)]);
        ports[2].Should().Be(new JoystickPosition(X: 192, Y: 128, Fire: false, Second: true));
        ports[2].Switches.Should().Be(CommodoreJoystick.Fire, "half way is not yet a push");
        ports[1].Should().Be(new JoystickPosition(X: 128, Y: 0, Fire: true, Second: false), "the key wins over the stick");

        joysticks.Apply([]);
        joysticks.Request(new() { ["port"] = 1 });
        ports[1].Should().Be(JoystickPosition.Centered);
        ports[2].Should().Be(JoystickPosition.Centered);

        Action wrong = () => joysticks.Request(new() { ["port"] = 3 });
        wrong.Should().Throw<ArgumentException>().WithMessage("port must be 1 or 2.");
    }

    /// <summary>
    ///  Each machine reads the joystick where its hardware has it: the VIC-20's VIAs, the 128's CIA 1 (port 2 on port
    ///  A and port 1 on port B), the Color Computer's comparator and PA0, and the BBC Micro's converter, whose channels
    ///  are low for right and down.
    /// </summary>
    [TestMethod]
    public void MachinesReadTheJoystick()
    {
        using (Vic20DebugTarget vic = Vic20DebugTarget.Launch([]))
        {
            Push(vic, port: 1);
            vic.Machine.Bus.Joystick.Should().Be(CommodoreJoystick.Up | CommodoreJoystick.Right | CommodoreJoystick.Fire);
        }

        using (C128DebugTarget c128 = C128DebugTarget.Launch([]))
        {
            Push(c128, port: 2);
            c128.Machine.StepCycle();
            (c128.Machine.Bus.Cia1.PortAInput & 0x1F).Should().Be(0x1F & ~0x19);
            (c128.Machine.Bus.Cia1.PortBInput & 0x1F).Should().Be(0x1F);
            Push(c128, port: 1);
            c128.Machine.StepCycle();
            (c128.Machine.Bus.Cia1.PortBInput & 0x1F).Should().Be(0x1F & ~0x19);
        }

        using (CocoDebugTarget coco = CocoDebugTarget.Launch([]))
        {
            Push(coco, port: 1);
            coco.Machine.Bus.Joysticks.Axis(0).Should().Be(63);
            coco.Machine.Bus.Joysticks.Axis(1).Should().Be(0);
            coco.Machine.Bus.Joysticks.Axis(2).Should().Be(32);
            coco.Machine.Bus.Joysticks.Buttons.Should().Be(1);
        }

        using BbcDebugTarget bbc = BbcDebugTarget.Launch([]);
        Push(bbc, port: 2);
        bbc.Machine.Bus.Analogue?[2].Should().Be(0);
        bbc.Machine.Bus.Analogue?[3].Should().Be(0xFFFF);
        bbc.Machine.Bus.Analogue?[0].Should().Be(0x8000);
        bbc.Machine.Bus.Analogue?.Buttons.Should().Be(2);

        static void Push(IDebugTarget target, int port) => target.Devices.Requests["retro/joystick"](
            new() { ["port"] = port, ["up"] = true, ["right"] = true, ["fire"] = true });
    }

    /// <summary>
    ///  The Desktop's joystick keys are offered for as many ports as each machine has.
    /// </summary>
    /// <param name="id">The machine's catalog id.</param>
    /// <param name="ports">Its ports.</param>
    [TestMethod]
    [DataRow("vic20", 1)]
    [DataRow("c128", 2)]
    [DataRow("coco2", 2)]
    [DataRow("dragon64", 2)]
    [DataRow("bbcb", 2)]
    [DataRow("bbca", 0)]
    [DataRow("pet4032", 0)]
    public void TheDesktopOffersEachMachinesPorts(string id, int ports)
    {
        CatalogMachine machine = MachineCatalog.Machines.First(machine => machine.Id == id);
        using MachineHost host = new(MachineCatalog.Configuration(machine), saved: null);
        host.JoystickPorts.Should().Be(ports);
    }
}