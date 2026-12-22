// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6809;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The HD6309's native assembly syntax, disassembler and instruction documentation, where they are not the MC6809's.
/// </summary>
[TestClass]
public class HD6309AssemblerTests
{
    /// <summary>
    ///  The added instructions, registers and addressing modes encode to the bytes of "The 6309 Book" (Burke &amp;
    ///  Burke) and the "HD63B09EP Technical Reference Guide" (Simpson and DeKok).
    /// </summary>
    /// <param name="source">The instruction, assembled at <c>$1000</c>.</param>
    /// <param name="expected">The encoded bytes as hex pairs.</param>
    [TestMethod]
    [DataRow("LDA ,X", "A6 84")]
    [DataRow("LDY #$BEEF", "10 8E BE EF")]
    [DataRow("SEXW", "14")]
    [DataRow("LDQ #$12345678", "CD 12 34 56 78")]
    [DataRow("LDQ <$20", "10 DC 20")]
    [DataRow("STQ $1234", "10 FD 12 34")]
    [DataRow("LDW #$1234", "10 86 12 34")]
    [DataRow("LDE #$12", "11 86 12")]
    [DataRow("STF 5,X", "11 E7 05")]
    [DataRow("CMPW ,Y", "10 A1 A4")]
    [DataRow("LSLD", "10 48")]
    [DataRow("ASLD", "10 48")]
    [DataRow("CLRW", "10 5F")]
    [DataRow("TSTE", "11 4D")]
    [DataRow("MULD #$1234", "11 8F 12 34")]
    [DataRow("DIVD #$12", "11 8D 12")]
    [DataRow("DIVQ <$20", "11 9E 20")]
    [DataRow("LDMD #1", "11 3D 01")]
    [DataRow("BITMD #$80", "11 3C 80")]
    [DataRow("PSHSW", "10 38")]
    [DataRow("PULUW", "10 3B")]
    [DataRow("OIM #$80,<$20", "01 80 20")]
    [DataRow("OIM #$80,$20", "01 80 20")]
    [DataRow("OIM #$80,>$20", "71 80 00 20")]
    [DataRow("AIM #$7F,$1234", "72 7F 12 34")]
    [DataRow("EIM #1,5,X", "65 01 05")]
    [DataRow("EIM #1,,Y", "65 01 A4")]
    [DataRow("TIM #',',,X", "6B 2C 84")]
    [DataRow("TIM #1,[$1234]", "6B 01 9F 12 34")]
    [DataRow("TIM #1,$1010,PCR", "6B 01 8C 0C")]
    [DataRow("ADDR A,B", "10 30 89")]
    [DataRow("ADCR X,Y", "10 31 12")]
    [DataRow("CMPR W,D", "10 37 60")]
    [DataRow("EORR 0,E", "10 36 CE")]
    [DataRow("TFR W,V", "1F 67")]
    [DataRow("TFR 0,F", "1F CF")]
    [DataRow("TFR A,X", "1F 81")]
    [DataRow("EXG E,F", "1E EF")]
    [DataRow("TFM X+,Y+", "11 38 12")]
    [DataRow("TFM U-,S-", "11 39 34")]
    [DataRow("TFM D+,X", "11 3A 01")]
    [DataRow("TFM X,Y+", "11 3B 12")]
    [DataRow("BAND A,1,$20,2", "11 30 51 20")]
    [DataRow("LDBT CC,0,$20,7", "11 36 38 20")]
    [DataRow("LDBT B,7,<$20,0", "11 36 87 20")]
    [DataRow("STBT A,1,$20,2", "11 37 4A 20")]
    [DataRow("LDA E,X", "A6 87")]
    [DataRow("LDA F,Y", "A6 AA")]
    [DataRow("LDA W,U", "A6 CE")]
    [DataRow("LDA [E,S]", "A6 F7")]
    [DataRow("LDA [F,X]", "A6 9A")]
    [DataRow("LDA [W,Y]", "A6 BE")]
    [DataRow("LDA ,W", "A6 8F")]
    [DataRow("LDA [,W]", "A6 90")]
    [DataRow("LDA 0,W", "A6 8F")]
    [DataRow("LDA 5,W", "A6 AF 00 05")]
    [DataRow("LDA >0,W", "A6 AF 00 00")]
    [DataRow("LDA [$1234,W]", "A6 B0 12 34")]
    [DataRow("LDA ,W++", "A6 CF")]
    [DataRow("LDA [,W++]", "A6 D0")]
    [DataRow("LDA ,--W", "A6 EF")]
    [DataRow("LDA [,--W]", "A6 F0")]
    public void EncodesInstructions(string source, string expected)
    {
        AssemblyResult result = Assemble(source, expected.Split(' ').Length);
        result.Diagnostics.Should().BeEmpty();
        Hex(result.Sections[0].Bytes.Span).Should().Be(expected);
    }

    /// <summary>
    ///  Operands the HD6309 does not have are diagnosed, once and with what is wrong.
    /// </summary>
    /// <param name="source">The invalid instruction.</param>
    /// <param name="message">Substring expected in the diagnostic.</param>
    [TestMethod]
    [DataRow("LDA ,W+", "steps by two")]
    [DataRow("LDA ,-W", "steps by two")]
    [DataRow("LDA A,W", "constant offset")]
    [DataRow("LDA <5,W", "always 16 bits")]
    [DataRow("TFM X+,Y-", "TFM")]
    [DataRow("TFM X++,Y+", "TFM")]
    [DataRow("TFM X-+,Y+", "TFM")]
    [DataRow("TFM A+,X+", "two of D, X, Y, U and S")]
    [DataRow("LDBT E,0,$20,0", "CC, A or B")]
    [DataRow("LDBT A,8,$20,0", "digit from 0 to 7")]
    [DataRow("LDBT A,0,$1234,0", "byte range")]
    [DataRow("ADDR A,Z", "register")]
    [DataRow("OIM #$123,$20", "byte")]
    [DataRow("OIM $20", "OIM")]
    [DataRow("LDA #1,$20", "LDA")]
    [DataRow("XDECA", "XDECA")]
    [DataRow("NEGW", "NEGW")]
    public void DiagnosesInvalidInstructions(string source, string message)
    {
        AssemblyResult result = Assemble(source);
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain(message);
    }

    /// <summary>
    ///  Every encoding, with every postbyte the disassembler takes, disassembles to source that assembles to the same
    ///  bytes, for the MC6809 too.
    /// </summary>
    /// <param name="variant">The CPU.</param>
    [TestMethod]
    [DataRow(M6809Variant.MC6809)]
    [DataRow(M6809Variant.HD6309)]
    public void EveryEncodingRoundTrips(M6809Variant variant)
    {
        InstructionSet set = variant == M6809Variant.HD6309 ? HD6309Isa.InstructionSet : M6809Isa.InstructionSet;
        List<byte[]> instructions = [];
        for (int encoding = 0; encoding < set.Encodings.Count; encoding++)
        {
            IsaEncoding value = set.GetEncoding(encoding);
            OperandForm form = set.GetForm(value.Form);
            for (int postbyte = 0; postbyte < (form.HasPostbyte ? 256 : 1); postbyte++)
            {
                byte[] bytes = [0, 0, 0x34, 0x56, 0x78, 0x9A, 0xBC, 0xDE];
                for (int index = 0; index < value.OpcodeLength; index++) { bytes[index] = value.OpcodeByte(index); }
                if (value.OpcodeLength == 1) { bytes[1] = 0x12; }
                if (form.HasPostbyte) { bytes[value.OpcodeLength + form.AddressField] = (byte)postbyte; }
                if (set.TryDecode(bytes, out int decoded, out int size) && decoded == encoding)
                {
                    instructions.Add(bytes[..size]);
                }
            }
        }

        instructions.Should().HaveCountGreaterThan(5_000);

        // An image of 16 KB at a time; the instructions run on from one another, so the disassembly is linear.
        List<string> failures = [];
        for (int start = 0; start < instructions.Count;)
        {
            List<byte> image = [];
            while (start < instructions.Count && image.Count < 0x4000) { image.AddRange(instructions[start++]); }
            byte[] code = [.. image];
            DisassemblyResult disassembly = Disassembler.Disassemble(code, 0x1000, set);
            disassembly.Success.Should().BeTrue();
            AssemblyResult assembled = new NativeAssembler().Assemble(
                new AssemblySource(disassembly.ExportSource(), "roundtrip.asm"),
                disassembly.Options);

            failures.AddRange(assembled.Diagnostics.Take(10).Select(diagnostic => $"{diagnostic}"));
            if (assembled.Diagnostics.Count == 0 && !assembled.Sections[0].Bytes.Span.SequenceEqual(code))
            {
                int at = assembled.Sections[0].Bytes.Span.CommonPrefixLength(code);
                failures.Add($"Differs at {at}: {Hex(code.AsSpan(Math.Max(0, at - 4), 8))}");
            }
        }

        failures.Should().BeEmpty(string.Join('\n', failures));
    }

    /// <summary>
    ///  A PC-relative postbyte with bits set that the CPU ignores disassembles as the instruction it is, and exports as
    ///  its bytes, which the instruction's text would not keep.
    /// </summary>
    /// <param name="variant">The CPU.</param>
    [TestMethod]
    [DataRow(M6809Variant.MC6809)]
    [DataRow(M6809Variant.HD6309)]
    public void IgnoredPostbyteBitsExportAsBytes(M6809Variant variant)
    {
        InstructionSet set = variant == M6809Variant.HD6309 ? HD6309Isa.InstructionSet : M6809Isa.InstructionSet;
        byte[] code = [0xA6, 0xEC, 0x01, 0x39, 0x39];
        DisassemblyResult result = Disassembler.Disassemble(code, 0x1000, set);
        result.Instructions[0].ToString().Should().Contain("LDA").And.Contain("PCR");
        result.ExportSource().Should().Contain(".byte $A6").And.NotContain("LDA");
        if (variant != M6809Variant.HD6309) { return; }

        // OIM #1,$1010,PCR, with its postbyte after the immediate.
        result = Disassembler.Disassemble([0x61, 0x01, 0xAC, 0x0C], 0x1000, set);
        result.Instructions[0].ToString().Should().Contain("OIM");
        result.ExportSource().Should().Contain(".byte $61").And.NotContain("OIM");
    }

    /// <summary>
    ///  Symbols size the operand after an immediate as they do another instruction's, and name a bit instruction's
    ///  direct-page byte.
    /// </summary>
    [TestMethod]
    public void SymbolsNameTheAddressAfterAnImmediate()
    {
        const string Source = """
            .cpu HD6309
            Flags = $20
                    OIM #Mask,Flags
                    OIM #Mask,Table
                    OIM #Mask,Table,PCR
                    LDBT A,7,Flags,2
                    BRA Table
            Mask = $80
            Table:  RTS
            """;

        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(Source, "test.asm"),
            new AssemblyOptions(HD6309Isa.Name, origin: 0x1000, imageSize: 18));

        result.Diagnostics.Should().BeEmpty();
        Hex(result.Sections[0].Bytes.Span).Should().Be("01 80 20 71 80 10 11 61 80 8C 06 11 36 57 20 20 00 39");
    }

    /// <summary>
    ///  The hovers describe the HD6309's own instructions and cycles, and leave out the MC6809's undocumented ones.
    /// </summary>
    [TestMethod]
    public void EveryMnemonicHasDocumentation()
    {
        InstructionSet set = HD6309Isa.InstructionSet;
        foreach (string mnemonic in InstructionDocs.MnemonicsFor(set))
        {
            string hover = InstructionDocs.Describe(mnemonic, set) ?? throw new AssertFailedException(mnemonic);
            hover.Should().StartWith($"**{mnemonic}**: ").And.Contain("| Mode |");
            InstructionDocs.Brief(mnemonic, set).Should().NotBeNull(mnemonic);
        }

        InstructionDocs.Describe("TFM", set).Should().Contain("| registers, both up `R1+,R2+` | `11 38 r1:r2` | 6+3W |");
        InstructionDocs.Describe("OIM", set).Should()
            .Contain("| immediate, direct `#n,<dp` | `01 n n` | 6 |")
            .And.Contain("`61 n pb [..]` | 7+ |");

        InstructionDocs.Describe("LDQ", set).Should().Contain("| immediate `#nnnn` | `CD nn nn nn nn` | 5 |");
        InstructionDocs.Describe("XDECA", set).Should().BeNull();
        InstructionDocs.Describe("OIM", M6809Isa.InstructionSet).Should().BeNull();
    }

    /// <summary>
    ///  An instruction's cycles are emulation mode's; a block transfer's depend on W, which it does not show.
    /// </summary>
    /// <param name="code">The instruction's bytes.</param>
    /// <param name="expected">The cycles, or 0 for none.</param>
    [TestMethod]
    [DataRow("A684", 4)]
    [DataRow("A6CF", 7)]
    [DataRow("118D12", 25)]
    [DataRow("119D20", 27)]
    [DataRow("119E20", 36)]
    [DataRow("118F1234", 28)]
    [DataRow("10380000", 6)]
    [DataRow("113812", 0)]
    [DataRow("3B", 0)]
    public void InstructionsHaveCycles(string code, int expected)
    {
        Disassembler.TryDecode(Convert.FromHexString(code), 0x1000, HD6309Isa.InstructionSet, out DisassembledInstruction instruction)
            .Should().BeTrue();

        InstructionCycles.Of(instruction).Should().Be(expected == 0 ? null : (expected, expected));
    }

    private static AssemblyResult Assemble(string line, int size = 8) =>
        new NativeAssembler().Assemble(
            new AssemblySource($".cpu HD6309\n{line}\n", "test.asm"),
            new AssemblyOptions(HD6309Isa.Name, origin: 0x1000, imageSize: size));

    private static string Hex(ReadOnlySpan<byte> bytes) =>
        string.Join(' ', bytes.ToArray().Select(value => value.ToString("X2")));
}
