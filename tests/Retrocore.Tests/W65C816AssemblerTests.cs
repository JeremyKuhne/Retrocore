// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.W65C816;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  Tests the injected instruction set against the W65C816S data sheet's addressing modes and opcode matrix
///  (§3 and Table 5-4). The default assembler does not expose this CPU.
/// </summary>
[TestClass]
public sealed class W65C816AssemblerTests
{
    private static readonly NativeAssembler s_assembler = new(
        new Dictionary<string, InstructionSet>(CpuCatalog.InstructionSets, StringComparer.OrdinalIgnoreCase)
        {
            [W65C816Isa.Name] = W65C816Isa.Set
        });

    /// <summary>
    ///  The default assembler still refuses the injected CPU's name.
    /// </summary>
    [TestMethod]
    public void DefaultAssemblerDoesNotRecognizeW65C816()
    {
        new NativeAssembler().Assemble(new AssemblySource("nop"), new(W65C816Isa.Name, 0x8000, 1))
            .Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("Unknown CPU");
    }

    /// <summary>
    ///  Unqualified numbers may choose a narrower field, while qualified addresses need a matching bank rule.
    /// </summary>
    /// <param name="source">The instruction.</param>
    /// <param name="hex">The expected opcode and operands.</param>
    [TestMethod]
    [DataRow("lda $12,x", "B512")]
    [DataRow("lda $1234,x", "BD3412")]
    [DataRow("lda $01234,x", "BF341200")]
    [DataRow("lda $0012,y", "B91200")]
    [DataRow("lda a:$128034,y", "B93480")]
    [DataRow("lda l:$12", "AF120000")]
    [DataRow("lda z:[$00012],y", "B712")]
    [DataRow("jmp a:($002000)", "6C0020")]
    [DataRow("jsr ($128034,x)", "FC3480")]
    [DataRow("bra $807F+2", "807F")]
    [DataRow(".logicalorg $12FFFE\nbra $120000", "8000")]
    [DataRow("brl $7F00", "82FDFE")]
    [DataRow("jml $FFFFFF", "5CFFFFFF")]
    [DataRow("brk $A5", "00A5")]
    public void EncodesDeclaredAddressWidths(string source, string hex)
    {
        byte[] expected = Convert.FromHexString(hex);
        AssertBytes(Assemble(source, expected.Length), expected);
    }

    /// <summary>
    ///  An unavailable, incompatible or overflowing width diagnoses instead of truncating or changing form.
    /// </summary>
    /// <param name="source">The instruction.</param>
    /// <param name="message">The distinguishing diagnostic.</param>
    [TestMethod]
    [DataRow("lda $00012,y", "explicit absolute width")]
    [DataRow("lda l:$12,y", "long address form")]
    [DataRow("lda z:$100", "byte range")]
    [DataRow("lda ($00012)", "register-relative offset")]
    [DataRow("lda z:$12,s", "zero-page address form")]
    [DataRow("jmp ($122000)", "bank zero")]
    [DataRow("bra 0x08000", "current PBR bank")]
    [DataRow("bra $8082", "signed 8-bit range")]
    [DataRow("jml $1000000", "24-bit address range")]
    [DataRow("ldx #$12", "M/X CPU mode")]
    public void RejectsIncompatibleOperands(string source, string message) =>
        Assemble(source, 4).Diagnostics.Should().ContainSingle().Which.Message.Should().Contain(message);

    /// <summary>
    ///  Both layout policies preserve the JSR/RTS and JSL/RTL frames, independently of target placement.
    /// </summary>
    /// <param name="policy">When instruction widths are chosen.</param>
    [TestMethod]
    [DataRow(AssemblyWidthPolicy.Shrink)]
    [DataRow(AssemblyWidthPolicy.SourceOrder)]
    public void CallSpellingDeterminesReturnFrame(AssemblyWidthPolicy policy)
    {
        AssemblyResult result = Assemble("""
            jsr Near
            jsl LocalLong
            jsl Far
            Near: rts
            LocalLong: rtl
            .section Other, $130000, 1
            Far: rtl
            """, 13, policy: policy);

        AssertBytes(result, Convert.FromHexString("200B80220C801222000013606B"));
        result.Sections[1].Bytes.ToArray().Should().Equal(0x6B);

        Assemble("jsr Far\n.section Other, $130000, 1\nFar: rtl", 3, policy: policy)
            .Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("current PBR bank");
    }

    /// <summary>
    ///  Forward equates, replayed operands and data keep the defining CPU's address arithmetic in either order.
    /// </summary>
    /// <param name="bankedFirst">Whether the banked or the linear definitions appear first.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void ForwardAliasesKeepDefiningCpuArithmetic(bool bankedFirst)
    {
        const string Banked = """
            .cpu W65C816
            .logicalorg $12FFFF
            LastBank:
            .logicalorg $120000
            FirstBank:
            Cursor = *-1
            .logicalorg
            """;

        const string Linear = """
            .cpu M68000
            .logicalorg $12FFFF
            LastLinear:
            .logicalorg
            Alias = +(1 + LastBank)
            """;

        string definitions = bankedFirst ? Banked + "\n" + Linear : Linear + "\n" + Banked;
        const string Uses = """
            .cpu W65C816
            LinearNext = LastLinear + 1
            jsr Alias
            jsr FirstBank-1
            jsl LinearNext
            .faraddr $12FFFF+1, Cursor
            .byte .bankbyte(Alias), <(Alias-FirstBank+$34)
            """;

        AssertBytes(Assemble(definitions + "\n" + Uses, 18), Convert.FromHexString("20000020FFFF22000013000013FFFF121234"));
    }

    /// <summary>
    ///  Qualified literals and scalar extraction survive a cached equate and versioned assignments.
    /// </summary>
    [TestMethod]
    public void EquatesAndVariableVersionsPreserveQualification()
    {
        AssertBytes(Assemble("""
            .set Value, $34
            lda Value
            Address = 0x00034
            .set Value, Address
            lda Value
            .set Value, <Value
            lda Value
            """, 8), Convert.FromHexString("A534AF340000A534"));
    }

    /// <summary>
    ///  A forward expression can relax to the middle width, including with a tight image size.
    /// </summary>
    [TestMethod]
    public void ForwardScalarRelaxesToAbsoluteRatherThanLong() =>
        AssertBytes(Assemble("lda Offset,x\nOffset = $1234", 3), Convert.FromHexString("BD3412"));

    /// <summary>
    ///  Linker aliases distinguish actual bank-zero addresses from scalar offsets in the current PBR.
    /// </summary>
    /// <param name="expression">The linker expression.</param>
    /// <param name="qualified">Whether it denotes a bus address.</param>
    [TestMethod]
    [DataRow("Low", true)]
    [DataRow("__ZERO_START__", true)]
    [DataRow("%S", true)]
    [DataRow("Low-Low+3", false)]
    [DataRow("%S-%S+3", false)]
    public void LinkerAliasesRetainAddressProvenance(string expression, bool qualified)
    {
        AssemblyOptions options = new(W65C816Isa.Name, 0x128000, 3)
        {
            LinkerConfiguration = new($$"""
                FEATURES { STARTADDRESS: default = $001234; }
                SYMBOLS { Alias: value = {{expression}}; }
                MEMORY {
                    Main: start = $128000, size = 3;
                    ZERO: start = 3, size = 1, define = yes;
                }
                SEGMENTS { CODE: load = Main, type = ro; LowCode: load = ZERO, type = ro; }
                """, "link.cfg")
        };

        AssemblyResult result = s_assembler.Assemble(new AssemblySource("jsr a:Alias\n.section LowCode\nLow: nop"), options);
        if (qualified)
        {
            result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("current PBR bank");
        }
        else
        {
            result.Diagnostics.Should().BeEmpty();
            result.Sections.Single(section => section.Name == "CODE").Bytes.ToArray().Should().Equal(0x20, 0x03, 0x00);
        }
    }

    /// <summary>
    ///  A matched operand, not another form that uses the same spelling, identifies a register or an expression.
    /// </summary>
    [TestMethod]
    public void ScopedExpressionsAreBoundInTheMatchedHoles() =>
        AssertBytes(Assemble("""
            x = $56
            y = $78
            .scope l
            Address = $123456
            .endscope
            .scope Code
            l = $42
            x = $34
            y = $12
                mvn y, x
                mvp x, y
                lda l : l::Address
                lda l
                lda z : x, x
            .endscope
            """, 14), Convert.FromHexString("543412441234AF563412A542B534"));

    private static AssemblyResult Assemble(
        string source,
        int size,
        AssemblyWidthPolicy policy = AssemblyWidthPolicy.Shrink)
    {
        AssemblyOptions options = new(W65C816Isa.Name, 0x128000, size)
        {
            WidthPolicy = policy
        };

        return s_assembler.Assemble(new AssemblySource(source), options);
    }

    private static void AssertBytes(AssemblyResult result, byte[] expected)
    {
        result.Diagnostics.Should().BeEmpty();
        result.Sections[0].Bytes.ToArray().Should().Equal(expected);
    }
}
