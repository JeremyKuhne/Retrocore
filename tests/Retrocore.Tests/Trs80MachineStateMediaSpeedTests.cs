// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Cpu.Z80;
using Retrocore.Debug;
using Retrocore.Machines;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  A Model I's state captured while a <c>level2</c> project's tape loads fast or is about to be skipped: running on
///  from a restore repeats the load, and a project tape's fast boot leaves the machine as a paced one does.
/// </summary>
/// <remarks>
///  <para>
///   The media speed is the host's: a fast tape runs the same cycles unpaced, and <see cref="Trs80DebugTarget"/>'s
///   <c>Accelerated</c> is its fast cassette setting while the deck's motor runs a tape. The motor, the tape's mode
///   and the head are the machine's, and are captured. The Model I's relay stops the motor at once, so there is no
///   motor-off countdown to capture. The skip checks the deck's tape, mount and version when it completes, rather
///   than caching what it verified, so a restore, which refuses changed media, needs nothing put back for it.
///  </para>
/// </remarks>
[TestClass]
public sealed class Trs80MachineStateMediaSpeedTests
{
    private const ushort Prompt = 0x02B2;           // ST_SYSTEM
    private const string Name = "HELLO";
    private const int Start = 0x4400;
    private const int Slice = 4096;

    /// <summary>
    ///  Captured mid-load, with the motor running a tape and the fast cassette accelerating it, the machine runs on
    ///  from a restore as it ran on from the capture: accelerated on the same cycles, the same bus activity, and the
    ///  same memory, registers and frame at SYSTEM's prompt.
    /// </summary>
    [TestMethod]
    public void ACaptureMidFastLoadRepeatsTheLoad()
    {
        Trs80DebugTarget target = Launch();
        Trs80Machine machine = target.Machine;
        Boot(target);
        Type(target, $"{Name}\r");

        // A project's fast boot runs the load in slices; on to a cycle partway into the program's bytes.
        while (target.BootDeck.Transport.Position < 40) { target.RunTapeBootCycles(Slice); }
        for (int cycle = 0; cycle < 1_234; cycle++) { machine.StepCycle(); }

        target.Accelerated.Should().BeTrue("the fast cassette runs while the motor plays the tape");
        target.BootDeck.Activity.Should().Be(DeviceActivity.Reading);
        MachineState state = machine.Capture();

        // The first run goes on to the prompt and counts its cycles; the repeat runs the same count.
        var first = Load(target, until: null);
        machine.Bus.Peek(Start).Should().Be(Program()[0], "the program loaded");
        target.Accelerated.Should().BeFalse("the ROM stopped the motor");

        machine.Restore(state);
        target.Accelerated.Should().BeTrue("the restore puts the motor and the tape back");
        Load(target, until: first.Cycles).Should().BeEquivalentTo(first);
    }

    /// <summary>
    ///  Captured at the loader's boundary with a skip pending, the machine restores to the same point, where the
    ///  same skip completes again with the same result, or, not taken, the ROM loads the rest of the tape to the same
    ///  memory. A state captured after the skip restores as any other.
    /// </summary>
    [TestMethod]
    public void ACaptureWithASkipPendingRestoresCleanly()
    {
        Trs80DebugTarget target = Launch();
        Trs80Machine machine = target.Machine;
        Boot(target);
        ITapeSkip skip = Trs80TapeSkip.Prepare(target, Name, Start, Program(), Start)
            ?? throw new AssertFailedException("The skip was not prepared.");

        Type(target, $"{Name}\r");
        while (!(machine.Processor.Registers.PC == skip.Boundary
            && machine.Processor.IsInstructionBoundary
            && machine.Processor.CycleCount >= skip.EarliestCycle))
        {
            machine.StepCycle();
        }

        MachineState pending = machine.Capture();
        skip.TryComplete().Should().BeTrue();
        MachineState skipped = machine.Capture();
        var first = Load(target, until: null);

        machine.Restore(pending);
        skip.TryComplete().Should().BeTrue("the restore leaves the tape, its mount and its version as they were");
        Load(target, until: first.Cycles).Should().BeEquivalentTo(first);

        machine.Restore(skipped);
        Load(target, until: first.Cycles).Should().BeEquivalentTo(first);

        // Not taken, the skip falls back to the ROM's load, which reads the rest of the tape to the same memory.
        machine.Restore(pending);
        // The clock's latch differs with the time the load took, so the comparison is of the screen and RAM.
        RunToPrompt(target);
        Memory(machine)[0x3C00..].Should().Equal(first.Memory[0x3C00..]);
    }

    /// <summary>
    ///  A project tape's fast boot, run in the slices a fast boot runs, and a paced boot, run an instruction at a
    ///  time, leave the machine in the same state at the same cycle: the same bus activity on from there, and the same
    ///  memory, registers and frame.
    /// </summary>
    [TestMethod]
    public void AFastBootLeavesTheMachineAsAPacedOne()
    {
        var fast = BootAndRun(fastTape: true);
        var paced = BootAndRun(fastTape: false);
        paced.Should().BeEquivalentTo(fast);

        static (ulong Cycles, ulong BusHash, byte[] Memory, byte[] Frame, Z80Registers Registers) BootAndRun(bool fastTape)
        {
            Trs80DebugTarget target = Launch();
            Trs80Machine machine = target.Machine;
            Boot(target);
            Type(target, $"{Name}\r");
            const ulong Loaded = 40_000_000;
            if (fastTape)
            {
                while (machine.Processor.CycleCount + Slice < Loaded) { target.RunTapeBootCycles(Slice); }
            }
            else
            {
                while (machine.Processor.CycleCount + 64 < Loaded) { machine.StepInstruction(); }
            }

            while (machine.Processor.CycleCount < Loaded) { machine.StepCycle(); }
            target.BootDeck.Activity.Should().Be(DeviceActivity.Idle, "the load is over");
            machine.Bus.Peek(Start + 599).Should().Be(Program()[599], "the program loaded");
            return Run(target, 600_000);
        }
    }

    // A Model I with Level II and the Expansion Interface, as a level2 project boots it, with the project's tape.
    private static Trs80DebugTarget Launch()
    {
        Trs80DebugTarget target = Trs80DebugTarget.Launch(new JsonObject { ["diskController"] = false });
        target.BootDeck.Play(new CassetteImage(SystemTape.Write(Name, Start, Program(), Start)), "test");
        return target;
    }

    // A program of 600 bytes, six blocks, that starts with JR $.
    private static byte[] Program()
    {
        byte[] program = new byte[600];
        for (int index = 0; index < program.Length; index++) { program[index] = (byte)((index * 7) + 3); }
        program[0] = 0x18;
        program[1] = 0xFE;
        return program;
    }

    // Answers MEMORY SIZE? and types SYSTEM, as a level2 launch does, to SYSTEM's prompt.
    private static void Boot(Trs80DebugTarget target)
    {
        RunUntil(target, () => Count(target, "SIZE?") != 0);
        Type(target, "\r");
        RunUntil(target, () => Count(target, "READY") != 0);
        Type(target, "SYSTEM\r");
        RunUntil(target, () => Count(target, "*?") != 0);
    }

    // Runs to the prompt after the load, or for the given cycles, hashing the bus and the acceleration every cycle.
    private static (ulong Cycles, ulong BusHash, byte[] Memory, byte[] Frame, Z80Registers Registers) Load(
        Trs80DebugTarget target, ulong? until)
    {
        Trs80Machine machine = target.Machine;
        ulong began = machine.Processor.CycleCount;
        ulong hash = 14695981039346656037;
        while (until is { } cycles
            ? machine.Processor.CycleCount - began < cycles
            : !AtPrompt(target))
        {
            machine.StepCycle();
            hash = Hash(hash, machine, target.Accelerated);
        }

        machine.Processor.Registers.PC.Should().Be(Prompt);
        return (machine.Processor.CycleCount - began, hash, Memory(machine), Frame(machine), machine.Processor.Registers);
    }

    // Runs on for the given cycles, hashing every cycle's bus activity.
    private static (ulong Cycles, ulong BusHash, byte[] Memory, byte[] Frame, Z80Registers Registers) Run(
        Trs80DebugTarget target, int cycles)
    {
        Trs80Machine machine = target.Machine;
        ulong hash = 14695981039346656037;
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            machine.StepCycle();
            hash = Hash(hash, machine, target.Accelerated);
        }

        return (machine.Processor.CycleCount, hash, Memory(machine), Frame(machine), machine.Processor.Registers);
    }

    private static ulong Hash(ulong hash, Trs80Machine machine, bool accelerated)
    {
        ProcessorCycle last = machine.LastCycle;
        ulong activity = (accelerated ? 1UL << 40 : 0)
            | ((ulong)last.Address << 16)
            | ((ulong)last.Value << 8)
            | (ulong)last.Operation;

        return (hash ^ activity) * 1099511628211;
    }

    // Whether the machine is back at SYSTEM's prompt, an instruction's start, with the motor stopped.
    private static bool AtPrompt(Trs80DebugTarget target)
    {
        Z80Processor<Trs80Bus> cpu = target.Machine.Processor;
        return cpu.Registers.PC == Prompt
            && cpu.IsInstructionBoundary
            && target.BootDeck.Activity == DeviceActivity.Idle;
    }

    private static void RunToPrompt(Trs80DebugTarget target)
    {
        Trs80Machine machine = target.Machine;
        ulong limit = machine.Processor.CycleCount + 200_000_000;
        while (!AtPrompt(target))
        {
            machine.Processor.CycleCount.Should().BeLessThan(limit);
            machine.StepCycle();
        }
    }

    private static byte[] Memory(Trs80Machine machine)
    {
        IMachine view = machine;
        return [.. Enumerable.Range(0, 0x10000).Select(address => view.Peek((ushort)address))];
    }

    private static byte[] Frame(Trs80Machine machine)
    {
        byte[] frame = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
        machine.Bus.Video.Render(frame, scanned: true);
        return frame;
    }

    private static void Type(Trs80DebugTarget target, string keys)
    {
        foreach (char key in keys) { target.Key(key).Should().BeTrue(); }
    }

    // Runs whole instructions until the condition holds at one's start.
    private static void RunUntil(Trs80DebugTarget target, Func<bool> done)
    {
        ulong limit = target.CycleCount + 200_000_000;
        while (!done())
        {
            target.CycleCount.Should().BeLessThan(limit);
            target.Machine.StepInstruction();
        }
    }

    // How many times the screen, 64 by 16 from $3C00, shows text.
    private static int Count(Trs80DebugTarget target, string text)
    {
        char[] screen = new char[64 * 16];
        for (int index = 0; index < screen.Length; index++)
        {
            int value = target.Peek((ushort)(0x3C00 + index)) & 0x7F;
            screen[index] = (char)(value < 0x20 ? value + 0x40 : value);
        }

        int count = 0;
        string shown = new(screen);
        for (int at = shown.IndexOf(text, StringComparison.Ordinal); at >= 0; at = shown.IndexOf(text, at + 1, StringComparison.Ordinal))
        {
            count++;
        }

        return count;
    }
}
