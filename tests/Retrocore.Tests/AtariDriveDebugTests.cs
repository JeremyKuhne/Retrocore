// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Atari;
using Retrocore.Media.Atari;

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
        int line = ReadSectorLine(path);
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
    ///  Stepping a drive's thread by instruction runs one at a time, though ANTIC's DMA for a line of text holds the 6502
    ///  while the drive runs many: each stop is where the instruction at the last leads. So is each stop of a run with a
    ///  breakpoint on every line, for every drive, and of steps and runs in turn.
    /// </summary>
    /// <param name="drive">The launch's <c>diskDrive</c>.</param>
    /// <param name="source">Its firmware's source.</param>
    /// <param name="breakpoints">Whether every indented line has a breakpoint.</param>
    /// <param name="steps">How many of each two resumes are steps, rather than runs to the next breakpoint.</param>
    [TestMethod]
    [DataRow("atari810", "Atari810.asm", false, 2)]
    [DataRow("atari1050", "Atari1050.asm", false, 2)]
    [DataRow("atari810", "Atari810.asm", true, 0)]
    [DataRow("atari1050", "Atari1050.asm", true, 0)]
    [DataRow("atari810", "Atari810.asm", true, 1)]
    [DataRow("atari1050", "Atari1050.asm", true, 1)]
    [Timeout(600000)]
    public void StopsAtEachInstruction(string drive, string source, bool breakpoints, int steps)
    {
        using DapTestClient client = new();
        int thread = StopReadingASector(client, drive, source);
        if (breakpoints)
        {
            string path = Path.GetFullPath(Path.Join(AtariSdkModules.SdkDirectory(directory: null), source));
            JsonArray lines = [];
            string[] text = File.ReadAllLines(path);
            for (int line = 0; line < text.Length; line++)
            {
                // Instructions are indented, as are directives and macro calls, whose breakpoints do no harm.
                if (text[line].StartsWith("    ", StringComparison.Ordinal))
                {
                    lines.Add(new JsonObject { ["line"] = line + 1 });
                }
            }

            client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = path },
                ["breakpoints"] = lines
            });
        }

        // Where each drive last stopped, and where the instruction there leads: every drive runs into the breakpoints.
        Dictionary<int, (uint From, byte Opcode, uint[]? Leads)> last = new() { [thread] = Next(client, thread) };
        int refused = 0;
        for (int stop = 0; stop < 600; stop++)
        {
            client.Request(stop % 2 < steps ? "stepIn" : "continue", new()
            {
                ["threadId"] = thread,
                ["granularity"] = "instruction"
            });

            int stopped = client.Event("stopped").Int("threadId") ?? 0;
            if (!breakpoints) { stopped.Should().Be(thread); }
            (uint From, byte Opcode, uint[]? Leads) next = Next(client, stopped);
            if (last.TryGetValue(stopped, out (uint From, byte Opcode, uint[]? Leads) at) && at.Leads is { } leads)
            {
                leads.Should().Contain(
                    next.From,
                    $"stop {stop} on thread {stopped} follows ${at.Opcode:X2} at ${at.From:X4}");
            }

            last[stopped] = next;

            // A step that can't start leaves what the last stop left to check: nothing called what that drive runs.
            int uncalled = steps == 1 ? last.Keys.FirstOrDefault(key => Frames(client, key).Length == 1) : 0;
            if (uncalled != 0)
            {
                client.Fails("stepOut", new() { ["threadId"] = uncalled }).Should().Contain("No tracked caller");
                refused++;
            }
        }

        if (steps == 1) { refused.Should().BeGreaterThan(0); }
    }

    /// <summary>
    ///  A drive with nothing to do doesn't run its firmware's idle loop, but a breakpoint set there while the machine runs
    ///  stops it all the same, each time around.
    /// </summary>
    /// <param name="drive">The launch's <c>diskDrive</c>.</param>
    /// <param name="source">Its firmware's source.</param>
    [TestMethod]
    [DataRow("atari810", "Atari810.asm")]
    [DataRow("atari1050", "Atari1050.asm")]
    [Timeout(120000)]
    public void ABreakpointInTheIdleLoopStops(string drive, string source)
    {
        // Drive 1's disk boots, one sector that loads at $0700 and jumps to itself there, so that the computer then
        // leaves the bus alone: with none it asks for the sector again and again, which drive 2 hears too, and an empty
        // 1050 refuses it at once, some 16 times a second.
        string disk = Path.Join(Path.GetTempPath(), $"retrocore-idle-{Guid.NewGuid():N}.atr");
        AtariDisk boot = AtariDisk.Create();
        byte[] sector = new byte[128];
        ((ReadOnlySpan<byte>)[0x00, 1, 0x00, 0x07, 0x06, 0x07, 0x4C, 0x06, 0x07]).CopyTo(sector);
        boot.WriteSector(1, sector);
        File.WriteAllBytes(disk, boot.ToAtr());
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject arguments = Arguments(drive);
        arguments["disks"] = new JsonArray(disk);
        try
        {
            client.Request("launch", arguments);
        }
        finally
        {
            File.Delete(disk);
        }

        client.Request("configurationDone", []);
        client.Event("stopped");
        client.Request("continue", new() { ["threadId"] = 1 });

        AtariDebugTarget target = client.Session.Launched as AtariDebugTarget
            ?? throw new AssertFailedException("The Atari wasn't launched.");

        // Drive 2 has nothing to do once the disk has booted, in the machine's time, however fast the host runs it.
        ulong booted = 5 * (ulong)target.Clock.TicksPerSecond.Hertz;
        while (target.Clock.Ticks < booted) { Thread.Sleep(1); }

        // The program may be in the vertical blank interrupt at any one look.
        SpinWait.SpinUntil(
            () => target.Machine.Processor.Registers.ProgramCounter is >= 0x0706 and <= 0x0708,
            TimeSpan.FromSeconds(30)).Should().BeTrue("the disk has booted");

        AtariDiskDrive idle = target.Machine.Drives[1];
        int asleep = 0;
        for (int look = 0; look < 100; look++)
        {
            Thread.Sleep(2);
            if (idle is Atari810 { IsAsleep: true } or Atari1050 { IsAsleep: true }) { asleep++; }
        }

        asleep.Should().BeGreaterThan(50, "with no breakpoints the drive sleeps in a session too");
        string path = Path.GetFullPath(Path.Join(AtariSdkModules.SdkDirectory(directory: null), source));
        int line = Array.IndexOf(File.ReadAllLines(path), "POLL:") + 2;
        line.Should().BeGreaterThan(1);
        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = line })
        });

        for (int stop = 0; stop < 6; stop++)
        {
            JsonObject stopped = client.Event("stopped");
            stopped.String("reason").Should().Be("breakpoint");
            int thread = stopped.Int("threadId") ?? 0;
            thread.Should().NotBe(1);
            Frames(client, thread)[0].Int("line").Should().Be(line);
            client.Request("continue", new() { ["threadId"] = thread });
        }
    }

    /// <summary>
    ///  Running ANTIC's DMA cycles one at a time changes nothing of what the machine does, and in none of them does a
    ///  drive reach more than one instruction.
    /// </summary>
    [TestMethod]
    public void DmaCyclesRunOneAtATime()
    {
        using AtariDebugTarget whole = AtariDebugTarget.Launch(Arguments("atari1050"));
        using AtariDebugTarget split = AtariDebugTarget.Launch(Arguments("atari1050"));
        AtariDriveDebugProcessor view = split.DriveProcessors[0];
        AtariDriveDebugProcessor other = whole.DriveProcessors[0];

        // Until the OS has given up on the empty drive and shows it.
        split.RunCycles(4_000_000);
        whole.RunCycles(4_000_000);
        int most = 0;
        for (int step = 0; step < 100_000; step++)
        {
            int held = 0;
            for (ulong before = view.Boundaries; split.RunDmaCycle(); before = view.Boundaries)
            {
                (view.Boundaries - before).Should().BeLessThanOrEqualTo(1);
                held++;
            }

            most = Math.Max(most, held);
            split.StepCycle();
            whole.StepCycle();
        }

        most.Should().BeGreaterThan(40, "the screen is on");
        split.MachineTicks.Should().Be(whole.MachineTicks);
        split.Machine.Processor.Registers.Should().BeEquivalentTo(whole.Machine.Processor.Registers);
        view.Boundaries.Should().Be(other.Boundaries);
        view.ProgramCounter.Should().Be(other.ProgramCounter);
        split.RenderVideo().SequenceEqual(whole.RenderVideo()).Should().BeTrue();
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

    // Launches, and stops drive 1 at the start of its firmware's reading of the boot sector; gets its thread.
    private static int StopReadingASector(DapTestClient client, string drive, string source)
    {
        client.Request("initialize", []);
        client.Request("launch", Arguments(drive));
        string path = Path.GetFullPath(Path.Join(AtariSdkModules.SdkDirectory(directory: null), source));
        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = ReadSectorLine(path) })
        });

        client.Request("configurationDone", []);
        client.Event("stopped");
        client.Request("continue", new() { ["threadId"] = 1 });
        int thread = client.Event("stopped").Int("threadId") ?? 0;
        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray()
        });

        return thread;
    }

    // The instruction a drive has stopped at, and the addresses it can lead to: null when that is anywhere.
    private static (uint From, byte Opcode, uint[]? Leads) Next(DapTestClient client, int thread)
    {
        string reference = Frames(client, thread)[0].String("instructionPointerReference") ?? "";
        uint from = Convert.ToUInt32(reference[(reference.IndexOf(":0x", StringComparison.Ordinal) + 3)..], 16);
        byte[] code = Convert.FromBase64String(client.Request("readMemory", new()
        {
            ["memoryReference"] = reference,
            ["count"] = 3
        }).String("data") ?? "");

        uint after = from + (uint)Length(code[0]);
        uint word = (uint)(code[1] | (code[2] << 8));
        uint[]? leads = code[0] switch
        {
            0x20 or 0x4C => [word],

            // RTS and JMP indirect.
            0x60 or 0x6C => null,
            _ when (code[0] & 0x1F) == 0x10 => [after, (uint)(after + (sbyte)code[1])],
            _ => [after]
        };

        return (from, code[0], leads);
    }

    private static int ReadSectorLine(string path) => Array.IndexOf(File.ReadAllLines(path), "COMMAND_READ_SECTOR:") + 2;

    // The length of a documented 6502 instruction, by its opcode's low five bits.
    private static int Length(byte opcode) => opcode switch
    {
        0x20 => 3,
        0x00 or 0x40 or 0x60 => 1,
        _ => (opcode & 0x1F) switch
        {
            0x08 or 0x0A or 0x18 or 0x1A => 1,
            0x0C or 0x0D or 0x0E or 0x19 or 0x1C or 0x1D or 0x1E => 3,
            _ => 2
        }
    };

    private static JsonObject[] Frames(DapTestClient client, int thread)
    {
        JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = thread });
        return [.. (trace["stackFrames"] as JsonArray ?? []).OfType<JsonObject>()];
    }
}
