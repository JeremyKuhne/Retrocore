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
            frame.Should().BeGreaterThan(1000, name);

            JsonArray scopes = client.Request("scopes", new() { ["frameId"] = frame })["scopes"] as JsonArray ?? [];
            JsonObject registers = scopes.OfType<JsonObject>().First(scope => scope.String("name") == "Registers");
            JsonArray values = client.Request("variables", new()
            {
                ["variablesReference"] = registers.Int("variablesReference")
            })["variables"] as JsonArray ?? [];

            values.OfType<JsonObject>().Select(value => value.String("name")).Should().Contain(["A", "B", "X", "PC"], name);
        }
    }
}
