// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The 8080 on the FIF's IFM board, as a debugger sees it.
/// </summary>
[TestClass]
public sealed class ImsaiFloppyDebugTests
{
    /// <summary>
    ///  The FIF's processor is a thread. A breakpoint in its firmware's source stops the machine on that thread as it
    ///  looks for a drive, a step into the call has the caller below it, and a step out comes back to it.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheFloppySystemsProcessorIsAThread()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Arguments());
        string path = Path.GetFullPath(Path.Join(ImsaiSdkModules.RomDirectory, ImsaiSdkModules.FirmwareSource));
        List<string> source = [.. File.ReadAllLines(path)];
        int line = source.FindIndex(source.IndexOf("    NextDrive:"), text => text.Trim() == "call Drives::Next") + 1;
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

        threads.Keys.Should().Equal("IMSAI 8080", "FIF 8080");
        int floppy = threads["FIF 8080"];
        client.Request("continue", new() { ["threadId"] = 1 });
        JsonObject stopped = client.Event("stopped");
        stopped.String("reason").Should().Be("breakpoint");
        stopped.Int("threadId").Should().Be(floppy);
        JsonObject top = Frames(client, floppy)[0];
        top.Int("line").Should().Be(line);
        string reference = top.String("instructionPointerReference") ?? "";
        reference.Should().StartWith("fif:");
        JsonObject memory = client.Request("readMemory", new() { ["memoryReference"] = reference, ["count"] = 1 });
        Convert.FromBase64String(memory.String("data") ?? "").Should().Equal(0xCD);

        client.Request("stepIn", new() { ["threadId"] = floppy });
        client.Event("stopped").Int("threadId").Should().Be(floppy);
        JsonObject[] frames = Frames(client, floppy);
        frames[0].Int("line").Should().NotBe(line);
        frames[1].Int("line").Should().Be(line);
        Frames(client, 1)[0].String("instructionPointerReference").Should().NotStartWith("fif:");

        client.Request("stepOut", new() { ["threadId"] = floppy });
        client.Event("stopped").Int("threadId").Should().Be(floppy);
        Frames(client, floppy)[0].Int("line").Should().Be(line + 1);
    }

    /// <summary>
    ///  Its memory is the board's: the firmware, which cannot be changed, the RAM, which can, and the window on the
    ///  computer's memory. Each instruction it ends is one more boundary, except
    ///  where an interrupt returns to the boundary it was taken at, and a reset starts it at 0 with no calls.
    /// </summary>
    [TestMethod]
    public void ItsMemoryAndBoundariesAreItsOwn()
    {
        using ImsaiDebugTarget target = ImsaiDebugTarget.Launch(Arguments());
        ImsaiFloppyDebugProcessor view = target.FloppyProcessor ?? throw new AssertFailedException("The machine has no FIF.");
        target.Processors.Should().Equal(target, view);
        view.CanPoke(0x0000).Should().BeFalse();
        view.CanPoke(0x0800).Should().BeTrue();
        view.CanPoke(0x8000).Should().BeFalse();
        Action firmware = () => view.Poke(0x0000, 0);
        firmware.Should().Throw<ArgumentException>();
        view.Poke(0x09FF, 0x5A);
        view.Peek(0x09FF).Should().Be(0x5A);
        target.Peek(0x09FF).Should().Be(0);
        target.Poke(0x0123, 0xA5);
        view.Peek(0x8123).Should().Be(0xA5);

        ulong boundaries = view.Boundaries;
        int instructions = 0;
        int interrupts = 0;
        for (int cycle = 0; cycle < 100_000; cycle++)
        {
            bool before = view.IsInstructionBoundary;
            view.StepCycle();
            if (view.IsInstructionBoundary && !before) { instructions++; }
            if (view.IsTakingInterrupt && before) { interrupts++; }
        }

        instructions.Should().BeGreaterThan(5_000);
        interrupts.Should().BeGreaterThan(100, "each look at an empty drive interrupts");
        (instructions - (int)(view.Boundaries - boundaries)).Should().BeInRange(interrupts - 1, interrupts);
        target.Reset();
        view.IsInstructionBoundary.Should().BeTrue();
        view.ProgramCounter.Should().Be(0);
    }

    /// <summary>
    ///  A machine without the FIF has one processor.
    /// </summary>
    [TestMethod]
    public void WithoutTheFloppySystemThereIsOneProcessor()
    {
        using ImsaiDebugTarget target = ImsaiDebugTarget.Launch([]);
        target.Processors.Should().ContainSingle();
        target.Banks.Should().BeEmpty();
    }

    private static JsonObject Arguments() => new()
    {
        ["machine"] = "imsai",
        ["diskController"] = true,
        ["speed"] = "max",
        ["stopOnEntry"] = true
    };

    private static JsonObject[] Frames(DapTestClient client, int thread)
    {
        JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = thread });
        return [.. (trace["stackFrames"] as JsonArray ?? []).OfType<JsonObject>()];
    }
}
