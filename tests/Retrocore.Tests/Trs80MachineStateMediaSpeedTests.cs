// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Cpu.Z80;
using Retrocore.Debug;
using Retrocore.Hosting;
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
///   motor-off countdown to capture. The skip keeps the tape, mount and version it verified and checks them when it
///   completes, along with the head's position and the loader's PC, SP and interrupts then, so a restore, which
///   refuses changed media, needs nothing put back for it.
///  </para>
///  <para>
///   The debugger's stepper keeps the call stack and an instruction it has begun apart from the machine, and a state
///   does not hold them. These tests run on from a restore with the machine itself, or, through the fast boot's
///   slices, only from a restore of a state captured where the stepper was left.
///  </para>
/// </remarks>
[TestClass]
public sealed class Trs80MachineStateMediaSpeedTests
{
    private const ushort Prompt = 0x02B2;           // ST_SYSTEM
    private const string Name = "HELLO";
    private const int Start = 0x4400;
    private const int Slice = 4096;
    private const ulong Limit = 200_000_000;

    /// <summary>
    ///  Captured partway into a block's bytes, with the motor running a tape and the fast cassette accelerating it,
    ///  the machine runs on from a restore as it ran on from the capture: accelerated on the same cycles, the same bus
    ///  activity, and the same memory, registers and frame at SYSTEM's prompt. Run on in the fast boot's slices
    ///  instead, it reaches the same memory, registers and frame there.
    /// </summary>
    [TestMethod]
    public void ACaptureMidFastLoadRepeatsTheLoad()
    {
        Trs80DebugTarget target = Launch();
        Trs80Machine machine = target.Machine;
        Boot(target);
        Type(target, $"{Name}\r");

        // A project's fast boot runs the load in slices; on, past the leader, sync, header and name, into the first
        // block's bytes, then by a slice of another size.
        ulong limit = machine.Processor.CycleCount + Limit;
        while (target.BootDeck.Transport.Position < 400)
        {
            machine.Processor.CycleCount.Should().BeLessThan(limit);
            target.RunTapeBootCycles(Slice);
        }

        target.RunTapeBootCycles(1_234);
        target.Accelerated.Should().BeTrue("the fast cassette runs while the motor plays the tape");
        target.BootDeck.Activity.Should().Be(DeviceActivity.Reading);
        MachineState state = machine.Capture();

        // The first run goes on to the prompt and counts its cycles; the repeats run the same count.
        var first = Load(target, until: null);
        machine.Bus.Peek(Start + 599).Should().Be(Program()[599], "the program loaded");
        target.Accelerated.Should().BeFalse("the ROM stopped the motor");

        machine.Restore(state);
        target.Accelerated.Should().BeTrue("the restore puts the motor and the tape back");
        Slices(target, machine.Processor.CycleCount + first.Cycles, [Slice]);
        (Memory(machine), Frame(machine), machine.Processor.Registers, machine.Processor.Latches)
            .Should().BeEquivalentTo(
                (first.Memory, first.Frame, first.Registers, first.Latches),
                "the fast boot's slices load the same");

        machine.Restore(state);
        Load(target, until: first.Cycles).Should().BeEquivalentTo(first);
    }

    /// <summary>
    ///  Captured at the loader's boundary with a skip pending, the machine restores to the same point, where the
    ///  same skip completes again with the same result, or, not taken, the ROM loads the rest of the tape to the same
    ///  screen and RAM. Restored after the skip, the skip refuses to complete again, changing nothing, and the run goes
    ///  on as it did.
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
        ulong limit = machine.Processor.CycleCount + Limit;
        while (!(machine.Processor.Registers.PC == skip.Boundary
            && machine.Processor.IsInstructionBoundary
            && machine.Processor.CycleCount >= skip.EarliestCycle))
        {
            machine.Processor.CycleCount.Should().BeLessThan(limit);
            machine.StepCycle();
        }

        byte[] memoryPending = Memory(machine);
        MachineState pending = machine.Capture();
        skip.TryComplete().Should().BeTrue();
        MachineState skipped = machine.Capture();
        var first = Load(target, until: null);

        machine.Restore(pending);
        skip.TryComplete().Should().BeTrue("the restore leaves the tape, its mount and its version as they were");
        Load(target, until: first.Cycles).Should().BeEquivalentTo(first);

        // The head is past the blocks, so the skip refuses at the boundary again.
        machine.Restore(skipped);
        Z80Registers registers = machine.Processor.Registers;
        Z80Latches latches = machine.Processor.Latches;
        byte[] memory = Memory(machine);
        skip.TryComplete().Should().BeFalse("the head is past the blocks");
        machine.Processor.Registers.Should().Be(registers);
        machine.Processor.Latches.Should().Be(latches);
        Memory(machine).Should().Equal(memory);
        Load(target, until: first.Cycles).Should().BeEquivalentTo(first);

        // Not taken, the skip falls back to the ROM's load, which takes longer, so only the screen and RAM are
        // compared.
        machine.Restore(pending);
        Memory(machine).Should().Equal(memoryPending, "the restore takes back what the skip wrote");
        RunToPrompt(target);
        Memory(machine)[0x3C00..].Should().Equal(first.Memory[0x3C00..]);
    }

    /// <summary>
    ///  A project tape's fast boot, run in slices of varied sizes as the session's probes and polls vary them, and a
    ///  paced boot, run a cycle at a time through the debugger with the fast cassette off, leave the machine the same at
    ///  the same cycle: the deck, the frame count, memory, registers and frame there, and the same bus activity on from
    ///  there, through SYSTEM's / to the program. In each, a state captured there restores to run the program the same.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A state belongs to the machine that captured it, so two machines' states are compared by what they show and
    ///   by running on. Both stop at one fixed cycle here. In a session, which cycle the load is seen to finish on, and
    ///   the next keys typed, is the host's: the session tests the screen between slices, and a fast boot's slices
    ///   differ from a paced one's.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void AFastBootLeavesTheMachineAsAPacedOne()
    {
        var fast = BootAndRun(fastTape: true);
        var paced = BootAndRun(fastTape: false);
        paced.Should().BeEquivalentTo(fast);

        static (
            long Position,
            ulong Frames,
            byte[] Memory,
            byte[] Frame,
            Z80Registers Registers,
            Z80Latches Latches,
            ulong BusHash) BootAndRun(bool fastTape)
        {
            Trs80DebugTarget target = Launch();
            Trs80Machine machine = target.Machine;
            target.FastCassette = fastTape;
            Boot(target);
            Type(target, $"{Name}\r");
            const ulong Loaded = 40_000_000;
            if (fastTape)
            {
                Slices(target, Loaded, [Slice, 1_000, 2_731, 3_096, 17]);
            }
            else
            {
                while (machine.Processor.CycleCount < Loaded) { target.StepCycle(); }
            }

            machine.Processor.CycleCount.Should().Be(Loaded);
            target.BootDeck.Activity.Should().Be(DeviceActivity.Idle, "the load is over");
            machine.Bus.Peek(Start + 599).Should().Be(Program()[599], "the program loaded");
            long position = target.BootDeck.Transport.Position;
            ulong frames = machine.Bus.Video.Frames;
            byte[] memory = Memory(machine);
            byte[] frame = Frame(machine);
            Z80Registers registers = machine.Processor.Registers;
            Z80Latches latches = machine.Processor.Latches;

            // Captured here, the state restores to run the program the same again.
            MachineState state = machine.Capture();
            Type(target, "/\r");
            var run = Run(target, 3_000_000);
            machine.Processor.Registers.PC.Should().BeInRange(Start, Start + 2, "the program runs its JR $");
            machine.Restore(state);
            Type(target, "/\r");
            Run(target, 3_000_000).Should().BeEquivalentTo(run, "the restored state runs the program the same");
            return (position, frames, memory, frame, registers, latches, run.BusHash);
        }
    }

    // Runs the fast boot's slices, of the sizes given in turn, until no more than the next slice and 64 cycles more are
    // left to a cycle, then a cycle at a time to it.
    private static void Slices(Trs80DebugTarget target, ulong cycle, int[] sizes)
    {
        Trs80Machine machine = target.Machine;
        for (int index = 0; machine.Processor.CycleCount + (ulong)sizes[index % sizes.Length] + 64 < cycle; index++)
        {
            target.RunTapeBootCycles(sizes[index % sizes.Length]);
        }

        while (machine.Processor.CycleCount < cycle) { machine.StepCycle(); }
    }

    // A Model I with Level II and the Expansion Interface, as a level2 project boots it, with the project's tape.
    private static Trs80DebugTarget Launch()
    {
        Trs80DebugTarget target = Trs80DebugTarget.Launch(new JsonObject { ["diskController"] = false });
        target.BootDeck.Play(new CassetteImage(SystemTape.Write(Name, Start, Program(), Start)), "test");
        return target;
    }

    // A program of 600 bytes, three blocks, that starts with JR $.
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
    private static (
        ulong Cycles,
        ulong BusHash,
        byte[] Memory,
        byte[] Frame,
        Z80Registers Registers,
        Z80Latches Latches,
        ulong Frames) Load(
        Trs80DebugTarget target, ulong? until)
    {
        Trs80Machine machine = target.Machine;
        ulong began = machine.Processor.CycleCount;
        ulong hash = 14695981039346656037;
        ulong limit = began + Limit;
        while (until is { } cycles
            ? machine.Processor.CycleCount - began < cycles
            : !AtPrompt(target))
        {
            machine.Processor.CycleCount.Should().BeLessThan(limit);
            machine.StepCycle();
            hash = Hash(hash, machine, target.Accelerated);
        }

        machine.Processor.Registers.PC.Should().Be(Prompt);
        return (
            machine.Processor.CycleCount - began,
            hash,
            Memory(machine),
            Frame(machine),
            machine.Processor.Registers,
            machine.Processor.Latches,
            machine.Bus.Video.Frames);
    }

    // Runs on for the given cycles, hashing every cycle's bus activity, then takes memory, the frame, the registers and
    // where the video is in its frames.
    private static (
        ulong BusHash,
        byte[] Memory,
        byte[] Frame,
        Z80Registers Registers,
        Z80Latches Latches,
        ulong Frames,
        int CycleInFrame) Run(
        Trs80DebugTarget target, int cycles)
    {
        Trs80Machine machine = target.Machine;
        ulong hash = 14695981039346656037;
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            machine.StepCycle();
            hash = Hash(hash, machine, target.Accelerated);
        }

        return (
            hash,
            Memory(machine),
            Frame(machine),
            machine.Processor.Registers,
            machine.Processor.Latches,
            machine.Bus.Video.Frames,
            machine.Bus.Video.CycleInFrame);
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
        ulong limit = machine.Processor.CycleCount + Limit;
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
        ulong limit = target.CycleCount + Limit;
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
