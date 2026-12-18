// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Emulator programs, assembled by <see cref="AltoEmulatorAssembler"/>, run by the SDK's ROM0 on
///  <see cref="AltoMachine"/>, against the instructions' descriptions in the <i>Alto Hardware Manual</i>'s section 3.1.
/// </summary>
/// <remarks>
///  <para>
///   The standard microcode keeps PC in R6 and AC0-AC3 in R3-R0 (section 3.1); each program starts at its label
///   <c>start</c> from the emulator's main loop, with no interrupts waiting, and ends when the emulator is about to
///   fetch the instruction at a label <c>halt</c> (or, for single instructions, the word after or the one after that).
///  </para>
/// </remarks>
[TestClass]
public class AltoEmulatorProgramTests
{
    private static readonly Lazy<int> s_emuStart = new(() => AltoSdkMicrocode.AssembleRom0().Labels["EmuStart"]);

    /// <summary>
    ///  Page 0, relative, base register and indirect addressing (3.1's effective address).
    /// </summary>
    [TestMethod]
    public void LoadsAndStores()
    {
        AltoMachine alto = Run("""
            .LOC 20
            p0:     123
            ptr:    target
            .LOC 1000
            start:  LDA 0 p0
                    LDA 1 near
                    LDA 2 @ptr
                    LDA 3 tablePointer
                    STA 0 2,3
                    LDA 0 1,3
            halt:   JMP halt
            near:   4567
            tablePointer: table
            table:  11
                    22
                    0
            target: 7777
            """, out AltoEmulatorAssembly assembly);

        Accumulator(alto, 0).Should().Be(0x12, "AC0 = table[1], 22B");
        Accumulator(alto, 1).Should().Be(0x977, "AC1 = 4567B");
        Accumulator(alto, 2).Should().Be(0xFFF, "AC2 = rv(rv(ptr)), 7777B");
        Accumulator(alto, 3).Should().Be(assembly.Labels["table"]);
        alto.Memory.Bank(0)[assembly.Labels["table"] + 2].Should().Be(0x53, "STA stored 123B at table+2");

        // The last reference was LDA 0 1,3's, of table+1 (the run stops before halt is fetched): MEAR shadows MAR,
        // though the processor reads table+1 XOR 1 as well.
        alto.Memory.Read(0, AltoMemory.ErrorAddress, extended: false).Should().Be(
            (ushort)(assembly.Labels["table"] + 1));
    }

    /// <summary>
    ///  JSR saves the return in AC3, ISZ and DSZ count and skip at zero.
    /// </summary>
    [TestMethod]
    public void SubroutinesAndCounting()
    {
        AltoMachine alto = Run("""
            .LOC 1000
            start:  LDA 0 count
            loop:   JSR sub
                    DSZ count
                    JMP loop
            halt:   JMP halt
            sub:    ISZ calls
                    JMP 0,3
            count:  5
            calls:  0
            """, out AltoEmulatorAssembly assembly);

        ushort[] memory = alto.Memory.Bank(0).ToArray();
        memory[assembly.Labels["calls"]].Should().Be(5);
        memory[assembly.Labels["count"]].Should().Be(0);
        Accumulator(alto, 0).Should().Be(5);
        Accumulator(alto, 3).Should().Be((ushort)(assembly.Labels["loop"] + 1), "JSR left AC3 at the word after it");
    }

    /// <summary>
    ///  JSRII and JSRIS jump through two levels of pointers, leaving the return in AC3.
    /// </summary>
    [TestMethod]
    public void DoubleIndirectCalls()
    {
        AltoMachine alto = Run("""
            .LOC 1000
            start:  JSRII pointer
                    LDA 2 tablePointer
                    JSRIS 1
            halt:   JMP halt
            first:  SUBZL 0 0
                    JMP 0,3
            second: SUBZL 1 1
                    INC 1 1
                    JMP 0,3
            pointer: firstPointer
            firstPointer: first
            tablePointer: table
            table:  0
                    secondPointer
            secondPointer: second
            """, out AltoEmulatorAssembly assembly);

        Accumulator(alto, 0).Should().Be(1, "JSRII reached first");
        Accumulator(alto, 1).Should().Be(2, "JSRIS reached second");
        Accumulator(alto, 3).Should().Be(assembly.Labels["halt"]);
    }

    /// <summary>
    ///  Every arithmetic group instruction, from random accumulators and carry, against the manual's carry generator,
    ///  function generator, shifter, skip sensor and no-load switch (figure 4).
    /// </summary>
    [TestMethod]
    public void ArithmeticGroup()
    {
        Random random = new(1979);
        AltoMachine alto = new();
        for (int i = 0; i < 2000; i++)
        {
            ushort instruction = (ushort)(0x8000 | random.Next(0x8000));
            ushort[] accumulators = [.. Enumerable.Range(0, 4).Select(_ => RandomWord(random))];
            bool carry = random.Next(2) != 0;

            (ushort[] expected, bool expectedCarry, bool skips) = Arithmetic(instruction, accumulators, carry);
            bool skipped = RunOne(alto, [instruction], accumulators, carry);

            string text = $"{Convert.ToString(instruction, 8)} ({AltoEmulatorDisassembler.Disassemble(instruction)})";
            skipped.Should().Be(skips, text);
            Enumerable.Range(0, 4).Select(ac => Accumulator(alto, ac)).Should().Equal(expected, text);
            alto.Engine.Carry.Should().Be(expectedCarry, text);
        }
    }

    /// <summary>
    ///  MUL: AC0,AC1 = AC1 × AC2 + AC0, unsigned, AC2 unchanged.
    /// </summary>
    [TestMethod]
    public void Multiply()
    {
        Random random = new(1980);
        AltoMachine alto = new();
        for (int i = 0; i < 100; i++)
        {
            ushort[] accumulators = [RandomWord(random), RandomWord(random), RandomWord(random), RandomWord(random)];
            uint product = ((uint)accumulators[1] * accumulators[2]) + accumulators[0];
            RunOne(alto, [0x6210], accumulators, random.Next(2) != 0);

            Accumulator(alto, 0).Should().Be((ushort)(product >> 16));
            Accumulator(alto, 1).Should().Be((ushort)product);
            Accumulator(alto, 2).Should().Be(accumulators[2]);
        }
    }

    /// <summary>
    ///  DIV: AC0,AC1 ÷ AC2, quotient in AC1 and remainder in AC0, skipping unless AC0 &gt; AC2 (overflow).
    /// </summary>
    [TestMethod]
    public void Divide()
    {
        Random random = new(1981);
        AltoMachine alto = new();
        for (int i = 0; i < 100; i++)
        {
            ushort divisor = (ushort)random.Next(1, 0x10000);
            ushort high = (ushort)random.Next(divisor);
            ushort[] accumulators = [high, RandomWord(random), divisor, RandomWord(random)];
            uint dividend = ((uint)high << 16) | accumulators[1];

            RunOne(alto, [0x6211], accumulators, random.Next(2) != 0).Should().BeTrue("DIV skips without overflow");
            Accumulator(alto, 1).Should().Be((ushort)(dividend / divisor));
            Accumulator(alto, 0).Should().Be((ushort)(dividend % divisor));
            Accumulator(alto, 2).Should().Be(divisor);
        }

        ushort[] overflow = [0x8000, 0x1234, 0x7FFF, 0];
        RunOne(alto, [0x6211], overflow, carry: false).Should().BeFalse("AC0 > AC2 is overflow, which doesn't skip");
    }

    /// <summary>
    ///  CYCLE n rotates AC0 left by n, or by AC1's bits 12-15 when n is 0.
    /// </summary>
    [TestMethod]
    public void Cycle()
    {
        Random random = new(1982);
        AltoMachine alto = new();
        for (int i = 0; i < 64; i++)
        {
            int count = i & 0xF;
            ushort[] accumulators = [RandomWord(random), RandomWord(random), RandomWord(random), RandomWord(random)];
            int amount = count == 0 ? accumulators[1] & 0xF : count;
            ushort expected = (ushort)((accumulators[0] << amount) | (accumulators[0] >> (16 - amount)));

            RunOne(alto, [(ushort)(0x6000 | count)], accumulators, carry: false);
            Accumulator(alto, 0).Should().Be(expected, $"CYCLE {count} of {accumulators[0]:X4}, AC1 {accumulators[1]:X4}");
        }
    }

    // AC0-AC3 are R3-R0.
    private static ushort Accumulator(AltoMachine alto, int accumulator) => alto.Engine.R[3 - accumulator];

    private static ushort RandomWord(Random random) => (ushort)random.Next(0x10000);

    private static AltoMachine Run(string source, out AltoEmulatorAssembly assembly)
    {
        assembly = AltoEmulatorAssembler.Assemble(source, "test.asm");
        assembly.Succeeded.Should().BeTrue(string.Join("\n", assembly.Diagnostics));

        AltoMachine alto = new();
        Span<ushort> memory = alto.Memory.Bank(0);
        for (int address = 0; address < AltoMemory.IoPage; address++)
        {
            if (assembly.Lines[address] != 0)
            {
                memory[address] = assembly.Words[address];
            }
        }

        Start(alto, assembly.Labels["start"]);
        RunTo(alto, [assembly.Labels["halt"]]);
        return alto;
    }

    // Runs instructions at 1000B with the given accumulators and carry; true if they skipped the word after them.
    private static bool RunOne(AltoMachine alto, ushort[] instructions, ushort[] accumulators, bool carry)
    {
        const ushort Origin = 0x200;
        Span<ushort> memory = alto.Memory.Bank(0);
        instructions.CopyTo(memory[Origin..]);
        ushort after = (ushort)(Origin + instructions.Length);

        // JMP . at both the word after and the one after that.
        memory[after] = 0x0100;
        memory[after + 1] = 0x0100;
        for (int ac = 0; ac < 4; ac++)
        {
            alto.Engine.R[3 - ac] = accumulators[ac];
        }

        alto.Engine.Carry = carry;
        Start(alto, Origin);
        return RunTo(alto, [after, (ushort)(after + 1)]) != after;
    }

    private static void Start(AltoMachine alto, ushort pc)
    {
        // PC is R6; NWW, the interrupts waiting, is R4.
        alto.Engine.R[6] = pc;
        alto.Engine.R[4] = 0;
        alto.Engine.Skip = false;
        ICpuDebugView view = alto.Engine;
        view.TrySetRegister("BANK", (uint)AltoMicrocodeBank.Rom0);
        view.TrySetRegister("PC", (uint)s_emuStart.Value);
    }

    // Runs until the emulator's main loop is about to fetch one of the addresses, and returns it.
    private static ushort RunTo(AltoMachine alto, ushort[] halts)
    {
        int emuStart = s_emuStart.Value;
        for (int step = 0; step < 200_000; step++)
        {
            alto.Step();
            if (alto.Engine.InstructionAddress == emuStart && alto.Engine.InstructionBank == AltoMicrocodeBank.Rom0)
            {
                ushort fetch = (ushort)(alto.Engine.R[6] + (alto.Engine.Skip ? 1 : 0));
                if (halts.Contains(fetch))
                {
                    return fetch;
                }
            }
        }

        Assert.Fail("The program didn't reach its end.");
        return 0;
    }

    // Section 3.1, figure 4: the carry generator, function generator, shifter, skip sensor and no-load switch.
    private static (ushort[] Accumulators, bool Carry, bool Skips) Arithmetic(
        ushort instruction,
        ushort[] accumulators,
        bool carry)
    {
        int sourceAc = (instruction >> 13) & 3;
        int destinationAc = (instruction >> 11) & 3;
        int function = (instruction >> 8) & 7;
        int shift = (instruction >> 6) & 3;
        int carryField = (instruction >> 4) & 3;
        bool noLoad = (instruction & 8) != 0;
        int skip = instruction & 7;

        int source = accumulators[sourceAc];
        int destination = accumulators[destinationAc];
        bool c = carryField switch
        {
            0 => carry,
            1 => false,
            2 => true,
            _ => !carry,
        };

        int result;
        switch (function)
        {
            case 0:
                result = ~source & 0xFFFF;
                break;
            case 1:
                result = -source & 0xFFFF;
                c ^= source == 0;
                break;
            case 2:
                result = source;
                break;
            case 3:
                result = (source + 1) & 0xFFFF;
                c ^= source == 0xFFFF;
                break;
            case 7:
                result = source & destination;
                break;
            default:
                int sum = function switch
                {
                    4 => destination + (~source & 0xFFFF),
                    5 => destination + (~source & 0xFFFF) + 1,
                    _ => destination + source,
                };

                result = sum & 0xFFFF;
                c ^= sum > 0xFFFF;
                break;
        }

        switch (shift)
        {
            case 1:
                (result, c) = (((result << 1) | (c ? 1 : 0)) & 0xFFFF, (result & 0x8000) != 0);
                break;
            case 2:
                (result, c) = ((result >> 1) | (c ? 0x8000 : 0), (result & 1) != 0);
                break;
            case 3:
                result = ((result << 8) | (result >> 8)) & 0xFFFF;
                break;
        }

        bool skips = skip switch
        {
            0 => false,
            1 => true,
            2 => !c,
            3 => c,
            4 => result == 0,
            5 => result != 0,
            6 => !c || result == 0,
            _ => c && result != 0,
        };

        ushort[] after = (ushort[])accumulators.Clone();
        if (noLoad)
        {
            return (after, carry, skips);
        }

        after[destinationAc] = (ushort)result;
        return (after, c, skips);
    }
}
