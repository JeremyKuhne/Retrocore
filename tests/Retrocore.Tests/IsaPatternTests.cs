// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  Opcode words given as bit patterns, with operand fields in their bits, as the 68000's are: parsing, the word
///  decode table, which pattern wins a word, and ext fields sized by the set's codec.
/// </summary>
[TestClass]
public class IsaPatternTests
{
    private const string Header = """
        [isa]
        endian big
        [forms]
        Implied       ""
        Quick         "#{},D{}"        fields=sbits,bits
        AddQuick      "#{},{}"         fields=quick,ext
        Trap          "#{}"            fields=bits
        Immediate     "#{}"            fields=word
        DataToEa      "D{},{}"         fields=bits,ext
        Postincrement "[A{}+],[A{}+]"  fields=bits,bits
        Branch        "{}"             fields=ext
        """;

    // A 68000-like set: NOP and TRAP share a prefix, CMPM fixes more bits than EOR where their words overlap, and
    // ADDQ's and BRA's ext fields take extension words.
    private const string Cpu = """
        [Cpu]
        0100_1110_0111_0001    NOP    Implied t=4
        0100_1110_0100_vvvv    TRAP   Trap $1=v
        0100_1110_0111_0010    STOP   Immediate
        0111_DDD_0_iiiiiiii    MOVEQ  Quick $1=i $2=D
        0101_qqq_0_01_MMMRRR   ADDQ.W AddQuick $1=q $2=MR:alterable
        1011_DDD_1_01_MMMRRR   EOR.W  DataToEa $1=D $2=MR:data-alterable
        1011_XXX_1_01_001_YYY  CMPM.W Postincrement $1=Y $2=X
        0110_0000_dddddddd     BRA    Branch $1=d:branch
        """;

    /// <summary>
    ///  A word decodes to its pattern's encoding, whose fields read and write back through the opcode's bits.
    /// </summary>
    [TestMethod]
    public void FieldsAreReadFromAndPutIntoTheOpcodeBits()
    {
        InstructionSet set = Parse();
        set.HasOpcodePatterns.Should().BeTrue();
        set.FirstByteMap[0x76].Should().Be(InstructionSet.NoSingleByteOpcode);

        // MOVEQ #-1,D3.
        set.TryDecode([0x76, 0xFF], out int moveq, out int size).Should().BeTrue();
        Name(set, moveq).Should().Be("MOVEQ");
        size.Should().Be(2);
        set.OpcodeFieldValue(moveq, 0, 0x76FF).Should().Be(-1);
        set.OpcodeFieldValue(moveq, 1, 0x76FF).Should().Be(3);

        set.TryPutOpcodeField(moveq, 0, 0x7000, -128, out uint word).Should().BeTrue();
        set.TryPutOpcodeField(moveq, 1, word, 7, out word).Should().BeTrue();
        word.Should().Be(0x7E80);
        set.TryPutOpcodeField(moveq, 0, 0x7000, 128, out _).Should().BeFalse();
        set.TryPutOpcodeField(moveq, 1, 0x7000, 8, out _).Should().BeFalse();

        // The fixed bits, as bytes in the order a hex opcode line gives them.
        IsaEncoding encoding = set.GetEncoding(moveq);
        encoding.OpcodeLength.Should().Be(2);
        encoding.Opcode.Should().Be(0x0070u);
        encoding.OpcodeMask.Should().Be(0x00F1u);
        encoding.OpcodeByte(0).Should().Be(0x70);

        set.TryDecode([0x4E, 0x71], out int nop, out size).Should().BeTrue();
        Name(set, nop).Should().Be("NOP");
        set.GetEncoding(nop).Cycles.Should().Be(4);
        set.GetEncoding(nop).OpcodeMask.Should().Be(0xFFFFu);
        set.TryDecode([0x4E, 0x4F], out int trap).Should().BeTrue();
        set.OpcodeFieldValue(trap, 0, 0x4E4F).Should().Be(15);
        set.TryDecode([0x4E, 0x72, 0x27, 0x00], out int stop, out size).Should().BeTrue();
        Name(set, stop).Should().Be("STOP");
        size.Should().Be(4);

        set.TryDecode([0x4E, 0x73], out _).Should().BeFalse();
        set.TryDecode([0x4E], out _).Should().BeFalse();
    }

    /// <summary>
    ///  A quick count reads all bits clear as one more than the largest value they hold, and its ext field's
    ///  extension words count in the size.
    /// </summary>
    [TestMethod]
    public void ExtFieldsAddTheirExtensionWords()
    {
        InstructionSet set = Parse();

        // ADDQ.W #8,$12345678 (mode 7, register 1: a long absolute address).
        set.TryDecode([0x50, 0x79, 0x12, 0x34, 0x56, 0x78], out int addq, out int size).Should().BeTrue();
        Name(set, addq).Should().Be("ADDQ.W");
        size.Should().Be(6);
        set.OpcodeFieldValue(addq, 0, 0x5079).Should().Be(8);
        set.OpcodeFieldValue(addq, 1, 0x5079).Should().Be(0b111_001);
        set.ExtendedFieldClass(addq, 1).Should().Be(PatternTestCodec.Alterable);
        set.TryPutOpcodeField(addq, 0, 0x5079, 8, out uint word).Should().BeTrue();
        word.Should().Be(0x5079);
        set.TryPutOpcodeField(addq, 0, 0x5079, 0, out _).Should().BeFalse();

        // Its extension words are missing.
        set.TryDecode([0x50, 0x79, 0x12, 0x34], out _, out _).Should().BeFalse();

        // ADDQ.W #1,D0 takes none; mode 7, register 2 is not alterable, so the word decodes as nothing.
        set.TryDecode([0x52, 0x40], out _, out size).Should().BeTrue();
        size.Should().Be(2);
        set.TryDecode([0x50, 0x7A, 0x00, 0x00], out _, out _).Should().BeFalse();

        // BRA with a zero 8-bit displacement takes a 16-bit one.
        set.TryDecode([0x60, 0x00, 0x00, 0x10], out int bra, out size).Should().BeTrue();
        size.Should().Be(4);
        set.TryDecode([0x60, 0x10], out _, out size).Should().BeTrue();
        size.Should().Be(2);
        set.OpcodeFieldValue(bra, 0, 0x6010).Should().Be(0x10);
    }

    /// <summary>
    ///  Where EOR's and CMPM's patterns overlap, CMPM fixes more bits and takes the words.
    /// </summary>
    [TestMethod]
    public void MoreSpecificPatternsTakeOverlappingWords()
    {
        InstructionSet set = Parse();
        set.TryDecode([0xB3, 0x40], out int eor).Should().BeTrue();
        Name(set, eor).Should().Be("EOR.W");
        set.TryDecode([0xB3, 0x48], out int cmpm).Should().BeTrue();
        Name(set, cmpm).Should().Be("CMPM.W");
        set.OpcodeFieldValue(cmpm, 0, 0xB348).Should().Be(0);
        set.OpcodeFieldValue(cmpm, 1, 0xB348).Should().Be(1);
    }

    /// <summary>
    ///  A word two patterns match decodes as the one that fixes more bits; two that fix as many are an error.
    /// </summary>
    [TestMethod]
    public void ThePatternThatFixesMoreBitsWins()
    {
        InstructionSet set = IsaParser.Parse($$"""
            {{Header}}
            [Cpu]
            0000_0000_0000_aaaa  ANY  Trap $1=a
            0000_0000_0000_0001  ONE  Implied
            """).InstructionSets["Cpu"];

        set.TryDecode([0x00, 0x01], out int one).Should().BeTrue();
        Name(set, one).Should().Be("ONE");
        set.TryDecode([0x00, 0x02], out int any).Should().BeTrue();
        Name(set, any).Should().Be("ANY");

        Action tie = () => IsaParser.Parse($$"""
            {{Header}}
            [Cpu]
            0000_0000_aaaa_0000  HIGH  Trap $1=a
            0000_0000_0000_bbbb  LOW   Trap $1=b
            """);

        tie.Should().Throw<FormatException>().WithMessage("*HIGH Trap and LOW Trap both decode $0000*");
    }

    /// <summary>
    ///  A word whose bits a pattern's ext class rejects decodes as the next pattern that matches it.
    /// </summary>
    [TestMethod]
    public void ClassesLeaveWordsToPatternsThatFixFewerBits()
    {
        InstructionSet set = IsaParser.Parse($$"""
            {{Header}}
            [Cpu]
            0100_0000_00_MMMRRR  TST  Branch $1=MR:data-alterable
            0100_0000_aaaa_aaaa  ANY  Trap $1=a
            """, extensions: _ => PatternTestCodec.Instance).InstructionSets["Cpu"];

        set.TryDecode([0x40, 0x00], out int data).Should().BeTrue();
        Name(set, data).Should().Be("TST");

        // Mode 1, an address register, is not data-alterable.
        set.TryDecode([0x40, 0x08], out int address).Should().BeTrue();
        Name(set, address).Should().Be("ANY");
        set.OpcodeFieldValue(address, 0, 0x4008).Should().Be(0x08);
        set.TryDecode([0x40, 0x09], out int other).Should().BeTrue();
        Name(set, other).Should().Be("ANY");
    }

    /// <summary>
    ///  A form's extension order says which field's extension words come first, whatever the operand order.
    /// </summary>
    [TestMethod]
    public void ExtensionOrderPlacesEachFieldsWords()
    {
        InstructionSet set = IsaParser.Parse($$"""
            {{Header}}
            Reordered "{},{}" fields=ext,ext extension-order=2,1
            [Cpu]
            0100_1100_10_MMMRRR  LOAD  Reordered $1=MR:alterable $2=:counted
            """, extensions: _ => PatternTestCodec.Instance).InstructionSets["Cpu"];

        set.GetForm(set.GetEncoding(0).Form).ExtensionOrder.Should().Equal(1, 0);

        // The counted field's word comes first and counts itself and one more word; then mode 7, register 1's two.
        set.TryDecode([0x4C, 0xB9, 0x00, 0x02, 0x00, 0x00, 0x12, 0x34, 0x56, 0x78], out _, out int size).Should().BeTrue();
        size.Should().Be(10);
    }

    /// <summary>
    ///  An extension order names every field once, and only fields held in opcode bits.
    /// </summary>
    /// <param name="form">The form line.</param>
    [TestMethod]
    [DataRow("Bad \"{},{}\" fields=ext,ext extension-order=1")]
    [DataRow("Bad \"{},{}\" fields=ext,ext extension-order=1,1")]
    [DataRow("Bad \"{},{}\" fields=ext,ext extension-order=2,3")]
    [DataRow("Bad \"{},{}\" fields=ext,word extension-order=2,1")]
    [DataRow("Bad \"{},{}\" fields=ext,ext extension-order=2,x")]
    public void MalformedExtensionOrdersAreErrors(string form)
    {
        Action parse = () => IsaParser.Parse($"{Header}\n{form}\n");
        parse.Should().Throw<FormatException>().WithMessage("*xtension*order*");
    }

    /// <summary>
    ///  Without a codec, patterns with ext fields do not decode and the others still do; a derived set replaces a
    ///  pattern its base lists.
    /// </summary>
    [TestMethod]
    public void PatternsWithExtFieldsNeedACodec()
    {
        IsaDescription description = IsaParser.Parse($"""
            {Header}
            {Cpu}
            [Later : Cpu]
            0100_1110_0111_0001  NOP2  Implied
            """);

        InstructionSet set = description.InstructionSets["Cpu"];
        set.Extensions.Should().BeNull();
        set.TryDecode([0x76, 0xFF], out _).Should().BeTrue();
        set.TryDecode([0x52, 0x40], out _).Should().BeFalse();
        set.TryDecode([0xB3, 0x48], out _).Should().BeTrue();

        InstructionSet later = description.InstructionSets["Later"];
        later.TryDecode([0x4E, 0x71], out int nop).Should().BeTrue();
        Name(later, nop).Should().Be("NOP2");
    }

    /// <summary>
    ///  A little-endian description reads the opcode word low byte first.
    /// </summary>
    [TestMethod]
    public void LittleEndianWordsReadLowByteFirst()
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            [forms]
            Implied ""
            [Cpu]
            0100_1110_0111_0001  NOP  Implied
            """).InstructionSets["Cpu"];

        set.TryDecode([0x71, 0x4E], out int nop).Should().BeTrue();
        set.GetEncoding(nop).Opcode.Should().Be(0x4E71u);
        set.TryDecode([0x4E, 0x71], out _).Should().BeFalse();
    }

    /// <summary>
    ///  The byte order is the description's, even where <c>endian</c> follows the pattern lines.
    /// </summary>
    [TestMethod]
    public void ByteOrderComesFromTheWholeDescription()
    {
        InstructionSet set = IsaParser.Parse("""
            [forms]
            Implied ""
            [Cpu]
            0100_1110_0111_0001  NOP  Implied
            [isa]
            endian big
            """).InstructionSets["Cpu"];

        set.TryDecode([0x4E, 0x71], out int nop).Should().BeTrue();
        set.GetEncoding(nop).Opcode.Should().Be(0x714Eu);
        set.GetEncoding(nop).OpcodeByte(0).Should().Be(0x4E);
    }

    /// <summary>
    ///  Hex opcode lines keep every bit of their bytes fixed, except a field's bits 3-5.
    /// </summary>
    [TestMethod]
    public void HexOpcodesFixEveryBit()
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            [forms]
            Implied ""
            Bit     "{},B"  fields=bit
            [Cpu]
            00 NOP Implied
            ED 44 NEG Implied
            CB 40 BIT Bit
            """).InstructionSets["Cpu"];

        set.HasOpcodePatterns.Should().BeFalse();
        set.GetEncoding(0).OpcodeMask.Should().Be(0xFFu);
        set.TryDecode([0xED, 0x44], out int neg).Should().BeTrue();
        set.GetEncoding(neg).OpcodeMask.Should().Be(0xFFFFu);

        // Bits 3-5 of BIT's last byte hold its bit number.
        set.TryDecode([0xCB, 0x48], out int bit).Should().BeTrue();
        set.GetEncoding(bit).OpcodeMask.Should().Be(0xC7FFu);
    }

    /// <summary>
    ///  Malformed pattern lines name what is wrong.
    /// </summary>
    /// <param name="lines">The set's lines.</param>
    /// <param name="message">The error's pattern.</param>
    [TestMethod]
    [DataRow("0100_1110_0100_vvvv TRAP Trap", "*bind it with $1=letters*")]
    [DataRow("0100_1110_0100_vvvv TRAP Implied", "*No field is bound to the pattern's 'v' bits*")]
    [DataRow("0100_1110_0100_vvvv TRAP Trap $1=w", "*no 'w' bits*")]
    [DataRow("0100_1110_0100_vvvv TRAP Trap $2=v", "*n a field of form 'Trap'*")]
    [DataRow("0100_1110_0100_vvvv TRAP Trap $1=v:class", "*Only an ext field names a class*")]
    [DataRow("0110_0000_dddddddd BRA Branch $1=d", "*name its class*")]
    [DataRow("0100_1110_0100_vvvv STOP Immediate $1=v", "*not held in opcode bits*")]
    [DataRow("0111_DDD_0_iiiiiiii MOVEQ Quick $1=i $2=D $2=D", "*bound twice*")]
    [DataRow("0111_DDD_0_iiiiiiii MOVEQ Quick $1=iD $2=D", "*'D' bits are bound twice*")]
    [DataRow("0100_1110_0111_0001 NOP Implied\n0100_1110_0111_0001 NOP Implied", "*lists this pattern twice*")]
    [DataRow("0100_1110_0111_0001 NOP Implied\n00 OTHER Implied", "*some opcodes as bit patterns and others as bytes*")]
    [DataRow("4E TRAP Trap", "*give the opcode as a bit pattern*")]
    [DataRow("0100_1110_0111_0001 NOP Missing", "*Unknown form 'Missing'*")]
    [DataRow("0110_0000_dddddddd BRA Branch $1=d:unknown", "*knows no class 'unknown'*")]
    public void MalformedPatternLinesAreErrors(string lines, string message)
    {
        Action parse = () => IsaParser.Parse($"{Header}\n[Cpu]\n{lines}\n", extensions: _ => PatternTestCodec.Instance);
        parse.Should().Throw<FormatException>().WithMessage(message);
    }

    /// <summary>
    ///  A set whose opcodes are bytes gives them as 8-bit patterns: a one-byte opcode word, its fields in its bits,
    ///  and operand bytes and extension words after it.
    /// </summary>
    [TestMethod]
    public void BytePatternsDecodeOneByteWords()
    {
        InstructionSet set = ParseBytes();
        set.HasOpcodePatterns.Should().BeTrue();
        set.OpcodeWordSize.Should().Be(1);

        set.TryDecode([0x01], out int rtn, out int size).Should().BeTrue();
        Name(set, rtn).Should().Be("RTN");
        size.Should().Be(1);

        set.TryDecode([0xA5], out int trap, out size).Should().BeTrue();
        Name(set, trap).Should().Be("TRAP");
        size.Should().Be(1);
        set.OpcodeFieldValue(trap, 0, 0xA5).Should().Be(5);
        set.TryPutOpcodeField(trap, 0, 0xA5, 9, out uint word).Should().BeTrue();
        word.Should().Be(0xA9);
        set.TryDecodeOpcodeWord(0xA9, out int decoded).Should().BeTrue();
        decoded.Should().Be(trap);

        // STOP's word follows its opcode byte.
        set.TryDecode([0x02, 0x12, 0x34], out int stop, out size).Should().BeTrue();
        Name(set, stop).Should().Be("STOP");
        size.Should().Be(3);
        set.TryGetFieldBytes(stop, 0, [0x02, 0x12, 0x34], out int offset, out int length).Should().BeTrue();
        offset.Should().Be(1);
        length.Should().Be(2);

        // BRA's ext field takes an extension word when its bits are clear.
        set.TryDecode([0x60, 0x00, 0x10], out int bra, out size).Should().BeTrue();
        Name(set, bra).Should().Be("BRA");
        size.Should().Be(3);
        set.TryDecode([0x61], out _, out size).Should().BeTrue();
        size.Should().Be(1);

        set.TryDecode([0xFF], out _, out _).Should().BeFalse();
        set.TryReadOpcodeWord([0xA5, 0x00], out word).Should().BeTrue();
        word.Should().Be(0xA5);
    }

    /// <summary>
    ///  The assembler writes a byte pattern's opcode as one byte, its fields in its bits and its operands after it.
    /// </summary>
    [TestMethod]
    public void BytePatternsAssembleToOneByteOpcodes()
    {
        Assembler.Assembler assembler = new(new Dictionary<string, InstructionSet>(StringComparer.OrdinalIgnoreCase)
        {
            ["Bytes"] = ParseBytes()
        });

        Assembler.AssemblyResult result = assembler.Assemble(
            new Assembler.AssemblySource("rtn\ntrap #12\nstop #$1234\nrtn"),
            new("Bytes", origin: 0x100, imageSize: 6));

        result.Diagnostics.Should().BeEmpty();
        result.Sections[0].Bytes.ToArray().Should().Equal(0x01, 0xAC, 0x02, 0x12, 0x34, 0x01);

        result = assembler.Assemble(new Assembler.AssemblySource("trap #16"), new("Bytes", origin: 0, imageSize: 1));
        result.Diagnostics.Should().ContainSingle();
    }

    /// <summary>
    ///  The disassembler reads a byte pattern's fields from its one opcode byte, not from the operand after it.
    /// </summary>
    [TestMethod]
    public void BytePatternsDisassembleFromTheirOneByte()
    {
        InstructionSet set = ParseBytes();
        byte[] trapBytes = [0xA7, 0xFF];
        bool decoded = Disassembler.TryDecode(trapBytes, 0x100, set, out DisassembledInstruction trap);
        decoded.Should().BeTrue();
        trap.Size.Should().Be(1);
        trap.ToString().Should().Be("TRAP #7");

        byte[] stopBytes = [0x02, 0xBE, 0xEF];
        decoded = Disassembler.TryDecode(stopBytes, 0x100, set, out DisassembledInstruction stop);
        decoded.Should().BeTrue();
        stop.ToString().Should().Be("STOP #$BEEF");
    }

    /// <summary>
    ///  A set may give some opcodes as one byte and others as two, first byte first even in a little-endian set. A
    ///  one-byte opcode leaves the byte after it to its operands, or to the next instruction.
    /// </summary>
    [TestMethod]
    public void OneAndTwoByteOpcodesMixInOneSet()
    {
        InstructionSet set = ParseMixed();
        set.OpcodeWordSize.Should().Be(2);

        set.TryDecode([0x01], out int rtn, out int size).Should().BeTrue();
        Name(set, rtn).Should().Be("RTN");
        size.Should().Be(1);
        set.GetEncoding(rtn).OpcodeLength.Should().Be(1);
        set.GetEncoding(rtn).Opcode.Should().Be(0x01u);
        set.GetEncoding(rtn).OpcodeMask.Should().Be(0xFFu);

        // The word after a one-byte opcode is little-endian, and its fields come from its own byte.
        Disassembler.TryDecode([0x02, 0x34, 0x12], 0x100, set, out DisassembledInstruction stop).Should().BeTrue();
        stop.ToString().Should().Be("STOP #$1234");
        Disassembler.TryDecode([0xA7, 0xFF], 0x100, set, out DisassembledInstruction trap).Should().BeTrue();
        trap.Size.Should().Be(1);
        trap.ToString().Should().Be("TRAP #7");
        set.TryPutOpcodeField(trap.EncodingId, 0, 0xA7FF, 9, out uint word).Should().BeTrue();
        word.Should().Be(0xA9FF);

        // The second byte selects the instruction where the first doesn't, and holds a field.
        Disassembler.TryDecode([0x80, 0x25], 0x100, set, out DisassembledInstruction low).Should().BeTrue();
        low.Size.Should().Be(2);
        low.ToString().Should().Be("LOW #5");
        Disassembler.TryDecode([0x80, 0x35], 0x100, set, out DisassembledInstruction high).Should().BeTrue();
        high.ToString().Should().Be("HIGH #5");
        high.Encoding.Opcode.Should().Be(0x3080u);
        high.Encoding.OpcodeMask.Should().Be(0xF0FFu);
        set.TryDecode([0x80, 0x45], out _, out _).Should().BeFalse();
        Disassembler.TryDecode([0x80], 0x100, set, out _).Should().BeFalse();

        // One byte is not enough where there are two, though the pattern takes a second byte of zero.
        set.TryDecode([0x03], out _, out _).Should().BeFalse();
        set.TryDecode([0x03, 0x00], out int zero, out size).Should().BeTrue();
        Name(set, zero).Should().Be("ZERO");
        size.Should().Be(2);
    }

    /// <summary>
    ///  The assembler writes each opcode at its own length.
    /// </summary>
    [TestMethod]
    public void OneAndTwoByteOpcodesAssembleAtTheirOwnLengths()
    {
        Assembler.Assembler assembler = new(new Dictionary<string, InstructionSet>(StringComparer.OrdinalIgnoreCase)
        {
            ["Mixed"] = ParseMixed()
        });

        Assembler.AssemblyResult result = assembler.Assemble(
            new Assembler.AssemblySource("rtn\ntrap #12\nstop #$1234\nhigh #6\nrtn"),
            new("Mixed", origin: 0x100, imageSize: 8));

        result.Diagnostics.Should().BeEmpty();
        result.Sections[0].Bytes.ToArray().Should().Equal(0x01, 0xAC, 0x02, 0x34, 0x12, 0x80, 0x36, 0x01);

        // The operand's first byte would make this HALT.
        result = assembler.Assemble(new Assembler.AssemblySource("stop #$5678"), new("Mixed", origin: 0, imageSize: 3));
        result.Diagnostics.Should().ContainSingle();
    }

    /// <summary>
    ///  An 8-bit pattern never stands for a 16-bit one that fixes the same bits, in the same section or a derived
    ///  set's: the more specific of the two that match takes the opcode, and as many fixed bits are an error.
    /// </summary>
    [TestMethod]
    public void PatternsOfTwoLengthsStayApart()
    {
        // vvvvvvvv_0000_0001 and 0000_0001 fix the same bits of their words.
        Action same = () => IsaParser.Parse($"{Header}\n[Cpu]\nvvvvvvvv_0000_0001 TRAP Trap $1=v\n0000_0001 RTN Implied\n");
        same.Should().Throw<FormatException>().WithMessage("*TRAP Trap and RTN Implied both decode $0101*");

        InstructionSet derived = IsaParser.Parse(
            $"{Header}\n[Cpu]\n0000_0001_0000_0001 NOP Implied\n[Small : Cpu]\n0000_0001 RTN Implied\n").InstructionSets["Small"];

        derived.TryDecode([0x01, 0x01], out int nop).Should().BeTrue();
        Name(derived, nop).Should().Be("NOP");
        derived.TryDecode([0x01, 0x02], out int rtn).Should().BeTrue();
        Name(derived, rtn).Should().Be("RTN");
    }

    /// <summary>
    ///  An opcode may have a third byte that selects the instruction or holds fields, after two that are fixed. The two
    ///  may be an opcode of their own, which takes the third bytes that no longer one does.
    /// </summary>
    [TestMethod]
    public void OpcodesMayHaveThreeBytes()
    {
        InstructionSet set = ParseWide();
        set.OpcodeWordSize.Should().Be(3);

        Disassembler.TryDecode([0x0F, 0x01, 0x25, 0xFF], 0x100, set, out DisassembledInstruction low).Should().BeTrue();
        low.ToString().Should().Be("LOW #5");
        low.Size.Should().Be(3);
        low.Encoding.OpcodeLength.Should().Be(3);
        low.Encoding.Opcode.Should().Be(0x20_010Fu);
        low.Encoding.OpcodeMask.Should().Be(0xF0_FFFFu);
        Disassembler.TryDecode([0x0F, 0x01, 0x25], 0x100, set, out _).Should().BeTrue();
        set.TryDecode([0x0F, 0x01], out _, out _).Should().BeFalse();
        set.TryDecode([0x0F, 0x01, 0x45], out _, out _).Should().BeFalse();
        Disassembler.TryDecode([0x0F, 0x02, 0x35], 0x100, set, out DisassembledInstruction high).Should().BeTrue();
        high.ToString().Should().Be("HIGH #5");

        // 0F 03 is an opcode with an operand, except where the operand's first byte makes it another.
        Disassembler.TryDecode([0x0F, 0x03, 0x34, 0x12], 0x100, set, out DisassembledInstruction stop).Should().BeTrue();
        stop.ToString().Should().Be("STOP #$1234");
        stop.Size.Should().Be(4);
        Disassembler.TryDecode([0x0F, 0x03, 0x78, 0x12], 0x100, set, out DisassembledInstruction halt).Should().BeTrue();
        halt.ToString().Should().Be("HALT");
        halt.Size.Should().Be(3);

        // Shorter opcodes keep their fields in their own bytes.
        Disassembler.TryDecode([0xA7, 0xFF, 0xFF], 0x100, set, out DisassembledInstruction trap).Should().BeTrue();
        trap.ToString().Should().Be("TRAP #7");
        trap.Size.Should().Be(1);
        Disassembler.TryDecode([0x80, 0x25, 0xFF], 0x100, set, out DisassembledInstruction two).Should().BeTrue();
        two.ToString().Should().Be("TWO #5");
        two.Size.Should().Be(2);
    }

    /// <summary>
    ///  The assembler writes an opcode of three bytes, and refuses an operand that would make another instruction of a
    ///  shorter one.
    /// </summary>
    [TestMethod]
    public void OpcodesOfThreeBytesAssemble()
    {
        Assembler.Assembler assembler = new(new Dictionary<string, InstructionSet>(StringComparer.OrdinalIgnoreCase)
        {
            ["Wide"] = ParseWide()
        });

        Assembler.AssemblyResult result = assembler.Assemble(
            new Assembler.AssemblySource("low #5\ntrap #12\ntwo #6\nstop #$1234\nhalt\nhigh #15"),
            new("Wide", origin: 0x100, imageSize: 16));

        result.Diagnostics.Should().BeEmpty();
        byte[] expected = [0x0F, 0x01, 0x25, 0xAC, 0x80, 0x26, 0x0F, 0x03, 0x34, 0x12, 0x0F, 0x03, 0x78, 0x0F, 0x02, 0x3F];
        result.Sections[0].Bytes.ToArray().Should().Equal(expected);

        // The operand's first byte would make this HALT.
        result = assembler.Assemble(new Assembler.AssemblySource("stop #$5678"), new("Wide", origin: 0, imageSize: 4));
        result.Diagnostics.Should().ContainSingle();
    }

    /// <summary>
    ///  An opcode of three bytes fixes the first two, and one that fixes no more than an opcode of two is ambiguous.
    /// </summary>
    [TestMethod]
    public void OpcodesOfThreeBytesFixTheFirstTwo()
    {
        Action open = () => IsaParser.Parse($"{Header}\n[Cpu]\n0000_1111_0000_vvvv_0000_0000 TRAP Trap $1=v\n");
        open.Should().Throw<FormatException>().WithMessage("*must fix the first two*");

        Action same = () => IsaParser.Parse(
            $"{Header}\n[Cpu]\n0000_1111_0000_0001_vvvvvvvv TRAP Trap $1=v\n0000_1111_0000_0001 RTN Implied\n");

        same.Should().Throw<FormatException>().WithMessage("*RTN Implied and TRAP Trap both decode $0F0100*");
    }

    /// <summary>
    ///  An opcode may have a second word, any of whose bits are fields. Of the patterns that match both words the one
    ///  that fixes more bits wins, and a pattern of one word takes the second words that none of two does.
    /// </summary>
    [TestMethod]
    public void OpcodesMayHaveASecondWord()
    {
        InstructionSet set = IsaParser.Parse($"""
            {Header}
            [Cpu]
            0001_0000_0000_vvvv                        ONE   Trap $1=v
            0001_0000_0000_00aa_0000_0000_bbbb_0000    TWO   Quick $1=b $2=a
            0001_0000_0000_0010_0000_0000_0001_0000    BOTH  Implied
            0010_0000_0000_0000_0000_0000_0000_cccc    LONG  Trap $1=c
            """).InstructionSets["Cpu"];

        set.OpcodeWordSize.Should().Be(4);
        Text(0x10, 0x01, 0x00, 0x20).Should().Be("TWO #$02,D1 4");
        Text(0x10, 0x01, 0x00, 0x21).Should().Be("ONE #1 2");
        Text(0x10, 0x02, 0x00, 0x10).Should().Be("BOTH 4");
        Text(0x10, 0x02, 0x00, 0x20).Should().Be("TWO #$02,D2 4");
        Text(0x10, 0x04, 0x00, 0x10).Should().Be("ONE #4 2");
        Text(0x20, 0x00, 0x00, 0x0F).Should().Be("LONG #15 4");
        set.TryDecode([0x20, 0x00, 0x00, 0x10], out _, out _).Should().BeFalse();
        set.TryDecode([0x20, 0x00], out _, out _).Should().BeFalse();

        set.TryDecode([0x10, 0x01, 0x00, 0x20], out int two).Should().BeTrue();
        set.GetEncoding(two).OpcodeLength.Should().Be(4);
        set.TryPutOpcodeField(two, 1, 0x1000_0020, 3, out uint word).Should().BeTrue();
        word.Should().Be(0x1003_0020);

        string Text(params ReadOnlySpan<byte> bytes)
        {
            Disassembler.TryDecode(bytes, 0, set, out DisassembledInstruction instruction).Should().BeTrue();
            return $"{instruction} {instruction.Size}";
        }
    }

    /// <summary>
    ///  Two patterns of two words that fix as many bits and match the same words are an error, and so is a pattern of
    ///  another length than one or two words beside them.
    /// </summary>
    [TestMethod]
    public void OpcodesWithASecondWordAreUnambiguous()
    {
        Action tie = () => IsaParser.Parse($"""
            {Header}
            [Cpu]
            0001_0000_0000_0000_vvvv_0000_0000_0000  ONE  Trap $1=v
            0001_0000_0000_0000_0000_0000_0000_vvvv  TWO  Trap $1=v
            """);

        tie.Should().Throw<FormatException>().WithMessage("*TWO Trap and ONE Trap both decode $10000000*");

        Action twice = () => IsaParser.Parse($"""
            {Header}
            [Cpu]
            0001_0000_0000_0000_0000_0000_0000_vvvv  ONE  Trap $1=v
            0001_0000_0000_0000_0000_0000_0000_wwww  ONE  Trap $1=w
            """);

        twice.Should().Throw<FormatException>().WithMessage("*lists this pattern twice*");

        Action three = () => IsaParser.Parse($"""
            {Header}
            [Cpu]
            0001_0000_0000_0000_0000_0000_0000_vvvv  ONE  Trap $1=v
            0000_0001                                RTN  Implied
            """);

        three.Should().Throw<FormatException>().WithMessage("*the others need two*");
    }

    private static InstructionSet ParseWide() => IsaParser.Parse($"""
        {Header.Replace("endian big", "endian little", StringComparison.Ordinal)}
        [Wide]
        1010_vvvv                      TRAP  Trap $1=v
        1000_0000_0010_vvvv            TWO   Trap $1=v
        0000_1111_0000_0011            STOP  Immediate
        0000_1111_0000_0011_0111_1000  HALT  Implied
        0000_1111_0000_0001_0010_vvvv  LOW   Trap $1=v
        0000_1111_0000_0010_0011_vvvv  HIGH  Trap $1=v
        """).InstructionSets["Wide"];

    private static InstructionSet ParseMixed() => IsaParser.Parse($"""
        {Header.Replace("endian big", "endian little", StringComparison.Ordinal)}
        [Mixed]
        0000_0001            RTN   Implied
        0000_0010            STOP  Immediate
        1010_vvvv            TRAP  Trap $1=v
        0000_0010_0111_1000  HALT  Implied
        0000_0010_0000_0000  TWO   Implied
        0000_0011_0000_0000  ZERO  Implied
        1000_0000_0010_vvvv  LOW   Trap $1=v
        1000_0000_0011_vvvv  HIGH  Trap $1=v
        """).InstructionSets["Mixed"];

    private static InstructionSet ParseBytes() => IsaParser.Parse($"""
        {Header}
        [Bytes]
        0000_0001  RTN   Implied
        0000_0010  STOP  Immediate
        1010_vvvv  TRAP  Trap $1=v
        0110_dddd  BRA   Branch $1=d:branch
        """, extensions: _ => PatternTestCodec.Instance).InstructionSets["Bytes"];

    private static InstructionSet Parse() =>
        IsaParser.Parse($"{Header}\n{Cpu}\n", extensions: _ => PatternTestCodec.Instance).InstructionSets["Cpu"];

    private static string Name(InstructionSet set, int encoding) => set.MnemonicName(set.GetEncoding(encoding).Mnemonic);
}
