// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Cpu.Z80;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Trs80;
using Machine = (
    Retrocore.Hosting.IDebugTarget Target,
    Retrocore.Machines.Trs80.Trs80CassetteDrive Deck,
    System.Func<Retrocore.Cpu.Z80.Z80Registers> Registers,
    System.Func<Retrocore.Cpu.Z80.Z80Latches> Latches,
    System.Action Step,
    System.Func<string, int, byte[], Retrocore.Hosting.ITapeSkip?> Prepare);
using Loaded = (
    ulong Cycles,
    long Position,
    Retrocore.Cpu.Z80.Z80Registers AtBlocks,
    Retrocore.Cpu.Z80.Z80Latches LatchesAtBlocks,
    byte[] MemoryAtBlocks,
    Retrocore.Cpu.Z80.Z80Registers AtPrompt,
    Retrocore.Cpu.Z80.Z80Latches LatchesAtPrompt,
    byte[] Memory);

namespace Retrocore.Tests;

/// <summary>
///  A <c>level2</c> project's SYSTEM tape skip leaves the machine as a real load does, at the loader's <c>GETDT</c>
///  after the last block and back at SYSTEM's prompt: memory, the screen's blinking asterisk, the registers but R, the
///  latches (WZ and Q among them), and the deck.
/// </summary>
[TestClass]
public sealed class Trs80TapeSkipTests
{
    private const ushort Blocks = 0x02E7;           // GETDT
    private const ushort Prompt = 0x02B2;           // ST_SYSTEM
    private const int PushedBelowStack = 0x40;

    /// <summary>
    ///  The skip and a real load of the same tape reach the loader's <c>GETDT</c> after the last block, and then
    ///  SYSTEM's prompt, in the same state: for one block and several, which blink Level II's asterisk an odd and an
    ///  even number of times and the Model III's every 32 bytes; a short last block and a full one; a name shorter
    ///  than six, which the loader stops matching where it was typed, and one of six; and a program that ends at
    ///  <c>$FFFF</c>, past which HL wraps.
    /// </summary>
    /// <param name="model3">Whether the machine is a Model III rather than a Model I.</param>
    /// <param name="revision">The Model I's Level II revision.</param>
    /// <param name="size">The program's bytes.</param>
    /// <param name="name">The tape's name, typed at the prompt.</param>
    /// <param name="start">Where the program loads, and its entry.</param>
    [TestMethod]
    [DataRow(false, "1.3", 100, "HELLO", 0x4400)]
    [DataRow(false, "1.3", 600, "HELLO", 0x4400)]
    [DataRow(false, "1.2", 300, "SIXLET", 0x4400)]
    [DataRow(false, "1.3", 512, "SIXLET", 0xFE00)]
    [DataRow(true, null, 100, "HELLO", 0x4400)]
    [DataRow(true, null, 600, "HELLO", 0x4400)]
    [DataRow(true, null, 512, "SIXLET", 0xFE00)]
    public void SkipMatchesTheRomsLoad(bool model3, string? revision, int size, string name, int start)
    {
        byte[] program = new byte[size];
        for (int index = 0; index < size; index++) { program[index] = (byte)((index * 7) + 3); }
        program[0] = 0x18;                          // JR $, the entry
        program[1] = 0xFE;

        Loaded normal = Load(skip: false);
        Loaded skipped = Load(skip: true);
        skipped.Cycles.Should().BeLessThan(normal.Cycles);
        skipped.Position.Should().Be(normal.Position);
        skipped.AtBlocks.Should().Be(normal.AtBlocks, "GETDT after the last block has the same registers");
        skipped.LatchesAtBlocks.Should().Be(normal.LatchesAtBlocks, "GETDT has the same latches");
        skipped.MemoryAtBlocks.Should().Equal(normal.MemoryAtBlocks, "memory is the same at GETDT outside the 64 bytes below SP");
        skipped.AtPrompt.Should().Be(normal.AtPrompt, "SYSTEM's prompt has the same registers");
        skipped.LatchesAtPrompt.Should().Be(normal.LatchesAtPrompt, "SYSTEM's prompt has the same latches");
        skipped.Memory.Should().Equal(normal.Memory);

        Loaded Load(bool skip)
        {
            Machine machine = Create(model3, revision);
            machine.Deck.Play(new CassetteImage(SystemTape.Write(name, start, program, start)), "test");
            Boot(machine, model3);
            ITapeSkip? transfer = skip ? machine.Prepare(name, start, program) : null;
            if (skip) { transfer.Should().NotBeNull(); }
            ulong began = machine.Target.CycleCount;
            Type(machine, $"{name}\r");
            bool completed = false;
            Z80Registers atBlocks = default;
            Z80Latches latchesAtBlocks = default;
            byte[] memoryAtBlocks = [];

            // Each arrival at GETDT, the last after the last block; the skip's is the one it completes at.
            RunUntil(machine, () =>
            {
                if (machine.Target.Processor.ProgramCounter == Blocks)
                {
                    if (transfer is not null && machine.Target.CycleCount >= transfer.EarliestCycle)
                    {
                        completed |= transfer.TryComplete();
                    }

                    // The arrival compared is the last. Below SP is what the last tape read pushed, the name's for
                    // the skip, which differs until the reads after it; memory at the prompt is compared whole.
                    atBlocks = WithoutRefresh(machine.Registers());
                    latchesAtBlocks = machine.Latches();
                    memoryAtBlocks = Memory(machine);
                    Array.Clear(memoryAtBlocks, atBlocks.SP - PushedBelowStack - 0x3C00, PushedBelowStack);
                }

                return machine.Target.Processor.ProgramCounter == Prompt && machine.Target.CycleCount - began > 1000;
            });

            completed.Should().Be(skip, "a fallback is not a skip");
            machine.Deck.Activity.Should().Be(Machines.Devices.DeviceActivity.Idle, "the ROM stops the motor");
            Loaded loaded = (
                machine.Target.CycleCount - began,
                machine.Deck.Transport.Position,
                atBlocks,
                latchesAtBlocks,
                memoryAtBlocks,
                WithoutRefresh(machine.Registers()),
                machine.Latches(),
                Memory(machine));

            // The prompt takes / and runs the program from its entry.
            RunUntil(machine, () => Count(machine, "*?") == 2);
            Type(machine, "/\r");
            RunUntil(machine, () => machine.Target.Processor.ProgramCounter == start);
            return loaded;
        }
    }

    /// <summary>
    ///  A tape that is not the one the build wrote, a program in the ROM's own RAM or past the machine's RAM, and a ROM
    ///  that is not one the skip knows, the Model 4's, leave the load to run in full.
    /// </summary>
    [TestMethod]
    public void UnverifiedLoadsAreNotSkipped()
    {
        byte[] program = [0x18, 0xFE, 1, 2, 3];
        Machine machine = Create(model3: false, "1.3");
        byte[] tape = SystemTape.Write("HELLO", 0x4400, program, 0x4400);
        tape[^5]++;
        machine.Deck.Play(new CassetteImage(tape), "test");
        machine.Prepare("HELLO", 0x4400, program).Should().BeNull("the tape is not what the build wrote");

        machine.Deck.Play(new CassetteImage(SystemTape.Write("HELLO", 0x4200, program, 0x4200)), "test");
        machine.Prepare("HELLO", 0x4200, program).Should().BeNull("the program would load over the loader's stack");

        machine.Deck.Play(new CassetteImage(SystemTape.Write("HELLO", 0x4400, program, 0x4400)), "test");
        machine.Prepare("HELLO", 0x4400, program).Should().NotBeNull();
        machine.Target.CycleCount.Should().Be(0);

        Trs80DebugTarget small = Trs80DebugTarget.Launch(new JsonObject
        {
            ["diskController"] = false,
            ["ramKilobytes"] = 16
        });

        byte[] large = new byte[512];
        small.BootDeck.Play(new CassetteImage(SystemTape.Write("HELLO", 0x7F00, large, 0x7F00)), "test");
        Trs80TapeSkip.Prepare(small, "HELLO", 0x7F00, large, 0x7F00).Should().BeNull("16K of RAM ends at $7FFF");

        Trs80Model3DebugTarget model4 = Trs80Model3DebugTarget.Launch(new JsonObject
        {
            ["model"] = "4",
            ["diskController"] = false
        });

        Trs80CassetteDrive deck = model4.BootDeck ?? throw new InvalidOperationException("The Model 4 has a cassette.");
        deck.Play(new CassetteImage(SystemTape.Write("HELLO", 0x4400, program, 0x4400)), "test");
        Trs80TapeSkip.Prepare(model4, "HELLO", 0x4400, program, 0x4400).Should().BeNull("the Model 4's ROM is not verified");
    }

    /// <summary>
    ///  A tape put in again after the skip was prepared, the same tape in a new mount, is not skipped at the boundary,
    ///  which changes nothing and expires the skip, and the ROM loads it in full.
    /// </summary>
    [TestMethod]
    public void ARemountedTapeLoadsInFull()
    {
        byte[] program = [0x18, 0xFE, 1, 2, 3];
        byte[] tape = SystemTape.Write("HELLO", 0x4400, program, 0x4400);
        Machine machine = Create(model3: false, "1.3");
        CassetteImage image = new(tape);
        machine.Deck.Play(image, "test");
        Boot(machine, model3: false);
        ITapeSkip? transfer = machine.Prepare("HELLO", 0x4400, program);
        transfer.Should().NotBeNull();
        machine.Deck.Play(image, "again");
        Type(machine, "HELLO\r");
        bool tried = false;
        RunUntil(machine, () =>
        {
            if (!tried && transfer is not null && machine.Target.Processor.ProgramCounter == transfer.Boundary)
            {
                tried = true;
                Z80Registers before = machine.Registers();
                transfer.TryComplete().Should().BeFalse("the tape in the deck is another mount");
                transfer.Expired.Should().BeTrue("it can't complete with another mount");
                machine.Registers().Should().Be(before);
            }

            return Count(machine, "*?") == 2;
        });

        tried.Should().BeTrue();
        for (int index = 0; index < program.Length; index++)
        {
            machine.Target.Processor.Peek((ushort)(0x4400 + index)).Should().Be(program[index]);
        }
    }

    /// <summary>
    ///  At the boundary, the skip refuses interrupts that are enabled and a stack that is not the loader's, changing
    ///  nothing. Interrupts leave it to complete once they are as the loader leaves them; the stack expires it, so it
    ///  no longer completes and a launch stops looking for the boundary.
    /// </summary>
    [TestMethod]
    public void TheBoundaryIsCheckedBeforeAnythingChanges()
    {
        byte[] program = [0x18, 0xFE, 1, 2, 3];
        Machine machine = Create(model3: false, "1.3");
        machine.Deck.Play(new CassetteImage(SystemTape.Write("HELLO", 0x4400, program, 0x4400)), "test");
        Boot(machine, model3: false);
        ITapeSkip transfer = machine.Prepare("HELLO", 0x4400, program) ?? throw new InvalidOperationException("Not prepared.");
        Type(machine, "HELLO\r");
        RunUntil(machine, () => machine.Target.Processor.ProgramCounter == transfer.Boundary);

        Trs80DebugTarget target = (Trs80DebugTarget)machine.Target;
        Z80Registers at = machine.Registers();
        byte[] memory = Memory(machine);
        long position = machine.Deck.Transport.Position;
        Z80Registers moved = at;
        moved.SP -= 2;
        Z80Registers enabled = at;
        enabled.Iff1 = enabled.Iff2 = true;
        foreach (Z80Registers wrong in (Z80Registers[])[enabled, moved])
        {
            target.Machine.Processor.Registers = wrong;
            transfer.TryComplete().Should().BeFalse();
            transfer.Expired.Should().Be(wrong.SP != at.SP, "only a stack that isn't the loader's refuses it for good");
            machine.Registers().Should().Be(wrong);
            Memory(machine).Should().Equal(memory);
            machine.Deck.Transport.Position.Should().Be(position);
        }

        target.Machine.Processor.Registers = at;
        transfer.TryComplete().Should().BeFalse("the stack expired it");
        machine.Registers().Should().Be(at);
        Memory(machine).Should().Equal(memory);
        machine.Deck.Transport.Position.Should().Be(position);
    }

    /// <summary>
    ///  A skip refused at the boundary while interrupts are enabled, as one due there refuses it, hasn't expired, so a
    ///  launch keeps it, and it completes when the loader arrives there again, as after an interrupt's handler returns.
    /// </summary>
    [TestMethod]
    public void ARefusedSkipTriesAgainAtTheNextArrival()
    {
        byte[] program = [0x18, 0xFE, 1, 2, 3];
        Machine machine = Create(model3: false, "1.3");
        machine.Deck.Play(new CassetteImage(SystemTape.Write("HELLO", 0x4400, program, 0x4400)), "test");
        Boot(machine, model3: false);
        ITapeSkip? skip = machine.Prepare("HELLO", 0x4400, program) ?? throw new InvalidOperationException("Not prepared.");
        Trs80DebugTarget target = (Trs80DebugTarget)machine.Target;
        ushort ret = (ushort)Enumerable.Range(0, 0x3000).First(address => target.Peek((ushort)address) == 0xC9);
        Type(machine, "HELLO\r");
        int arrivals = 0;
        bool skipped = false;
        RunUntil(machine, () =>
        {
            if (skip is not null && machine.Target.Processor.ProgramCounter == skip.Boundary)
            {
                arrivals++;
                if (arrivals == 1)
                {
                    // Interrupts enabled here: the skip refuses. Then a detour, a RET in the ROM standing in for a
                    // handler, returns to GETDT with them disabled again.
                    Z80Registers at = machine.Registers();
                    Z80Registers enabled = at;
                    enabled.Iff1 = enabled.Iff2 = true;
                    target.Machine.Processor.Registers = enabled;
                    skip.TryComplete().Should().BeFalse("interrupts are enabled");
                    skip.Expired.Should().BeFalse("the refusal is for now, not for good");
                    at.SP -= 2;
                    target.Machine.Bus.Write(at.SP, (byte)skip.Boundary);
                    target.Machine.Bus.Write((ushort)(at.SP + 1), (byte)(skip.Boundary >> 8));
                    at.PC = ret;
                    target.Machine.Processor.Registers = at;
                    return false;
                }

                // The launch's own rule: a completed or expired skip is dropped.
                skipped = skip.TryComplete();
                if (skipped || skip.Expired) { skip = null; }
            }

            return Count(machine, "*?") == 2;
        });

        arrivals.Should().Be(2);
        skipped.Should().BeTrue("the second arrival skips");
        for (int index = 0; index < program.Length; index++)
        {
            machine.Target.Processor.Peek((ushort)(0x4400 + index)).Should().Be(program[index]);
        }
    }

    /// <summary>
    ///  A skip never taken expires once the ROM has read past the name into the blocks.
    /// </summary>
    [TestMethod]
    public void ASkipExpiresOnceItCanNoLongerComplete()
    {
        byte[] program = [0x18, 0xFE, 1, 2, 3];
        Machine machine = Create(model3: false, "1.3");
        machine.Deck.Play(new CassetteImage(SystemTape.Write("HELLO", 0x4400, program, 0x4400)), "test");
        Boot(machine, model3: false);
        ITapeSkip skip = machine.Prepare("HELLO", 0x4400, program) ?? throw new InvalidOperationException("Not prepared.");
        Type(machine, "HELLO\r");
        RunUntil(machine, () => machine.Target.Processor.ProgramCounter == skip.Boundary);
        skip.Expired.Should().BeFalse("the head is at or before the name's end");
        RunUntil(machine, () => Count(machine, "*?") == 2);
        skip.Expired.Should().BeTrue("the ROM read the blocks itself");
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
                modelIII, deck, () => modelIII.Machine.Processor.Registers, () => modelIII.Machine.Processor.Latches,
                () => modelIII.Machine.StepInstruction(),
                (name, start, program) => Trs80TapeSkip.Prepare(modelIII, name, start, program, start));
        }

        Trs80DebugTarget modelI = Trs80DebugTarget.Launch(new JsonObject
        {
            ["diskController"] = false,
            ["revision"] = revision
        });

        return new(
            modelI, modelI.BootDeck, () => modelI.Machine.Processor.Registers, () => modelI.Machine.Processor.Latches,
            () => modelI.Machine.StepInstruction(),
            (name, start, program) => Trs80TapeSkip.Prepare(modelI, name, start, program, start));
    }

    // Answers the start-up questions and types SYSTEM, as a level2 launch does, to SYSTEM's prompt.
    private static void Boot(Machine machine, bool model3)
    {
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
    }

    private static Z80Registers WithoutRefresh(Z80Registers registers)
    {
        registers.R = 0;
        return registers;
    }

    // The screen and RAM, from $3C00.
    private static byte[] Memory(Machine machine)
    {
        byte[] memory = new byte[0x10000 - 0x3C00];
        for (int index = 0; index < memory.Length; index++)
        {
            memory[index] = machine.Target.Processor.Peek((ushort)(0x3C00 + index));
        }

        return memory;
    }

    private static void Type(Machine machine, string keys)
    {
        foreach (char key in keys) { machine.Target.Input.Key(key).Should().BeTrue(); }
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
            int value = machine.Target.Processor.Peek((ushort)(0x3C00 + index)) & 0x7F;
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
