// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Altair's and the IMSAI's front panels as the hosts show them: their layouts, how bright the lights are, the
///  switches, and the debugger's <c>retro/panel</c> request.
/// </summary>
[TestClass]
public sealed class MachinePanelTests
{
    /// <summary>
    ///  Each panel has its maker's count of lights and switches, 16 of them for the address, all on the panel and none
    ///  over another.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="lights">
    ///  Its lights, as the Altair's Operator's Manual (p. 28) and the IMSAI's User Manual (the CP-A's theory
    ///  of operations) count them.
    /// </param>
    /// <param name="switches">Its switches.</param>
    [TestMethod]
    [DataRow("altair", 36, 25)]
    [DataRow("imsai", 44, 22)]
    public void ALayoutHasItsMakersLightsAndSwitches(string machine, int lights, int switches)
    {
        PanelLayout layout = PanelOf(Launch(machine)).Layout;
        layout.Lights.Should().HaveCount(lights);
        layout.Switches.Should().HaveCount(switches);
        layout.Lights.Select(light => light.Name).Should().OnlyHaveUniqueItems();
        layout.Switches.Select(item => item.Id).Should().OnlyHaveUniqueItems();
        layout.Switches.Select(item => item.Bit).OfType<int>().Order().Should().Equal(Enumerable.Range(0, 16));

        (double X, double Y)[] places = [.. layout.Lights.Select(light => (light.X, light.Y)), .. layout.Switches.Select(item => (item.X, item.Y))];
        foreach ((double x, double y) in places)
        {
            x.Should().BeInRange(20, layout.Width - 20);
            y.Should().BeInRange(20, layout.Height - 20);
        }

        for (int one = 0; one < places.Length; one++)
        {
            for (int other = one + 1; other < places.Length; other++)
            {
                double distance = Math.Max(Math.Abs(places[one].X - places[other].X), Math.Abs(places[one].Y - places[other].Y));
                distance.Should().BeGreaterThan(50, $"{places[one]} and {places[other]} are apart");
            }
        }
    }

    /// <summary>
    ///  While a program runs, a light is as bright as the part of the time that it is on, however the machine is run:
    ///  <c>JMP 0</c> reads memory in each of its cycles, one of the three an opcode fetch, at addresses 0 to 2.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="steps">Whether it runs a cycle at a time, as with breakpoints set.</param>
    [TestMethod]
    [DataRow("altair", false)]
    [DataRow("altair", true)]
    [DataRow("imsai", false)]
    [DataRow("imsai", true)]
    public void ARunningMachinesLightsShowTheirShareOfTheTime(string machine, bool steps)
    {
        DebugTargetBase target = Launch(machine);
        target.Load(0, [0xC3, 0x00, 0x00]);
        const int Cycles = 200_000;
        if (steps)
        {
            for (int cycle = 0; cycle < Cycles; cycle++) { target.Processor.StepCycle(); }
        }
        else
        {
            target.RunCycles(Cycles);
        }

        // The fetch is 4 of the 10 states, and the two operand reads 3 each.
        MachinePanel panel = PanelOf(target);
        byte[] levels = panel.Levels(running: true).ToArray();
        int Level(string name) => levels[panel.Layout.Lights.ToList().FindIndex(light => light.Name == name)];
        Level("MEMR").Should().Be(255);
        Level("WO").Should().Be(255);
        Level("M1").Should().BeInRange(80, 130);
        Level("A0").Should().BeInRange(55, 100);
        Level("A1").Should().BeInRange(55, 100);
        Level("A2").Should().Be(0);
        Level("OUT").Should().Be(0);
        Level("WAIT").Should().Be(0);

        // With no cycle run since, the levels stay as they were.
        panel.Levels(running: true).ToArray().Should().Equal(levels);
    }

    /// <summary>
    ///  The switches stop the machine, put a program in memory, show it in the lights and run it, as an operator did.
    /// </summary>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("altair")]
    [DataRow("imsai")]
    public void TheSwitchesPutInAProgramAndRunIt(string machine)
    {
        DebugTargetBase target = Launch(machine);
        MachinePanel panel = PanelOf(target);
        target.Processor.IsHeld.Should().BeFalse();
        Press("run", up: machine == "altair");
        target.Processor.IsHeld.Should().BeTrue("STOP holds the CPU");

        // At $0100: MVI A,$5A / STA $2000 / JMP $0105.
        byte[] program = [0x3E, 0x5A, 0x32, 0x00, 0x20, 0xC3, 0x05, 0x01];
        SetSwitches(0x0100);
        Press("examine", up: true);
        Lights("A").Should().Be(0x0100);
        for (int index = 0; index < program.Length; index++)
        {
            SetSwitches(program[index]);
            Press("deposit", up: index == 0);
        }

        SetSwitches(0x0100);
        Press("examine", up: true);
        (Lights("A"), Lights("D")).Should().Be((0x0100, 0x3E));
        Press("examine", up: false);
        (Lights("A"), Lights("D")).Should().Be((0x0101, 0x5A));
        Press("examine", up: true);
        Press("run", up: machine == "imsai");
        target.RunCycles(100);
        target.Processor.IsHeld.Should().BeFalse();
        target.Processor.Peek(0x2000).Should().Be(0x5A);

        void Press(string id, bool up)
        {
            panel.Press(panel.Find(id), up);
            target.RunCycles(100);
        }

        void SetSwitches(int value)
        {
            for (int bit = 0; bit < 16; bit++) { panel.Press(panel.Find($"a{bit}"), (value >> bit & 1) != 0); }
            panel.Switches.Should().Be(value);
        }

        int Lights(string bus)
        {
            ReadOnlySpan<byte> levels = panel.Levels(running: false);
            int value = 0;
            for (int light = 0; light < levels.Length; light++)
            {
                string name = panel.Layout.Lights[light].Name;
                bool lit = levels[light] != 0 && name[..1] == bus;
                if (lit && int.TryParse(name[1..], out int bit)) { value |= 1 << bit; }
            }

            return value;
        }
    }

    /// <summary>
    ///  The IMSAI's own lights: RUN, and the PROGRAMMED OUTPUT lights, which 0 bits light.
    /// </summary>
    [TestMethod]
    public void TheImsaisProgrammedOutputLightsShowZeros()
    {
        // MVI A,$F0 / OUT $FF / JMP $0004.
        DebugTargetBase target = Launch("imsai");
        target.Load(0, [0x3E, 0xF0, 0xD3, 0xFF, 0xC3, 0x04, 0x00]);
        MachinePanel panel = PanelOf(target);
        Lit().Should().Equal("P0", "P1", "P2", "P3", "P4", "P5", "P6", "P7", "RUN");
        target.RunCycles(100);
        Lit().Should().Equal("P0", "P1", "P2", "P3", "RUN");

        // RESET lights them all again, and leaves the machine stopped, unlike the debugger's own reset.
        panel.Press(panel.Find("reset"), up: true);
        target.RunCycles(100);
        Lit().Should().Equal("P0", "P1", "P2", "P3", "P4", "P5", "P6", "P7");
        target.Processor.IsHeld.Should().BeTrue();
        target.Reset();
        target.RunCycles(100);
        target.Processor.IsHeld.Should().BeFalse();

        string[] Lit()
        {
            byte[] levels = panel.Levels(running: false).ToArray();
            return [.. panel.Layout.Lights
                .Where((light, index) => levels[index] != 0 && (light.Name == "RUN" || light.Name[0] == 'P'))
                .Select(light => light.Name)
                .Order(StringComparer.Ordinal)];
        }
    }

    /// <summary>
    ///  In a debug session, <c>retro/panel</c> gives the layout and moves the switches. Its STOP leaves the session
    ///  running, so a pause still answers; with the debugger's stop, only the switches that stay put move.
    /// </summary>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("altair")]
    [DataRow("imsai")]
    public void ADebugSessionsPanelStopsAndRunsTheMachine(string machine)
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject { ["machine"] = machine, ["speed"] = "max", ["stopOnEntry"] = true });
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");

        List<string?> lights = [.. Elements(client.Request("retro/panel", [])["layout"]?["lights"])
            .Select(light => light?["name"]?.GetValue<string>())];

        lights.Should().HaveCount(machine == "altair" ? 36 : 44);
        JsonObject moved = client.Request("retro/panel", new JsonObject { ["switch"] = "a3", ["up"] = true });
        (moved["panel"]?["switches"]?.GetValue<int>()).Should().Be(8);
        Action press = () => client.Request("retro/panel", new JsonObject { ["switch"] = "reset", ["up"] = true });
        press.Should().Throw<Exception>().WithMessage("*continue it to use the panel's switches*");
        Action unknown = () => client.Request("retro/panel", new JsonObject { ["switch"] = "a16", ["up"] = true });
        unknown.Should().Throw<Exception>().WithMessage("*no switch a16*");

        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Request("retro/panel", new JsonObject { ["switch"] = "run", ["up"] = machine == "altair" });
        // STOP waits for the next fetch, which a pause could come before.
        SpinWait.SpinUntil(Waiting, TimeSpan.FromSeconds(30)).Should().BeTrue();
        client.Request("pause", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("pause");
        Waiting().Should().BeTrue();

        // Now RUN, after the debugger lets the machine go on, starts the CPU again.
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Request("retro/panel", new JsonObject { ["switch"] = "run", ["up"] = machine == "imsai" });
        SpinWait.SpinUntil(() => !Waiting(), TimeSpan.FromSeconds(30)).Should().BeTrue();
        client.Request("pause", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("pause");
        Waiting().Should().BeFalse();

        bool Waiting() => Elements(client.Request("retro/panel", [])["panel"]?["lights"])[lights.IndexOf("WAIT")]
            ?.GetValue<int>() == 255;
    }

    /// <summary>
    ///  In the Desktop, a machine that is off has dark lights and moves only the switches that stay put; one that is on
    ///  shows its lights and stops and starts by its switches.
    /// </summary>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("altair")]
    [DataRow("imsai")]
    public void TheDesktopsPanelStopsAndRunsTheMachine(string machine)
    {
        CatalogMachine row = MachineCatalog.ById(machine) ?? throw new AssertFailedException("The machine is not in the catalog.");
        using MachineHost host = new(MachineCatalog.Configuration(row));
        PanelLayout layout = host.FrontPanel ?? throw new AssertFailedException("The machine has no front panel.");
        PanelSwitch run = layout.Switches.Single(item => item.Id == "run");
        bool runUp = machine == "imsai";
        int wait = layout.Lights.ToList().FindIndex(light => light.Name == "WAIT");
        byte[] levels = new byte[layout.Lights.Count];

        host.PressPanel(layout.Switches.Single(item => item.Id == "a3"), up: true);
        host.PressPanel(run, !runUp);
        host.TakePanel(levels).Should().Be(8);
        levels.Should().OnlyContain(level => level == 0);

        // The STOP pressed while it was off did nothing.
        host.Start();
        WaitIs(lit: false);
        host.PressPanel(run, !runUp);
        WaitIs(lit: true);
        host.PressPanel(run, runUp);
        WaitIs(lit: false);

        void WaitIs(bool lit) => SpinWait.SpinUntil(
            () =>
            {
                host.TakePanel(levels);
                return levels.Any(level => level != 0) && levels[wait] == (lit ? 255 : 0);
            },
            TimeSpan.FromSeconds(30)).Should().BeTrue($"WAIT is {(lit ? "lit" : "dark")}");
    }

    /// <summary>
    ///  Between machine cycles, where a debugger stops, and in <c>DAD</c>'s internal ones, the status lights keep the
    ///  last cycle's, as the CPU card's latch does.
    /// </summary>
    [TestMethod]
    public void TheStatusLightsKeepTheLastCycles()
    {
        AltairDebugTarget target = AltairDebugTarget.Launch([]);

        // LXI SP,$0100 / PUSH B / DAD B / INX B / STA $0200 / JMP 4.
        target.Load(0, [0x31, 0x00, 0x01, 0xC5, 0x09, 0x03, 0x32, 0x00, 0x02, 0xC3, 0x04, 0x00]);
        MachinePanel panel = target.Panel;
        target.RunCycles(10);
        Status().Should().Equal("WO", "MEMR");
        target.RunCycles(11);
        Status().Should().Equal("STACK");
        for (int state = 0; state < 10; state++)
        {
            target.RunCycles(1);
            Status().Should().Equal("WO", "M1", "MEMR");
        }

        // The loop has one write in its 38 states, which alone puts WO out, 3 of them long.
        target.RunCycles(200_000);
        byte[] levels = panel.Levels(running: true).ToArray();
        levels[Index("WO")].Should().BeInRange(225, 245);

        IEnumerable<string> Status()
        {
            byte[] now = panel.Levels(running: false).ToArray();
            return S100MachinePanel.CommonLights[24..32].Where(name => now[Index(name)] == 255);
        }

        int Index(string name) => panel.Layout.Lights.ToList().FindIndex(light => light.Name == name);
    }

    /// <summary>
    ///  Turning the machine off, as a new host takes its place, leaves the 16 switches where they were put, and
    ///  putting it back as its launch gives it, as the launch has them.
    /// </summary>
    [TestMethod]
    public void TheDesktopsSwitchesStayAsTheMachineIsTurnedOff()
    {
        CatalogMachine row = MachineCatalog.ById("altair") ?? throw new AssertFailedException("The machine is not in the catalog.");
        string root = Path.Join(AppContext.BaseDirectory, $"retrocore-panel-{Guid.NewGuid():N}");
        try
        {
            DesktopUser user = DesktopUser.In(root);
            using MachineSession session = new(user.Settings, user.Machines, named: MachineCatalog.Configuration(row));
            session.Start();
            MachineHost running = session.Host;
            PanelLayout layout = running.FrontPanel ?? throw new AssertFailedException("The machine has no front panel.");
            running.PressPanel(layout.Switches.Single(item => item.Id == "a10"), up: true);

            session.Stop();

            session.Host.Should().NotBeSameAs(running);
            session.Host.TakePanel(new byte[layout.Lights.Count]).Should().Be(1 << 10);

            session.ResetSaved();

            session.Host.TakePanel(new byte[layout.Lights.Count]).Should().Be(0);
        }
        finally
        {
            if (Directory.Exists(root)) { Directory.Delete(root, recursive: true); }
        }
    }

    private static JsonArray Elements(JsonNode? node) => node?.AsArray() ?? [];

    private static DebugTargetBase Launch(string machine) =>
        machine == "altair" ? AltairDebugTarget.Launch([]) : ImsaiDebugTarget.Launch([]);

    private static MachinePanel PanelOf(DebugTargetBase target) =>
        target.Devices.Panel ?? throw new AssertFailedException("The machine has no front panel.");
}
