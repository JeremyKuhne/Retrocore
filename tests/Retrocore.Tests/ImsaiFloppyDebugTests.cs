// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Imsai;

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
    ///  computer's memory. Each instruction the firmware ends is one more boundary, except where an interrupt returns
    ///  to the boundary it was taken at, and a reset starts it at 0 with no calls.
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
    ///  The FIF does not follow calls during a free run, but still reports resets and follows calls when stepping.
    /// </summary>
    [TestMethod]
    public void FreeRunStopsFollowingCallsAndSteppingResumes()
    {
        byte[] firmware = new byte[0x800];
        ((ReadOnlySpan<byte>)[0x31, 0x00, 0x0A, 0xCD, 0x10, 0x00, 0xC3, 0x03, 0x00]).CopyTo(firmware);
        firmware[0x10] = 0xC9;
        ImsaiMachine machine = new(new() { FloppyFirmware = firmware });
        using ImsaiDebugTarget target = new(machine);
        ImsaiFloppyDebugProcessor view = target.FloppyProcessor ?? throw new AssertFailedException("The machine has no FIF.");

        StepToCall();
        ulong boundaries = view.Boundaries;
        target.RunCycles(256);
        view.Boundaries.Should().Be(boundaries);
        view.CallStack.Innermost.Should().BeNull();
        StepToCall();

        boundaries = view.Boundaries;
        target.RunCycles(1);
        view.IsInstructionBoundary.Should().BeFalse("the RET has not completed yet");
        view.StepCycle();
        view.IsInstructionBoundary.Should().BeFalse();
        view.Boundaries.Should().Be(boundaries, "the observer must not invent boundaries in the unfinished RET");
        StepToCall();

        ulong cycles = view.PauseTracking();
        machine.ExternalClear();
        view.ResumeTracking(cycles);
        view.ProgramCounter.Should().Be(0);
        view.CallStack.Innermost.Should().BeNull();
        StepToCall();

        void StepToCall()
        {
            for (int cycle = 0; cycle < 256 && view.CallStack.Innermost is null; cycle++) { view.StepCycle(); }
            view.ProgramCounter.Should().Be(0x0010);
            view.CallStack.Innermost.Should().NotBeNull();
        }
    }

    /// <summary>
    ///  With a firmware of the user's own, a step over its <c>HLT</c> stops at the wait, which nothing ends, and a call
    ///  followed from a program counter that was set has its caller.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void AStepStopsInAWait()
    {
        // LXI SP,$0A00; CALL $0010; HLT; and at $0010, RET.
        byte[] firmware = new byte[0x800];
        ((ReadOnlySpan<byte>)[0x31, 0x00, 0x0A, 0xCD, 0x10, 0x00, 0x76]).CopyTo(firmware);
        firmware[0x10] = 0xC9;
        string path = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(path, firmware);
            JsonObject arguments = Arguments();
            arguments["floppyFirmware"] = path;
            using ImsaiDebugTarget target = ImsaiDebugTarget.Launch(arguments);
            ImsaiFloppyDebugProcessor view = target.FloppyProcessor ?? throw new AssertFailedException("The machine has no FIF.");
            for (int cycle = 0; cycle < 1000; cycle++) { view.StepCycle(); }
            view.IsWaiting.Should().BeTrue();
            view.IsInstructionBoundary.Should().BeTrue();
            target.Reset();
            view.ProgramCounter = 0x0003;
            do { view.StepCycle(); } while (!view.IsInstructionBoundary);
            view.ProgramCounter.Should().Be(0x0010);
            view.CallStack.Innermost.Should().NotBeNull("the call at the counter that was set is followed");

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", (JsonObject)arguments.DeepClone());
            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "fif:0x0006" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped");
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stopped = client.Event("stopped");
            stopped.String("reason").Should().Be("instruction breakpoint");
            int floppy = stopped.Int("threadId") ?? 0;
            client.Request("next", new() { ["threadId"] = floppy });
            client.Event("stopped").String("reason").Should().Be("step");
            Frames(client, floppy)[0].String("instructionPointerReference").Should().EndWith("7");
        }
        finally
        {
            File.Delete(path);
        }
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
