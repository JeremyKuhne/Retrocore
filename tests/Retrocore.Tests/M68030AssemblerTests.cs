// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68030;
using Retrocore.Hosting;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The 68030's instructions decode as the MC68030 User's Manual encodes them, and the text the disassembler writes
///  assembles back to the same bytes.
/// </summary>
[TestClass]
public class M68030AssemblerTests
{
    private const int Origin = 0x1000;

    /// <summary>
    ///  An instruction at address 0 disassembles to its text, which assembles back to it. GNU's assembler gives these
    ///  bytes for the instructions.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="hex">Its bytes, in hex.</param>
    [TestMethod]
    [DataRow("MOVE.B [$04,A0,D1.L*4],D0", "10301C04")]
    [DataRow("MOVE.L [$1234.W,A0,D1.W],D0", "203011201234")]
    [DataRow("MOVE.L [$12345678.L,ZA0,D1.L*2],D0", "20301BB012345678")]
    [DataRow("MOVE.L [[$0008.W,A1],$0010.W],D2", "2431016200080010")]
    [DataRow("MOVE.L [[$0008.W,A1,D3.W*8],$0010.W],D2", "2431372200080010")]
    [DataRow("MOVE.L [[$0008.W,A1],D3.L,$00012345.L],D2", "24313927000800012345")]
    [DataRow("MOVE.L [[-$0008.W,A1]],[[$00020000.L,A2],-$0004.W]", "25B10161FFF8017200020000FFFC")]
    [DataRow("MOVE.L [[$40800000.L]],D0", "203001F140800000")]
    [DataRow("TST.L A1", "4A89")]
    [DataRow("TST.B [$00000012,PC]", "4A3A0010")]
    [DataRow("CMPI.B #$05,[$00000014,PC]", "0C3A00050010")]
    [DataRow("CHK.L D1,D2", "4501")]
    [DataRow("LINK.L A6,#-$00011170", "480EFFFEEE90")]
    [DataRow("EXTB.L D3", "49C3")]
    [DataRow("RTD #$0008", "4E740008")]
    [DataRow("BKPT #3", "484B")]
    [DataRow("MOVE CCR,D1", "42C1")]
    [DataRow("TRAPEQ", "57FC")]
    [DataRow("TRAPNE.W #$0007", "56FA0007")]
    [DataRow("TRAPF.L #$12345678", "51FB12345678")]
    [DataRow("PACK D1,D2,#$0003", "85410003")]
    [DataRow("UNPK -[A1],-[A2],#$3030", "85893030")]
    [DataRow("BRA.L $00020000", "60FF0001FFFE")]
    [DataRow("BSR.L $00020000", "61FF0001FFFE")]
    [DataRow("BNE.L $00020000", "66FF0001FFFE")]
    [DataRow("MULU.L [A0],D3", "4C103000")]
    [DataRow("MULS.L D1,D4:D3", "4C013C04")]
    [DataRow("DIVU.L D1,D3", "4C413003")]
    [DataRow("DIVUL.L D1,D4:D3", "4C413004")]
    [DataRow("DIVS.L #$0000000A,D4:D3", "4C7C3C040000000A")]
    [DataRow("CMP2.W [A0],D3", "02D03000")]
    [DataRow("CHK2.L [$0004,A0],A3", "04E8B8000004")]
    [DataRow("CAS.W D1,D2,[A0]+", "0CD80081")]
    [DataRow("BFEXTU [$0004,A0]{3:9},D1", "E9E810C90004")]
    [DataRow("BFINS D1,D2{D3:D4}", "EFC218E4")]
    [DataRow("BFFFO D2{0:32},D5", "EDC25000")]
    [DataRow("BFSET [A0]{D1:32}", "EED00840")]
    [DataRow("MOVEC VBR,A0", "4E7A8801")]
    [DataRow("MOVEC D0,CACR", "4E7B0002")]
    [DataRow("MOVEC ISP,D1", "4E7A1804")]
    [DataRow("MOVES.L D0,[A0]", "0E900800")]
    [DataRow("MOVES.B [A0]+,A1", "0E189000")]
    [DataRow("PMOVE TC,[A0]", "F0104200")]
    [DataRow("PMOVE [A0],CRP", "F0104C00")]
    [DataRow("PMOVE [A0],TT0", "F0100800")]
    [DataRow("PMOVEFD [A0],SRP", "F0104900")]
    [DataRow("PMOVE MMUSR,[A7]", "F0176200")]
    [DataRow("PFLUSHA", "F0002400")]
    [DataRow("PFLUSH #1,#4", "F0003091")]
    [DataRow("PFLUSH DFC,#7,[A1]", "F01138E1")]
    [DataRow("PLOADR #5,[A0]", "F0102215")]
    [DataRow("PLOADW D2,[$0004,A0]", "F028200A0004")]
    [DataRow("PTESTR #1,[A0],#7,A2", "F0109F51")]
    [DataRow("PTESTW SFC,[A0],#0", "F0108000")]
    [DataRow("CAS2.L D0:D1,D2:D3,[A0]:[D4]", "0EFC808040C1")]
    public void InstructionsHaveTheirTextAndBytes(string text, string hex)
    {
        byte[] bytes = Convert.FromHexString(hex);
        Disassembler.TryDecode(bytes, 0, M68030Isa.InstructionSet, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.ToString().Should().Be(text);
        instruction.Size.Should().Be(bytes.Length);
        AssembleOne(text, bytes.Length).Should().Be(hex);
    }

    /// <summary>
    ///  Opcode words with a spread of extension words, whose index words cover the full format's sizes and kinds of
    ///  indirection, disassemble to text that assembles back to their bytes, but for those with bits that have no text.
    /// </summary>
    /// <param name="extensionHex">The words after each opcode word, in hex.</param>
    [TestMethod]
    [DataRow("0012305678009800000C12345678000900000002")]
    [DataRow("38021BB2FFFC1234012233445566778899AABBCC")]
    [DataRow("1D65812181F6FFFF800012340000ABCD00000000")]
    [DataRow("40C1FFF7FFFFFFF00001000200030004E00F0000")]
    [DataRow("24003FD3800000017FFFFFFF0123456789ABCDEF")]
    [DataRow("9F510172FFFFFFFE000000807FFF800000000000")]
    public void EveryOpcodeRoundTrips(string extensionHex)
    {
        byte[] extension = Convert.FromHexString(extensionHex);
        InstructionSet set = M68030Isa.InstructionSet;
        List<byte> bytes = [];
        List<(int Offset, string Text)> lines = [];
        byte[] candidate = new byte[2 + extension.Length];
        extension.CopyTo(candidate, 2);
        for (int word = 0; word <= ushort.MaxValue; word++)
        {
            candidate[0] = (byte)(word >> 8);
            candidate[1] = (byte)word;
            uint address = (uint)(Origin + bytes.Count);
            if (Disassembler.TryDecode(candidate, address, set, out DisassembledInstruction instruction)
                && !HasUnusedRegister(in instruction))
            {
                lines.Add((bytes.Count, instruction.ToString()));
                bytes.AddRange(candidate[..instruction.Size]);
            }
        }

        lines.Count.Should().BeGreaterThan(40_000);
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(string.Join('\n', lines.Select(line => "    " + line.Text)), "opcodes.asm"),
            new AssemblyOptions(M68030Isa.Name, Origin, bytes.Count));

        result.Diagnostics.Take(10).Select(diagnostic => $"{lines[diagnostic.StatementIndex].Text}: {diagnostic.Message}")
            .Should().BeEmpty();

        ReadOnlySpan<byte> assembled = result.Sections[0].Bytes.Span;
        int mismatch = assembled.CommonPrefixLength([.. bytes]);
        if (mismatch < bytes.Count)
        {
            (int start, string text) = lines.Last(line => line.Offset <= mismatch);
            string wrong = Convert.ToHexString(assembled[start..Math.Min(start + 22, assembled.Length)]);
            Assert.Fail($"{text} at ${Origin + start:X} assembles to {wrong}.");
        }
    }

    /// <summary>
    ///  Words the 68030 has no instruction for decode as nothing: reserved combinations of a full extension word,
    ///  second words with other bits set, the 68020's own instructions, and the other coprocessors'.
    /// </summary>
    /// <param name="hex">The words, in hex.</param>
    [TestMethod]
    [DataRow("20300100")] // A full extension word with the reserved size of base displacement.
    [DataRow("20300114")] // The reserved kind of memory indirection, without and with an index.
    [DataRow("20300155")]
    [DataRow("20300118")] // Bit 3 of a full extension word.
    [DataRow("4A08")] // TST.B A0: no byte from an address register.
    [DataRow("4A3C0001")] // TST.B #1, which the manual allows for words and long words only.
    [DataRow("06C0")] // RTM, the 68020's.
    [DataRow("06D00001")] // CALLM, the 68020's.
    [DataRow("4C008000")] // MULU.L's second word with bit 15 set.
    [DataRow("4E7A0003")] // MOVEC from the 68040's TC.
    [DataRow("F0106300")] // PMOVEFD to MMUSR.
    [DataRow("F0108110")] // PTEST of level 0 with an address register.
    [DataRow("F2002000")] // The floating-point coprocessor's undefined class of command word.
    [DataRow("F2014800")] // FMOVE.X D1,FP0: no extended number from a data register.
    [DataRow("F2400020")] // FS with a condition over 31.
    [DataRow("F4000000")] // Coprocessor 2.
    public void WordsWithoutAnInstructionDoNotDecode(string hex)
    {
        byte[] bytes = [.. Convert.FromHexString(hex), .. new byte[20]];
        M68030Isa.InstructionSet.TryDecode(bytes, out _, out _).Should().BeFalse();
    }

    /// <summary>
    ///  The floating-point coprocessor's instructions have their text, and the bytes that the GNU assembler gives them.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="hex">Its bytes, in hex.</param>
    [TestMethod]
    [DataRow("FMOVE.X FP1,FP2", "F2000500")]
    [DataRow("FMOVE.S #$3FC00000,FP0", "F23C44003FC00000")]
    [DataRow("FMOVE.D [A0]+,FP3", "F2185580")]
    [DataRow("FMOVE.P [$0004,A0],FP1", "F2284C800004")]
    [DataRow("FADD.L D1,FP0", "F2014022")]
    [DataRow("FABS.X FP4", "F2001218")]
    [DataRow("FSINCOS.X FP1,FP2:FP3", "F20005B2")]
    [DataRow("FSINCOS.B D0,FP2:FP3", "F20059B2")]
    [DataRow("FTST.X FP2", "F200083A")]
    [DataRow("FTST.W [A0]", "F210503A")]
    [DataRow("FMOVECR.X #15,FP7", "F2005F8F")]
    [DataRow("FMOVE.P FP2,[A0]{-5}", "F2106D7B")]
    [DataRow("FMOVE.P FP2,[A0]{D3}", "F2107D30")]
    [DataRow("FMOVE.X FP2,-[A7]", "F2276900")]
    [DataRow("FMOVE.L FP2,D0", "F2006100")]
    [DataRow("FMOVE.L D0,FPCR", "F2009000")]
    [DataRow("FMOVE.L FPSR,D1", "F201A800")]
    [DataRow("FMOVE.L A1,FPIAR", "F2098400")]
    [DataRow("FMOVE.L FPIAR,A2", "F20AA400")]
    [DataRow("FMOVEM.L [A0]+,FPCR/FPSR", "F2189800")]
    [DataRow("FMOVEM.L FPCR/FPSR/FPIAR,-[A7]", "F227BC00")]
    [DataRow("FMOVEM.L #$00000010,#$00000020,FPCR/FPSR", "F23C98000000001000000020")]
    [DataRow("FMOVEM.L #$00000001,#$00000002,#$80000003,FPCR/FPSR/FPIAR", "F23C9C00000000010000000280000003")]
    [DataRow("FMOVEM.X FP0-FP2/FP7,-[A7]", "F227E087")]
    [DataRow("FMOVEM.X [A7]+,FP0-FP2/FP7", "F21FD0E1")]
    [DataRow("FMOVEM.X D2,-[A7]", "F227E820")]
    [DataRow("FMOVEM.X D2,[A0]", "F210F820")]
    [DataRow("FMOVEM.X [$0008,A0],D2", "F228D8200008")]
    [DataRow("FSAVE -[A7]", "F327")]
    [DataRow("FRESTORE [A7]+", "F35F")]
    [DataRow("FNOP", "F2800000")]
    [DataRow("FBEQ.L $00012344", "F2C100012342")]
    [DataRow("FBNGT.W $00000004", "F29D0002")]
    [DataRow("FSOR [A0]", "F2500007")]
    [DataRow("FDBULT D2,$00000004", "F24A000C0000")]
    [DataRow("FTRAPNE", "F27C000E")]
    [DataRow("FTRAPGT.W #$0007", "F27A00120007")]
    [DataRow("FTRAPT.L #$12345678", "F27B000F12345678")]
    [DataRow("FSGLDIV.X FP1,FP2", "F2000524")]
    [DataRow("FCMP.S D3,FP2", "F2034538")]
    public void FloatingPointInstructionsHaveTheirTextAndBytes(string text, string hex) =>
        InstructionsHaveTheirTextAndBytes(text, hex);

    /// <summary>
    ///  Every second word of a floating-point instruction disassembles to text that assembles back to it.
    /// </summary>
    /// <param name="opcode">The first word.</param>
    /// <param name="instructions">How many second words have an instruction.</param>
    [TestMethod]
    [DataRow(0xF200, 5298)]
    [DataRow(0xF209, 2)]
    [DataRow(0xF210, 4147)]
    [DataRow(0xF21F, 3884)]
    [DataRow(0xF227, 3884)]
    [DataRow(0xF230, 4147)]
    [DataRow(0xF23A, 2741)]
    [DataRow(0xF23C, 2478)]
    [DataRow(0xF240, 32)]
    [DataRow(0xF24A, 32)]
    [DataRow(0xF27A, 32)]
    [DataRow(0xF27C, 32)]
    public void EveryFloatingPointCommandRoundTrips(int opcode, int instructions)
    {
        List<byte> bytes = [];
        List<string> lines = [];
        InstructionSet set = M68030Isa.InstructionSet;
        byte[] candidate = Convert.FromHexString("00000000" + "012312345678899877665544");
        candidate[0] = (byte)(opcode >> 8);
        candidate[1] = (byte)opcode;
        for (int word = 0; word <= ushort.MaxValue; word++)
        {
            candidate[2] = (byte)(word >> 8);
            candidate[3] = (byte)word;
            uint address = (uint)(Origin + bytes.Count);
            if (!Disassembler.TryDecode(candidate, address, set, out DisassembledInstruction instruction))
            {
                continue;
            }

            lines.Add(instruction.ToString());
            bytes.AddRange(candidate[..instruction.Size]);
        }

        lines.Count.Should().Be(instructions);
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(string.Join('\n', lines.Select(line => "    " + line)), "opcodes.asm"),
            new AssemblyOptions(M68030Isa.Name, Origin, bytes.Count));

        result.Diagnostics.Take(10).Select(diagnostic => $"{lines[diagnostic.StatementIndex]}: {diagnostic.Message}")
            .Should().BeEmpty();

        result.Sections[0].Bytes.Span.SequenceEqual([.. bytes]).Should().BeTrue();
    }

    /// <summary>
    ///  Real numbers as immediate operands have the nearest value that their format has.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="hex">Its bytes after the command word, in hex.</param>
    [TestMethod]
    [DataRow("FMOVE.S #1.5,FP0", "3FC00000")]
    [DataRow("FMOVE.S #-2E10,FP0", "D09502F9")]
    [DataRow("FMOVE.S #16777217,FP0", "4B800000")]
    [DataRow("FMOVE.S #16777219,FP0", "4B800002")]
    [DataRow("FMOVE.S #1E-45,FP0", "00000001")]
    [DataRow("FMOVE.S #3.4028235E38,FP0", "7F7FFFFF")]
    [DataRow("FMOVE.S #0,FP0", "00000000")]
    [DataRow("FMOVE.D #0.1,FP0", "3FB999999999999A")]
    [DataRow("FMOVE.D #2.2250738585072011E-308,FP0", "000FFFFFFFFFFFFF")]
    [DataRow("FMOVE.X #1,FP0", "3FFF00008000000000000000")]
    [DataRow("FMOVE.X #0.1,FP0", "3FFB0000CCCCCCCCCCCCCCCD")]
    [DataRow("FMOVE.X #-3.14159265358979323846264,FP0", "C0000000C90FDAA22168C235")]
    [DataRow("FMOVE.X #1E-4932,FP0", "000000004C248F91E526AFE0")]
    [DataRow("FMOVE.X #1E-4950,FP0", "000000000000000000000005")]
    [DataRow("FMOVE.P #12345.678,FP0", "000400012345678000000000")]
    [DataRow("FMOVE.P #-1E-999,FP0", "C99900010000000000000000")]
    [DataRow("FMOVE.X #$3FFF00008000000000000000,FP0", "3FFF00008000000000000000")]
    [DataRow("fadd.x #.5e1,fp0", "40010000A000000000000000")]
    public void RealImmediatesAssemble(string text, string hex) =>
        AssembleOne($"    {text}", 4 + hex.Length / 2)[8..].Should().Be(hex);

    /// <summary>
    ///  Two words of opcode need both, and an address needs all of its displacements.
    /// </summary>
    /// <param name="hex">An instruction's first bytes, in hex.</param>
    [TestMethod]
    [DataRow("4C00")]
    [DataRow("E9D0")]
    [DataRow("203001FF000000010000")]
    public void MissingWordsAreNotDecoded(string hex) =>
        M68030Isa.InstructionSet.TryDecode(Convert.FromHexString(hex), out _, out _).Should().BeFalse();

    /// <summary>
    ///  The longest instruction, a move of two addresses with a full extension word and two long displacements each.
    /// </summary>
    [TestMethod]
    public void TheLongestInstructionHas22Bytes()
    {
        const string Text = "MOVE.L [[$10000001.L,A0,D1.L*4],-$10000002.L],[[$10000003.L,A2],D3.W*8,$7FFFFFFF.L]";
        string hex = AssembleOne(Text, DisassembledInstruction.MaximumSize);
        hex.Should().Be("25B01D3310000001EFFFFFFE3737100000037FFFFFFF");
        Disassembler.TryDecode(Convert.FromHexString(hex), 0, M68030Isa.InstructionSet, out DisassembledInstruction instruction)
            .Should().BeTrue();

        instruction.ToString().Should().Be(Text);
        instruction.Size.Should().Be(DisassembledInstruction.MaximumSize);
    }

    /// <summary>
    ///  Spellings the disassembler does not write assemble too: parts left out, sizes left to their defaults, constants
    ///  where a number is needed, and addresses whose text says a shorter one.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="hex">Its bytes, in hex.</param>
    [TestMethod]
    [DataRow("move.l [d1.l*4],d0", "20301D90")]
    [DataRow("MOVE.L [$1234,D1.L*2],D0", "20301BB000001234")]
    [DataRow("MOVE.L [8.W,A0],D0", "20280008")]
    [DataRow("MOVE.L [8.L,A0],D0", "2030017000000008")]
    [DataRow("MOVE.L [A0,D1],D0", "20301110")]
    [DataRow("MOVE.L [[8,A0],4],D0", "20300172000000080004")]
    [DataRow("MOVE.L [[SP],D1*2],D0", "20371315")]
    [DataRow("MOVE.L [[A0,D1],Outer + 2],D0", "20301112000A")]
    [DataRow("MOVE.L [[Outer.W,A0],Outer.L],D0", "20300163000800000008")]
    [DataRow("BFEXTU D1{Outer:Outer * 2},D0", "E9C10210")]
    [DataRow("BFEXTU [Outer,A0]{Outer:d3},D0", "E9E802230008")]
    [DataRow("BFEXTU D1{Field::Width:Field::Width + 1},D0", "E9C10105")]
    [DataRow("BFEXTU D1{::Outer:::Outer},D0", "E9C10208")]
    [DataRow("PFLUSH #Outer - 3,#Outer - 4", "F0003095")]
    [DataRow("DIVUL.L D0,D2:D1", "4C401002")]
    [DataRow("movec d0,vbr", "4E7B0801")]
    [DataRow("FABS.X FP4,FP4", "F2001218")]
    [DataRow("fmovem.x fp7/fp0 - fp2,-[a7]", "F227E087")]
    [DataRow("fmovem.l fpsr/fpcr,-[a7]", "F227B800")]
    [DataRow("fbne.w Outer", "F28E0006")]
    [DataRow("fbne Outer", "F28E0006")]
    [DataRow("FMOVE.P FP2,[A0]{Outer - 13}", "F2106D7B")]
    [DataRow("FMOVE.P FP2,[[A0],Outer]{Outer}", "F2306D0801520008")]
    [DataRow("FMOVEM.L #Outer, #-1, FPCR/FPIAR", "F23C940000000008FFFFFFFF")]
    public void OtherSpellingsAssemble(string text, string hex)
    {
        const string Constants = "Outer = 8\n.scope Field\nWidth = 4\n.endscope\n";
        AssembleOne($"{Constants}    {text}", hex.Length / 2).Should().Be(hex);
    }

    /// <summary>
    ///  Instructions in a scope take the scope's own constants by their short names, in every part of an operand.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="hex">Its bytes, in hex.</param>
    [TestMethod]
    [DataRow("BFTST D0{Start:Width}", "E8C00084")]
    [DataRow("BFTST [Width,A0]{Start:D1}", "E8E800A10004")]
    [DataRow("MOVE.L [[A0],Width],D1", "223001520004")]
    [DataRow("MOVE.L [[Start.W,A0],D0,Width],D1", "2230012600020004")]
    public void OperandsTakeTheirScopesConstants(string text, string hex) =>
        AssembleOne($".scope Field\nStart = 2\nWidth = 4\n    {text}\n.endscope", hex.Length / 2).Should().Be(hex);

    /// <summary>
    ///  Operands an instruction cannot take are reported.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="message">The expected diagnostic fragment.</param>
    [TestMethod]
    [DataRow("MOVE.L [D0],D1", "Malformed")]
    [DataRow("MOVE.L [[A0,D1],D2,4],D1", "Malformed")]
    [DataRow("MOVE.L [A0,D1*3],D1", "Malformed")]
    [DataRow("MOVE.L [[A0],Here],D1\nHere:", "constants defined earlier")]
    [DataRow("MOVE.L [[A0],$8000],D1", "outer displacement")]
    [DataRow("BFTST [A0]", "offset and width")]
    [DataRow("BFTST [A0]{32:1}", "offset is 0 to 31")]
    [DataRow("BFTST [A0]{0:33}", "width is 1 to 32")]
    [DataRow("BFTST [A0]+{0:1}", "cannot take")]
    [DataRow("DIVUL.L D0,D1:D1", "two different data registers")]
    [DataRow("MOVEC D0,TC", "control register")]
    [DataRow("PMOVEFD [A0],MMUSR", "SRP or CRP")]
    [DataRow("PFLUSH #8,#0", "0 to 7")]
    [DataRow("PTESTR #1,[A0],#0,A2", "1 to 7")]
    [DataRow("CAS2.L D0:D1,D2:D3,A0:A1", "two sets of registers")]
    [DataRow("BRA Next\nNext:", "BRA.W")]
    [DataRow("FMOVE.S #1.5.2,FP0", "real number")]
    [DataRow("FMOVE.S #Pi,FP0", "real number")]
    [DataRow("FMOVE.S #$123456789,FP0", "at most 8")]
    [DataRow("FMOVE.S #1E39,FP0", "doesn't fit")]
    [DataRow("FMOVE.X #1E4933,FP0", "doesn't fit")]
    [DataRow("FMOVE.P #123456789012345678,FP0", "doesn't fit")]
    [DataRow("FMOVE.P FP0,[A0]", "k-factor")]
    [DataRow("FMOVE.P FP0,[A0]{64}", "-64 to 63")]
    [DataRow("FMOVE.X FP0,D0", "cannot take")]
    [DataRow("FMOVEM.X FP3-FP1,[A0]", "list of floating-point registers")]
    [DataRow("FMOVEM.L FPCR,[A0]", "list of control registers")]
    [DataRow("FMOVEM.L #1,FPCR/FPSR", "a constant for each and the list")]
    [DataRow("FMOVEM.L #1,#Start,FPCR/FPSR", "constants defined earlier")]
    [DataRow("FABS.X D0", "floating-point register")]
    public void InvalidOperandsAreReported(string text, string message)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource("    " + text),
            new AssemblyOptions(M68030Isa.Name, 0, 0x20));

        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain(message);
    }

    /// <summary>
    ///  Branches, absolute addresses and addresses relative to the PC reach 32-bit addresses.
    /// </summary>
    [TestMethod]
    public void AddressesHave32Bits()
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource("""
                .cpu M68030
                Start:  LEA [Table,PC],A0
                        MOVE.L [$F0000000],D0
                        LEA [$FFFF8000].W,A1
                        BRA.L Start
                        MOVE.L [[Table.L,PC,D0.W],4],D1
                Table:  .dbyt .hiword(Start), .loword(Start)
                """),
            new AssemblyOptions(M68030Isa.Name, 0x40800000, 34));

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be(
            "41FA001C" + "2039F0000000" + "43F88000" + "60FFFFFFFFF0" + "223B0132000000080004" + "40800000");
    }

    /// <summary>
    ///  Checks whether a multiply of a 32-bit product names a register for the high half it doesn't have.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <returns>Whether its text leaves the register out.</returns>
    private static bool HasUnusedRegister(in DisassembledInstruction instruction) =>
        instruction.Mnemonic is "MULU.L" or "MULS.L" && (instruction.Encoding.Opcode & 0x0407) is > 0 and < 0x0400;

    /// <summary>
    ///  Without a linker configuration, a file ends with its code rather than with the 32-bit address space.
    /// </summary>
    [TestMethod]
    public void AFileEndsWithItsCode()
    {
        string path = Path.Join(Path.GetTempPath(), $"{Guid.NewGuid():N}.asm");
        File.WriteAllText(path, "    rts\n.align 8\n    rts\n");
        try
        {
            const int SourceOrigin = 0x40800000;
            AssemblyResult result = SourceBuild.Assemble(path, dialect: null, M68030Isa.Name, SourceOrigin, linkerConfiguration: null);
            Convert.ToHexString(SourceBuild.OutputBytes(result).Span).Should().Be("4E750000000000004E75");
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  Alignment past the last address, and a file too large to hold, are errors.
    /// </summary>
    /// <param name="origin">The load address.</param>
    /// <param name="source">The source.</param>
    /// <param name="message">The expected diagnostic fragment.</param>
    [TestMethod]
    [DataRow(0x40800000, ".align $40000000", "past the last address")]
    [DataRow(0, ".org $7FFFFFF0\n    rts", "too large")]
    [DataRow(0x1000, ".align $80000000", "32-bit address space")]
    public void TheEndOfTheAddressSpaceIsReported(int origin, string source, string message)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(source),
            new AssemblyOptions(M68030Isa.Name, origin, int.MaxValue - origin) { TrimDefaultSection = true });

        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain(message);
    }

    private static string AssembleOne(string text, int size)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(text),
            new AssemblyOptions(M68030Isa.Name, 0, size));

        result.Diagnostics.Should().BeEmpty();
        return Convert.ToHexString(result.Sections[0].Bytes.Span);
    }
}
