// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Stops on the Adam's 6801s in a debug session: each firmware's breakpoints stop its own 6801, and a stop leaves
///  what the machine does as it was.
/// </summary>
[TestClass]
public sealed class Adam6801StopTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco");

    // The 6801s' threads, after the Z80's, and the source each one's firmware is in.
    private static readonly (string Thread, string Source)[] s_firmware =
    [
        ("ADAMnet master 6801", "Master.asm"),
        ("Keyboard 6801", "Keyboard.asm"),
        ("Data Pack 6801", "DataPack.asm"),
        ("Printer 6801", "Printer.asm"),
        ("Disk 1 6801", "Disk.asm"),
        ("Disk 2 6801", "Disk.asm")
    ];

    /// <summary>
    ///  A breakpoint at the first instruction of each firmware's main loop, by its source line, stops that firmware's
    ///  6801 there: a disk drive's stops whichever drive reaches it first, as both run <c>Disk.asm</c>.
    /// </summary>
    [TestMethod]
    [Timeout(180000)]
    public void Each6801StopsInItsFirmwareBySourceLine()
    {
        using DapTestClient client = Launch();
        Dictionary<string, int> ids = Threads(client);
        RunAWhile(client, 500);

        foreach ((string name, string source) in s_firmware)
        {
            string path = TopFrame(client, ids[name])["source"]?["path"]?.GetValue<string>() ?? "";
            path.Should().EndWith(source, name);
            int line = MainLoop(path);
            client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = path },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = line })
            });

            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stopped = client.Event("stopped", TimeSpan.FromSeconds(60));
            (stopped.String("reason") ?? "").Should().Be("breakpoint", name);
            int thread = stopped.Int("threadId") ?? 0;
            int[] expected = source == "Disk.asm" ? [ids["Disk 1 6801"], ids["Disk 2 6801"]] : [ids[name]];
            thread.Should().BeOneOf(expected, name);
            JsonObject at = TopFrame(client, thread);
            (at["source"]?["path"]?.GetValue<string>() ?? "").Should().Be(path, name);
            at.Int("line").Should().Be(line, name);

            client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = path },
                ["breakpoints"] = new JsonArray()
            });
        }
    }

    /// <summary>
    ///  The machine runs the same with stops on a 6801 as without: run from reset until SmartWriter first draws a
    ///  SMART key's label, with and without the master and the keyboard stopping at the first instruction of their
    ///  main loops on the way, every register of the Z80 and of each 6801 is the same.
    /// </summary>
    [TestMethod]
    [Timeout(300000)]
    public void StopsOnA6801LeaveTheMachineAsItWas()
    {
        // Where the master's and the keyboard's firmware sources are.
        string master;
        string keyboard;
        using (DapTestClient probe = Launch())
        {
            Dictionary<string, int> ids = Threads(probe);
            RunAWhile(probe, 0);
            master = TopFrame(probe, ids["ADAMnet master 6801"])["source"]?["path"]?.GetValue<string>() ?? "";
            keyboard = TopFrame(probe, ids["Keyboard 6801"])["source"]?["path"]?.GetValue<string>() ?? "";
            master.Should().EndWith("Master.asm");
            keyboard.Should().EndWith("Keyboard.asm");
        }

        string plain = RunTo([], out int plainStops);
        string stopped = RunTo([master, keyboard], out int sixStops);
        plainStops.Should().Be(0);
        sixStops.Should().BeGreaterThan(2, "the 6801s stopped on the way");
        stopped.Should().Be(plain);
    }

    // Runs a new session from reset until SmartWriter first draws a SMART key's label, well into the boot, stopping on
    // the way every 5th time each given firmware source's 6801 starts its main loop. Returns every processor's
    // registers there, and counts the 6801 stops.
    private static string RunTo(string[] sources, out int stops)
    {
        using DapTestClient client = Launch();
        Dictionary<string, int> ids = Threads(client);
        foreach (string path in sources)
        {
            int loop = MainLoop(path);
            client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = path },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = loop, ["hitCondition"] = "%5" })
            });
        }

        client.Request("setFunctionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["name"] = "DRAW_SMART_KEY_LABEL" })
        });

        stops = 0;
        int[] sixes = [ids["ADAMnet master 6801"], ids["Keyboard 6801"]];
        while (true)
        {
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stop = client.Event("stopped", TimeSpan.FromSeconds(60));
            int thread = stop.Int("threadId") ?? 0;
            if (thread == 1)
            {
                (stop.String("reason") ?? "").Should().Be("function breakpoint");
                break;
            }

            (stop.String("reason") ?? "").Should().Be("breakpoint");
            thread.Should().BeOneOf(sixes);
            stops++;
        }

        // The Z80's thread and the 6801s'.
        return string.Join(
            "\n",
            ids.Where(pair => pair.Value == 1 || pair.Value >= 4)
                .OrderBy(pair => pair.Value)
                .Select(pair => $"{pair.Key}: {Registers(client, pair.Value)}"));
    }

    // The line of a firmware source's main loop's first instruction, the one after its MAIN_LOOP label.
    private static int MainLoop(string path)
    {
        int line = Array.FindIndex(File.ReadAllLines(path), text => text.StartsWith("MAIN_LOOP:", StringComparison.Ordinal)) + 2;
        line.Should().BeGreaterThan(1, path);
        return line;
    }

    // A session on the Adam built from the SDK's sources, stopped at its first instruction.
    private static DapTestClient Launch()
    {
        DapTestClient client = new();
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
        return client;
    }

    // Runs for a while from a stop and pauses: past the 6801s' resets at least, as their first instructions run
    // before the session can stop.
    private static void RunAWhile(DapTestClient client, int milliseconds)
    {
        client.Request("continue", new() { ["threadId"] = 1 });
        Thread.Sleep(Math.Max(milliseconds, 200));
        client.Request("pause", new() { ["threadId"] = 1 });
        client.Event("stopped");
    }

    // The threads by name.
    private static Dictionary<string, int> Threads(DapTestClient client) =>
        (client.Request("threads", [])["threads"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .ToDictionary(thread => thread.String("name") ?? "", thread => thread.Int("id") ?? 0);

    // The top frame of a thread's stack.
    private static JsonObject TopFrame(DapTestClient client, int thread) =>
        (client.Request("stackTrace", new() { ["threadId"] = thread })["stackFrames"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .First();

    // A thread's registers in its top frame, as name=value pairs.
    private static string Registers(DapTestClient client, int thread)
    {
        int frame = TopFrame(client, thread).Int("id") ?? 0;
        JsonArray scopes = client.Request("scopes", new() { ["frameId"] = frame })["scopes"] as JsonArray ?? [];
        JsonObject registers = scopes.OfType<JsonObject>().First(scope => scope.String("name") == "Registers");
        JsonArray values = client.Request("variables", new()
        {
            ["variablesReference"] = registers.Int("variablesReference")
        })["variables"] as JsonArray ?? [];

        return string.Join(' ', values.OfType<JsonObject>().Select(value => $"{value.String("name")}={value.String("value")}"));
    }
}
