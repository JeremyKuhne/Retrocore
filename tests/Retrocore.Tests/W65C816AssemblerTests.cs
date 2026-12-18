// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.W65C816;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  Tests W65C816 assembly and layout against the W65C816S data sheet's addressing modes and opcode matrix
///  (§3 and Table 5-4).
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
    ///  The default assembler selects W65C816 by its starting name or a native directive.
    /// </summary>
    /// <param name="cpu">The starting CPU name.</param>
    /// <param name="header">A CPU switch in the source, or no header.</param>
    [TestMethod]
    [DataRow("w65c816", "")]
    [DataRow("Mos6502", ".CPU w65c816\n")]
    public void DefaultAssemblerSelectsW65C816(string cpu, string header)
    {
        AssemblyResult result = new NativeAssembler().Assemble(new AssemblySource(header + "jml $128000"), new(cpu, 0x128000, 4));
        AssertBytes(result, [0x5C, 0x00, 0x80, 0x12]);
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
    [DataRow(".a16\nldx #$12", "assert it with .i8 or .i16")]
    [DataRow("sep #$20\nlda #$12", "assert it with .a8 or .a16")]
    [DataRow(".a8\nlda #$100", "byte range")]
    [DataRow(".i16\nldy #$10000", "16-bit address range")]
    [DataRow(".a16 $12", "takes no label or operand")]
    [DataRow("Width: .i16", "takes no label or operand")]
    [DataRow(".cpu W65C816\n.a16\n.cpu Mos6502\n.cpu W65C816\nlda #$12", "assert it with .a8 or .a16")]
    public void RejectsIncompatibleOperands(string source, string message) =>
        Assemble(source, 4).Diagnostics.Should().ContainSingle().Which.Message.Should().Contain(message);

    /// <summary>
    ///  Width assertions are rejected for a flat 6502 instruction set, whose immediate operands are fixed.
    /// </summary>
    [TestMethod]
    public void WidthAssertionRequiresW65C816()
    {
        AssemblyResult result = s_assembler.Assemble(new AssemblySource("nop\n.i8"), new("Mos6502", 0x8000, 4));
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("require W65C816");
    }

    /// <summary>
    ///  The initial CPU declaration applies to both an instruction and its width assertion before that line.
    /// </summary>
    [TestMethod]
    public void FirstCpuDeclarationAlsoSelectsTheWidthAssertionCpu()
    {
        AssemblyResult banked = s_assembler.Assemble(
            new AssemblySource(".a16\nlda #$1234\n.cpu W65C816"),
            new("Mos6502", 0x8000, 3));

        AssertBytes(banked, [0xA9, 0x34, 0x12]);

        AssemblyResult flat = s_assembler.Assemble(
            new AssemblySource(".a16\nlda #$12\n.cpu Mos6502"),
            new("W65C816", 0x8000, 2));

        flat.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("require W65C816");
    }

    /// <summary>
    ///  A literal native width assertion in a Merlin source cannot silently alter surrounding native code.
    /// </summary>
    [TestMethod]
    public void MerlinCannotSilentlyOverrideNativeImmediateWidth()
    {
        AssemblyParseResult parsed = NativeAssembler.Parse(
            [
                new AssemblySource(".cpu W65C816\n.a16", "prefix.asm"),
                new AssemblySource("        .a8", "width.s", AssemblyDialect.Merlin),
                new AssemblySource("lda #$12", "suffix.asm")
            ],
            new("W65C816", 0x8000, 3));

        AssemblyDiagnostic diagnostic = parsed.Diagnostics.Should().ContainSingle().Which;
        diagnostic.Location?.Path.Should().Be("width.s");
        diagnostic.Message.Should().Contain("Unsupported Merlin");
    }

    /// <summary>
    ///  A Merlin macro still owns its name when it is also a native width directive.
    /// </summary>
    [TestMethod]
    public void MerlinCanInvokeAMacroNamedLikeANativeWidthDirective()
    {
        AssemblyResult result = s_assembler.Assemble(
            new AssemblySource(".A8 MAC\n        DFB $EA\n        EOM\n        .A8", "width.s", AssemblyDialect.Merlin),
            new("Mos6502", 0x8000, 1));

        result.Diagnostics.Should().BeEmpty();
        result.Files.Single().Value.ToArray().Should().Equal(0xEA);
    }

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

    /// <summary>
    ///  File order, physical loads and logical debug spans have independent seams.
    /// </summary>
    /// <param name="relocate">Whether the logical origin differs from the physical origin.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void LayoutKeepsLoadAndRunSeamsIndependent(bool relocate)
    {
        string directory = Directory.GetCurrentDirectory();
        string path = Path.Join(directory, "bank-layout.asm");
        string source = (relocate ? ".logicalorg $34FFFF\n" : "") + ".byte $11,$22\nnop";
        AssemblyResult result = AssembleLayout(source, new(W65C816Isa.Name, 0x12FFFE, 3), path);
        AssertBytes(result, [0x11, 0x22, 0xEA]);
        IEnumerable<AssemblySourceMapEntry> emitted = result.SourceMap.Where(entry => entry.Size != 0);
        emitted.Select(entry => (entry.Offset, entry.Size)).Should().Equal((0, 2), (2, 1));
        result.Sections[0].LoadRanges.Should().Equal(new AssemblyAddressRange(0x12FFFE, 0, 2), new(0x120000, 2, 1));
        LoadBytes(result).Should().Equal((0x12FFFE, (byte)0x11), (0x12FFFF, (byte)0x22), (0x120000, (byte)0xEA));

        string debug = SourceBuild.DebugInfo(result);
        uint first = relocate ? 0x34FFFFu : 0x12FFFEu;
        uint second = relocate ? 0x340000u : 0x12FFFFu;
        uint third = relocate ? 0x340001u : 0x120000u;
        debug.Should().Contain($"start=0x{first:X6},size=0x{(relocate ? 1 : 2):X4},addrsize=far");
        debug.Should().Contain($"start=0x{(relocate ? second : third):X6},size=0x{(relocate ? 2 : 1):X4},addrsize=far");
        SymbolTable symbols = new();
        symbols.LoadDebugInfo(debug.Split('\n'), directory);
        int dataLine = relocate ? 2 : 1;
        symbols.Addresses(path, dataLine).Should().Equal(relocate ? [second, first] : [first, second]);
        symbols.Location(first).Should().Be((path, dataLine));
        symbols.Location(second).Should().Be((path, dataLine));
        symbols.Location(third).Should().Be((path, dataLine + 1));
        symbols.Span(first).Should().Be((first, relocate ? 1 : 2));
        symbols.Span(second).Should().Be(relocate ? (second, 1) : (first, 2));
        symbols.Span(third).Should().Be((third, 1));
        symbols.Location(first + (relocate ? 1u : 2u)).Should().BeNull();
    }

    /// <summary>
    ///  Provisional wrapping and padding converge to the same image and addresses as forced narrow encoding.
    /// </summary>
    /// <param name="padding">The directive to pad to the last byte of the bank.</param>
    /// <param name="fill">The expected padding byte.</param>
    [TestMethod]
    [DataRow(".org $12FFFF", 0)]
    [DataRow(".res $12FFFF-*, $DB", 0xDB)]
    public void LayoutRelaxationSettlesBeforeCheckingPadding(string padding, int fill)
    {
        string rest = $"\n{padding}\nLast: nop\nFirst: stp\nSMALL = $34";
        AssemblyOptions options = new(W65C816Isa.Name, 0x12FFFC, 5);
        AssemblyResult relaxed = AssembleLayout("lda SMALL" + rest, options);
        AssemblyResult forced = AssembleLayout("lda z:SMALL" + rest, options);
        byte[] expected = [0xA5, 0x34, (byte)fill, 0xEA, 0xDB];
        AssertBytes(relaxed, expected);
        AssertBytes(forced, expected);
        relaxed.Symbols["Last"].Should().Be(0x12FFFF);
        relaxed.Symbols["First"].Should().Be(0x120000);
        relaxed.Symbols.Should().BeEquivalentTo(forced.Symbols);
        LoadBytes(relaxed).Should().Equal(LoadBytes(forced));
        LoadBytes(relaxed)[^1].Should().Be((0x120000, (byte)0xDB));
    }

    /// <summary>
    ///  Padding that fits by itself can still displace later data until a forward operand shrinks.
    /// </summary>
    /// <param name="padding">The directive to pad to the last byte of the bank.</param>
    [TestMethod]
    [DataRow(".org $12FFFF")]
    [DataRow(".res $12FFFF-*")]
    public void LayoutChecksTheStatementsAfterProvisionalPadding(string padding)
    {
        string source = $"""
            .section Code, $12FFFC, $10003, 0, 1
                lda SMALL
                {padding}
            Last: nop
            First: .byte $11,$22
            SMALL = $34
            """;

        AssemblyResult forced = AssembleLayout(source.Replace("lda SMALL", "lda z:SMALL"), origin: 0x8000, size: 1);
        forced.Diagnostics.Should().BeEmpty();
        AssemblyResult relaxed = AssembleLayout(source, origin: 0x8000, size: 1);
        relaxed.Diagnostics.Should().BeEmpty();
        relaxed.Sections.Single(section => section.Name == "Code").Bytes.ToArray()
            .Should().Equal(0xA5, 0x34, 0, 0xEA, 0x11, 0x22);

        relaxed.Symbols["Last"].Should().Be(0x12FFFF);
        relaxed.Symbols["First"].Should().Be(0x120000);
        LoadBytes(relaxed).Should().Equal(LoadBytes(forced));
        LoadBytes(relaxed)[^2..].Should().Equal((0x120000, (byte)0x11), (0x120001, (byte)0x22));
    }

    /// <summary>
    ///  Deferring a possible provisional wrap cannot turn permanently oversized padding into a zero-sized gap.
    /// </summary>
    /// <param name="padding">The oversized padding directive.</param>
    [TestMethod]
    [DataRow(".org $12FFFF")]
    [DataRow(".res $12FFFF-*")]
    public void LayoutRejectsPaddingThatStillDoesNotFit(string padding)
    {
        AssemblyResult result = AssembleLayout($"lda $1234\n{padding}\nnop", origin: 0x12FFFD, size: 4);
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("exceeds the current section");
    }

    /// <summary>
    ///  Padding and native model placement use the final physical cursor, even at exactly the bank end.
    /// </summary>
    /// <param name="first">The contents of the preceding section.</param>
    /// <param name="next">The expected load address.</param>
    [TestMethod]
    [DataRow(".byte $11", 0x120000)]
    [DataRow(".byte $11,$22", 0x120001)]
    [DataRow(".org $130000\n.byte $22", 0x130001)]
    public void LayoutPlacesNextSectionAtThePhysicalCursor(string first, int next)
    {
        AssemblyProject project = NativeAssembler.Parse(new(first + "\n.section Next\n.byte $33")).Project;
        project.SectionDefinitions.Add(new("Next", size: 1));
        AssemblyResult result = s_assembler.AssembleWithLoadRanges(project, new(W65C816Isa.Name, 0x12FFFF, 2));

        result.Diagnostics.Should().BeEmpty();
        result.Sections[1].Origin.Should().Be(next);
        LoadBytes(result)[^1].Should().Be((next, (byte)0x33));
    }

    /// <summary>
    ///  Wide image capacity is independent of directive order, and an unused tail follows the final allocating CPU.
    /// </summary>
    /// <param name="prefix">An optional CPU directive that emits nothing.</param>
    [TestMethod]
    [DataRow("")]
    [DataRow(".cpu M68000\n")]
    public void LayoutMixedCapacityDoesNotDependOnCpuOrder(string prefix)
    {
        string source = prefix + ".cpu W65C816\nnop\n.cpu M68000\nnop";
        AssemblyResult result = AssembleLayout(source, origin: 0x128000, size: 0x10001);

        result.Diagnostics.Should().BeEmpty();
        result.Sections.Single().Size.Should().Be(0x10001);
        LoadBytes(result).Should().Equal((0x128000, (byte)0xEA), (0x128001, (byte)0x4E), (0x128002, (byte)0x71));
    }

    /// <summary>
    ///  An automatic section can move from a provisional out-of-range address to a valid one.
    /// </summary>
    [TestMethod]
    public void LayoutChecksTheAutomaticSectionAfterItsPredecessorSettles()
    {
        AssemblyProject project = NativeAssembler.Parse(new(".cpu W65C816\nnop\n.section Next\n.cpu M68000\nnop")).Project;
        project.SectionDefinitions.Add(new("Next", size: 2));
        AssemblyOptions options = new(W65C816Isa.Name, 0xFFFFFF, 2, allowPcWrap: true);
        AssemblyResult result = s_assembler.AssembleWithLoadRanges(project, options);

        result.Diagnostics.Should().BeEmpty();
        LoadBytes(result).Should().Equal((0xFFFFFF, (byte)0xEA), (0xFF0000, (byte)0x4E), (0xFF0001, (byte)0x71));
        project.SectionDefinitions[0] = new("Next", size: 1);
        result = s_assembler.AssembleWithLoadRanges(project, options);
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("exceeds the current section");
    }

    /// <summary>
    ///  A section may occupy exactly one program bank, but cannot reuse bytes in that bank.
    /// </summary>
    [TestMethod]
    public void LayoutBankCapacityIsNotTheLinearDistanceToTheBusEnd()
    {
        AssemblyResult result = AssembleLayout(".section Bank, $FFFFFF, $10000\n.res $10000,$11", origin: 0x8000, size: 1);
        result.Diagnostics.Should().BeEmpty();
        IEnumerable<(int, int)> ranges = SourceBuild.Emitted(result).Select(segment => (segment.Address, segment.Bytes.Length));
        ranges.Should().Equal((0xFFFFFF, 1), (0xFF0000, 0xFFFF));

        result = AssembleLayout(".res $10001", origin: 0x128000, size: 0x10001);
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("exceeds the current section");

        result = AssembleLayout("nop", origin: 0x128000, size: 0x10001);
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("overlaps itself");
    }

    /// <summary>
    ///  An explicit linear origin can place bytes in another bank without wrapping the output.
    /// </summary>
    [TestMethod]
    public void LayoutAllowsLinearImagesLargerThanOneProgramBank()
    {
        AssemblyOptions options = new(W65C816Isa.Name, 0x120000, 0x10001);
        AssemblyResult result = s_assembler.Assemble(new AssemblySource(".org $130000\nPlaced: nop"), options);
        result.Diagnostics.Should().BeEmpty();
        AssemblySection section = result.Sections.Should().ContainSingle().Which;
        section.LoadRanges.Should().Equal(new AssemblyAddressRange(0x120000, 0, 0x10001));
        section.Bytes.Span[..0x10000].IndexOfAnyExcept((byte)0).Should().Be(-1);
        section.Bytes.Span[^1].Should().Be(0xEA);
        result.Symbols["Placed"].Should().Be(0x130000);
    }

    /// <summary>
    ///  Independent data elements advance within the file and the current program bank, even at the top of the bus.
    /// </summary>
    [TestMethod]
    public void LayoutAdvancesTheLocationForEachDataElement()
    {
        AssemblyOptions options = new(W65C816Isa.Name, 0xFFFFFF, 6, allowPcWrap: true);
        AssemblyResult result = AssembleLayout(".faraddr *, *", options);
        AssertBytes(result, [0xFF, 0xFF, 0xFF, 0x02, 0x00, 0xFF]);
        result.Sections[0].LoadRanges.Should().Equal(new AssemblyAddressRange(0xFFFFFF, 0, 1), new(0xFF0000, 1, 5));
    }

    /// <summary>
    ///  Absolute alignment uses reachable addresses in the active bank, not the next linear bank.
    /// </summary>
    [TestMethod]
    public void LayoutAlignsWithinTheCurrentProgramBank()
    {
        const string Source = ".align $20000,$DB\nAligned: nop";
        AssemblyResult aligned = AssembleLayout(Source, origin: 0x12FFF0, size: 17);
        AssertBytes(aligned, [.. Enumerable.Repeat((byte)0xDB, 16), 0xEA]);
        aligned.Symbols["Aligned"].Should().Be(0x120000);
        LoadBytes(aligned)[^1].Should().Be((0x120000, (byte)0xEA));

        AssemblyResult unreachable = AssembleLayout(Source, origin: 0x13FFF0, size: 17);
        unreachable.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("alignment within the current program bank");
    }

    /// <summary>
    ///  A banked CPU in the project cannot turn a linear load beyond the bus into a valid range.
    /// </summary>
    [TestMethod]
    public void LayoutChecksPhysicalBoundsEvenWhenTheRunFits()
    {
        AssemblyOptions options = new(W65C816Isa.Name, 0xFFFFFF, 2, allowPcWrap: true);
        AssemblyResult result = AssembleLayout(".cpu W65C816\n.cpu M68000\n.logicalorg $128000\nnop", options);
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("exceeds the CPU address space");
    }

    /// <summary>
    ///  Only actual allocated ranges overlap, not the linear interval of a bank-wrapped byte buffer.
    /// </summary>
    /// <param name="other">The other section's origin.</param>
    /// <param name="overlap">Whether the other section physically overlaps the wrapped section.</param>
    [TestMethod]
    [DataRow(0x120000, true)]
    [DataRow(0x130000, false)]
    public void LayoutChecksThePhysicalRangesForOverlap(int other, bool overlap)
    {
        AssemblyResult result = AssembleLayout($"""
            .section Wrapped, $12FFFF, 2
                .byte $11,$22
            .section Other, ${other:X6}, 1
                stp
            """, origin: 0x8000, size: 1);

        if (overlap)
        {
            result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("overlaps section 'Wrapped'");
        }
        else
        {
            result.Diagnostics.Should().BeEmpty();
            LoadBytes(result).Should().Equal((0x12FFFF, (byte)0x11), (0x120000, (byte)0x22), (other, (byte)0xDB));
        }
    }

    /// <summary>
    ///  Enough capacity for linear placement does not allow a wrapped section to reuse its own load addresses.
    /// </summary>
    [TestMethod]
    public void LayoutRejectsASelfOverlappingLoad()
    {
        AssemblyResult result = AssembleLayout(".section Full, $12FFFF, $10001\n.res $10000\nnop", origin: 0x8000, size: 1);
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("overlaps itself");
    }

    /// <summary>
    ///  Scope and dummy sizes count their own bytes instead of subtracting wrapped addresses.
    /// </summary>
    [TestMethod]
    public void LayoutSizeofCountsBytesAcrossTheBankEnd()
    {
        AssemblyResult result = AssembleLayout("""
            .proc Code
                nop
                .dum $34FFFF
                .scope Storage
                    .res 2
                .endscope
                .dend
                .byte .sizeof(Storage)
            .endproc
                .byte .sizeof(Code)
            """, origin: 0x12FFFF, size: 3);

        AssertBytes(result, [0xEA, 2, 2]);
        LoadBytes(result).Should().Equal((0x12FFFF, (byte)0xEA), (0x120000, (byte)2), (0x120001, (byte)2));
    }

    /// <summary>
    ///  A storage map cannot allocate a byte twice, but independent maps can cover the same bank.
    /// </summary>
    /// <param name="separate">Whether to start a second storage map before the final allocation.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void LayoutChecksDummyRangesWithinEachStorageMap(bool separate)
    {
        string boundary = separate ? ".dend\n.dum $12FFFF" : "";
        AssemblyResult result = AssembleLayout($"""
            .dum $12FFFF
            First: .res $10000
            {boundary}
            Next: .res 1
            .dend
            .faraddr First, Next
            """, origin: 0x128000, size: 6);

        if (separate)
        {
            AssertBytes(result, [0xFF, 0xFF, 0x12, 0xFF, 0xFF, 0x12]);
        }
        else
        {
            result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("overlaps itself");
        }
    }

    /// <summary>
    ///  The end of a relocated region restores the underlying run cursor even after section re-entry.
    /// </summary>
    [TestMethod]
    public void LayoutRestoresTheUnderlyingRunCursorAfterRelocation()
    {
        AssemblyResult result = AssembleLayout("""
            .logicalorg $34FFFF
                .byte $11,$22
            .section Other, $8000, 1
                stp
            .section .text
            StillRelocated: .byte $33
            .logicalorg
            Back: nop
            """, origin: 0x12FFFE, size: 4);

        AssertBytes(result, [0x11, 0x22, 0x33, 0xEA]);
        result.Symbols["StillRelocated"].Should().Be(0x340001);
        result.Symbols["Back"].Should().Be(0x120001);
    }

    /// <summary>
    ///  Linked file offsets stay linear and may have a region prefix even if an individual CPU cursor wraps.
    /// </summary>
    [TestMethod]
    public void LayoutRejectsOnlyUnrepresentableWrapsInLinkerRegions()
    {
        AssemblyOptions options = new(W65C816Isa.Name, 0x8000, 1)
        {
            LinkerConfiguration = new("""
                MEMORY {
                    Header: start = $8000, size = 2, file = %O, fill = yes, fillval = $5A;
                    ROM: start = $12FFFF, size = 2, file = %O, define = yes;
                }
                SEGMENTS { CODE: load = ROM, type = ro; Tail: load = ROM, type = ro; }
                """, "link.cfg")
        };

        AssemblyResult linear = AssembleLayout(".byte $11\n.section Tail\nstp", options);
        linear.Diagnostics.Should().BeEmpty();
        LoadBytes(linear).Should().Equal((0x12FFFF, (byte)0x11), (0x130000, (byte)0xDB));
        linear.Files[options.OutputFile].ToArray().Should().Equal(0x5A, 0x5A, 0x11, 0xDB);
        linear.Symbols["__ROM_FILEOFFS__"].Should().Be(2);

        AssemblyResult wrapped = AssembleLayout(".byte $11,$22", options);
        wrapped.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("cannot wrap in a linear linker MEMORY region");
        wrapped.Files.Should().BeEmpty();
    }

    /// <summary>
    ///  A logically straddling instruction cannot be placed even when the output buffer has room.
    /// </summary>
    [TestMethod]
    public void LayoutRejectsStraddlingInstructions()
    {
        AssemblyResult result = AssembleLayout(".logicalorg $34FFFF\nlda $12", origin: 0x128000, size: 2);
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("bank boundary");
    }

    /// <summary>
    ///  A missing section is reported before inspecting the layout of its statements.
    /// </summary>
    [TestMethod]
    public void LayoutDiagnosesUnknownSections()
    {
        AssemblyResult result = Assemble(".section Missing\nnop", 1);
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("Unknown section 'Missing'");
    }

    /// <summary>
    ///  The public model cannot give a linear loader a wrapped buffer, but still accepts an explicit linear origin.
    /// </summary>
    [TestMethod]
    public void LayoutPublicAssemblyRequiresLinearLoadAddresses()
    {
        const string Wrapped = ".byte $00,$EA";
        AssemblyOptions options = new(W65C816Isa.Name, 0x12FFFF, 2);
        AssemblyResult wrapped = s_assembler.Assemble(new AssemblySource(Wrapped), options);
        wrapped.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("nonlinear load");
        wrapped.Sections.Should().BeEmpty();

        AssemblyResult linear = s_assembler.Assemble(new AssemblySource(".org $130000\nnop"), options);
        AssertBytes(linear, [0, 0xEA]);
        SourceBuild.OutputBytes(linear).ToArray().Should().Equal(0, 0xEA);

        AssemblyResult mapped = AssembleLayout(Wrapped, options);
        AssertBytes(mapped, [0, 0xEA]);
        Action raw = () => SourceBuild.OutputBytes(mapped);
        raw.Should().Throw<InvalidDataException>().WithMessage("*nonlinear load*");
    }

    private static (int Address, byte Byte)[] LoadBytes(AssemblyResult result)
    {
        List<(int Address, byte Byte)> bytes = [];
        foreach ((int address, ReadOnlyMemory<byte> data) in SourceBuild.Emitted(result))
        {
            for (int offset = 0; offset < data.Length; offset++) { bytes.Add((address + offset, data.Span[offset])); }
        }

        return [.. bytes];
    }

    private static AssemblyResult AssembleLayout(string source, int origin, int size) =>
        AssembleLayout(source, new(W65C816Isa.Name, origin, size));

    private static AssemblyResult AssembleLayout(string source, AssemblyOptions options, string path = "")
    {
        AssemblyParseResult parsed = NativeAssembler.Parse(new AssemblySource(source, path), options);
        return parsed.Success
            ? s_assembler.AssembleWithLoadRanges(parsed.Project, options)
            : NativeAssembler.Failed(parsed);
    }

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
