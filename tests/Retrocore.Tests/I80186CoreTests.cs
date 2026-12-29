// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80186;
using Retrocore.Cpu.I8086;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  The 80186's processor against Intel's manuals: the clocks of each instruction, its interrupts, reset, wait states,
///  hold and lock, and what a caller can do with it. <see cref="I80186AgreementTests"/> has what the instructions do.
/// </summary>
[TestClass]
public class I80186CoreTests
{
    private const uint Program = 0x1_0000;

    /// <summary>
    ///  An instruction whose bytes are in the queue takes the clocks of table 2-9 (210912-001), or of table 1-16 for
    ///  the loops. The word that memory forms use is at an even address. An instruction whose second byte makes room in
    ///  the queue waits for the fetch that follows, when it needs the bus before the fetch ends.
    /// </summary>
    /// <param name="hex">The instruction, in hex.</param>
    /// <param name="clocks">Its clocks.</param>
    /// <param name="waits">The clocks it waits for the bus.</param>
    [TestMethod]
    [DataRow("8BC3", 2)]
    [DataRow("8907", 12)]
    [DataRow("8B07", 9)]
    [DataRow("B005", 3)]
    [DataRow("B80500", 4)]
    [DataRow("A11000", 9, 3)]
    [DataRow("A31000", 8, 1)]
    [DataRow("8ED8", 2)]
    [DataRow("8E07", 9)]
    [DataRow("8CD8", 2)]
    [DataRow("8C1F", 11)]
    [DataRow("C60705", 12)]
    [DataRow("C7070500", 13)]
    [DataRow("FF37", 16)]
    [DataRow("50", 10)]
    [DataRow("1E", 9)]
    [DataRow("680500", 10)]
    [DataRow("60", 36)]
    [DataRow("8F07", 20)]
    [DataRow("58", 10)]
    [DataRow("1F", 8)]
    [DataRow("61", 51)]
    [DataRow("87D3", 4)]
    [DataRow("8717", 17)]
    [DataRow("93", 3)]
    [DataRow("E510", 10)]
    [DataRow("ED", 8)]
    [DataRow("E710", 9)]
    [DataRow("EF", 7)]
    [DataRow("D7", 11)]
    [DataRow("8D07", 6)]
    [DataRow("C437", 18)]
    [DataRow("9F", 2)]
    [DataRow("9E", 3)]
    [DataRow("9C", 9)]
    [DataRow("9D", 8)]
    [DataRow("03C3", 3)]
    [DataRow("0307", 10)]
    [DataRow("0107", 10)]
    [DataRow("83C305", 4)]
    [DataRow("830705", 16, 3)]
    [DataRow("0405", 3)]
    [DataRow("050500", 4)]
    [DataRow("43", 3)]
    [DataRow("FF07", 15)]
    [DataRow("F7DB", 3)]
    [DataRow("83FB05", 3)]
    [DataRow("833F05", 10, 3)]
    [DataRow("37", 8)]
    [DataRow("27", 4)]
    [DataRow("3F", 7)]
    [DataRow("2F", 4)]
    [DataRow("F6E3", 28)]
    [DataRow("F7E3", 37)]
    [DataRow("F727", 43)]
    [DataRow("F6EB", 28)]
    [DataRow("F72F", 43)]
    [DataRow("6BC305", 25)]
    [DataRow("69C30501", 32)]
    [DataRow("F6F3", 29)]
    [DataRow("F7F3", 38)]
    [DataRow("F6FB", 52)]
    [DataRow("F7FB", 61)]
    [DataRow("D40A", 19)]
    [DataRow("D50A", 15)]
    [DataRow("98", 2)]
    [DataRow("99", 4)]
    [DataRow("D1E3", 2)]
    [DataRow("D127", 15)]
    [DataRow("D3E3", 8)]
    [DataRow("D327", 20)]
    [DataRow("C1E304", 9)]
    [DataRow("85C3", 3)]
    [DataRow("8507", 10)]
    [DataRow("A90500", 4)]
    [DataRow("A5", 14)]
    [DataRow("A7", 22)]
    [DataRow("AF", 15)]
    [DataRow("AD", 12)]
    [DataRow("AB", 10)]
    [DataRow("6D", 14)]
    [DataRow("6F", 14)]
    [DataRow("F3A5", 8 + (8 * 3))]
    [DataRow("F26F", 8 + (8 * 3))]
    [DataRow("F36D", 8 + (8 * 3))]
    [DataRow("F3A7", 5 + (22 * 3))]
    [DataRow("F3AF", 5 + (15 * 3))]
    [DataRow("F3AD", 6 + (11 * 3))]
    [DataRow("F3AB", 6 + (9 * 3))]
    [DataRow("E81000", 15)]
    [DataRow("FFD6", 13)]
    [DataRow("FF17", 19)]
    [DataRow("9A00000020", 23)]
    [DataRow("FF1F", 38)]
    [DataRow("EB10", 14)]
    [DataRow("E91000", 14)]
    [DataRow("EA00000020", 14)]
    [DataRow("FFE6", 11)]
    [DataRow("FF27", 17)]
    [DataRow("FF2F", 26)]
    [DataRow("C3", 16)]
    [DataRow("C20400", 18, 3)]
    [DataRow("CB", 22)]
    [DataRow("CA0400", 25, 3)]
    [DataRow("7510", 13)]
    [DataRow("7410", 4)]
    [DataRow("E010", 16)]
    [DataRow("E110", 6)]
    [DataRow("E210", 15)]
    [DataRow("E310", 5)]
    [DataRow("C8080000", 15, 2)]
    [DataRow("C8080001", 25, 2)]
    [DataRow("C8080003", 22 + (16 * 2), 2)]
    [DataRow("C9", 8)]
    [DataRow("CD21", 47)]
    [DataRow("CC", 45)]
    [DataRow("CE", 4)]
    [DataRow("CF", 28)]
    [DataRow("6237", 35)]
    [DataRow("F8", 2)]
    [DataRow("FB", 2)]
    [DataRow("9B", 6)]
    [DataRow("D9C0", 6)]
    [DataRow("2E8B07", 11, 3)]
    [DataRow("F0FF07", 17, 3)]
    public void InstructionsTakeIntelsClocks(string hex, int clocks, int waits = 0)
    {
        // DIV BP, which leaves the bus time to fill the queue.
        I80186Processor<I8086TestBus> cpu = Create([0xF7, 0xF5, .. Convert.FromHexString(hex), 0x90, 0x90, 0x90, 0x90]);
        for (int address = 0x2_0100; address < 0x2_0120; address += 2) { SetWord(cpu, address, 0x0040); }

        // Even return addresses for the instructions that pop them.
        for (int address = 0x4_0100; address < 0x4_0120; address += 2) { SetWord(cpu, address, 0x0040); }
        cpu.Registers = cpu.Registers with { AX = 2, BP = 0x0200, BX = 0x0102, CX = 3, SI = 0x0040, DI = 0x0020 };
        while (cpu.Registers.IP != 2) { cpu.StepInstruction(); }
        cpu.QueueLength.Should().Be(6);
        cpu.StepInstruction().Cycles.Should().Be((ulong)(clocks + waits));
        cpu.IsInstructionNext.Should().BeTrue("the next instruction's first byte is there");
    }

    /// <summary>
    ///  A bus cycle takes four clocks, and one more for each wait state the bus asks for or while READY is low. A word
    ///  at an odd address takes two.
    /// </summary>
    [TestMethod]
    public void WaitStatesAndOddWordsStretchAnInstruction()
    {
        // DIV BP / MOV AX,[BX] / MOV AX,[BX]
        Measure(0x0100, waitClocks: 0).Should().Be(9);
        Measure(0x0101, waitClocks: 0).Should().Be(13);
        Measure(0x0100, waitClocks: 2).Should().Be(11);
        Measure(0x0101, waitClocks: 2).Should().Be(17);

        I80186Processor<I8086TestBus> cpu = Create(0x90);
        cpu.Signals = I8086Signals.NotReady;
        cpu.Run(50);
        cpu.BusState.Should().Be(I8086BusState.Wait);
        cpu.IsLastDataClock.Should().BeFalse();
        cpu.Bus.Cycles.Should().BeEmpty("the data moves at the end");
        cpu.Signals = I8086Signals.None;
        cpu.StepCycle();
        cpu.IsLastDataClock.Should().BeTrue();
        cpu.Bus.Cycles.Should().HaveCount(1);
        cpu.StepCycle();
        cpu.BusState.Should().Be(I8086BusState.T4);

        static int Measure(ushort offset, int waitClocks)
        {
            I80186Processor<I8086TestBus> cpu = Create(0xF7, 0xF5, 0x8B, 0x07, 0x90, 0x90, 0x90, 0x90);
            cpu.Bus.WaitClocks = waitClocks;
            cpu.Registers = cpu.Registers with { AX = 1, BP = 0x0200, BX = offset };
            while (cpu.Registers.IP != 2) { cpu.StepInstruction(); }
            return (int)cpu.StepInstruction().Cycles;
        }
    }

    /// <summary>
    ///  A jump leaves nothing of what was fetched for the old address, however long the last fetch takes.
    /// </summary>
    /// <param name="waitClocks">The wait states of each bus cycle.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(4)]
    [DataRow(5)]
    [DataRow(6)]
    [DataRow(7)]
    [DataRow(8)]
    [DataRow(9)]
    public void JumpsDropTheFetchInProgress(int waitClocks)
    {
        // Each jump goes to the next, over two HLTs, or in every second round over three.
        string[] jumps = ["FFE3", "EB00", "E90000", "7500", "EA00000010", "E200", "E300", "FFD3", "E80000", "C3"];
        foreach (string jump in jumps)
        {
            foreach (int skipped in (int[])[2, 3])
            {
                List<byte> program = [0xEB, 0x00];
                for (int index = 0; index < 4; index++)
                {
                    byte[] bytes = Convert.FromHexString(jump);
                    int target = program.Count + 4 + bytes.Length + skipped;

                    // MOV BX,target / PUSH BX / the jump / the HLTs
                    program.AddRange([0xBB, (byte)target, (byte)(target >> 8), 0x53]);
                    if (jump is "EA00000010")
                    {
                        bytes[1] = (byte)target;
                        bytes[2] = (byte)(target >> 8);
                    }
                    else if (bytes[0] is not (0xFF or 0xC3))
                    {
                        bytes[1] = (byte)skipped;
                    }

                    program.AddRange(bytes);
                    for (int count = 0; count < skipped; count++) { program.Add(0xF4); }
                }

                // INC DX / HLT
                program.AddRange([0x42, 0xF4]);
                I80186Processor<I8086TestBus> cpu = Create([.. program]);
                cpu.Bus.WaitClocks = waitClocks;
                cpu.Registers = cpu.Registers with { CX = (ushort)(jump == "E300" ? 0 : 100) };
                cpu.Run(3000);
                cpu.IsHalted.Should().BeTrue();
                cpu.Registers.DX.Should().Be(1, $"{jump} over {skipped}");
            }
        }
    }

    /// <summary>
    ///  NMI is latched from the clock in which RESET goes low, and then comes before the first instruction (270788-001,
    ///  "NMI").
    /// </summary>
    /// <param name="delay">The clocks after RESET before NMI goes high.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    [DataRow(5)]
    [DataRow(6)]
    [DataRow(9)]
    public void NmiAfterResetComesBeforeTheFirstInstruction(int delay)
    {
        I80186Processor<I8086TestBus> cpu = Create(0x90);
        SetVector(cpu, 2, 0xF000, 0x0010);
        cpu.Bus.Memory.AsSpan(0xF_FFF0, 16).Fill(0x90);
        cpu.Signals = I8086Signals.Reset;
        cpu.Run(20);
        cpu.Signals = I8086Signals.None;
        cpu.Run((ulong)delay);
        cpu.Signals = I8086Signals.NonMaskableInterrupt;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.CS.Should().Be(0xF000);
        Stack(cpu, 0).Should().Be(0);
        Stack(cpu, 1).Should().Be(0xFFFF);
    }

    /// <summary>
    ///  Registers replaced while the processor still resets itself don't bring its first fetch forward.
    /// </summary>
    /// <param name="signals">What comes with the end of RESET.</param>
    /// <param name="clocks">The clocks that follow.</param>
    [TestMethod]
    [DataRow(I8086Signals.None, "Idle Idle Idle Idle T1")]
    [DataRow(I8086Signals.Hold, "Idle Idle Idle Idle+ Idle+")]
    public void ReplacedRegistersWaitForTheEndOfReset(I8086Signals signals, string clocks)
    {
        I80186Processor<I8086TestBus> cpu = Create(0x90);
        cpu.Signals = I8086Signals.Reset | signals;
        cpu.Run(20);
        cpu.Signals = signals;
        cpu.Run(2);
        cpu.Registers = cpu.Registers with { CS = 0x1000 };
        Clocks(cpu, 5).Should().Be(clocks);
    }

    /// <summary>
    ///  RESET starts the processor at <c>$FFFF0</c> with CS at <c>$FFFF</c> and the flags and other segments clear
    ///  (table 2-30), and the first fetch is in the seventh clock after the line goes low.
    /// </summary>
    [TestMethod]
    public void ResetStartsAtTheTopOfMemory()
    {
        I80186Processor<I8086TestBus> cpu = Create(0x90, 0x90);
        cpu.Bus.Memory.AsSpan(0xF_FFF0, 16).Fill(0x90);
        cpu.TrapsEscape = true;
        cpu.StepInstruction();
        cpu.Signals = I8086Signals.Reset;
        cpu.Bus.Cycles.Clear();
        cpu.Run(20).Stop.Should().Be(StepStop.Waiting);
        cpu.Bus.Cycles.Should().BeEmpty();
        cpu.Registers.Should().Be(new I8086Registers { SP = 0x0100, CS = 0xFFFF });
        cpu.TrapsEscape.Should().BeTrue("the machine keeps the relocation register");
        cpu.Signals = I8086Signals.None;
        Clocks(cpu, 7).Should().Be("Idle Idle Idle Idle Idle Idle T1");
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Bus.Cycles[0].Address.Should().Be(0xF_FFF0);
        cpu.Bus.Cycles[0].Access.Should()
            .Be(new I8086BusAccess(I8086BusCycle.Fetch, IsWord: true, I8086Segment.Code, IsLocked: false));

        cpu.Reset();
        cpu.Registers.Should().Be(new I8086Registers { SP = 0x0100, CS = 0xFFFF });

        // HOLD during RESET gets the bus before the first fetch (270788-001, "HOLD/HLDA Timing and Bus Latency").
        cpu.Signals = I8086Signals.Reset | I8086Signals.Hold;
        cpu.StepCycle();
        cpu.Bus.Cycles.Clear();
        cpu.Signals = I8086Signals.Hold;
        cpu.Run(50);
        cpu.IsHoldAcknowledged.Should().BeTrue();
        cpu.Bus.Cycles.Should().BeEmpty();
    }

    /// <summary>
    ///  An interrupt that has its type reaches its handler's first fetch in 42 clocks, and INTR in 55, with two locked
    ///  acknowledge cycles. The bus cycles are where the 80C186XL User's Manual has them (figures 2-27 and 8-21).
    /// </summary>
    /// <param name="signal">The interrupt.</param>
    /// <param name="isInternal">Whether the interrupt controller on the chip gives the type.</param>
    /// <param name="type">The type.</param>
    /// <param name="starts">The clocks in which the bus cycles begin.</param>
    [TestMethod]
    [DataRow(I8086Signals.NonMaskableInterrupt, false, 2, new[] { 6, 15, 23, 30, 34, 43 })]
    [DataRow(I8086Signals.InterruptRequest, true, 0x20, new[] { 6, 15, 23, 30, 34, 43 })]
    [DataRow(I8086Signals.InterruptRequest, false, 0x20, new[] { 6, 12, 21, 28, 36, 43, 47, 56 })]
    public void InterruptsTakeIntelsClocks(I8086Signals signal, bool isInternal, int type, int[] starts)
    {
        // STI / DIV BP / NOP
        I80186Processor<I8086TestBus> cpu = Create(0xFB, 0xF7, 0xF5, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90);
        SetVector(cpu, type, 0xF000, 0x0010);
        cpu.HasInternalVectors = isInternal;
        cpu.Registers = cpu.Registers with { BP = 0x0200 };
        if (isInternal)
        {
            // The bus's first acknowledge cycle gives no type, and its second does.
            I8086BusAccess acknowledge = new(
                I8086BusCycle.InterruptAcknowledge,
                IsWord: false,
                I8086Segment.Code,
                IsLocked: false);

            cpu.Bus.Read(0, acknowledge, out _);
        }

        cpu.StepInstruction();
        cpu.Run(10);
        cpu.IsInstructionBoundary.Should().BeFalse("the request comes during the division");
        cpu.Signals = signal;
        while (!cpu.IsInstructionBoundary) { cpu.StepCycle(); }
        cpu.IsTakingInterrupt.Should().BeTrue();
        cpu.Registers.IP.Should().Be(3);
        cpu.Bus.Cycles.Clear();
        List<int> actual = [];
        for (int clock = 1; cpu.BusCycle != I8086BusCycle.Fetch; clock++)
        {
            cpu.StepCycle();
            if (cpu.BusState == I8086BusState.T1) { actual.Add(clock); }
            bool acknowledges = !isInternal && signal == I8086Signals.InterruptRequest && clock is >= 6 and < 15;
            cpu.IsLocked.Should().Be(acknowledges, $"clock {clock}");
        }

        actual.Should().Equal(starts);
        cpu.Bus.Cycles.Count(cycle => cycle.Access.Cycle == I8086BusCycle.InterruptAcknowledge).Should()
            .Be(signal == I8086Signals.NonMaskableInterrupt ? 0 : isInternal ? 1 : 2);

        do { cpu.StepCycle(); } while (!cpu.IsInstructionBoundary);
        cpu.Registers.CS.Should().Be(0xF000);
        cpu.Registers.IP.Should().Be(0x0010);
        cpu.Registers.Flags.Should().Be(I8086Flags.None);
        Stack(cpu, 0).Should().Be(3);
        Stack(cpu, 1).Should().Be(0x1000);
        Stack(cpu, 2).Should().Be(0xF202);
    }

    /// <summary>
    ///  An exception returns to the next instruction, as the manual calls all but the coprocessor's traps. That one is
    ///  a fault, which returns to the instruction itself, with its prefix (272164-003, "Exceptions", and 270788-001,
    ///  "Escape Opcode Exception").
    /// </summary>
    /// <param name="hex">The instruction, in hex.</param>
    /// <param name="type">The interrupt.</param>
    /// <param name="address">The offset it returns to.</param>
    [TestMethod]
    [DataRow("F6F0", 0, 2)]
    [DataRow("CC", 3, 1)]
    [DataRow("6207", 5, 2)]
    [DataRow("0F", 6, 1)]
    [DataRow("63", 6, 1)]
    [DataRow("67", 6, 1)]
    [DataRow("F1", 6, 1)]
    [DataRow("FFFF", 6, 2)]
    [DataRow("FEF8", 6, 2)]
    [DataRow("8EC8", 6, 2)]
    [DataRow("62C0", 6, 2)]
    [DataRow("D9C0", 7, 0)]
    [DataRow("26D907", 7, 0)]
    public void ExceptionsReturn(string hex, int type, int address)
    {
        I80186Processor<I8086TestBus> cpu = Create(Convert.FromHexString(hex));
        SetVector(cpu, type, 0xF000, 0x0010);
        cpu.TrapsEscape = true;
        cpu.Registers = cpu.Registers with { AX = 0x8000 };
        cpu.StepInstruction();
        cpu.Registers.CS.Should().Be(0xF000);
        cpu.Registers.IP.Should().Be(0x0010);
        Stack(cpu, 0).Should().Be((ushort)address);
    }

    /// <summary>
    ///  With everything pending at once, the exception's handler is entered, then NMI's, and then the trap's, whose
    ///  code runs first (272164-003, figure 2-30).
    /// </summary>
    [TestMethod]
    public void InterruptsNestInIntelsOrder()
    {
        // DIV BP, which divides by zero.
        I80186Processor<I8086TestBus> cpu = Create(0xF7, 0xF5, 0x90);
        foreach (int type in (int[])[0, 1, 2, 0x20]) { SetVector(cpu, type, 0xF000, (ushort)(type * 0x10)); }
        cpu.Registers = cpu.Registers with { Flags = I8086Flags.Trap | I8086Flags.InterruptEnable };
        cpu.Run(20);
        cpu.IsInstructionBoundary.Should().BeFalse();
        cpu.Signals = I8086Signals.NonMaskableInterrupt | I8086Signals.InterruptRequest;
        cpu.StepInstruction();
        cpu.Registers.IP.Should().Be(0x0000);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.IP.Should().Be(0x0020);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.IP.Should().Be(0x0010);
        cpu.IsTakingInterrupt.Should().BeFalse();
        Stack(cpu, 0).Should().Be(0x0020);
        Stack(cpu, 3).Should().Be(0x0000);
        Stack(cpu, 6).Should().Be(0x0002);
    }

    /// <summary>
    ///  No interrupt comes right after a segment register is loaded, or after <c>WAIT</c> has seen TEST low, or, if it
    ///  is maskable, after <c>STI</c> (210912-001, "Interrupt Latency").
    /// </summary>
    /// <param name="hex">The instruction, in hex.</param>
    /// <param name="signal">The interrupt.</param>
    /// <param name="address">The offset it returns to, one for each NOP that runs before it.</param>
    [TestMethod]
    [DataRow("8ED8", I8086Signals.NonMaskableInterrupt, 3)]
    [DataRow("1F", I8086Signals.InterruptRequest, 2)]
    [DataRow("9B", I8086Signals.InterruptRequest, 2)]
    [DataRow("FAFB", I8086Signals.InterruptRequest, 3)]
    [DataRow("FAFB", I8086Signals.NonMaskableInterrupt, 1)]
    [DataRow("8BC3", I8086Signals.InterruptRequest, 2)]
    public void SomeInstructionsHoldInterruptsOff(string hex, I8086Signals signal, int address)
    {
        I80186Processor<I8086TestBus> cpu = Create([.. Convert.FromHexString(hex), 0x90, 0x90, 0x90]);
        SetVector(cpu, 2, 0xF000, 0);
        SetVector(cpu, 0x20, 0xF000, 0);
        cpu.Registers = cpu.Registers with { Flags = I8086Flags.InterruptEnable };
        do { cpu.StepCycle(); } while (cpu.QueueOperation != I8086QueueOperation.FirstByte);
        cpu.Signals = signal;
        while (cpu.Registers.CS != 0xF000) { cpu.StepInstruction(); }
        Stack(cpu, 0).Should().Be((ushort)address);
    }

    /// <summary>
    ///  An interrupt stops a repeated string instruction between elements, and IRET takes it up again with all of its
    ///  prefixes (270788-001, appendix A.7, which its section 9.3 contradicts).
    /// </summary>
    [TestMethod]
    public void InterruptedStringInstructionResumes()
    {
        // REP MOVSB from the stack segment / HLT
        I80186Processor<I8086TestBus> cpu = Create(0xF3, 0x36, 0xA4, 0xF4);
        SetVector(cpu, 0x20, 0xF000, 0x0000);
        cpu.Bus.Memory[0xF_0000] = 0xCF;
        for (int index = 0; index < 40; index++) { cpu.Bus.Memory[0x4_0200 + index] = (byte)(index + 1); }
        cpu.Registers = cpu.Registers with { CX = 40, SI = 0x0200, Flags = I8086Flags.InterruptEnable };
        cpu.Run(200);
        cpu.Signals = I8086Signals.InterruptRequest;
        while (cpu.Registers.CS != 0xF000) { cpu.StepInstruction(); }
        cpu.Signals = I8086Signals.None;
        Stack(cpu, 0).Should().Be(0, "IP is back at the first prefix");
        cpu.Registers.CX.Should().BeInRange(1, 39);
        while (!cpu.IsHalted) { cpu.StepInstruction(); }
        cpu.Registers.CX.Should().Be(0);
        cpu.Bus.Memory.AsSpan(0x3_0000, 40).ToArray()
            .Should().Equal(Enumerable.Range(1, 40).Select(value => (byte)value));

        cpu.Bus.Memory[0x3_0028].Should().Be(0);
    }

    /// <summary>
    ///  The trap comes after each element of a repeated string instruction, and WAIT runs until TEST goes low or an
    ///  interrupt comes, which returns to it.
    /// </summary>
    [TestMethod]
    public void TrapsAndWaits()
    {
        // REP STOSB / WAIT / NOP
        I80186Processor<I8086TestBus> cpu = Create(0xF3, 0xAA, 0x9B, 0x90);
        SetVector(cpu, 1, 0xF000, 0x0000);
        SetVector(cpu, 2, 0xF000, 0x0000);
        cpu.Bus.Memory[0xF_0000] = 0xCF;
        cpu.Registers = cpu.Registers with { CX = 2, Flags = I8086Flags.Trap };
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.CX.Should().Be(1);
        cpu.Registers.IP.Should().Be(0);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.StepInstruction();
        cpu.StepInstruction();
        cpu.Registers.CX.Should().Be(0);
        cpu.Registers.IP.Should().Be(2);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        SetWord(cpu, 0x4_0100 - 2, 0);
        cpu.Signals = I8086Signals.Busy;
        cpu.StepInstruction();
        cpu.StepInstruction().Stop.Should().Be(StepStop.BudgetExhausted);
        cpu.Signals = I8086Signals.Busy | I8086Signals.NonMaskableInterrupt;
        while (!cpu.IsInstructionBoundary) { cpu.StepCycle(); }
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        Stack(cpu, 0).Should().Be(2);
        cpu.StepInstruction();
        cpu.Signals = I8086Signals.None;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.IP.Should().Be(3);
    }

    /// <summary>
    ///  WAIT looks at TEST every five clocks (270788-001, "TEST").
    /// </summary>
    [TestMethod]
    public void WaitLooksAtTestEveryFiveClocks()
    {
        List<int> ends = [];
        for (int length = 1; length <= 25; length++)
        {
            // DIV BP / WAIT / NOP
            I80186Processor<I8086TestBus> cpu = Create(0xF7, 0xF5, 0x9B, 0x90);
            cpu.Registers = cpu.Registers with { BP = 1 };
            cpu.StepInstruction();
            while (!cpu.IsInstructionNext) { cpu.StepCycle(); }
            cpu.Signals = I8086Signals.Busy;
            cpu.Run((ulong)length);
            cpu.Signals = I8086Signals.None;
            int clocks = length;
            for (; !cpu.IsInstructionBoundary; clocks++) { cpu.StepCycle(); }
            if (!ends.Contains(clocks)) { ends.Add(clocks); }
        }

        ends.Should().Equal(6, 11, 16, 21, 26, 31);
    }

    /// <summary>
    ///  What a machine sets for the interrupt controller and the coprocessor counts from the next interrupt or
    ///  coprocessor instruction, at whatever clock it does so.
    /// </summary>
    [TestMethod]
    public void MachineSettingsChangeAtAnyClock()
    {
        for (int clock = 0; clock < 60; clock++)
        {
            foreach (bool value in (bool[])[false, true])
            {
                // NOP and an instruction for the coprocessor with an operand, and INTR.
                foreach (bool interrupt in (bool[])[false, true])
                {
                    I80186Processor<I8086TestBus> cpu = Create([interrupt ? (byte)0x90 : (byte)0xD9, 0x07, 0x90, 0x90]);

                    // The bus gives the type in its second acknowledge cycle, and $FF in the first.
                    SetVector(cpu, 0x20, 0xF000, 0x0010);
                    SetVector(cpu, 0xFF, 0xF000, 0x0010);
                    SetVector(cpu, 7, 0xF000, 0x0070);
                    if (interrupt)
                    {
                        cpu.Registers = cpu.Registers with { Flags = I8086Flags.InterruptEnable };
                        cpu.Signals = I8086Signals.InterruptRequest;
                    }

                    cpu.HasInternalVectors = value;
                    cpu.TrapsEscape = value;
                    cpu.Run((ulong)clock);
                    cpu.HasInternalVectors = !value;
                    cpu.TrapsEscape = !value;
                    cpu.StepInstruction();
                    while (interrupt && cpu.Registers.CS != 0xF000) { cpu.StepInstruction(); }
                    if (cpu.Registers.CS == 0xF000)
                    {
                        Stack(cpu, 1).Should().Be(0x1000);
                        cpu.Registers.SP.Should().Be(0x00FA);
                        if (interrupt) { cpu.Registers.IP.Should().BeInRange(0x0010, 0x0040); }
                    }
                }
            }
        }
    }

    /// <summary>
    ///  Interrupts wait for HOLD to end, and a request that ends before it is not there (272164-003, "Interrupt
    ///  Latency").
    /// </summary>
    [TestMethod]
    public void HoldKeepsInterruptsOff()
    {
        // STI / HLT
        I80186Processor<I8086TestBus> cpu = Create(0xFB, 0xF4, 0x90);
        SetVector(cpu, 2, 0xF000, 0x0000);
        cpu.Run(50);
        cpu.Signals = I8086Signals.Hold;
        cpu.Run(10);
        cpu.Signals = I8086Signals.Hold | I8086Signals.InterruptRequest;
        cpu.Run(10);
        cpu.IsTakingInterrupt.Should().BeFalse();
        cpu.Signals = I8086Signals.None;
        cpu.Run(50);
        cpu.IsHalted.Should().BeTrue();
        cpu.Signals = I8086Signals.Hold;
        cpu.Run(5);
        cpu.Signals = I8086Signals.Hold | I8086Signals.NonMaskableInterrupt;
        cpu.Run(10);
        cpu.IsTakingInterrupt.Should().BeFalse("it is latched");
        cpu.Signals = I8086Signals.None;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.CS.Should().Be(0xF000);
    }

    /// <summary>
    ///  An interrupt that stops a repeated string instruction or WAIT is taken, though HOLD gets the bus then, as it
    ///  does each time when LOCK ends (272164-003, "Using a Locked Bus").
    /// </summary>
    /// <param name="hex">The instruction, in hex.</param>
    [TestMethod]
    [DataRow("F0F3AA")]
    [DataRow("F3AA")]
    [DataRow("F3AC")]
    [DataRow("F3AF")]
    [DataRow("9B")]
    public void HoldDoesNotLoseAnInterruptBetweenElements(string hex)
    {
        for (int hold = 1; hold < 40; hold++)
        {
            for (int delay = -6; delay <= 6; delay++)
            {
                // DIV BP, the instruction and HLT
                I80186Processor<I8086TestBus> cpu = Create([0xF7, 0xF5, .. Convert.FromHexString(hex), 0xF4]);
                SetVector(cpu, 2, 0xF000, 0x0000);
                cpu.Bus.Memory[0xF_0000] = 0xCF;
                cpu.Registers = cpu.Registers with { BP = 1, CX = 20 };
                while (cpu.Registers.IP != 2) { cpu.StepInstruction(); }
                cpu.Bus.Memory.AsSpan(0x2_0000, 0x200).Clear();
                for (int clock = 0; clock < 100; clock++)
                {
                    cpu.Signals = I8086Signals.Busy
                        | (clock >= hold ? I8086Signals.Hold : I8086Signals.None)
                        | (clock >= hold + delay ? I8086Signals.NonMaskableInterrupt : I8086Signals.None);

                    cpu.StepCycle();
                }

                cpu.Signals = I8086Signals.Busy;
                cpu.Run(200);
                Stack(cpu, -3).Should().Be(2, $"HOLD at {hold} and NMI {delay} later");
                cpu.Signals = I8086Signals.None;
                cpu.Run(1000);
                cpu.IsHalted.Should().BeTrue();
                cpu.Registers.IP.Should().Be((ushort)(3 + hex.Length / 2));
                cpu.Registers.CX.Should().Be((ushort)(hex == "9B" ? 20 : 0));
            }
        }
    }

    /// <summary>
    ///  HOLD takes the bus after the bus cycle in progress. HLDA follows it by two clocks when the bus is idle, and
    ///  goes low a clock after it does (270788-001, figures 44 to 46). The execution unit goes on until it needs the
    ///  bus.
    /// </summary>
    [TestMethod]
    public void HoldTakesTheBusBetweenCycles()
    {
        // DIV BP and NOPs.
        I80186Processor<I8086TestBus> cpu = Create(0xF7, 0xF5, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90);
        cpu.Registers = cpu.Registers with { BP = 1 };
        while (cpu.Bus.Cycles.Count < 2) { cpu.StepCycle(); }
        cpu.StepCycle();
        cpu.StepCycle();
        cpu.BusState.Should().Be(I8086BusState.T1);
        cpu.Signals = I8086Signals.Hold;
        Clocks(cpu, 6).Should().Be("T2 T3 T4 Idle+ Idle+ Idle+");
        cpu.Run(200);
        cpu.Bus.Cycles.Should().HaveCount(3);
        cpu.Registers.IP.Should().Be(6, "the division and the queue's NOPs have run");
        cpu.Signals = I8086Signals.None;
        Clocks(cpu, 5).Should().Be("Idle+ Idle Idle T1 T2");

        cpu = Create(0xF4);
        cpu.Run(50);
        cpu.IsHalted.Should().BeTrue();
        cpu.Signals = I8086Signals.Hold;
        Clocks(cpu, 3).Should().Be("Idle Idle+ Idle+");
        cpu.Bus.Cycles.Should().NotContain(cycle => cycle.Access.Cycle == I8086BusCycle.Halt);
    }

    /// <summary>
    ///  LOCK holds from the instruction's first bus cycle to its end, and HOLD waits for that, and for a word's second
    ///  byte. HLT with the prefix never gives up the bus (272164-003, "Using a Locked Bus").
    /// </summary>
    [TestMethod]
    public void LockKeepsTheBus()
    {
        // DIV BP / LOCK XCHG AX,[BX] / NOP
        I80186Processor<I8086TestBus> cpu = Create(0xF7, 0xF5, 0xF0, 0x87, 0x07, 0x90, 0x90, 0x90, 0x90);
        cpu.Registers = cpu.Registers with { BP = 1, BX = 0x0101 };
        while (cpu.Registers.IP != 2) { cpu.StepInstruction(); }
        cpu.Bus.Cycles.Clear();
        while (cpu.BusCycle != I8086BusCycle.MemoryRead)
        {
            cpu.IsLocked.Should().BeFalse();
            cpu.StepCycle();
        }

        cpu.Signals = I8086Signals.Hold;
        while (!cpu.IsInstructionBoundary)
        {
            cpu.IsLocked.Should().BeTrue();
            cpu.IsHoldAcknowledged.Should().BeFalse();
            cpu.StepCycle();
        }

        cpu.IsLastDataClock.Should().BeTrue();
        cpu.IsLocked.Should().BeTrue();
        cpu.StepCycle();
        cpu.IsLocked.Should().BeFalse();
        (uint Address, I8086BusAccess Access, ushort Value)[] data =
        [
            .. cpu.Bus.Cycles.Where(
                cycle => cycle.Access.Cycle is I8086BusCycle.MemoryRead or I8086BusCycle.MemoryWrite)
        ];

        data.Select(cycle => cycle.Address).Should().Equal(0x2_0101, 0x2_0102, 0x2_0101, 0x2_0102);
        data.Should().OnlyContain(cycle => cycle.Access.IsLocked && !cycle.Access.IsWord);
        cpu.Run(2);
        cpu.IsHoldAcknowledged.Should().BeTrue();

        cpu = Create(0xF0, 0xF4);
        cpu.Run(50);
        cpu.IsHalted.Should().BeTrue();
        cpu.Signals = I8086Signals.Hold;
        cpu.Run(50);
        cpu.IsHoldAcknowledged.Should().BeFalse();
    }

    /// <summary>
    ///  A word at offset <c>$FFFF</c> goes on past the end of its segment, and so does a push with SP at 1 (270788-001,
    ///  appendix A.7).
    /// </summary>
    [TestMethod]
    public void WordsRunPastTheSegment()
    {
        // MOV [$FFFF],AX / PUSH AX / MOV BX,[$FFFF]
        I80186Processor<I8086TestBus> cpu = Create(0xA3, 0xFF, 0xFF, 0x50, 0x8B, 0x1E, 0xFF, 0xFF);
        cpu.Registers = cpu.Registers with { AX = 0x1234, SP = 1 };
        for (int index = 0; index < 3; index++) { cpu.StepInstruction(); }
        cpu.Registers.BX.Should().Be(0x1234);
        cpu.Registers.SP.Should().Be(0xFFFF);
        foreach (int address in (int[])[0x2_FFFF, 0x4_FFFF])
        {
            cpu.Bus.Memory[address].Should().Be(0x34);
            cpu.Bus.Memory[address + 1].Should().Be(0x12);
        }
    }

    /// <summary>
    ///  <c>ENTER</c> uses all of its level's bits, as the manual's listing has no limit; the 80286 uses five.
    /// </summary>
    [TestMethod]
    public void EnterCopiesManyLevels()
    {
        // ENTER 4,40
        I80186Processor<I8086TestBus> cpu = Create(0xC8, 0x04, 0x00, 40);
        for (int index = 0; index < 40; index++) { SetWord(cpu, 0x4_0800 - 2 * index, (ushort)(0x5000 + index)); }
        cpu.Registers = cpu.Registers with { BP = 0x0800, SP = 0x0400 };
        cpu.StepInstruction(2000);
        cpu.Registers.BP.Should().Be(0x03FE);
        cpu.Registers.SP.Should().Be(0x03FE - 40 * 2 - 4);
        cpu.Bus.Memory[0x4_03FE].Should().Be(0x00);
        for (int index = 1; index < 40; index++)
        {
            cpu.Bus.Memory[0x4_03FE - 2 * index].Should().Be((byte)index);
        }

        cpu.Bus.Memory[0x4_03FE - 80].Should().Be(0xFE);
    }

    /// <summary>
    ///  A halted processor is at no instruction boundary, and a step from there ends at the interrupt's code. INTR with
    ///  interrupts disabled doesn't wake it.
    /// </summary>
    /// <param name="flags">The flags.</param>
    /// <param name="signal">What comes, or none for the trap after HLT.</param>
    /// <param name="wakes">Whether it ends the halt.</param>
    [TestMethod]
    [DataRow(I8086Flags.None, I8086Signals.NonMaskableInterrupt, true)]
    [DataRow(I8086Flags.InterruptEnable, I8086Signals.InterruptRequest, true)]
    [DataRow(I8086Flags.None, I8086Signals.InterruptRequest, false)]
    [DataRow(I8086Flags.Trap, I8086Signals.None, true)]
    public void HaltEndsWithAnInterrupt(I8086Flags flags, I8086Signals signal, bool wakes)
    {
        I80186Processor<I8086TestBus> cpu = Create(0xF4, 0x90, 0x90, 0x90);
        foreach (int type in (int[])[1, 2, 0x20]) { SetVector(cpu, type, 0xF000, 0x0000); }
        cpu.Registers = cpu.Registers with { Flags = flags };
        if (signal != I8086Signals.None)
        {
            cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
            Clocks(cpu, 6).Should().EndWith("T1 Idle Idle Idle", "HLT's bus cycle has one clock");
            cpu.IsInstructionBoundary.Should().BeFalse();
            cpu.Signals = signal;
        }

        cpu.StepInstruction().Stop.Should().Be(wakes ? StepStop.InterruptEntered : StepStop.Waiting);
        cpu.IsHalted.Should().Be(!wakes);
        if (!wakes) { return; }
        cpu.Registers.CS.Should().Be(0xF000);
        Stack(cpu, 0).Should().Be(1);
    }

    /// <summary>
    ///  Replacing registers between instructions keeps the queue, unless they move the program, and a latched NMI.
    /// </summary>
    /// <param name="moves">Whether IP changes.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ReplacedRegistersKeepAPendingNmi(bool moves)
    {
        // MOV SS,AX / INC CX / INC CX / INC CX
        I80186Processor<I8086TestBus> cpu = Create(0x8E, 0xD0, 0x41, 0x41, 0x41);
        SetVector(cpu, 2, 0xF000, 0x0000);
        cpu.Registers = cpu.Registers with { AX = 0x4000 };
        cpu.Signals = I8086Signals.NonMaskableInterrupt;
        do { cpu.StepCycle(); } while (cpu.IsInstructionBoundary && !cpu.IsTakingInterrupt);
        cpu.IsTakingInterrupt.Should().BeTrue();
        cpu.Reset();
        cpu.Signals = I8086Signals.None;
        cpu.Registers = cpu.Registers with { AX = 0x4000, CS = 0x1000, IP = 0, SP = 0x0100 };
        do { cpu.StepCycle(); } while (cpu.QueueOperation != I8086QueueOperation.FirstByte);
        cpu.Signals = I8086Signals.NonMaskableInterrupt;
        cpu.StepInstruction();
        cpu.Registers.IP.Should().Be(2);
        cpu.IsTakingInterrupt.Should().BeFalse("MOV SS holds it off");
        int queued = cpu.QueueLength;
        cpu.Registers = cpu.Registers with { CX = 0x100, IP = (ushort)(moves ? 3 : 2) };
        cpu.QueueLength.Should().Be(moves ? 0 : queued);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.CX.Should().Be(0x101);
        cpu.IsTakingInterrupt.Should().BeTrue();

        // The interrupt chosen stays so, and returns to the new address.
        cpu.Registers = cpu.Registers with { IP = 0x0050 };
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.CS.Should().Be(0xF000);
        Stack(cpu, 0).Should().Be(0x0050);
    }

    /// <summary>
    ///  Registers are replaced only between instructions, and signals only with lines the processor has.
    /// </summary>
    [TestMethod]
    public void InvalidUsesThrow()
    {
        I80186Processor<I8086TestBus> cpu = Create(0xF7, 0xE3);
        cpu.Run(20);
        cpu.IsInstructionBoundary.Should().BeFalse();
        Assert.ThrowsExactly<InvalidOperationException>(() => cpu.Registers = default);
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => cpu.Signals = (I8086Signals)0x80);
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => cpu.StepInstruction(0));
        Assert.ThrowsExactly<InvalidOperationException>(() => cpu.RestoreBus(new()));
        Assert.ThrowsExactly<ArgumentException>(() => cpu.RestoreState(snapshot: default));
    }

    /// <summary>
    ///  Any bytes run, with any of the interrupts, and a copy of the processor, taken at any clock, goes on as it does.
    /// </summary>
    /// <param name="seed">What the bytes come from.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void AnyBytesRun(int seed)
    {
        const I8086Signals Inputs = I8086Signals.InterruptRequest
            | I8086Signals.NonMaskableInterrupt
            | I8086Signals.Busy
            | I8086Signals.Hold;

        Random random = new(seed);
        I8086TestBus bus = new();
        random.NextBytes(bus.Memory);
        I80186Processor<I8086TestBus> cpu = new(bus);
        I8086TestBus otherBus = new();
        I80186Processor<I8086TestBus> other = new(otherBus);
        for (int round = 0; round < 300; round++)
        {
            cpu.Run((ulong)random.Next(200));
            bus.ClearCycles();
            otherBus.ClearCycles();

            // The other bus doesn't know of a first acknowledge cycle. HLT with the prefix stays locked.
            while (cpu.IsLocked && !cpu.IsHalted) { cpu.Run(1); }
            bus.Memory.CopyTo(otherBus.Memory, 0);
            other.RestoreState(cpu.CaptureState());
            for (int clock = 0; clock < 1000; clock++)
            {
                if (random.Next(64) == 0)
                {
                    I8086Signals signals = (I8086Signals)random.Next(64) & Inputs;
                    cpu.Signals = signals;
                    other.Signals = signals;
                }

                cpu.StepCycle();
                other.StepCycle();
            }

            other.Registers.Should().Be(cpu.Registers);
            other.BusState.Should().Be(cpu.BusState);
            cpu.Signals = I8086Signals.None;
            cpu.Reset();
            cpu.Registers = cpu.Registers with
            {
                CS = (ushort)random.Next(0x1_0000),
                IP = (ushort)random.Next(0x1_0000),
                Flags = (I8086Flags)random.Next(0x1000)
            };
        }
    }

    /// <summary>
    ///  The debugger's view has the instruction set's registers by name, and a changed register is the one that the
    ///  next instruction uses.
    /// </summary>
    [TestMethod]
    public void DebuggerSeesTheRegisters()
    {
        // STC / INC BX
        I80186Processor<I8086TestBus> cpu = Create(0xF9, 0x43);
        ICpuDebugView view = cpu;
        view.InstructionSet.Should().BeSameAs(I80186Isa.InstructionSet);
        foreach (IsaRegister register in I80186Isa.Description.Registers)
        {
            uint value = register.Name switch
            {
                "FLAGS" => 0x0AD4u,
                "CS" => 0x1000,
                "IP" => 0,
                _ => register.Bits == 8 ? 0xA5u : 0x5AA5u
            };

            view.TrySetRegister(register.Name, value).Should().BeTrue(register.Name);
            view.TryGetRegister(register.Name.ToLowerInvariant(), out uint actual).Should().BeTrue();
            actual.Should().Be(value, register.Name);
        }

        view.TryGetRegister("PC", out _).Should().BeFalse();
        view.ProgramCounter.Should().Be(Program);
        view.StackAddress.Should().Be(0x6_04F5);
        cpu.StepInstruction();
        (cpu.Registers.Flags & I8086Flags.Carry).Should().Be(I8086Flags.Carry);
        view.TrySetRegister("BX", 0x0FFF);
        cpu.StepInstruction();
        cpu.Registers.BX.Should().Be(0x1000);
        view.CycleCount.Should().Be(cpu.ClockCount);
    }

    // A processor about to run a program at $1000:$0000, with data at $2000, the extra segment at $3000 and the stack
    // at $4000.
    private static I80186Processor<I8086TestBus> Create(params byte[] program)
    {
        I8086TestBus bus = new();
        program.CopyTo(bus.Memory, Program);
        return new(bus)
        {
            Registers = new() { CS = 0x1000, DS = 0x2000, ES = 0x3000, SS = 0x4000, SP = 0x0100 }
        };
    }

    private static void SetWord(I80186Processor<I8086TestBus> cpu, int address, ushort value)
    {
        cpu.Bus.Memory[address] = (byte)value;
        cpu.Bus.Memory[address + 1] = (byte)(value >> 8);
    }

    private static void SetVector(I80186Processor<I8086TestBus> cpu, int type, ushort segment, ushort offset)
    {
        SetWord(cpu, type * 4, offset);
        SetWord(cpu, type * 4 + 2, segment);
    }

    private static ushort Stack(I80186Processor<I8086TestBus> cpu, int index)
    {
        int address = (cpu.Registers.SS << 4) + cpu.Registers.SP + (2 * index);
        return (ushort)(cpu.Bus.Memory[address] | cpu.Bus.Memory[address + 1] << 8);
    }

    // Each clock's bus state, with a + when HLDA is high.
    private static string Clocks(I80186Processor<I8086TestBus> cpu, int count)
    {
        List<string> clocks = [];
        for (int clock = 0; clock < count; clock++)
        {
            cpu.StepCycle();
            clocks.Add($"{cpu.BusState}{(cpu.IsHoldAcknowledged ? "+" : "")}");
        }

        return string.Join(' ', clocks);
    }
}
