// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The 810's and 1050's own 6507s, as a debugger sees them.
/// </summary>
[TestClass]
public sealed class AtariDriveDebugTests
{
    /// <summary>
    ///  Each drive's processor is a thread. A breakpoint in the firmware's source stops the machine when drive 1 reads
    ///  the boot sector, on its own thread, and a step into a call has the caller below it on the stack.
    /// </summary>
    /// <param name="drive">The launch's <c>diskDrive</c>.</param>
    /// <param name="source">Its firmware's source.</param>
    [TestMethod]
    [DataRow("atari810", "Atari810.asm")]
    [DataRow("atari1050", "Atari1050.asm")]
    [Timeout(120000)]
    public void TheDrivesProcessorsAreThreads(string drive, string source)
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Arguments(drive));
        string path = Path.GetFullPath(Path.Join(AtariSdkModules.SdkDirectory(directory: null), source));
        int line = Array.IndexOf(File.ReadAllLines(path), "COMMAND_READ_SECTOR:") + 2;
        line.Should().BeGreaterThan(1);
        JsonObject set = client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = line })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>() ?? false).Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped");
        Dictionary<string, int> threads = (client.Request("threads", [])["threads"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .ToDictionary(thread => thread.String("name") ?? "", thread => thread.Int("id") ?? 0);

        threads.Keys.Should().Contain(["800 6502", "Drive 1 6507", "Drive 2 6507"]);
        int first = threads["Drive 1 6507"];
        client.Request("continue", new() { ["threadId"] = 1 });
        JsonObject stopped = client.Event("stopped");
        stopped.String("reason").Should().Be("breakpoint");
        stopped.Int("threadId").Should().Be(first);
        JsonObject top = Frames(client, first)[0];
        top.Int("line").Should().Be(line);
        string reference = top.String("instructionPointerReference") ?? "";
        reference.Should().StartWith("drive1:");
        JsonObject memory = client.Request("readMemory", new()
        {
            ["memoryReference"] = reference,
            ["count"] = 1
        });

        Convert.FromBase64String(memory.String("data") ?? "").Should().Equal(0x20);
        client.Request("stepIn", new() { ["threadId"] = first });
        client.Event("stopped").Int("threadId").Should().Be(first);
        JsonObject[] frames = Frames(client, first);
        frames[0].Int("line").Should().NotBe(line);
        frames[1].Int("line").Should().Be(line);
        Frames(client, 1)[0].String("instructionPointerReference").Should().NotStartWith("drive1:");
    }

    /// <summary>
    ///  A drive at the command level has no processor of its own.
    /// </summary>
    [TestMethod]
    public void ACommandLevelDriveHasNoProcessor()
    {
        using AtariDebugTarget target = AtariDebugTarget.Launch(Arguments("sio"));
        target.Processors.Should().ContainSingle();
        target.Banks.Should().BeEmpty();
    }

    /// <summary>
    ///  The debugger writes a drive's RAM and nothing else, and each region it names answers as it says.
    /// </summary>
    /// <param name="drive">The launch's <c>diskDrive</c>.</param>
    [TestMethod]
    [DataRow("atari810")]
    [DataRow("atari1050")]
    public void OnlyTheDrivesRamIsWritten(string drive)
    {
        using AtariDebugTarget target = AtariDebugTarget.Launch(Arguments(drive));
        AtariDriveDebugProcessor view = target.DriveProcessors[1];
        view.Memory.Should().BeSameAs(target.Banks[1]);
        foreach (DebugRegion region in view.Memory.Regions)
        {
            foreach (int address in (int[])[region.Start, region.Start + region.Length - 1])
            {
                view.KindAt((uint)address).Should().Be(region.Kind, $"{region.Name} at ${address:X4}");
                byte before = view.Peek((uint)address);
                bool written = target.Banks[1].Write((uint)address, (uint)(before ^ 0xFF));
                written.Should().Be(region.Kind == "ram");
                if (!written) { continue; }
                view.Peek((uint)address).Should().Be((byte)(before ^ 0xFF));
                target.DriveProcessors[0].Peek((uint)address).Should().Be(before, "each drive has its own RAM");
                view.Poke((uint)address, before);
            }
        }

        view.Invoking(processor => processor.Poke(0x0FFC, 0)).Should().Throw<ArgumentException>();
    }

    private static JsonObject Arguments(string drive) => new()
    {
        ["machine"] = "atari800",
        ["roms"] = "sdk",
        ["diskDrive"] = drive,
        ["diskDrives"] = 2,
        ["basicCartridge"] = "none",
        ["controllers"] = false,
        ["stopOnEntry"] = true,
        ["speed"] = "max",
        ["sound"] = "off"
    };

    private static JsonObject[] Frames(DapTestClient client, int thread)
    {
        JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = thread });
        return [.. (trace["stackFrames"] as JsonArray ?? []).OfType<JsonObject>()];
    }
}
