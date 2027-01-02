// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  The Videoterm as a launch and Add Card install it, and as the debugger sees its firmware and its screen.
/// </summary>
[TestClass]
public sealed class VideotermLaunchTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  The launch puts the card in slot 3, and a breakpoint in its firmware's source stops when <c>PR#3</c> runs it.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheLaunchInstallsTheCard()
    {
        using DapTestClient client = new();
        Launch(client, Arguments());
        Row(client).String("value").Should().Be("Videx Videoterm");
        client.Request("retro/devices", []).Object("configuration").Object("cards").String("3").Should().Be("videoterm");
        client.Request("retro/video", []).Int("width").Should().Be(560);

        string path = Path.Join(Inputs, "Apple2", "Videoterm", "VideotermPage.asm");
        string[] lines = File.ReadAllLines(path);
        int line = Array.FindIndex(lines, Array.IndexOf(lines, ".proc BasicInitialize"), text => text.StartsWith("    bit ", StringComparison.Ordinal)) + 1;
        line.Should().BePositive();
        Break(client, path, line);
        client.Request("retro/type", new() { ["text"] = "\rPR#3\r" });
        client.Request("continue", new() { ["threadId"] = 1 });
        client.Event("stopped");
        JsonObject frame = (client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .First();

        (Path.GetFileName(frame.Object("source").String("path")), frame.Int("line")).Should().Be(("VideotermPage.asm", line));
        Break(client, path, line: 0);
    }

    /// <summary>
    ///  Add Card installs and removes the card, a saved machine has it again, and its picture takes the display over.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void AddCardInstallsAndRemovesTheCard()
    {
        JsonObject arguments = Arguments();
        arguments["videoterm"] = false;
        Apple2DebugTarget target = Apple2DebugTarget.Launch(arguments);
        target.HardwareAction("slot3", "addVideoterm", []);
        target.Hardware().Single(row => row.Id == "slot3").Actions.Should().Equal("removeCard");
        target.VideoSize.Should().Be((560, 192));
        target.Machine.Bus.Read(0xC059);
        target.VideoSize.Should().Be((720, 216));
        target.RenderVideo().Length.Should().Be(720 * 216 * 4);
        target.VideoState().Int("width").Should().Be(720);
        target.HardwareAction("slot3", "removeCard", []);
        target.VideoSize.Should().Be((560, 192));
        target.Machine.Bus.IsSlotFree(3).Should().BeTrue();

        using DapTestClient client = new();
        arguments["machineState"] = new JsonObject { ["cards"] = new JsonObject { ["3"] = "videoterm" } };
        Launch(client, arguments);
        Row(client).String("value").Should().Be("Videx Videoterm");
    }

    /// <summary>
    ///  The text a debugger reads is the card's while the monitor shows it.
    /// </summary>
    [TestMethod]
    public void TheTextIsTheCards()
    {
        Apple2DebugTarget target = Apple2DebugTarget.Launch(Arguments());
        Apple2Machine machine = target.Machine;
        Run(machine, 1_000_000);
        target.ReadTextSurface("visibleText")?.Columns.Should().Be(40);
        foreach (char character in "PR#3\rPRINT \"IN EIGHTY COLUMNS\"\r")
        {
            machine.Bus.QueueKey((byte)character);
        }

        Run(machine, 4_000_000);
        DebugTextSurface text = target.ReadTextSurface("visibleText") ?? throw new InvalidOperationException("The machine has text.");
        text.Columns.Should().Be(80);
        text.Rows.Should().HaveCount(24).And.Contain(row => row.TrimEnd() == "IN EIGHTY COLUMNS");
        target.Rows().Should().Contain("IN EIGHTY COLUMNS");
        target.ReadTextSurface("textMemory")?.Columns.Should().Be(40, "the Apple's own page is still there");
        target.RenderVideo().ToArray().Distinct().Should().HaveCountGreaterThan(2);

        static void Run(Apple2Machine machine, ulong cycles)
        {
            ulong end = machine.Bus.CycleCount + cycles;
            while (machine.Bus.CycleCount < end) { machine.StepCycle(); }
        }
    }

    /// <summary>
    ///  A launch says why the card can't go in.
    /// </summary>
    [TestMethod]
    public void MistakesAreNamed()
    {
        JsonObject iie = Arguments();
        iie["model"] = "iie-enhanced";
        ((Action)(() => Apple2DebugTarget.Launch(iie))).Should().Throw<ArgumentException>().WithMessage("*80 columns of its own*");
        JsonObject full = Arguments();
        full["softCard"] = 3;
        ((Action)(() => Apple2DebugTarget.Launch(full))).Should().Throw<ArgumentException>();
        JsonObject serial = Arguments();
        serial["superSerialCards"] = new JsonArray(new JsonObject { ["slot"] = 3 });
        ((Action)(() => Apple2DebugTarget.Launch(serial))).Should().Throw<ArgumentException>();
    }

    private static void Break(DapTestClient client, string path, int line)
    {
        JsonArray breakpoints = [];
        if (line > 0) { breakpoints.Add(new JsonObject { ["line"] = line }); }
        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = breakpoints
        });
    }

    private static JsonObject Row(DapTestClient client) =>
        (client.Request("retro/devices", []).Array("hardware") ?? []).OfType<JsonObject>().Single(row => row.String("id") == "slot3");

    private static JsonObject Arguments() => new()
    {
        ["machine"] = "apple2",
        ["model"] = "iiplus",
        ["sdkRoms"] = Inputs,
        ["videoterm"] = true,
        ["controllers"] = false,
        ["stopOnEntry"] = true,
        ["speed"] = "max",
        ["sound"] = "off"
    };

    private static void Launch(DapTestClient client, JsonObject arguments)
    {
        client.Request("initialize", []);
        client.Request("launch", arguments);
        client.Request("configurationDone", []);
        client.Event("stopped");
    }
}
