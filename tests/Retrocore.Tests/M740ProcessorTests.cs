// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M740;

namespace Retrocore.Tests;

/// <summary>
///  The 740-series processor against Mitsubishi's <em>MELPS 740 (Software) User's Manual</em> (1989): each
///  instruction's cycles (Appendix 2), each addressing mode's bus accesses (Appendix 1), and what each instruction
///  does (chapter 3).
/// </summary>
[TestClass]
public class M740ProcessorTests
{
    private const ushort Start = 0x1000;

    // Appendix 2's cycles by opcode, with T clear and branches not taken; "." is no instruction. It prints 6 for STY's
    // absolute mode ($8C), where the instruction's own page (95), its timing diagram and the data book have the 5 here.
    private static readonly string s_cycles = """
        7674.3553222.465
        2624.4652522.575
        6654335542224465
        2624.46525224575
        6624535532223465
        26.4.46525.2.575
        66.4335542225465
        26.4.46525.2.575
        478444452.225555
        27.455552622.6.5
        2624333522224445
        2644444525225555
        2624335522224465
        26.4.46525.2.575
        2624335522224465
        26.4.46525.2.575
        """.ReplaceLineEndings("");

    /// <summary>
    ///  Gets an opcode's cycles in Appendix 2, with T clear and a branch not taken, or null for no instruction.
    /// </summary>
    /// <param name="opcode">The opcode.</param>
    /// <returns>The cycles.</returns>
    internal static int? CyclesOf(int opcode) => s_cycles[opcode] == '.' ? null : s_cycles[opcode] - '0';

    private static M740Processor<M740TestBus> Create(string code, byte status = 0)
    {
        M740TestBus bus = new();
        Convert.FromHexString(code.Replace(" ", "")).CopyTo(bus.Memory, Start);
        M740Processor<M740TestBus> cpu = new(bus) { Status = status, S = 0x5F };
        cpu.JumpTo(Start);
        return cpu;
    }

    // Runs an instruction, an interrupt's response or a reset, listing each cycle's access, or "-" for none.
    private static string Run(M740Processor<M740TestBus> cpu)
    {
        List<string> cycles = [];
        do
        {
            cpu.Bus.Accesses.Clear();
            cpu.Step();
            cpu.Bus.Accesses.Count.Should().BeLessThan(2, "a cycle has one access at most");
            cycles.Add(cpu.Bus.Accesses.Count == 0 ? "-" : cpu.Bus.Accesses[0]);
        }
        while (!cpu.IsInstructionBoundary && !cpu.IsStopped);

        return string.Join(' ', cycles);
    }

    private static int CountCycles(int opcode, byte status, byte memory)
    {
        M740TestBus bus = new();
        bus.Memory.AsSpan().Fill(memory);
        bus.Memory[Start] = (byte)opcode;
        M740Processor<M740TestBus> cpu = new(bus) { Status = status, A = memory, S = 0x5F };
        cpu.JumpTo(Start);
        Run(cpu);
        return (int)cpu.Cycles;
    }

    /// <summary>
    ///  Each opcode takes the manual's cycles, a taken branch two more, and one without an instruction throws.
    /// </summary>
    [TestMethod]
    public void EachInstructionTakesItsCycles()
    {
        for (int opcode = 0; opcode < 256; opcode++)
        {
            if (s_cycles[opcode] == '.')
            {
                Action run = () => CountCycles(opcode, status: 0, memory: 0);
                run.Should().Throw<InvalidOperationException>();
                continue;
            }

            int expected = s_cycles[opcode] - '0';
            int clear = CountCycles(opcode, status: 0, memory: 0);
            int set = CountCycles(opcode, status: 0xC3, memory: 0xFF);
            Math.Min(clear, set).Should().Be(expected, $"${opcode:X2}");
            bool branches = (opcode & 0x1F) == 0x10 || (opcode & 0x0F) is 0x03 or 0x07;
            Math.Max(clear, set).Should().Be(branches ? expected + 2 : expected, $"${opcode:X2}");
        }
    }

    /// <summary>
    ///  With T set, <c>LDA</c> takes 2 cycles more, <c>CMP</c> 1, and the rest of the accumulator's arithmetic 3
    ///  (Appendix 2, notes 1 to 3); nothing else changes, branches aside, which this leaves out.
    /// </summary>
    [TestMethod]
    public void MemoryModeTakesMoreCycles()
    {
        for (int opcode = 0; opcode < 256; opcode++)
        {
            if (s_cycles[opcode] == '.' || (opcode & 0x1F) == 0x10 || (opcode & 0x0F) is 0x03 or 0x07) { continue; }

            int more = (opcode & 3) != 1 ? 0 : (opcode >> 5) switch { 4 => 0, 5 => 2, 6 => 1, _ => 3 };
            CountCycles(opcode, status: 0x20, memory: 0).Should().Be(s_cycles[opcode] - '0' + more, $"${opcode:X2}");
        }
    }

    /// <summary>
    ///  Each cycle's access is Appendix 1's; a cycle whose read strobe it shows idle has none.
    /// </summary>
    /// <param name="code">The instruction.</param>
    /// <param name="status">The flags before it.</param>
    /// <param name="expected">The accesses.</param>
    [TestMethod]
    [DataRow("EA", 0, "R1000 R1001")]
    [DataRow("0A", 0, "R1000 R1001")]
    [DataRow("A9 12", 0, "R1000 R1001")]
    [DataRow("A5 40", 0, "R1000 R1001 R0040")]
    [DataRow("85 40", 0, "R1000 R1001 - W0040=33")]
    [DataRow("E6 40", 0, "R1000 R1001 R0040 - W0040=01")]
    [DataRow("82 40", 0, "R1000 R1001 R0040 - - - - W0040=00")]
    [DataRow("2F 40", 0, "R1000 R1001 R0040 - W0040=02")]
    [DataRow("3C 56 40", 0, "R1000 R1001 R1002 W0040=56")]
    [DataRow("B5 FE", 0, "R1000 R1001 - R0003")]
    [DataRow("95 FE", 0, "R1000 R1001 - - W0003=33")]
    [DataRow("96 FE", 0, "R1000 R1001 - - W0008=05")]
    [DataRow("F6 FE", 0, "R1000 R1001 - R0003 - W0003=01")]
    [DataRow("AD 34 12", 0, "R1000 R1001 R1002 R1234")]
    [DataRow("8D 34 12", 0, "R1000 R1001 R1002 - W1234=33")]
    [DataRow("EE 34 12", 0, "R1000 R1001 R1002 R1234 - W1234=01")]
    [DataRow("BD FE 12", 0, "R1000 R1001 R1002 - R1303")]
    [DataRow("B9 01 12", 0, "R1000 R1001 R1002 - R120B")]
    [DataRow("9D FE 12", 0, "R1000 R1001 R1002 - - W1303=33")]
    [DataRow("FE FE 12", 0, "R1000 R1001 R1002 - R1303 - W1303=01")]
    [DataRow("A1 1B", 0, "R1000 R1001 - R0020 R0021 R12FE")]
    [DataRow("81 1B", 0, "R1000 R1001 - R0020 R0021 - W12FE=33")]
    [DataRow("B1 20", 0, "R1000 R1001 R0020 R0021 - R1308")]
    [DataRow("91 20", 0, "R1000 R1001 R0020 R0021 - - W1308=33")]
    [DataRow("4C 34 12", 0, "R1000 R1001 R1002")]
    [DataRow("6C FF 20", 0, "R1000 R1001 R1002 R20FF R2000")]
    [DataRow("B2 20", 0, "R1000 R1001 R0020 R0021")]
    [DataRow("20 34 12", 0, "R1000 R1001 - W005F=10 W005E=02 R1002")]
    [DataRow("02 20", 0, "R1000 R1001 - W005F=10 W005E=01 R0020 R0021")]
    [DataRow("22 34", 0, "R1000 R1001 - W005F=10 W005E=01")]
    [DataRow("60", 0, "R1000 R1001 - R0060 R0061 -")]
    [DataRow("40", 0, "R1000 R1001 - R0060 R0061 R0062")]
    [DataRow("48", 0, "R1000 R1001 W005F=33")]
    [DataRow("68", 0, "R1000 R1001 - R0060")]
    [DataRow("00", 0, "R1000 R1001 W005F=10 W005E=02 W005D=10 RFFF4 RFFF5")]
    [DataRow("90 10", 1, "R1000 R1001")]
    [DataRow("90 10", 0, "R1000 R1001 - -")]
    [DataRow("80 10", 0, "R1000 R1001 - -")]
    [DataRow("43 10", 0, "R1000 R1001 R1001 R1001")]
    [DataRow("53 10", 0, "R1000 R1001 R1001 R1001 - -")]
    [DataRow("47 40 10", 0, "R1000 R1001 R0040 R1002 R1002")]
    [DataRow("57 40 10", 0, "R1000 R1001 R0040 R1002 R1002 - -")]
    [DataRow("69 12", 0x20, "R1000 R1001 R0005 - W0005=12")]
    [DataRow("C9 12", 0x20, "R1000 R1001 R0005")]
    [DataRow("A9 12", 0x20, "R1000 R1001 - W0005=12")]
    [DataRow("65 40", 0x20, "R1000 R1001 R0040 R0005 - W0005=00")]
    [DataRow("C5 40", 0x20, "R1000 R1001 R0040 R0005")]
    [DataRow("A5 40", 0x20, "R1000 R1001 R0040 - W0005=00")]
    [DataRow("71 20", 0x20, "R1000 R1001 R0020 R0021 - R1308 R0005 - W0005=00")]
    public void EachCycleHasItsAccess(string code, int status, string expected)
    {
        M740Processor<M740TestBus> cpu = Create(code, (byte)status);
        cpu.A = 0x33;
        cpu.X = 0x05;
        cpu.Y = 0x0A;
        cpu.Bus.Memory[0x20] = 0xFE;
        cpu.Bus.Memory[0x21] = 0x12;
        Run(cpu).Should().Be(expected);
    }

    /// <summary>
    ///  Jumps, calls, branches and returns go where they say, a call's return address being that of its last byte.
    /// </summary>
    /// <param name="code">The instruction.</param>
    /// <param name="expected">The program counter after it.</param>
    [TestMethod]
    [DataRow("4C 34 12", 0x1234)]
    [DataRow("6C 40 00", 0x3412)]
    [DataRow("B2 40", 0x3412)]
    [DataRow("20 34 12", 0x1234)]
    [DataRow("02 40", 0x3412)]
    [DataRow("22 34", 0xFF34)]
    [DataRow("80 FE", 0x1000)]
    [DataRow("80 7F", 0x1081)]
    [DataRow("13 80", 0x0F82)]
    [DataRow("57 41 10", 0x1013)]
    [DataRow("B0 10", 0x1002)]
    [DataRow("60", 0x5679)]
    [DataRow("40", 0x7856)]
    [DataRow("00", 0x2211)]
    public void ControlGoesWhereItSays(string code, int expected)
    {
        M740Processor<M740TestBus> cpu = Create(code);
        cpu.Bus.Memory[0x40] = 0x12;
        cpu.Bus.Memory[0x41] = 0x34;
        cpu.Bus.Memory[0x60] = 0x78;
        cpu.Bus.Memory[0x61] = 0x56;
        cpu.Bus.Memory[0x62] = 0x78;
        cpu.Bus.Memory[0xFFF4] = 0x11;
        cpu.Bus.Memory[0xFFF5] = 0x22;
        if (code == "57 41 10") { cpu.Bus.Memory[0x41] = 0xFB; }
        Run(cpu);
        cpu.ProgramCounter.Should().Be((ushort)expected);
    }

    /// <summary>
    ///  Arithmetic, tests, shifts and single-bit instructions give their results and flags, on the accumulator
    ///  or memory.
    /// </summary>
    /// <param name="code">The instruction, on the accumulator, an operand or <c>$40</c>.</param>
    /// <param name="value">The accumulator and <c>$40</c> before it.</param>
    /// <param name="status">The flags before it.</param>
    /// <param name="result">The accumulator, or <c>$40</c> if it changed, after it.</param>
    /// <param name="flags">The flags after it.</param>
    [TestMethod]
    [DataRow("69 01", 0x7F, 0x00, 0x80, 0xC0)]
    [DataRow("69 00", 0xFF, 0x01, 0x00, 0x03)]
    [DataRow("69 27", 0x15, 0x09, 0x43, 0x08)]
    [DataRow("69 01", 0x99, 0x08, 0x00, 0x89)]
    [DataRow("E9 01", 0x80, 0x01, 0x7F, 0x41)]
    [DataRow("E9 01", 0x00, 0x01, 0xFF, 0x80)]
    [DataRow("E9 19", 0x42, 0x09, 0x23, 0x09)]
    [DataRow("E9 01", 0x00, 0x09, 0x99, 0x88)]
    [DataRow("C9 40", 0x40, 0x00, 0x40, 0x03)]
    [DataRow("C9 41", 0x40, 0x00, 0x40, 0x80)]
    [DataRow("09 0F", 0x70, 0x02, 0x7F, 0x00)]
    [DataRow("29 0F", 0x70, 0x00, 0x00, 0x02)]
    [DataRow("49 F0", 0x70, 0x00, 0x80, 0x80)]
    [DataRow("0A", 0xC1, 0x00, 0x82, 0x81)]
    [DataRow("4A", 0x81, 0x80, 0x40, 0x01)]
    [DataRow("2A", 0x80, 0x01, 0x01, 0x01)]
    [DataRow("6A", 0x01, 0x01, 0x80, 0x81)]
    [DataRow("1A", 0x00, 0x00, 0xFF, 0x80)]
    [DataRow("3A", 0xFF, 0x00, 0x00, 0x02)]
    [DataRow("44 40", 0x7F, 0x00, 0x80, 0x80)]
    [DataRow("82 40", 0x80, 0x01, 0x08, 0x01)]
    [DataRow("64 40", 0x80, 0x00, 0x80, 0x80)]
    [DataRow("24 40", 0x40, 0x00, 0x40, 0x40)]
    [DataRow("EB", 0x00, 0x02, 0x80, 0x02)]
    [DataRow("1B", 0x01, 0x00, 0x00, 0x00)]
    [DataRow("6F 40", 0x00, 0x02, 0x08, 0x02)]
    [DataRow("7F 40", 0xFF, 0x00, 0xF7, 0x00)]
    public void EachOperationGivesItsResult(string code, int value, int status, int result, int flags)
    {
        M740Processor<M740TestBus> cpu = Create(code, (byte)status);
        cpu.A = (byte)value;
        cpu.Bus.Memory[0x40] = (byte)value;
        Run(cpu);
        (cpu.Bus.Memory[0x40] != value ? cpu.Bus.Memory[0x40] : cpu.A).Should().Be((byte)result);
        cpu.Status.Should().Be((byte)flags);
    }

    /// <summary>
    ///  Transfers, counts, loads, pulls and compares use the register they name, and set the flags from the result,
    ///  but for <c>TXS</c>.
    /// </summary>
    /// <param name="code">The instruction, or a few.</param>
    /// <param name="expected">A, X, Y, S and the flags after it, from 81, 42, 00, 5F and 00.</param>
    [TestMethod]
    [DataRow("AA", "81 81 00 5F 80")]
    [DataRow("A8", "81 42 81 5F 80")]
    [DataRow("BA", "81 5F 00 5F 00")]
    [DataRow("8A", "42 42 00 5F 00")]
    [DataRow("A2 80 9A 38", "81 80 00 80 81")]
    [DataRow("A2 00 A8 9A", "81 00 81 00 80")]
    [DataRow("98", "00 42 00 5F 02")]
    [DataRow("E8", "81 43 00 5F 00")]
    [DataRow("C8", "81 42 01 5F 00")]
    [DataRow("CA", "81 41 00 5F 00")]
    [DataRow("88", "81 42 FF 5F 80")]
    [DataRow("A9 7F", "7F 42 00 5F 00")]
    [DataRow("A2 80", "81 80 00 5F 80")]
    [DataRow("A0 7F", "81 42 7F 5F 00")]
    [DataRow("E0 42", "81 42 00 5F 03")]
    [DataRow("C0 01", "81 42 00 5F 80")]
    [DataRow("68", "C3 42 00 60 80")]
    [DataRow("28", "81 42 00 60 C3")]
    public void RegistersTakeTheirResults(string code, string expected)
    {
        M740Processor<M740TestBus> cpu = Create(code + "FF");
        (cpu.A, cpu.X, cpu.Y) = (0x81, 0x42, 0x00);
        cpu.Bus.Memory[0x60] = 0xC3;
        for (int i = 0; i < 5 && cpu.Bus.Memory[cpu.ProgramCounter] != 0xFF; i++) { Run(cpu); }
        $"{cpu.A:X2} {cpu.X:X2} {cpu.Y:X2} {cpu.S:X2} {cpu.Status:X2}".Should().Be(expected);
    }

    /// <summary>
    ///  Each store writes its register, and <c>PHP</c> the flags.
    /// </summary>
    /// <param name="code">The instruction.</param>
    /// <param name="address">Where it writes.</param>
    /// <param name="expected">What it writes.</param>
    [TestMethod]
    [DataRow("85 40", 0x40, 0x11)]
    [DataRow("86 40", 0x40, 0x22)]
    [DataRow("84 40", 0x40, 0x33)]
    [DataRow("48", 0x5F, 0x11)]
    [DataRow("08", 0x5F, 0xC1)]
    public void StoresWriteTheirRegisters(string code, int address, int expected)
    {
        M740Processor<M740TestBus> cpu = Create(code, status: 0xC1);
        (cpu.A, cpu.X, cpu.Y) = (0x11, 0x22, 0x33);
        Run(cpu);
        cpu.Bus.Memory[address].Should().Be((byte)expected);
        cpu.Status.Should().Be(0xC1);
    }

    /// <summary>
    ///  Each flag instruction changes its flag alone.
    /// </summary>
    /// <param name="opcode">The instruction.</param>
    /// <param name="flag">Its flag.</param>
    /// <param name="set">Whether it sets it.</param>
    [TestMethod]
    [DataRow(0x18, 0x01, false)]
    [DataRow(0x38, 0x01, true)]
    [DataRow(0x58, 0x04, false)]
    [DataRow(0x78, 0x04, true)]
    [DataRow(0xD8, 0x08, false)]
    [DataRow(0xF8, 0x08, true)]
    [DataRow(0x12, 0x20, false)]
    [DataRow(0x32, 0x20, true)]
    [DataRow(0xB8, 0x40, false)]
    public void FlagInstructionsChangeTheirFlag(int opcode, int flag, bool set)
    {
        M740Processor<M740TestBus> cpu = Create($"{opcode:X2}", (byte)(set ? 0x00 : 0xFF));
        Run(cpu);
        cpu.Status.Should().Be((byte)(set ? flag : 0xFF & ~flag));
    }

    /// <summary>
    ///  Each conditional branch is taken on its flag's level alone.
    /// </summary>
    /// <param name="opcode">The branch.</param>
    /// <param name="flag">Its flag.</param>
    /// <param name="onSet">Whether it is taken with the flag set.</param>
    [TestMethod]
    [DataRow(0x10, 0x80, false)]
    [DataRow(0x30, 0x80, true)]
    [DataRow(0x50, 0x40, false)]
    [DataRow(0x70, 0x40, true)]
    [DataRow(0x90, 0x01, false)]
    [DataRow(0xB0, 0x01, true)]
    [DataRow(0xD0, 0x02, false)]
    [DataRow(0xF0, 0x02, true)]
    public void BranchesTestTheirFlag(int opcode, int flag, bool onSet)
    {
        foreach (int status in (int[])[flag, 0xFF & ~flag])
        {
            M740Processor<M740TestBus> cpu = Create($"{opcode:X2} 10", (byte)status);
            Run(cpu);
            bool taken = (status == flag) == onSet;
            cpu.ProgramCounter.Should().Be((ushort)(taken ? 0x1012 : 0x1002));
        }
    }

    /// <summary>
    ///  With T set, each arithmetic instruction works on the byte X points at, and sets its flags.
    /// </summary>
    /// <param name="code">The instruction.</param>
    /// <param name="result">The byte after it, from <c>$3C</c>.</param>
    /// <param name="flags">The flags after it, from T and C.</param>
    [TestMethod]
    [DataRow("09 81", 0xBD, 0xA1)]
    [DataRow("29 81", 0x00, 0x23)]
    [DataRow("49 81", 0xBD, 0xA1)]
    [DataRow("49 0F", 0x33, 0x21)]
    [DataRow("69 01", 0x3E, 0x20)]
    [DataRow("A9 81", 0x81, 0xA1)]
    [DataRow("C9 3D", 0x3C, 0xA0)]
    [DataRow("E9 3D", 0xFF, 0xA0)]
    public void MemoryModeGivesItsResult(string code, int result, int flags)
    {
        M740Processor<M740TestBus> cpu = Create(code, status: 0x21);
        (cpu.A, cpu.X) = (0x55, 0x40);
        cpu.Bus.Memory[0x40] = 0x3C;
        Run(cpu);
        cpu.Bus.Memory[0x40].Should().Be((byte)result);
        cpu.Status.Should().Be((byte)flags);
        cpu.A.Should().Be(0x55);
    }

    /// <summary>
    ///  With T set, arithmetic works on the byte that X points at, and leaves the accumulator alone.
    /// </summary>
    [TestMethod]
    public void MemoryModeLeavesTheAccumulator()
    {
        M740Processor<M740TestBus> cpu = Create("32 69 05 C9 25 12 69 05");
        cpu.A = 0x11;
        cpu.X = 0x40;
        cpu.Bus.Memory[0x40] = 0x20;
        for (int i = 0; i < 3; i++) { Run(cpu); }
        cpu.Bus.Memory[0x40].Should().Be(0x25);
        cpu.Status.Should().Be(0x23, "T is set, and the byte equals the operand");
        cpu.A.Should().Be(0x11);
        for (int i = 0; i < 2; i++) { Run(cpu); }
        cpu.A.Should().Be(0x17, "the compare set the carry");
    }

    /// <summary>
    ///  An interrupt waits for the interrupt disable flag, then stacks the next instruction's address and the flags,
    ///  with B clear, and <c>RTI</c> takes them back.
    /// </summary>
    [TestMethod]
    public void InterruptsStackAndReturn()
    {
        M740Processor<M740TestBus> cpu = Create("58 EA EA", status: 0x15);
        cpu.Bus.Memory[0xFFFB] = 0x20;
        cpu.Bus.Memory[0x2000] = 0x40;
        cpu.Bus.InterruptPending = true;
        Run(cpu).Should().Be("R1000 R1001", "the flag is set");
        Run(cpu).Should().Be("- - W005F=10 W005E=01 W005D=01 RFFFA RFFFB");
        cpu.ProgramCounter.Should().Be(0x2000);
        cpu.Status.Should().Be(0x05);
        Run(cpu);
        cpu.ProgramCounter.Should().Be(0x1001);
        cpu.Status.Should().Be(0x01);
        cpu.S.Should().Be(0x5F);
    }

    /// <summary>
    ///  <c>BRK</c> sets B and stacks the flags with it, then sets the interrupt disable flag, and leaves D alone.
    /// </summary>
    /// <param name="before">The status register before it.</param>
    /// <param name="stacked">The flags it stacks.</param>
    /// <param name="after">The status register after it.</param>
    [TestMethod]
    [DataRow(0x00, 0x10, 0x14)]
    [DataRow(0x08, 0x18, 0x1C)]
    public void BreakSetsItsFlags(int before, int stacked, int after)
    {
        M740Processor<M740TestBus> cpu = Create("00", status: (byte)before);
        Run(cpu);
        cpu.Bus.Memory[0x5D].Should().Be((byte)stacked);
        cpu.Status.Should().Be((byte)after);
    }

    /// <summary>
    ///  Reset takes seven cycles, reads its vector last, and sets the interrupt disable flag; the address bits a chip
    ///  lacks are dropped.
    /// </summary>
    [TestMethod]
    public void ResetReadsItsVector()
    {
        M740TestBus bus = new();
        bus.Memory[0x1FFE] = 0x34;
        bus.Memory[0x1FFF] = 0xF4;
        M740Processor<M740TestBus> cpu = new(bus, addressMask: 0x1FFF);
        Run(cpu).Should().Be("- - - - - R1FFE R1FFF");
        cpu.ProgramCounter.Should().Be(0x1434);
        cpu.Status.Should().Be(0x04);
    }

    /// <summary>
    ///  <c>STP</c> stops the processor until the chip lets it go on.
    /// </summary>
    [TestMethod]
    public void StopWaitsForTheChip()
    {
        M740Processor<M740TestBus> cpu = Create("42 E8");
        Run(cpu);
        cpu.IsStopped.Should().BeTrue();
        cpu.Step();
        cpu.Cycles.Should().Be(2);
        cpu.Resume();
        Run(cpu);
        cpu.X.Should().Be(1);
    }
}
