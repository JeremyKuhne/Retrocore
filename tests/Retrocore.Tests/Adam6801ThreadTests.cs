// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Adam's 6801s as threads of a debug session, beside the Z80's.
/// </summary>
[TestClass]
public sealed class Adam6801ThreadTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco");

    /// <summary>
    ///  Stopped, each 6801 is a thread whose stack is in its firmware's source, whose registers are the 6801's and
    ///  whose memory references name its own address space.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void Each6801IsAThreadInItsFirmwaresSource()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = "adam",
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["stopOnEntry"] = true,
            ["sound"] = "off"
        });

        client.Request("configurationDone", []);
        client.Event("stopped");
        JsonArray threads = client.Request("threads", [])["threads"] as JsonArray ?? [];
        Dictionary<string, int> ids = threads.OfType<JsonObject>()
            .ToDictionary(thread => thread.String("name") ?? "", thread => thread.Int("id") ?? 0);

        ids.Should().ContainKeys("Adam Z80", "ADAMnet master 6801", "Keyboard 6801");
        ids["ADAMnet master 6801"].Should().Be(4, "the first coprocessor's thread is the SoftCard's number");
        ids["Keyboard 6801"].Should().Be(5);

        // Run a little, so each 6801 is in its main loop.
        client.Request("continue", new() { ["threadId"] = 1 });
        Thread.Sleep(500);
        client.Request("pause", new() { ["threadId"] = 1 });
        client.Event("stopped");

        foreach ((string name, string source, string bank) in (ReadOnlySpan<(string, string, string)>)
            [("ADAMnet master 6801", "Master.asm", "master"), ("Keyboard 6801", "Keyboard.asm", "keyboard")])
        {
            JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = ids[name] });
            JsonArray frames = trace["stackFrames"] as JsonArray ?? [];

            JsonObject top = frames.OfType<JsonObject>().First();
            (top["source"]?["path"]?.GetValue<string>() ?? "").Should().EndWith(source, name);
            (top.String("instructionPointerReference") ?? "").Should().StartWith($"{bank}:", name);
            int frame = top.Int("id") ?? 0;
            frame.Should().BeGreaterThan(8192, name);

            JsonArray scopes = client.Request("scopes", new() { ["frameId"] = frame })["scopes"] as JsonArray ?? [];
            JsonObject registers = scopes.OfType<JsonObject>().First(scope => scope.String("name") == "Registers");
            JsonArray values = client.Request("variables", new()
            {
                ["variablesReference"] = registers.Int("variablesReference")
            })["variables"] as JsonArray ?? [];

            values.OfType<JsonObject>().Select(value => value.String("name")).Should().Contain(["A", "B", "X", "PC"], name);
        }
    }

    /// <summary>
    ///  A breakpoint in a 6801's firmware source stops the machine when that 6801 reaches it, on that 6801's thread,
    ///  each time round its main loop; stepping over on that thread runs the machine until the 6801 reaches its next
    ///  line.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void A6801StopsAtItsBreakpointsAndSteps()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = "adam",
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["stopOnEntry"] = true,
            ["sound"] = "off"
        });

        client.Request("configurationDone", []);
        client.Event("stopped");
        const int Keyboard = 5;

        // Out of reset, the keyboard's PC is in its firmware's source.
        client.Request("continue", new() { ["threadId"] = 1 });
        Thread.Sleep(300);
        client.Request("pause", new() { ["threadId"] = 1 });
        client.Event("stopped");
        string path = TopFrame(client, Keyboard)["source"]?["path"]?.GetValue<string>() ?? "";
        path.Should().EndWith("Keyboard.asm");

        // The first instruction of the keyboard's main loop, and the one after it.
        string[] lines = File.ReadAllLines(path);
        int loop = Array.FindIndex(lines, line => line.StartsWith("MAIN_LOOP:", StringComparison.Ordinal)) + 2;
        loop.Should().BeGreaterThan(1);
        JsonObject set = client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = loop })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>() ?? false).Should().BeTrue();

        for (int round = 0; round < 2; round++)
        {
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stopped = client.Event("stopped");
            (stopped.Int("threadId") ?? 0).Should().Be(Keyboard, $"round {round}");
            (stopped.String("reason") ?? "").Should().Be("breakpoint");
            TopFrame(client, Keyboard).Int("line").Should().Be(loop, $"round {round}");

            client.Request("next", new() { ["threadId"] = Keyboard });
            stopped = client.Event("stopped");
            (stopped.Int("threadId") ?? 0).Should().Be(Keyboard, $"round {round}");
            TopFrame(client, Keyboard).Int("line").Should().Be(loop + 1, $"round {round}");
        }

        // Stepping over the loop's call to GET_KEY stops at the line after it, the call stack followed through it.
        int call = Array.FindIndex(lines, loop, line => line.Trim() == "JSR GET_KEY") + 1;
        call.Should().BeGreaterThan(loop);
        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = call })
        });

        client.Request("continue", new() { ["threadId"] = 1 });
        (client.Event("stopped").Int("threadId") ?? 0).Should().Be(Keyboard);
        TopFrame(client, Keyboard).Int("line").Should().Be(call);
        client.Request("next", new() { ["threadId"] = Keyboard });
        (client.Event("stopped").Int("threadId") ?? 0).Should().Be(Keyboard);
        TopFrame(client, Keyboard).Int("line").Should().Be(call + 1);

        // The Z80's thread still shows its own frames.
        JsonObject z80 = client.Request("stackTrace", new() { ["threadId"] = 1 });
        (z80["stackFrames"] as JsonArray ?? []).Should().NotBeEmpty();
    }

    /// <summary>
    ///  Stepping over from a breakpoint where the 6801 then takes an interrupt runs the handler and the instruction at
    ///  the breakpoint, stopping at the next line: the handler's return comes back to a boundary already met, so the
    ///  breakpoint there does not stop the step again.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void SteppingOverFromABreakpointRunsAnInterruptTakenThere()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = "adam",
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["stopOnEntry"] = true,
            ["sound"] = "off"
        });

        client.Request("configurationDone", []);
        client.Event("stopped");
        const int Keyboard = 5;

        // From power on, with nothing pressed, the machine runs the same way each time: the keyboard's timer interrupt
        // (TICK) is taken at the call to GET_KEY on the third time round the main loop, and at others later.
        string path = Path.Join(Inputs, "Keyboard.asm");
        string[] lines = File.ReadAllLines(path);
        int call = Array.FindIndex(lines, line => line.Trim() == "JSR GET_KEY") + 1;
        call.Should().BeGreaterThan(0);
        JsonObject set = client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = call })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>() ?? false).Should().BeTrue();

        for (int round = 0; round < 8; round++)
        {
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stopped = client.Event("stopped");
            (stopped.Int("threadId") ?? 0).Should().Be(Keyboard, $"round {round}");
            (stopped.String("reason") ?? "").Should().Be("breakpoint", $"round {round}");
            TopFrame(client, Keyboard).Int("line").Should().Be(call, $"round {round}");

            client.Request("next", new() { ["threadId"] = Keyboard });
            stopped = client.Event("stopped");
            (stopped.String("reason") ?? "").Should().Be("step", $"round {round}");
            TopFrame(client, Keyboard).Int("line").Should().Be(call + 1, $"round {round}");
        }
    }

    // The top frame of a thread's stack.
    private static JsonObject TopFrame(DapTestClient client, int thread) =>
        (client.Request("stackTrace", new() { ["threadId"] = thread })["stackFrames"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .First();
}
