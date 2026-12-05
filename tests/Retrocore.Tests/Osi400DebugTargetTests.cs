// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Debug.Project;
using Retrocore.Machines.OhioScientific;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Model 400 launch, firmware selection and debugger interaction.
/// </summary>
[TestClass]
public sealed class Osi400DebugTargetTests
{
    private string _folder = "";

    /// <summary>
    ///  Gives each test its own files.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), $"retrocore-osi400-{Guid.NewGuid():N}");
        Directory.CreateDirectory(_folder);
    }

    /// <summary>
    ///  Removes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        if (Directory.Exists(_folder)) { Directory.Delete(_folder, recursive: true); }
    }

    /// <summary>
    ///  The replacement monitor remains available as an explicit launch choice.
    /// </summary>
    [TestMethod]
    public void MonitorRunsThroughTheDebugProtocol()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new() { ["machine"] = "osi400", ["monitor"] = "replacement", ["stopOnEntry"] = true });
        RunUntil(client, ">");
        RunUntil(client, "R0200A5", "W0200A5\rR0200\r");

        JsonObject text = client.Request("retro/text", []);
        text.Bool("supported").Should().BeTrue();
        text.String("machine").Should().Be("osi400");
        text.Int("columns").Should().Be(80);
        JsonArray rows = text["rows"] as JsonArray ?? throw new AssertFailedException("No terminal rows.");
        rows.Select(row => row?.GetValue<string>() ?? "").Should().Contain(line => line.Contains("R0200A5", StringComparison.Ordinal));
        Read(client, "0x0200", 1).Should().Equal(0xA5);
        Read(client, "0x0600", 1).Should().Equal(0xA5);

        JsonObject screen = client.Request("retro/snapshot", new() { ["surface"] = "screen" });
        screen.String("semantics").Should().Be("displayBuffer");
        screen.Object("video")?.Int("width").Should().Be(640);
        client.Event("retro/frame");
        client.Request("osi400/clearScreen", []);
        JsonArray clearedRows = client.Event("retro/frame")["rows"] as JsonArray
            ?? throw new AssertFailedException("No cleared terminal rows.");

        clearedRows.Select(row => row?.GetValue<string>() ?? "").Should().OnlyContain(line => string.IsNullOrWhiteSpace(line));
        client.Request("retro/text", [])["rows"]?.AsArray().Select(row => row?.GetValue<string>() ?? "")
            .Should().OnlyContain(line => string.IsNullOrWhiteSpace(line));
    }

    /// <summary>
    ///  The default OSI 65A monitor loads hex bytes through the serial terminal.
    /// </summary>
    [TestMethod]
    public void Default65AMonitorLoadsHexOverSerial()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new() { ["machine"] = "osi400", ["stopOnEntry"] = true });
        RunUntil(client, "L0200A5", "L0200A5");
        Read(client, "0x0200", 1).Should().Equal(0xA5);
    }

    /// <summary>
    ///  Each board name selects its CPU and identifies that variant in display events.
    /// </summary>
    /// <param name="model">The requested board name, or null for the default.</param>
    /// <param name="cpu">The expected processor.</param>
    /// <param name="displayModel">The model identified by the display.</param>
    [TestMethod]
    [DataRow(null, "Mos6502", "412A")]
    [DataRow("412A", "Mos6502", "412A")]
    [DataRow("414a", "Mos6502", "412A")]
    [DataRow("413A", "M6800", "413A")]
    [DataRow("415a", "M6800", "413A")]
    public void BoardNameSelectsCpuAndDisplayVariant(string? model, string cpu, string displayModel)
    {
        JsonObject options = [];
        if (model is not null) { options["model"] = model; }
        using IOsi400DebugTarget target = Osi400DebugTargetFactory.Launch(options);
        target.Cpu.Should().Be(cpu);
        target.DisplayState(running: false).String("model").Should().Be(displayModel);
        DebugTextSurface text = target.ReadTextSurface("visibleText") ?? throw new AssertFailedException("No terminal text.");
        text.Model.Should().Be(displayModel);
    }

    /// <summary>
    ///  The 413A selects the MC6800 and the OSI 68A2 monitor, whose source map follows its assembled bytes.
    /// </summary>
    [TestMethod]
    public void M6800VariantRuns68A2AndLoadsHexOverSerial()
    {
        using (IOsi400DebugTarget target = Osi400DebugTargetFactory.Launch(new() { ["model"] = "413A" }))
        {
            target.Cpu.Should().Be("M6800");
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            debug.Modules.Should().ContainSingle("the assembled monitor bytes match the 68A2 at $FF00");
        }

        DebugSession.ExceptionFilters("osi400", m6800: true)
            .Should().Contain(filter => filter.Filter == "brk" && filter.Label == "SWI instructions");

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new() { ["machine"] = "osi400", ["model"] = "413A", ["stopOnEntry"] = true });
        RunUntil(client, "L 0200B6", "L0200B6");
        Read(client, "0x0200", 1).Should().Equal(0xB6);
        client.Request("retro/snapshot", new() { ["surface"] = "screen" })
            .String("semantics").Should().Be("displayBuffer");
    }

    /// <summary>
    ///  Boot preparation must return when the MC6800 reaches a wait-for-interrupt instruction.
    /// </summary>
    [TestMethod]
    [Timeout(15000)]
    public void M6800BootStopsAtWaitForInterrupt()
    {
        using IOsi400DebugTarget target = Osi400DebugTargetFactory.Launch(new()
        {
            ["model"] = "413A",
            ["monitorRom"] = WaitingMonitor()
        });

        target.Boot(0.001);
        target.IsIdle.Should().BeTrue();
    }

    /// <summary>
    ///  A waiting monitor can launch without a program; a direct load can retry without running the monitor first.
    /// </summary>
    [TestMethod]
    [Timeout(15000)]
    public void M6800WaitingMonitorSupportsLaunchAndDirectLoadRetry()
    {
        string monitor = WaitingMonitor();
        string program = Path.Join(_folder, "program.bin");
        File.WriteAllBytes(program, [0x01]);
        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["monitorRom"] = monitor,
            ["bootSeconds"] = 0.001,
            ["stopOnEntry"] = true
        });

        client.Fails("launch", new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["monitorRom"] = monitor,
            ["program"] = program
        }).Should().Contain("bootSeconds");

        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["monitorRom"] = monitor,
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        Read(client, "0x0200", 1).Should().Equal(0x01);
    }

    /// <summary>
    ///  Stepping the MC6800 retains callers across nested JSRs and removes them on RTS.
    /// </summary>
    [TestMethod]
    public void M6800SteppingTracksNestedCalls()
    {
        using IOsi400DebugTarget target = Osi400DebugTargetFactory.Launch(new() { ["model"] = "413A" });
        target.Load(0x0200, [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x01]); // LDS; JSR $0210; NOP
        target.Load(0x0210, [0xBD, 0x02, 0x20, 0x39]); // JSR $0220; RTS
        target.Load(0x0220, [0x39]); // RTS
        target.ProgramCounter = 0x0200;

        Advance();
        Advance();
        target.CallStack.Frames(target.Frame).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x0210, (ushort)0x0203);

        target.CallStack.ReturnTarget().Should().Be(((ushort)0x0206, 0x03FF));
        Advance();
        target.CallStack.Frames(target.Frame).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x0220, (ushort)0x0210, (ushort)0x0203);

        Advance();
        target.CallStack.Frames(target.Frame).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x0213, (ushort)0x0203);

        Advance();
        target.CallStack.Frames(target.Frame).Select(frame => frame.ProgramCounter).Should().Equal((ushort)0x0206);

        void Advance()
        {
            for (int cycle = 0; cycle < 64; cycle++)
            {
                target.StepCycle();
                if (target.IsInstructionBoundary) { return; }
            }

            throw new AssertFailedException("The instruction did not finish.");
        }
    }

    /// <summary>
    ///  A binary launch runs the monitor first, so a program can send a byte through the initialized ACIA.
    /// </summary>
    [TestMethod]
    public void ProgramLaunchInitializesSerialBeforeEntry()
    {
        string program = Path.Join(_folder, "output.bin");
        File.WriteAllBytes(program, [0xA9, (byte)'Q', 0x8D, 0x01, 0xFC, 0x4C, 0x05, 0x02]);
        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new() { ["machine"] = "osi400", ["program"] = program, ["stopOnEntry"] = true });
        RunUntil(client, "Q");
        Read(client, "0x0200", 2).Should().Equal(0xA9, (byte)'Q');
    }

    /// <summary>
    ///  Supplied PROMs are loaded exactly, including the upper reset vector; mismatched firmware gets no source map.
    /// </summary>
    [TestMethod]
    public void SuppliedPromsAndSourceMapsFollowTheirBytes()
    {
        string monitorSource = Path.Join(Osi400SdkModules.RomDirectory, Osi400SdkModules.MonitorSource);
        byte[] replacement = Osi400SdkModules.AssembleMonitor(monitorSource).Sections[0].Bytes.ToArray();
        string lower = Path.Join(_folder, "lower.bin");
        string upper = Path.Join(_folder, "upper.bin");
        byte[] different = [.. replacement];
        different[0] ^= 0x01;
        byte[] upperBytes = Enumerable.Repeat((byte)0xEA, 256).ToArray();
        upperBytes[0xFC] = 0x00;
        upperBytes[0xFD] = 0xFF;
        File.WriteAllBytes(lower, different);
        File.WriteAllBytes(upper, upperBytes);

        JsonObject options = new() { ["monitor"] = "replacement", ["monitorRom"] = lower, ["upperRom"] = upper };
        using Osi400DebugTarget target = Osi400DebugTarget.Launch(options);
        target.ProgramCounter.Should().Be(0xFF00);
        target.Peek(0xFE00).Should().Be(different[0]);
        target.Peek(0xFF00).Should().Be(0xEA);
        target.ReadArea(0xFF00).Should().Be(Osi400MemoryArea.UpperProm);
        target.Hardware().Single(row => row.Id == "memory").Value.Should().Be("1 KB RAM, 512 bytes of PROM");
        target.CanPoke(0xFE00).Should().BeFalse();
        DebugInfo noSource = new();
        target.AddSdkModules(noSource, directory: null);
        noSource.Modules.Should().BeEmpty();

        File.WriteAllBytes(lower, replacement);
        using Osi400DebugTarget matching = Osi400DebugTarget.Launch(new()
        {
            ["monitor"] = "replacement",
            ["monitorRom"] = lower
        });

        DebugInfo source = new();
        matching.AddSdkModules(source, directory: null);
        source.Modules.Should().ContainSingle("the supplied bytes match the replacement source");
    }

    /// <summary>
    ///  Missing or malformed PROMs and invalid serial settings are rejected instead of selecting another firmware.
    /// </summary>
    [TestMethod]
    public void InvalidLaunchOptionsFail()
    {
        string shortProm = Path.Join(_folder, "short.bin");
        string emptyProm = Path.Join(_folder, "empty.bin");
        File.WriteAllBytes(shortProm, new byte[255]);
        File.WriteAllBytes(emptyProm, []);
        Action missing = () => Osi400DebugTarget.Launch(new() { ["monitorRom"] = Path.Join(_folder, "missing.bin") });
        Action shortMonitor = () => Osi400DebugTarget.Launch(new() { ["monitorRom"] = shortProm });
        Action shortUpper = () => Osi400DebugTarget.Launch(new() { ["upperRom"] = shortProm });
        Action emptyUpper = () => Osi400DebugTarget.Launch(new() { ["upperRom"] = emptyProm });
        Action baud = () => Osi400DebugTarget.Launch(new() { ["baudRate"] = 0 });
        Action model = () =>
        {
            using IOsi400DebugTarget target = Osi400DebugTargetFactory.Launch(new() { ["model"] = "other" });
        };

        missing.Should().Throw<FileNotFoundException>();
        shortMonitor.Should().Throw<ArgumentException>().WithMessage("*256*");
        shortUpper.Should().Throw<ArgumentException>().WithMessage("*256*");
        emptyUpper.Should().Throw<ArgumentException>().WithMessage("*256*");
        baud.Should().Throw<ArgumentException>().WithMessage("*baudRate*");
        model.Should().Throw<ArgumentException>().WithMessage("*model*");

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", new() { ["machine"] = "osi400", ["upperRom"] = emptyProm }).Should().Contain("256");
    }

    /// <summary>
    ///  A bare project gets the 6502 header and a map that keeps the monitor's zero page and mirrored RAM out of use.
    /// </summary>
    [TestMethod]
    public void BareProjectUsesThePhysicalRamMap()
    {
        File.WriteAllText(Path.Join(_folder, "retrocore.json"), """
            { "sdk": "1", "cpu": "6502", "sources": ["main.s"],
              "targets": { "t": { "machine": "osi400", "environment": "bare" } } }
            """);

        string source = Path.Join(_folder, "main.s");
        File.WriteAllText(source, ".include <machine.inc>\n    lda SerialStatus\n    rts\n");
        ProjectTarget target = RetrocoreProject.Load(_folder).Target("t");
        TargetBuild build = ProjectBuild.Build(target);
        build.Map?.Load.Should().Be(0x0200);
        target.Symbols()["RC_RAM_KB"].Should().Be(1);
        File.ReadAllBytes(build.Binary).Should().Equal(0xAD, 0x00, 0xFC, 0x60);

        File.WriteAllText(source, ".repeat 513\n    .byte $EA\n.endrepeat\n");
        Action tooLarge = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
        tooLarge.Should().Throw<ProjectException>();
    }

    /// <summary>
    ///  The 413A's bare project builds for the 6800, keeps the monitor's mirrored workspace reserved and launches as
    ///  the 6800 board.
    /// </summary>
    [TestMethod]
    public void M6800BareProjectUsesItsOwnCpuAndMemoryMap()
    {
        File.WriteAllText(Path.Join(_folder, "retrocore.json"), """
            { "sdk": "1", "cpu": "6800", "sources": ["main.s"],
              "targets": { "t": { "machine": "osi400-413a", "environment": "bare" } } }
            """);

        string source = Path.Join(_folder, "main.s");
        File.WriteAllText(source, "    ldaa #$42\n    staa $0200\n");
        ProjectTarget target = RetrocoreProject.Load(_folder).Target("t");
        TargetBuild build = ProjectBuild.Build(target);
        build.Map?.Load.Should().Be(0x0200);
        build.Map?.Reserved.Should().Contain(area => area.Start == 0x0300 && area.End == 0x03FF);
        File.ReadAllBytes(build.Binary).Should().Equal(0x86, 0x42, 0xB7, 0x02, 0x00);

        JsonObject launch = ProjectLaunch.Prepare(new()
        {
            ["project"] = Path.Join(_folder, "retrocore.json"),
            ["target"] = "t"
        }).Arguments;

        launch.String("machine").Should().Be("osi400");
        launch.String("model").Should().Be("413A");
        using IOsi400DebugTarget launched = Osi400DebugTargetFactory.Launch(launch);
        launched.Cpu.Should().Be("M6800");
    }

    private string WaitingMonitor()
    {
        string path = Path.Join(_folder, "wait.bin");
        byte[] image = new byte[256];
        image[0] = 0x3E; // WAI
        image[0xFE] = 0xFF;
        File.WriteAllBytes(path, image);
        return path;
    }

    private static void Launch(DapTestClient client, JsonObject options)
    {
        client.Request("launch", options);
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
    }

    private static void RunUntil(DapTestClient client, string text, string? input = null)
    {
        JsonObject request = new()
        {
            ["stopOn"] = new JsonObject { ["kind"] = "screenContains", ["contains"] = text },
            ["maxCycles"] = 1_000_000
        };

        if (input is not null) { request["input"] = new JsonObject { ["text"] = input, ["backend"] = "physical" }; }
        client.Request("retro/runUntil", request);
        JsonObject result = client.Event("retro/run/result");
        string? outcome = result.String("outcome");
        if (outcome != "matched")
        {
            JsonArray rows = client.Request("retro/text", [])["rows"] as JsonArray ?? [];
            throw new AssertFailedException($"{outcome}; terminal:\n{string.Join("\n", rows.Select(row => row?.GetValue<string>() ?? ""))}");
        }

        client.Event("stopped").String("reason").Should().Be("pause");
    }

    private static byte[] Read(DapTestClient client, string address, int count)
    {
        JsonObject request = new() { ["memoryReference"] = address, ["count"] = count };
        string data = client.Request("readMemory", request).String("data") ?? throw new AssertFailedException("No memory data.");
        return Convert.FromBase64String(data);
    }
}
