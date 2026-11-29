// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Cpu.Z80;
using Retrocore.Debug;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Trs80;
using Machine = (
    Retrocore.Debug.IDebugTarget Target,
    Retrocore.Machines.Trs80.Trs80CassetteDrive Deck,
    System.Func<Retrocore.Cpu.Z80.Z80Registers> Registers,
    System.Action Step,
    System.Func<int, byte[], Retrocore.Debug.ITapeSkip?> Prepare);

namespace Retrocore.Tests;

/// <summary>
///  A <c>level2</c> project's SYSTEM tape skip leaves the machine as a real load does when SYSTEM's loader is back at
///  its prompt: memory, the screen's blinking asterisk, the registers but R, and the deck.
/// </summary>
[TestClass]
public sealed class Trs80TapeSkipTests
{
    private const string Name = "HELLO";
    private const int Start = 0x4400;
    private const ushort Prompt = 0x02B2;           // ST_SYSTEM

    /// <summary>
    ///  The skip and a real load of the same tape reach SYSTEM's prompt again in the same state, for one block and
    ///  several, which blink Level II's asterisk an odd and an even number of times and the Model III's every 32 bytes.
    /// </summary>
    /// <param name="model3">Whether the machine is a Model III rather than a Model I.</param>
    /// <param name="revision">The Model I's Level II revision.</param>
    /// <param name="size">The program's bytes.</param>
    [TestMethod]
    [DataRow(false, "1.3", 100)]
    [DataRow(false, "1.3", 600)]
    [DataRow(false, "1.2", 300)]
    [DataRow(true, null, 100)]
    [DataRow(true, null, 600)]
    public void SkipMatchesTheRomsLoad(bool model3, string? revision, int size)
    {
        byte[] program = new byte[size];
        for (int index = 0; index < size; index++) { program[index] = (byte)((index * 7) + 3); }
        program[0] = 0x18;                          // JR $, the entry
        program[1] = 0xFE;

        (ulong Cycles, long Position, byte[] Memory, Z80Registers Registers) normal = Load(skip: false);
        (ulong Cycles, long Position, byte[] Memory, Z80Registers Registers) skipped = Load(skip: true);
        skipped.Cycles.Should().BeLessThan(normal.Cycles);
        skipped.Position.Should().Be(normal.Position);
        skipped.Memory.Should().Equal(normal.Memory);
        skipped.Registers.Should().Be(normal.Registers);

        (ulong, long, byte[], Z80Registers) Load(bool skip)
        {
            Machine machine = Create(model3, revision);
            machine.Deck.Play(new CassetteImage(SystemTape.Write(Name, Start, program, Start)), "test");
            if (model3)
            {
                RunUntil(machine, () => Count(machine, "Cass?") != 0);
                Type(machine, "L");
            }

            RunUntil(machine, () => Count(machine, model3 ? "Size?" : "SIZE?") != 0);
            Type(machine, "\r");
            RunUntil(machine, () => Count(machine, "READY") != 0);
            Type(machine, "SYSTEM\r");
            RunUntil(machine, () => Count(machine, "*?") != 0);
            ITapeSkip? transfer = skip ? machine.Prepare(Start, program) : null;
            if (skip) { transfer.Should().NotBeNull(); }
            ulong began = machine.Target.CycleCount;
            Type(machine, $"{Name}\r");
            bool completed = false;
            RunUntil(machine, () =>
            {
                if (transfer is not null && machine.Target.ProgramCounter == transfer.Boundary && machine.Target.CycleCount >= transfer.EarliestCycle)
                {
                    completed |= transfer.TryComplete();
                }

                return machine.Target.ProgramCounter == Prompt && machine.Target.CycleCount - began > 1000;
            });

            completed.Should().Be(skip, "a fallback is not a skip");
            machine.Deck.Activity.Should().Be(Machines.Devices.DeviceActivity.Idle, "the ROM stops the motor");
            Z80Registers registers = machine.Registers();
            registers.R = 0;
            byte[] memory = new byte[0x10000 - 0x3C00];
            for (int index = 0; index < memory.Length; index++)
            {
                memory[index] = machine.Target.Peek((ushort)(0x3C00 + index));
            }

            (ulong, long, byte[], Z80Registers) loaded = (machine.Target.CycleCount - began, machine.Deck.Transport.Position, memory, registers);

            // The prompt takes / and runs the program from its entry.
            RunUntil(machine, () => Count(machine, "*?") == 2);
            Type(machine, "/\r");
            RunUntil(machine, () => machine.Target.ProgramCounter == Start);
            return loaded;
        }
    }

    /// <summary>
    ///  A tape that is not the one the build wrote, or a program in the ROM's own RAM, leaves the load to run in full.
    /// </summary>
    [TestMethod]
    public void UnverifiedTapesAreNotSkipped()
    {
        byte[] program = [0x18, 0xFE, 1, 2, 3];
        Machine machine = Create(model3: false, "1.3");
        byte[] tape = SystemTape.Write(Name, Start, program, Start);
        tape[^5]++;
        machine.Deck.Play(new CassetteImage(tape), "test");
        machine.Prepare(Start, program).Should().BeNull("the tape is not what the build wrote");

        machine.Deck.Play(new CassetteImage(SystemTape.Write(Name, 0x4200, program, 0x4200)), "test");
        machine.Prepare(0x4200, program).Should().BeNull("the program would load over the loader's stack");

        machine.Deck.Play(new CassetteImage(SystemTape.Write(Name, Start, program, Start)), "test");
        machine.Prepare(Start, program).Should().NotBeNull();
        machine.Target.CycleCount.Should().Be(0);
    }

    // A Model I with Level II and the Expansion Interface or a Model III, as a level2 project boots them.
    private static Machine Create(bool model3, string? revision)
    {
        if (model3)
        {
            Trs80Model3DebugTarget modelIII = Trs80Model3DebugTarget.Launch(new JsonObject
            {
                ["diskController"] = false
            });

            Trs80CassetteDrive deck = modelIII.BootDeck ?? throw new InvalidOperationException("The Model III has a cassette.");
            return new(
                modelIII, deck, () => modelIII.Machine.Processor.Registers, () => modelIII.Machine.StepInstruction(),
                (start, program) => Trs80TapeSkip.Prepare(modelIII, Name, start, program, start));
        }

        Trs80DebugTarget modelI = Trs80DebugTarget.Launch(new JsonObject
        {
            ["diskController"] = false,
            ["revision"] = revision
        });

        return new(
            modelI, modelI.BootDeck, () => modelI.Machine.Processor.Registers, () => modelI.Machine.StepInstruction(),
            (start, program) => Trs80TapeSkip.Prepare(modelI, Name, start, program, start));
    }

    private static void Type(Machine machine, string keys)
    {
        foreach (char key in keys) { machine.Target.Key(key).Should().BeTrue(); }
    }

    // Runs whole instructions until the condition holds at one's start.
    private static void RunUntil(Machine machine, Func<bool> done)
    {
        ulong limit = machine.Target.CycleCount + 200_000_000;
        while (!done())
        {
            machine.Target.CycleCount.Should().BeLessThan(limit);
            machine.Step();
        }
    }

    // How many times the screen, 64 by 16 from $3C00, shows text.
    private static int Count(Machine machine, string text)
    {
        char[] screen = new char[64 * 16];
        for (int index = 0; index < screen.Length; index++)
        {
            int value = machine.Target.Peek((ushort)(0x3C00 + index)) & 0x7F;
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
