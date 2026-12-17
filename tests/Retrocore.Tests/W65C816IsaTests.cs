// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.W65C816;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  Checks the W65C816 ISA independently of the assembler and processor.
/// </summary>
[TestClass]
public class W65C816IsaTests
{
    // Transcribed by opcode from tables 5-4 and 5-5 of the WDC W65C816S data sheet, March 13, 2024:
    // https://www.westerndesigncenter.com/wdc/documentation/w65c816s.pdf
    // Use table 5-5 to distinguish the stack instructions with operands, and the M/X widths of '#' in 5-4.
    // 5-4 calls $5C JMP; section 6.3.2.4 also calls this long form JML.
    private const string Matrix = """
        BRK! ORA(u) COP! ORA(s) TSBd ORAd ASLd ORA[d] PHPs ORA#m ASLA PHDs TSBa ORAa ASLa ORAl
        BPLr ORA(v) ORA(d) ORA(t) TRBd ORAp ASLp ORA[v] CLCi ORAy INCA TCSi TRBa ORAx ASLx ORAz
        JSRj AND(u) JSLk AND(s) BITd ANDd ROLd AND[d] PLPs AND#m ROLA PLDs BITa ANDa ROLa ANDl
        BMIr AND(v) AND(d) AND(t) BITp ANDp ROLp AND[v] SECi ANDy DECA TSCi BITx ANDx ROLx ANDz
        RTIs EOR(u) WDM! EOR(s) MVPb EORd LSRd EOR[d] PHAs EOR#m LSRA PHKs JMPj EORa LSRa EORl
        BVCr EOR(v) EOR(d) EOR(t) MVNb EORp LSRp EOR[v] CLIi EORy PHYs TCDi JMPk EORx LSRx EORz
        RTSs ADC(u) PERh ADC(s) STZd ADCd RORd ADC[d] PLAs ADC#m RORA RTLs JMP(a) ADCa RORa ADCl
        BVSr ADC(v) ADC(d) ADC(t) STZp ADCp RORp ADC[v] SEIi ADCy PLYs TDCi JMP(u16) ADCx RORx ADCz
        BRAr STA(u) BRLR STA(s) STYd STAd STXd STA[d] DEYi BIT#m TXAi PHBs STYa STAa STXa STAl
        BCCr STA(v) STA(d) STA(t) STYp STAp STXq STA[v] TYAi STAy TXSi TXYi STZa STAx STZx STAz
        LDY#x LDA(u) LDX#x LDA(s) LDYd LDAd LDXd LDA[d] TAYi LDA#m TAXi PLBs LDYa LDAa LDXa LDAl
        BCSr LDA(v) LDA(d) LDA(t) LDYp LDAp LDXq LDA[v] CLVi LDAy TSXi TYXi LDYx LDAx LDXy LDAz
        CPY#x CMP(u) REP# CMP(s) CPYd CMPd DECd CMP[d] INYi CMP#m DEXi WAIi CPYa CMPa DECa CMPl
        BNEr CMP(v) CMP(d) CMP(t) PEI(d) CMPp DECp CMP[v] CLDi CMPy PHXs STPi JML[a] CMPx DECx CMPz
        CPX#x SBC(u) SEP# SBC(s) CPXd SBCd INCd SBC[d] INXi SBC#m NOPi XBAi CPXa SBCa INCa SBCl
        BEQr SBC(v) SBC(d) SBC(t) PEAw SBCp INCp SBC[v] SEDi SBCy PLXs XCEi JSR(u16) SBCx INCx SBCz
        """;

    /// <summary>
    ///  Checks every opcode's mnemonic, form and length in each distinct CPU mode.
    /// </summary>
    /// <param name="e">Emulation mode.</param>
    /// <param name="m">Eight-bit accumulator mode.</param>
    /// <param name="x">Eight-bit index mode.</param>
    [TestMethod]
    [DataRow(true, false, false)]
    [DataRow(false, false, false)]
    [DataRow(false, false, true)]
    [DataRow(false, true, false)]
    [DataRow(false, true, true)]
    public void OpcodesMatchWdcMatrix(bool e, bool m, bool x)
    {
        InstructionSet set = W65C816Isa.Set;
        string[] cells = Matrix.Split(separator: (char[]?)null, StringSplitOptions.RemoveEmptyEntries);
        cells.Length.Should().Be(256);
        set.Encodings.Count.Should().Be(256);
        IsaDecodeState state = new(e, m, x);
        for (int opcode = 0; opcode < cells.Length; opcode++)
        {
            string cell = cells[opcode];
            string mnemonic = opcode == 0x5C ? "JML" : cell[..3];
            (string form, int length) = Expected(opcode, cell[3..], e || m, e || x);
            string because = $"${opcode:X2} is {cell} in the WDC matrix";
            set.TryDecode([(byte)opcode], state, out int decoded, out int size).Should().BeTrue(because);
            IsaEncoding encoding = set.GetEncoding(decoded);
            set.MnemonicName(encoding.Mnemonic).Should().Be(mnemonic, because);
            set.Forms[encoding.Form].Name.Should().Be(form, because);
            size.Should().Be(length, because);
            set.Size(decoded, state).Should().Be(length, because);
        }
    }

    /// <summary>
    ///  Stateless decoding rejects only the instructions that need mode to determine their length.
    /// </summary>
    [TestMethod]
    public void StatelessDecodingDoesNotGuess()
    {
        InstructionSet set = W65C816Isa.Set;
        string[] cells = Matrix.Split(separator: (char[]?)null, StringSplitOptions.RemoveEmptyEntries);
        for (int opcode = 0; opcode < cells.Length; opcode++)
        {
            byte[] bytes = [(byte)opcode, 0x12, 0x34, 0x56];
            string mode = cells[opcode][3..];
            bool fixedSize = mode is not ("#m" or "#x");
            string because = $"opcode ${opcode:X2} {(fixedSize ? "has fixed width" : "needs CPU state")}";
            set.TryDecode(bytes, out int id).Should().Be(fixedSize, because);
            set.TryDecode(bytes, out int sizedId, out int size).Should().Be(fixedSize, because);
            if (fixedSize)
            {
                int expected = Expected(opcode, mode, narrowM: true, narrowX: true).Length;
                sizedId.Should().Be(id, because);
                size.Should().Be(expected, because);
                set.Size(id).Should().Be(expected, because);
                set.FirstByteMap[opcode].Should().Be((uint)(id | (expected << 16)), because);
            }
            else
            {
                id.Should().Be(-1, because);
                sizedId.Should().Be(-1, because);
                size.Should().Be(0, because);
                set.FirstByteMap[opcode].Should().Be(InstructionSet.NoSingleByteOpcode, because);
                set.TryDecode(bytes, new(E: false, M: false, X: false), out int stateId, out _).Should().BeTrue(because);
                Action stateless = () => set.Size(stateId);
                stateless.Should().Throw<InvalidOperationException>(because);
                set.Size(stateId, state: default).Should().BeNull(because);
            }
        }
    }

    /// <summary>
    ///  The other width bit is not needed, but a clear M or X does not disambiguate unknown E.
    /// </summary>
    [TestMethod]
    public void PartiallyKnownModeResolvesOnlyUnambiguousWidths()
    {
        InstructionSet set = W65C816Isa.Set;
        set.TryDecode([0xA9], new(E: false, M: false, X: null), out _, out int wide).Should().BeTrue();
        wide.Should().Be(3);
        set.TryDecode([0xA9], new(E: null, M: false, X: null), out _, out _).Should().BeFalse();
        set.TryDecode([0xA2], new(E: null, M: null, X: true), out _, out int narrow).Should().BeTrue();
        narrow.Should().Be(2);
        set.TryDecode([0xA2], new(E: false, M: false, X: null), out _, out _).Should().BeFalse();
        set.TryDecode([0xA9], new(E: true, M: null, X: null), out _, out int emulated).Should().BeTrue();
        emulated.Should().Be(2);
    }

    /// <summary>
    ///  Stack counts distinguish accumulator width, index width and the interrupt frame.
    /// </summary>
    [TestMethod]
    public void StackEffectsUseTheCorrectStateBit()
    {
        InstructionSet set = W65C816Isa.Set;
        IsaDecodeState native = new(E: false, M: false, X: true);
        Effect(0x48).BytesPushed(native).Should().Be(2); // PHA
        Effect(0xDA).BytesPushed(native).Should().Be(1); // PHX
        Effect(0x5A).BytesPushed(native).Should().Be(1); // PHY
        Effect(0x68).BytesPulled(native).Should().Be(2); // PLA
        Effect(0xFA).BytesPulled(native).Should().Be(1); // PLX
        Effect(0x7A).BytesPulled(native).Should().Be(1); // PLY
        Effect(0x08).BytesPushed(state: default).Should().Be(1); // PHP
        Effect(0x8B).BytesPushed(native).Should().Be(1); // PHB
        Effect(0x0B).BytesPushed(native).Should().Be(2); // PHD
        Effect(0x4B).BytesPushed(native).Should().Be(1); // PHK
        Effect(0xF4).BytesPushed(native).Should().Be(2); // PEA
        Effect(0xD4).BytesPushed(native).Should().Be(2); // PEI
        Effect(0x62).BytesPushed(native).Should().Be(2); // PER
        Effect(0x20).BytesPushed(native).Should().Be(2); // JSR
        Effect(0x22).BytesPushed(native).Should().Be(3); // JSL
        Effect(0xAB).BytesPulled(native).Should().Be(1); // PLB
        Effect(0x2B).BytesPulled(native).Should().Be(2); // PLD
        Effect(0x28).BytesPulled(native).Should().Be(1); // PLP
        Effect(0x60).BytesPulled(native).Should().Be(2); // RTS
        Effect(0x6B).BytesPulled(native).Should().Be(3); // RTL
        Effect(0x40).BytesPulled(new(E: true, M: true, X: true)).Should().Be(3); // RTI emulation frame
        Effect(0x40).BytesPulled(native).Should().Be(4); // RTI native frame
        Effect(0x48).BytesPushed(state: default).Should().BeNull();
        Effect(0x40).BytesPulled(state: default).Should().BeNull();

        InstructionEffects Effect(byte opcode)
        {
            set.TryDecode([opcode], out int encoding).Should().BeTrue();
            return set.Effects(encoding);
        }
    }

    /// <summary>
    ///  Checks program-byte reads and stack transfers counted in the first case of each pinned fixture.
    /// </summary>
    /// <param name="opcode">The fixture opcode.</param>
    /// <param name="e">The initial E bit.</param>
    /// <param name="p">The initial P byte.</param>
    /// <param name="length">The number of program-qualified reads.</param>
    /// <param name="pushed">The number of qualified writes to the stack.</param>
    /// <param name="pulled">The number of qualified reads from the stack.</param>
    [TestMethod]
    // SingleStepTests/65816, 307c63f5673c8c6b861c52f71ddb89212a227480, v1/{opcode}.{mode}.json.
    [DataRow(0x00, true, 0xBA, 2, 3, 0)]
    [DataRow(0x00, false, 0xB9, 2, 4, 0)]
    [DataRow(0x40, true, 0x76, 1, 0, 3)]
    [DataRow(0x40, false, 0x87, 1, 0, 4)]
    [DataRow(0xEA, true, 0x7A, 1, 0, 0)]
    [DataRow(0xEA, false, 0xAA, 1, 0, 0)]
    public void RepresentativeLengthsAndStackCountsMatchPinnedFixtures(int opcode, bool e, int p, int length, int pushed, int pulled)
    {
        InstructionSet set = W65C816Isa.Set;
        IsaDecodeState state = new(e, (p & 0x20) != 0, (p & 0x10) != 0);
        set.TryDecode([(byte)opcode], state, out int decoded, out int size).Should().BeTrue();
        size.Should().Be(length);
        InstructionEffects effects = set.Effects(decoded);
        effects.BytesPushed(state).Should().Be(pushed);
        effects.BytesPulled(state).Should().Be(pulled);
    }

    /// <summary>
    ///  Distinguishes pointer-read banks from destination banks and source syntax from byte order.
    /// </summary>
    [TestMethod]
    public void BankAndOperandMetadataDescribeReferences()
    {
        InstructionSet set = W65C816Isa.Set;
        Bank(0xAD, IsaBankSource.None, IsaBankSource.Data); // LDA absolute
        Bank(0xA3, IsaBankSource.None, IsaBankSource.Zero); // LDA e,S
        Bank(0xB3, IsaBankSource.Zero, IsaBankSource.Data); // LDA (e,S),Y
        Bank(0xB7, IsaBankSource.Zero, IsaBankSource.Pointer); // LDA [dp],Y
        Bank(0xAF, IsaBankSource.None, IsaBankSource.Encoded); // LDA long
        Bank(0x82, IsaBankSource.None, IsaBankSource.Program); // BRL
        Bank(0x4C, IsaBankSource.None, IsaBankSource.Program); // JMP a
        Bank(0x6C, IsaBankSource.Zero, IsaBankSource.Program); // JMP (a)
        Bank(0xFC, IsaBankSource.Program, IsaBankSource.Program); // JSR (a,X)
        Bank(0xDC, IsaBankSource.Zero, IsaBankSource.Pointer); // JML [a]
        Bank(0xD4, IsaBankSource.Zero, IsaBankSource.None); // PEI (dp)
        Bank(0xF4, IsaBankSource.None, IsaBankSource.None); // PEA

        set.TryDecode([0x54], out int move).Should().BeTrue();
        OperandForm block = set.Forms[set.GetEncoding(move).Form];
        block.Patterns[0].Should().Be("{},{}");
        block.FieldOffset(0).Should().Be(1); // Source bank
        block.FieldOffset(1).Should().Be(0); // Destination bank
        set.Flow(move).Should().Be(InstructionFlow.Repeat);
        Form(0x42).Field(0).Should().Be(OperandFieldKind.Signature);
        Form(0x42).Role.Should().Be(OperandRole.None);

        set.GetMnemonic("TAD").Should().Be(set.GetMnemonic("TCD"));

        void Bank(byte opcode, IsaBankSource pointer, IsaBankSource address)
        {
            OperandForm form = Form(opcode);
            form.PointerBank.Should().Be(pointer);
            form.AddressBank.Should().Be(address);
        }

        OperandForm Form(byte opcode)
        {
            set.TryDecode([opcode], out int encoding).Should().BeTrue();
            return set.Forms[set.GetEncoding(encoding).Form];
        }
    }

    /// <summary>
    ///  Width-sensitive effects preserve the accumulator's other byte and read the mode bits they depend on.
    /// </summary>
    [TestMethod]
    public void EffectsDescribeModeDependentRegisters()
    {
        InstructionSet set = W65C816Isa.Set;
        uint accumulator = set.Description.RegisterMask("A");
        uint accumulatorLow = set.Description.RegisterMask("AL");
        uint accumulatorHigh = set.Description.RegisterMask("B");
        uint emulation = set.Description.RegisterMask("E");
        set.TryDecode([0xA9], state: new(E: false, M: true, X: true), out int lda, out _).Should().BeTrue();
        InstructionEffects load = set.Effects(lda);
        (load.FlagsRead & 0x20).Should().Be(0x20);
        (load.RegistersRead & accumulator).Should().Be(0);
        (load.RegistersWritten & accumulatorLow).Should().Be(accumulatorLow);
        (load.RegistersWritten & accumulatorHigh).Should().Be(0);
        (load.RegistersMayWrite & accumulatorHigh).Should().Be(accumulatorHigh);

        set.TryDecode([0x54], out int move).Should().BeTrue();
        InstructionEffects blockMove = set.Effects(move);
        (blockMove.FlagsRead & 0x10).Should().Be(0x10);

        set.TryDecode([0x28], out int pull).Should().BeTrue();
        (set.Effects(pull).RegistersRead & emulation).Should().Be(emulation);
    }

    /// <summary>
    ///  Emulation affects stack updates and direct-page wrapping, but not every direct-page form.
    /// </summary>
    /// <param name="opcode">The opcode whose effect is checked.</param>
    /// <param name="readsEmulation">Whether changing E can change the stack update or address.</param>
    [TestMethod]
    [DataRow(0x08, true)] // PHP
    [DataRow(0x60, true)] // RTS
    [DataRow(0xB5, true)] // LDA dp,X
    [DataRow(0xB6, true)] // LDX dp,Y
    [DataRow(0xA1, true)] // LDA (dp,X)
    [DataRow(0xB2, true)] // LDA (dp)
    [DataRow(0xB1, true)] // LDA (dp),Y
    [DataRow(0xA5, false)] // LDA dp
    [DataRow(0xB7, false)] // LDA [dp],Y
    public void EffectsAccountForEmulationWrapping(int opcode, bool readsEmulation)
    {
        InstructionSet set = W65C816Isa.Set;
        uint emulation = set.Description.RegisterMask("E");
        set.TryDecode([(byte)opcode], out int encoding).Should().BeTrue();
        ((set.Effects(encoding).RegistersRead & emulation) != 0).Should().Be(readsEmulation);
    }

    /// <summary>
    ///  An accumulator operation can preserve B without preserving any of the flags it always sets.
    /// </summary>
    /// <param name="opcode">An opcode that writes AL and may write B.</param>
    /// <param name="flags">The unconditional status bits, in the CPU's P-byte layout.</param>
    [TestMethod]
    [DataRow(0x65, 0xC3)] // ADC dp
    [DataRow(0xE9, 0xC3)] // SBC immediate
    [DataRow(0x09, 0x82)] // ORA immediate
    [DataRow(0x29, 0x82)] // AND immediate
    [DataRow(0x45, 0x82)] // EOR dp
    [DataRow(0xA5, 0x82)] // LDA dp
    [DataRow(0x8A, 0x82)] // TXA
    [DataRow(0x98, 0x82)] // TYA
    [DataRow(0x68, 0x82)] // PLA
    public void ConditionalAccumulatorHighWritesDoNotAffectFlagCertainty(int opcode, int flags)
    {
        InstructionSet set = W65C816Isa.Set;
        uint high = set.Description.RegisterMask("B");
        foreach (bool narrow in new[] { false, true })
        {
            IsaDecodeState state = new(E: false, M: narrow, X: false);
            set.TryDecode([(byte)opcode], state, out int encoding, out _).Should().BeTrue();
            InstructionEffects effects = set.Effects(encoding);
            effects.FlagsWritten.Should().Be((byte)flags);
            effects.FlagsMayWrite.Should().Be(0);
            (effects.RegistersMayWrite & high).Should().Be(high);
            (effects.RegistersWritten & high).Should().Be(0);
        }
    }

    /// <summary>
    ///  WDC vectors are retained for both native and emulation mode.
    /// </summary>
    [TestMethod]
    public void VectorsMatchWdcTable()
    {
        InstructionSet set = W65C816Isa.Set;
        set.Description.NativeVectors["COP"].Should().Be(0xFFE4u);
        set.Description.NativeVectors["BRK"].Should().Be(0xFFE6u);
        set.Description.NativeVectors["ABORT"].Should().Be(0xFFE8u);
        set.Description.NativeVectors["NMI"].Should().Be(0xFFEAu);
        set.Description.NativeVectors["IRQ"].Should().Be(0xFFEEu);
        set.Description.EmulationVectors["COP"].Should().Be(0xFFF4u);
        set.Description.EmulationVectors["ABORT"].Should().Be(0xFFF8u);
        set.Description.EmulationVectors["NMI"].Should().Be(0xFFFAu);
        set.Description.EmulationVectors["RESET"].Should().Be(0xFFFCu);
        set.Description.EmulationVectors["IRQ"].Should().Be(0xFFFEu);
        set.Description.EmulationVectors["BRK"].Should().Be(0xFFFEu);
    }

    /// <summary>
    ///  Address forms retain their narrow-to-wide chains for direct-page, absolute and long encodings.
    /// </summary>
    [TestMethod]
    public void AddressFormsLinkTheirWidthAlternatives()
    {
        InstructionSet set = W65C816Isa.Set;
        Form("DirectPage").NarrowOf.Should().Be(Form("Absolute").Id);
        Form("Absolute").NarrowOf.Should().Be(Form("AbsoluteLong").Id);
        Form("DirectPageIndexedX").NarrowOf.Should().Be(Form("AbsoluteIndexedX").Id);
        Form("AbsoluteIndexedX").NarrowOf.Should().Be(Form("AbsoluteLongIndexedX").Id);
        Form("DirectPageIndexedY").NarrowOf.Should().Be(Form("AbsoluteIndexedY").Id);
        Form("AbsoluteProgram").NarrowOf.Should().Be(Form("AbsoluteLongProgram").Id);

        OperandForm Form(string name) =>
            set.Description.Form(name) ?? throw new AssertFailedException($"No {name} form.");
    }

    /// <summary>
    ///  Indexed Y syntax offers the two real LDX encodings, with no long alternative.
    /// </summary>
    [TestMethod]
    public void IndexedYMatcherOffersDirectPageAndAbsolute()
    {
        InstructionSet set = W65C816Isa.Set;
        int ldx = set.GetMnemonic("LDX");
        ushort wide = OperandFormMatcher.Get(set.Description).Classify(set, ldx, "$12,Y", out ushort narrow);
        set.TryGet(ldx, narrow, out int directPage).Should().BeTrue();
        set.GetEncoding(directPage).Opcode.Should().Be(0xB6u);
        set.TryGet(ldx, wide, out int absolute).Should().BeTrue();
        set.GetEncoding(absolute).Opcode.Should().Be(0xBEu);
    }

    /// <summary>
    ///  AL and B are distinct effect atoms; the full-width C alias covers both.
    /// </summary>
    [TestMethod]
    public void AccumulatorAliasesPartitionTheEffectMask()
    {
        InstructionSet set = W65C816Isa.Set;
        uint low = set.Description.RegisterMask("AL");
        uint high = set.Description.RegisterMask("B");
        uint full = low | high;
        low.Should().NotBe(0);
        high.Should().NotBe(0);
        (low & high).Should().Be(0);
        set.Description.RegisterMask("C").Should().Be(full);
        set.Description.RegisterMask("A").Should().Be(full);
    }

    /// <summary>
    ///  The 24-bit bus is distinct from the 16-bit PC; emulation reuses the saved M and X bits.
    /// </summary>
    [TestMethod]
    public void AddressAndModeMetadataAreIndependent()
    {
        InstructionSet set = W65C816Isa.Set;
        set.AddressBits.Should().Be(24);
        set.AddressDigits.Should().Be(6);
        set.PcWrapBits.Should().Be(16);
        set.Description.EmulationRegister.Should().Be("E");
        set.Description.Flags.Single(flag => flag.Name == "M").EmulationRole.Should().Be("unused");
        set.Description.Flags.Single(flag => flag.Name == "X").EmulationRole.Should().Be("break");
        set.Description.RegisterAliases
            .Select(alias => (alias.Name, alias.Register, alias.Offset, alias.Bits))
            .Should().Equal(("AL", "A", 0, 8), ("B", "A", 8, 8), ("C", "A", 0, 16));
    }

    /// <summary>
    ///  The descriptor is not selectable through the default toolchain catalog.
    /// </summary>
    [TestMethod]
    public void DescriptorIsNotInTheDefaultCpuCatalog() =>
        CpuCatalog.InstructionSets.Should().NotContainKey(W65C816Isa.Name);

    private static (string Form, int Length) Expected(int opcode, string mode, bool narrowM, bool narrowX) => mode switch
    {
        "i" => ("Implied", 1),
        "s" => ("Stack", 1),
        "A" => ("Accumulator", 1),
        "!" => ("Signature", 2),
        "#" => ("Immediate", 2),
        "#m" => ("ImmediateM", narrowM ? 2 : 3),
        "#x" => ("ImmediateX", narrowX ? 2 : 3),
        "d" => ("DirectPage", 2),
        "p" => ("DirectPageIndexedX", 2),
        "q" => ("DirectPageIndexedY", 2),
        "(d)" => (opcode == 0xD4 ? "StackDirectIndirect" : "DirectPageIndirect", 2),
        "(u)" => ("DirectPageIndexedIndirect", 2),
        "(v)" => ("DirectPageIndirectIndexedY", 2),
        "[d]" => ("DirectPageIndirectLong", 2),
        "[v]" => ("DirectPageIndirectLongIndexedY", 2),
        "(s)" => ("StackRelative", 2),
        "(t)" => ("StackRelativeIndirectIndexedY", 2),
        "a" => ("Absolute", 3),
        "x" => ("AbsoluteIndexedX", 3),
        "y" => ("AbsoluteIndexedY", 3),
        "j" => ("AbsoluteProgram", 3),
        "(a)" => ("AbsoluteIndirect", 3),
        "(u16)" => ("AbsoluteIndexedIndirect", 3),
        "l" => ("AbsoluteLong", 4),
        "z" => ("AbsoluteLongIndexedX", 4),
        "k" => ("AbsoluteLongProgram", 4),
        "[a]" => ("AbsoluteIndirectLong", 3),
        "r" => ("Relative", 2),
        "R" => ("RelativeLong", 3),
        "b" => ("BlockMove", 3),
        "w" => ("StackAbsolute", 3),
        "h" => ("StackRelativeLong", 3),
        _ => throw new ArgumentOutOfRangeException(nameof(mode), mode, "Unknown matrix mode.")
    };
}
