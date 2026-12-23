// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M740;
using Retrocore.Debug.Language;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The MELPS 740's instruction set: its native assembly syntax, disassembler, documentation and effects, against the
///  "MELPS 740 Series Software Manual" (Mitsubishi, 1989) and the processor.
/// </summary>
[TestClass]
public class M740AssemblerTests
{
    private const int Start = 0x1000;

    /// <summary>
    ///  The instructions encode to the manual's bytes.
    /// </summary>
    /// <param name="source">The instruction, assembled at <c>$1000</c>.</param>
    /// <param name="expected">The encoded bytes as hex pairs.</param>
    [TestMethod]
    [DataRow("lda #$12", "A9 12")]
    [DataRow("lda $12", "A5 12")]
    [DataRow("lda $1234", "AD 34 12")]
    [DataRow("lda ($12,x)", "A1 12")]
    [DataRow("lda ($12),y", "B1 12")]
    [DataRow("stx $12,y", "96 12")]
    [DataRow("inc a", "3A")]
    [DataRow("dec a", "1A")]
    [DataRow("bbs 0,a,$1000", "03 FE")]
    [DataRow("bbs 5,a,$1010", "A3 0E")]
    [DataRow("bbc 7,a,$1002", "F3 00")]
    [DataRow("bbs 0,$20,$1003", "07 20 00")]
    [DataRow("bbs 5,$20,$1010", "A7 20 0D")]
    [DataRow("bbc 7,$20,$1000", "F7 20 FD")]
    [DataRow("seb 3,a", "6B")]
    [DataRow("clb 3,a", "7B")]
    [DataRow("seb 7,$20", "EF 20")]
    [DataRow("clb 0,$20", "1F 20")]
    [DataRow("ldm #$34,$20", "3C 34 20")]
    [DataRow("com $20", "44 20")]
    [DataRow("tst $20", "64 20")]
    [DataRow("rrf $20", "82 20")]
    [DataRow("bra $1000", "80 FE")]
    [DataRow("jsr $1234", "20 34 12")]
    [DataRow("jsr ($20)", "02 20")]
    [DataRow(@"jsr \$1F00", "22 00")]
    [DataRow(@"jsr \$1FFF", "22 FF")]
    [DataRow("jmp ($20)", "B2 20")]
    [DataRow("jmp ($1234)", "6C 34 12")]
    [DataRow("set", "32")]
    [DataRow("clt", "12")]
    [DataRow("stp", "42")]
    [DataRow("slw", "C2")]
    [DataRow("fst", "E2")]
    public void EncodesInstructions(string source, string expected)
    {
        AssemblyResult result = Assemble(source, expected.Split(' ').Length);
        result.Diagnostics.Should().BeEmpty();
        Hex(result.Sections[0].Bytes.Span).Should().Be(expected);
    }

    /// <summary>
    ///  Operands the CPU does not have are diagnosed, once and with what is wrong.
    /// </summary>
    /// <param name="source">The invalid instruction.</param>
    /// <param name="message">Substring expected in the diagnostic.</param>
    [TestMethod]
    [DataRow("seb 8,a", "Bit number must be 0-7.")]
    [DataRow("bbs 8,$20,$1000", "Bit number must be 0-7.")]
    [DataRow("bbs 1,$20,$1100", "Branch target")]
    [DataRow(@"jsr \$1EFF", "The special page is $1F00-$1FFF.")]
    [DataRow(@"jsr \$FF00", "The special page is $1F00-$1FFF.")]
    [DataRow("seb 1,$1234", "byte")]
    [DataRow("stz $20", "stz")]
    [DataRow("phx", "phx")]
    [DataRow("rmb3 $20", "rmb3")]
    public void DiagnosesInvalidInstructions(string source, string message)
    {
        AssemblyResult result = Assemble(source, size: 3);
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().ContainEquivalentOf(message);
    }

    /// <summary>
    ///  Every opcode disassembles to source that assembles to the same bytes, and the description has the opcodes the
    ///  processor runs, with the manual's cycles for them.
    /// </summary>
    [TestMethod]
    public void EveryOpcodeRoundTrips()
    {
        InstructionSet set = M740Isa.InstructionSet;
        for (int opcode = 0; opcode <= byte.MaxValue; opcode++)
        {
            // An instruction at a time, so that a branch goes to an address outside the source, not into an instruction.
            byte[] bytes = [(byte)opcode, 0x12, 0x10];
            int? cycles = M740ProcessorTests.CyclesOf(opcode);
            set.TryDecode(bytes, out int encoding, out int size).Should().Be(cycles is not null, $"${opcode:X2}");
            if (cycles is not { } expected) { continue; }
            IsaEncoding value = set.GetEncoding(encoding);
            value.Cycles.Should().Be((byte)expected, $"${opcode:X2}");
            bool branches = set.GetForm(value.Form).RelativeField >= 0 && set.MnemonicName(value.Mnemonic) != "BRA";
            value.CyclesTaken.Should().Be((byte)(value.Cycles + (branches ? 2 : 0)), $"${opcode:X2}");

            byte[] code = bytes[..size];
            DisassemblyResult disassembly = Disassembler.Disassemble(code, Start, set);
            disassembly.Success.Should().BeTrue();
            string source = disassembly.ExportSource();
            source.Should().NotContain(".byte");
            AssemblyResult assembled = new NativeAssembler().Assemble(
                new AssemblySource(source, "roundtrip.asm"),
                disassembly.Options);

            assembled.Diagnostics.Should().BeEmpty(source);
            Hex(assembled.Sections[0].Bytes.Span).Should().Be(Hex(code), source);
        }
    }

    /// <summary>
    ///  The hovers describe the 740's own instructions, and what it has in common with the 6502 as the 740 does it.
    /// </summary>
    [TestMethod]
    public void EveryMnemonicHasDocumentation()
    {
        InstructionSet set = M740Isa.InstructionSet;
        foreach (string mnemonic in InstructionDocs.MnemonicsFor(set))
        {
            string hover = InstructionDocs.Describe(mnemonic, set) ?? throw new AssertFailedException(mnemonic);
            hover.Should().StartWith($"**{mnemonic}**: ").And.Contain("| Mode |").And.NotContain("65C02");
            InstructionDocs.Brief(mnemonic, set).Should().NotBeNull(mnemonic);
            InstructionDocs.IsMnemonic(mnemonic).Should().BeTrue(mnemonic);
        }

        InstructionDocs.Describe("SEB", set).Should()
            .Contain("| bit of A `bit,a` | $0B + $20 × bit | 2 | none |")
            .And.Contain("| bit of the zero page `bit,zp` | $0F + $20 × bit | 5 | none |");

        InstructionDocs.Describe("BBC", set).Should().Contain("| $13 + $20 × bit | 6/4 | none |");
        InstructionDocs.Describe("JSR", set).Should().Contain(@"| special page `\addr` | $22 | 5 | none |");
        InstructionDocs.Describe("SET", set).Should().Contain("Flags: T");
        InstructionDocs.Describe("STZ", set).Should().BeNull();
    }

    /// <summary>
    ///  Every encoding has effects; unlisted registers and flags stay unchanged, and constant flags hold, with T clear
    ///  and with it set.
    /// </summary>
    [TestMethod]
    public void EffectsMatchExecution()
    {
        InstructionSet set = M740Isa.InstructionSet;
        set.HasEffects.Should().BeTrue();
        Random random = new(740);
        M740TestBus bus = new();
        random.NextBytes(bus.Memory);
        M740Processor<M740TestBus> cpu = new(bus);
        List<string> failures = [];
        for (int index = 0; index < set.Encodings.Count; index++)
        {
            IsaEncoding encoding = set.GetEncoding(index);
            InstructionEffects effects = set.Effects(index);
            string label = $"{set.MnemonicName(encoding.Mnemonic)} ${encoding.OpcodeByte(0):X2}";
            if (!effects.IsKnown)
            {
                failures.Add($"{label}: no effects");
                continue;
            }

            for (int iteration = 0; iteration < 128 && set.MnemonicName(encoding.Mnemonic) != "STP"; iteration++)
            {
                bus.Accesses.Clear();
                bus.Memory[Start] = encoding.OpcodeByte(0);
                random.NextBytes(bus.Memory.AsSpan(Start + 1, 2));

                // Bit 4 is B, which is no flag of the description's: only a stacked copy of it means anything.
                (byte a, byte x, byte y, byte s) = (Next(), Next(), Next(), Next());
                byte status = (byte)(Next() & ~0x10);
                (cpu.A, cpu.X, cpu.Y, cpu.S, cpu.Status) = (a, x, y, s, status);
                cpu.JumpTo(Start);
                do { cpu.Step(); } while (!cpu.IsInstructionBoundary);

                CheckRegister("A", a, cpu.A);
                CheckRegister("X", x, cpu.X);
                CheckRegister("Y", y, cpu.Y);
                CheckRegister("S", s, cpu.S);
                byte after = (byte)(cpu.Status & ~0x10);
                if (((status ^ after) & ~(effects.FlagsWritten | effects.FlagsMayWrite)) != 0
                    || (after & effects.FlagsSet) != effects.FlagsSet
                    || (after & effects.FlagsCleared) != 0)
                {
                    failures.Add($"{label}: PS ${status:X2} -> ${after:X2}, effects {effects}");
                    break;
                }

                void CheckRegister(string name, int oldValue, int newValue)
                {
                    if (oldValue != newValue && !effects.ChangesAny(set.Description.RegisterMask(name)))
                    {
                        failures.Add($"{label}: {name} changed but is not written");
                    }
                }
            }
        }

        string.Join(Environment.NewLine, failures.Distinct()).Should().BeEmpty();

        byte Next() => (byte)random.Next(256);
    }

    /// <summary>
    ///  For the analysis, an instruction on a bit of the zero page stores at the address that it names, not through a
    ///  pointer that may reach any byte.
    /// </summary>
    /// <param name="instruction">The instruction between a register's save and its restore.</param>
    /// <param name="kept">Whether the register is kept.</param>
    [TestMethod]
    [DataRow("seb 5,$20", true)]
    [DataRow("clb 5,$20", true)]
    [DataRow("ldm #1,$20", true)]
    [DataRow("seb 5,$10", false)]
    [DataRow("sta ($20),Y", false)]
    public void BitInstructionsStoreAtTheirAddress(string instruction, bool kept)
    {
        InstructionSet set = M740Isa.InstructionSet;
        AssemblyResult result = Assemble($"stx $10\nldx #1\n{instruction}\nldx $10\nrts", 0x20);
        result.Diagnostics.Should().BeEmpty();
        byte[] memory = new byte[0x10000];
        bool[] defined = new bool[0x10000];
        result.Sections[0].Bytes.Span.CopyTo(memory.AsSpan(Start));
        defined.AsSpan(Start, 0x20).Fill(value: true);
        AnalysisRoutineEngine engine = new(set, memory, defined, _ => null, _ => null);
        AnalysisRoutineSummary summary = engine.Analyze(Start);
        ((summary.KeptRegisters & set.Description.RegisterMask("X")) != 0).Should().Be(kept);
    }

    private static AssemblyResult Assemble(string line, int size) =>
        new NativeAssembler().Assemble(
            new AssemblySource($".cpu M50740\n{line}\n", "test.asm"),
            new AssemblyOptions(M740Isa.Name, origin: Start, imageSize: size));

    private static string Hex(ReadOnlySpan<byte> bytes) =>
        string.Join(' ', bytes.ToArray().Select(value => value.ToString("X2")));
}
