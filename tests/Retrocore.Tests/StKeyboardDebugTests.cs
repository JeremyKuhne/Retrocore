// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Cpu.M68000;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The HD6301 in the Atari ST's keyboard, as a debugger sees it.
/// </summary>
[TestClass]
public sealed class StKeyboardDebugTests
{
    // A firmware that calls a routine for ever, which counts in RAM and clears a bit as only the HD6301 does.
    private const ushort Loop = 0xF003;
    private const ushort Routine = 0xF010;
    private const ushort Counter = 0x0090;

    private static readonly byte[] s_main = [0x8E, 0x00, 0xFF, 0xBD, 0xF0, 0x10, 0x20, 0xFB];
    private static readonly byte[] s_routine = [0x7C, 0x00, 0x90, 0x71, 0xFE, 0x91, 0x39];

    /// <summary>
    ///  The keyboard's processor is a thread with a memory of its own. A breakpoint in its firmware stops the machine
    ///  on that thread, its instructions are disassembled as the HD6301's, and its caller is below it on the stack.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheKeyboardsProcessorIsAThread()
    {
        string folder = RomFolder();
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "atarist",
                ["romDirectory"] = folder,
                ["controllers"] = false,
                ["sound"] = "off",
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped");
            Dictionary<string, int> threads = (client.Request("threads", [])["threads"] as JsonArray ?? [])
                .OfType<JsonObject>()
                .ToDictionary(thread => thread.String("name") ?? "", thread => thread.Int("id") ?? 0);

            threads.Keys.Should().Contain(["Atari ST 68000", "Keyboard HD6301"]);
            int keyboard = threads["Keyboard HD6301"];
            string reference = $"keyboard:0x{Routine:X4}";
            JsonObject set = client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = reference })
            });

            (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>() ?? false).Should().BeTrue();
            for (int stop = 1; stop <= 3; stop++)
            {
                client.Request("continue", new() { ["threadId"] = 1 });
                JsonObject stopped = client.Event("stopped");
                stopped.String("reason").Should().Be("instruction breakpoint");
                stopped.Int("threadId").Should().Be(keyboard);
                StDebugTarget target = StDebugTargetTests.Target(client);
                target.Keyboard.ProgramCounter.Should().Be(Routine);
                target.Keyboard.Peek(Counter).Should().Be((byte)(stop - 1), "each call is met once");
            }

            JsonObject stack = client.Request("stackTrace", new() { ["threadId"] = keyboard });
            JsonArray? frames = stack["stackFrames"] as JsonArray;
            (frames?.Count).Should().Be(2);
            frames?[1].String("instructionPointerReference").Should().Be($"keyboard:0x{Loop:X4}");
            JsonNode? instruction = client.Request("disassemble", new()
            {
                ["memoryReference"] = $"keyboard:0x{Routine + 3:X4}",
                ["instructionCount"] = 1
            })["instructions"]?[0];

            instruction.String("instruction").Should().StartWith("AIM");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Without a dump of the keyboard's ROM the keyboard runs the SDK's build, and a breakpoint in one of its source
    ///  files stops there, with the source on the call stack.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheKeyboardsSourceTakesBreakpoints()
    {
        string folder = RomFolder();
        try
        {
            File.Delete(Path.Join(folder, "keyboard.u1"));
            string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "AtariST");
            string source = Path.Join(roms, "IntelligentKeyboard.Start.asm");
            int line = File.ReadAllLines(source).IndexOf(".proc MainLoop") + 2;
            line.Should().BeGreaterThan(1);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "atarist",
                ["romDirectory"] = folder,
                ["controllers"] = false,
                ["sdkRoms"] = roms,
                ["sound"] = "off",
                ["stopOnEntry"] = true
            });

            JsonObject set = client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = source },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = line })
            });

            (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>() ?? false).Should().BeTrue();
            client.Request("configurationDone", []);
            client.Event("stopped");
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stopped = client.Event("stopped");
            stopped.String("reason").Should().Be("breakpoint");
            JsonNode? frame = client.Request("stackTrace", new()
            {
                ["threadId"] = stopped.Int("threadId") ?? 0
            })["stackFrames"]?[0];

            frame?["source"].String("path").Should().Be(source);
            frame.Int("line").Should().BeGreaterThanOrEqualTo(line);
            frame.String("name").Should().Contain("MainLoop");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  While the 68000 divides, the keyboard's processor runs several instructions. Run a piece at a time it reaches no
    ///  more than one in each, and the machine is as it is when the 68000's steps run them all.
    /// </summary>
    [TestMethod]
    public void LongStepsRunAPieceAtATime()
    {
        string folder = RomFolder();
        try
        {
            StDebugTarget split = Dividing(folder);
            StDebugTarget whole = Dividing(folder);
            int most = 0;
            for (int step = 0; step < 20_000; step++)
            {
                int pieces = 0;
                for (ulong before = split.Keyboard.Boundaries; split.RunDmaCycle(); before = split.Keyboard.Boundaries)
                {
                    (split.Keyboard.Boundaries - before).Should().BeLessThanOrEqualTo(1);
                    pieces++;
                }

                most = Math.Max(most, pieces);
                split.StepCycle();
                whole.StepCycle();
            }

            most.Should().BeGreaterThan(5, "a division has a long run of clocks without the bus");
            split.Machine.Clock.Should().Be(whole.Machine.Clock);
            split.Keyboard.Boundaries.Should().BeGreaterThan(1000).And.Be(whole.Keyboard.Boundaries);
            split.Keyboard.ProgramCounter.Should().Be(whole.Keyboard.ProgramCounter);
            split.Keyboard.Peek(Counter).Should().Be(whole.Keyboard.Peek(Counter));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Untracked execution clears the keyboard's old callers, but subsequent stepping follows new calls.
    /// </summary>
    [TestMethod]
    public void FreeRunClearsCallersAndSteppingFollowsNewOnes()
    {
        string folder = RomFolder();
        try
        {
            StDebugTarget target = Dividing(folder);
            M6801DebugProcessor keyboard = target.Keyboard;
            StepToCall();
            target.RunCycles(0);
            keyboard.CallStack.Depth().Should().Be(1, "the keyboard did not run");

            ulong boundaries = keyboard.Boundaries;
            target.RunCycles(4096);
            keyboard.CallStack.Depth().Should().Be(0);
            (keyboard.Boundaries - boundaries).Should().BeLessThanOrEqualTo(1);

            StepToCall();
            keyboard.CallStack.ReturnTarget().Should().Be(((uint)(Loop + 3), 0xFF));

            void StepToCall()
            {
                for (int cycle = 0; cycle < 256 && keyboard.CallStack.Depth() == 0; cycle++)
                {
                    keyboard.StepCycle();
                }

                keyboard.CallStack.Depth().Should().Be(1);
                keyboard.ProgramCounter.Should().Be(Routine);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Stepping the keyboard's processor runs one of its cycles, and the debugger writes its RAM and nothing else.
    /// </summary>
    [TestMethod]
    public void StepsACycleAndWritesItsRam()
    {
        string folder = RomFolder();
        try
        {
            StDebugTarget target = Dividing(folder);
            target.Processors.Select(processor => processor.Cpu).Should().Equal("M68000", "HD6301");
            target.Banks.Select(bank => bank.Name).Should().Equal("keyboard");
            for (int cycle = 0; cycle < 1000; cycle++)
            {
                ulong before = target.Machine.Bus.Keyboard.Processor.CycleCount;
                target.Keyboard.StepCycle();
                target.Machine.Bus.Keyboard.Processor.CycleCount.Should().Be(before + 1);
            }

            target.Keyboard.CanPoke(Counter).Should().BeTrue();
            target.Keyboard.CanPoke(0x0002).Should().BeFalse();
            target.Keyboard.CanPoke(Routine).Should().BeFalse();
            target.Keyboard.Poke(Counter, 0x5A);
            target.Machine.Bus.Keyboard.Processor.Ram[Counter - 0x80].Should().Be(0x5A);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // An ST whose 68000 divides for ever: MOVE.L #$FFFE0000,D0, DIVU D1,D0, BRA.
    private static StDebugTarget Dividing(string folder)
    {
        const uint Program = 0x1_0000;
        StDebugTarget target = StDebugTarget.Launch(new()
        {
            ["romDirectory"] = folder,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        target.Load((int)Program, [0x20, 0x3C, 0xFF, 0xFE, 0x00, 0x00, 0x80, 0xC1, 0x60, 0xF6]);
        M68000Registers registers = target.Machine.Processor.Registers;
        registers.D1 = 0xFFFF;
        registers.ProgramCounter = Program;
        target.Machine.Processor.Registers = registers;
        return target;
    }

    private static string RomFolder()
    {
        string folder = StDebugTargetTests.RomFolder();
        string path = Path.Join(folder, "keyboard.u1");
        byte[] rom = File.ReadAllBytes(path);
        s_main.CopyTo(rom, 0);
        s_routine.CopyTo(rom, Routine - 0xF000);
        rom[0xFFE] = 0xF0;
        File.WriteAllBytes(path, rom);
        return folder;
    }
}
