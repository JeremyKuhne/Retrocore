// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I80186;
using Retrocore.Cpu.I80286;
using Retrocore.Cpu.I8086;

namespace Retrocore.Tests;

/// <summary>
///  What the 80186's instructions do to the registers and memory is what they do on the 80286's core in real mode,
///  which <c>I80286ConformanceTests</c> holds to captures of a real one. Of the 80186 no such captures were found.
/// </summary>
[TestClass]
public class I80186AgreementTests
{
    private const I8086Flags Arithmetic = I8086Flags.Carry
        | I8086Flags.Parity
        | I8086Flags.Auxiliary
        | I8086Flags.Zero
        | I8086Flags.Sign
        | I8086Flags.Overflow;

    /// <summary>
    ///  Each opcode does the same with random operands, registers and memory.
    /// </summary>
    /// <param name="first">The first of 16 opcodes.</param>
    [TestMethod]
    [DataRow(0x00)]
    [DataRow(0x10)]
    [DataRow(0x20)]
    [DataRow(0x30)]
    [DataRow(0x40)]
    [DataRow(0x50)]
    [DataRow(0x60)]
    [DataRow(0x70)]
    [DataRow(0x80)]
    [DataRow(0x90)]
    [DataRow(0xA0)]
    [DataRow(0xB0)]
    [DataRow(0xC0)]
    [DataRow(0xD0)]
    [DataRow(0xE0)]
    [DataRow(0xF0)]
    public void InstructionsDoWhatTheI80286sDo(int first)
    {
        Random random = new(first);
        for (int opcode = first; opcode < first + 16; opcode++)
        {
            // Prefixes, HLT and WAIT, what neither or only the 80286 has, the coprocessor's, and PUSH SP, which
            // differs.
            if (opcode is 0x26 or 0x2E or 0x36 or 0x3E or 0x54 or 0x0F or 0x9B or 0xF4
                || opcode is (>= 0x63 and <= 0x67) or (>= 0xD8 and <= 0xDF) or (>= 0xF0 and <= 0xF3))
            {
                continue;
            }

            int compared = 0;
            for (int index = 0; index < 400; index++) { compared += Compare((byte)opcode, random) ? 1 : 0; }
            compared.Should().BeGreaterThan(20, $"${opcode:X2} can be compared");
        }
    }

    private static bool Compare(byte opcode, Random random)
    {
        byte[] operands = new byte[6];
        random.NextBytes(operands);
        int field = operands[0] >> 3 & 7;
        bool isRegister = operands[0] >= 0xC0;

        // The 80286 takes interrupt 6 where the reg field names nothing, and pushes SP as it was.
        if ((opcode is 0x8C or 0x8E && field > 3)
            || (opcode is 0x8F or 0xC6 or 0xC7 && field != 0)
            || (opcode == 0xFE && field is > 1 and < 7)
            || (opcode == 0xFF && operands[0] == 0xF4))
        {
            return false;
        }

        // The 80286 has five bits for ENTER's level.
        if (opcode == 0xC8) { operands[2] &= 0x1F; }
        List<byte> program = [];
        if (random.Next(4) == 0) { program.Add((byte)(0x26 + 8 * random.Next(4))); }
        bool isString = opcode is (>= 0x6C and <= 0x6F) or (>= 0xA4 and <= 0xA7) or (>= 0xAA and <= 0xAF);
        if (isString && random.Next(2) == 0) { program.Add((byte)(0xF2 + random.Next(2))); }
        program.Add(opcode);
        int opcodeIndex = program.Count - 1;
        program.AddRange(operands);
        byte[] bytes = [opcode, .. operands];
        if (Disassembler.TryDecode(bytes, 0, I80186Isa.InstructionSet, out DisassembledInstruction decoded))
        {
            program.RemoveRange(opcodeIndex + decoded.Size, bytes.Length - decoded.Size);
        }

        I8086Registers registers = new()
        {
            AX = Word(),
            BX = Word(),
            CX = isString || opcode is 0xD2 or 0xD3 ? (ushort)random.Next(isString ? 8 : 64) : Word(),
            DX = opcode is 0xF6 or 0xF7 ? (ushort)random.Next(16) : Word(),
            SI = Word(),
            DI = Word(),
            BP = Word(),
            SP = Word(),
            CS = (ushort)random.Next(0x1000, 0x4000),
            DS = (ushort)random.Next(0x1000, 0xF000),
            ES = (ushort)random.Next(0x1000, 0xF000),
            SS = (ushort)random.Next(0x1000, 0xF000),
            IP = (ushort)random.Next(0xFF00),
            Flags = (I8086Flags)random.Next(0x1000) & (Arithmetic | I8086Flags.Direction | I8086Flags.InterruptEnable)
        };

        // The 80286 carries from AL into AH here. The 80186's manual adds to each by itself.
        if (opcode is 0x37 or 0x3F) { registers.AX = (ushort)(registers.AX & 0xFF7F | 0x10); }
        int seed = random.Next();
        RealModeMemory expectedMemory = new(seed, program, registers);
        RealModeMemory actualMemory = new(seed, program, registers);
        I80286Processor<RealModeMemory> expected = new(expectedMemory)
        {
            Registers = new()
            {
                AX = registers.AX,
                BX = registers.BX,
                CX = registers.CX,
                DX = registers.DX,
                SI = registers.SI,
                DI = registers.DI,
                BP = registers.BP,
                SP = registers.SP,
                CS = registers.CS,
                DS = registers.DS,
                ES = registers.ES,
                SS = registers.SS,
                IP = registers.IP,
                Flags = (I80286Flags)registers.Flags
            }
        };

        I80186Processor<RealModeMemory> actual = new(actualMemory) { Registers = registers };
        expected.StepInstruction(4096);
        actual.StepInstruction(4096).Stop.Should().NotBe(StepStop.BudgetExhausted);
        I80286Registers old = expected.Registers;
        I8086Registers now = actual.Registers;

        // Only NOPs follow, and time for the last writes and for the trap that POPF can turn on.
        expected.Run(100);
        actual.Run(100);

        // A fault that the 80186 doesn't have, for a word at the end of a segment, and the range in which the 80286's
        // IDIV doesn't notice that the quotient is too large.
        bool interrupted = old.CS == RealModeMemory.HandlerSegment;
        if (expected.IsShutDown || (interrupted && old.IP is (8 * 16) or (13 * 16))) { return false; }
        if (opcode is 0xF6 or 0xF7 && now.CS == RealModeMemory.HandlerSegment && !interrupted)
        {
            (opcode == 0xF6 ? (byte)old.AX << 8 : old.AX).Should().Be(0x8000);
            return false;
        }

        string text = $"{Convert.ToHexString([.. program])} with {registers}";
        now.CS.Should().Be(old.CS, text);
        now.IP.Should().Be(old.IP, text);
        I8086Flags defined = ~(interrupted && old.IP == 0 ? Arithmetic : Undefined(opcode, field));
        ((I8086Flags)old.Flags & defined).Should().Be(now.Flags & defined, text);
        if (!interrupted) { (now.Flags & ~defined).Should().Be(registers.Flags & ~defined, text); }
        (now with { Flags = I8086Flags.None }).Should().Be(
            new I8086Registers
            {
                AX = old.AX,
                BX = old.BX,
                CX = old.CX,
                DX = old.DX,
                SI = old.SI,
                DI = old.DI,
                BP = old.BP,
                SP = old.SP,
                CS = old.CS,
                DS = old.DS,
                ES = old.ES,
                SS = old.SS,
                IP = old.IP
            },
            text);

        // The 80286 takes interrupt 13 at the end of a segment, which the NOPs can reach.
        if (old.IP > 0xFF00) { return true; }

        // The 80286's divide error, BOUND and undefined opcode return to the instruction itself, and a division leaves
        // flags of its own.
        if (interrupted && old.IP is 0 or (5 * 16) or (6 * 16))
        {
            foreach (int below in (int[])[1, 2, 5, 6])
            {
                uint pushed = Physical(registers.SS, (ushort)(registers.SP - below));
                actualMemory.Written.Remove(pushed);
                expectedMemory.Written.Remove(pushed);
            }
        }

        // The 80186 sets the top four bits of the flags word it pushes.
        int depth = opcode switch
        {
            0x9D => 2,
            0xCF => 6,
            _ => 0
        };

        uint flags = Physical(registers.SS, (ushort)(registers.SP + depth - 1));
        if ((opcode is 0x9C or 0x9D or 0xCF || interrupted) && actualMemory.Written.ContainsKey(flags))
        {
            actualMemory.Written[flags] &= 0x0F;
        }

        actualMemory.Changes.Should().BeEquivalentTo(expectedMemory.Changes, text);
        return true;

        ushort Word() => (ushort)random.Next(0x1_0000);
    }

    // The flags that Intel leaves undefined, which the 80186's core leaves alone. OF is undefined too after a shift by
    // more than one, and is compared because the core sets it as the 80286's does.
    private static I8086Flags Undefined(byte opcode, int field) =>
        opcode switch
        {
            < 0x40 when (opcode & 7) < 6 => opcode >> 3 is 1 or 4 or 6 ? I8086Flags.Auxiliary : I8086Flags.None,
            0x27 or 0x2F => I8086Flags.Overflow,
            0x37 or 0x3F => Arithmetic & ~(I8086Flags.Carry | I8086Flags.Auxiliary),
            0x69 or 0x6B => Arithmetic & ~(I8086Flags.Carry | I8086Flags.Overflow),
            >= 0x80 and <= 0x83 => field is 1 or 4 or 6 ? I8086Flags.Auxiliary : I8086Flags.None,
            0x84 or 0x85 or 0xA8 or 0xA9 => I8086Flags.Auxiliary,
            0xC0 or 0xC1 or (>= 0xD0 and <= 0xD3) => field >= 4 ? I8086Flags.Auxiliary : I8086Flags.None,
            0xD4 or 0xD5 => I8086Flags.Carry | I8086Flags.Auxiliary | I8086Flags.Overflow,
            0xF6 or 0xF7 => field switch
            {
                < 2 => I8086Flags.Auxiliary,
                4 or 5 => Arithmetic & ~(I8086Flags.Carry | I8086Flags.Overflow),
                > 5 => Arithmetic,
                _ => I8086Flags.None
            },
            _ => I8086Flags.None
        };

    private static uint Physical(ushort segment, ushort offset) =>
        RealModeMemory.Physical(segment, offset);
}
