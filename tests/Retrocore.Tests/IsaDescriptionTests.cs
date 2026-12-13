// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Cpu.M6809;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  The instruction-set description agrees with the generated opcode tables it is read from.
/// </summary>
[TestClass]
public class IsaDescriptionTests
{
    /// <summary>
    ///  Every opcode decodes to the same instruction and form, and every mnemonic and form encodes to the same
    ///  opcode as the assembler's tables.
    /// </summary>
    /// <param name="variant">The CPU variant.</param>
    [TestMethod]
    [DataRow(ProcessorVariant.Mos6502)]
    [DataRow(ProcessorVariant.Wdc65C02)]
    [DataRow(ProcessorVariant.Rockwell65C02)]
    public void EncodingsMatchOpcodeTables(ProcessorVariant variant)
    {
        InstructionSet set = M6502Isa.Get(variant);
        ReadOnlySpan<OpCode> table = OpcodeTable.Get(variant);

        set.Encodings.Count.Should().Be(256);
        Dictionary<(string, AddressMode), byte> canonical = [];
        for (int code = 0; code < 256; code++)
        {
            IsaEncoding encoding = set.Encodings[code];
            encoding.Opcode.Should().Be((uint)code);
            encoding.OpcodeLength.Should().Be(1);
            set.InstructionName(encoding.Mnemonic).Should().Be(table[code].Instruction.ToString());
            set.Forms[encoding.Form].Name.Should().Be(table[code].AddressMode.ToString());
            set.Size(code).Should().Be(InstructionEncoding.GetSize(table[code].AddressMode));
            set.TryDecode([(byte)code], out int decoded).Should().BeTrue();
            decoded.Should().Be(code);
            set.Flow(code).Should().Be(ExpectedFlow(table[code]), table[code].ToString());
            encoding.Undocumented.Should().Be(ExpectedUndocumented(variant, table[code]), table[code].ToString());

            // The first encoding of a mnemonic and mode is canonical, except that NOP prefers $EA.
            (string, AddressMode) key = (set.MnemonicName(encoding.Mnemonic), table[code].AddressMode);
            if (!canonical.ContainsKey(key) || code == InstructionEncoding.OfficialNop) { canonical[key] = (byte)code; }
        }

        for (int mnemonic = 0; mnemonic < set.MnemonicCount; mnemonic++)
        {
            string name = set.MnemonicName(mnemonic);
            foreach (AddressMode mode in Enum.GetValues<AddressMode>())
            {
                bool expected = canonical.TryGetValue((name, mode), out byte opcode);
                int form = set.Description.Form(mode.ToString())?.Id ?? -1;
                set.TryGet(mnemonic, form, out int encoding).Should().Be(expected, $"{name} {mode}");
                if (expected)
                {
                    set.Encodings[encoding].Opcode.Should().Be(opcode, $"{name} {mode}");
                }
            }
        }
    }

    /// <summary>
    ///  The 65SC02 subset excludes the bit and low-power instructions with the assembler's message.
    /// </summary>
    [TestMethod]
    public void SubsetExcludesInstructions()
    {
        InstructionSet set = M6502Isa.Description.InstructionSets["65SC02"];
        set.Exclusion(set.GetMnemonic("WAI")).Should().Be("Instruction '{0}' is not in the 65SC02 subset.");
        set.Exclusion(set.GetMnemonic("BBR3")).Should().NotBeNull();
        set.Exclusion(set.GetMnemonic("LDA")).Should().BeNull();
        set.GetMnemonic("smb7").Should().NotBe(InstructionSet.UnknownMnemonic);
    }

    /// <summary>
    ///  Exclusions on a canonical encoding also apply when the assembler resolves an alias for that encoding.
    /// </summary>
    [TestMethod]
    public void SubsetExcludesAliasToCanonicalInstruction()
    {
        IsaDescription description = IsaParser.Parse("""
            [isa]
            alias JSR:Pointer=JSL
            subset Lite of Base exclude JSL message "Instruction '{0}' is not in the Lite subset."
            [forms]
            Near "{}" fields=word memory
            Pointer "PTR"
            [Base]
            20 JSR Near
            22 JSL Pointer
            """);

        InstructionSet lite = description.InstructionSets["Lite"];
        int aliasMnemonic = lite.GetMnemonic("JSR");
        int pointer = description.Form("Pointer")?.Id ?? throw new AssertFailedException("No pointer form.");
        lite.TryGet(aliasMnemonic, pointer, out int aliased).Should().BeTrue();
        lite.GetEncoding(aliased).Mnemonic.Should().Be((ushort)lite.GetMnemonic("JSL"));
        lite.Exclusion(lite.GetMnemonic("JSL")).Should().NotBeNull();

        AssemblyResult result = new Retrocore.Assembler.Assembler(description.InstructionSets).Assemble(
            new AssemblySource("jsr PTR", "subset.asm"),
            new AssemblyOptions("Lite", 0, 3));

        result.Diagnostics.Should().ContainSingle();
        result.Diagnostics[0].Message.Should().Be("Instruction 'jsr' is not in the Lite subset.");
    }

    /// <summary>
    ///  Decode state does not change legacy stateless decoding or the first-byte map.
    /// </summary>
    [TestMethod]
    public void ModeStateDoesNotAffectLegacyEncodings()
    {
        InstructionSet mos = M6502Isa.Get(ProcessorVariant.Mos6502);
        InstructionSet z80 = Retrocore.Cpu.Z80.Z80Isa.InstructionSet;
        IsaDecodeState nativeWide = new(E: false, M: false, X: false);
        Legacy(mos, [0xA9], "LDA", 2);
        Legacy(z80, [0xDD, 0xCB, 0x7E, 0x46], "BIT", 4);

        mos.TryDecode([0xA9], out int lda).Should().BeTrue();
        mos.FirstByteMap[0xA9].Should().Be((uint)(lda | (2 << 16)));
        z80.FirstByteMap[0xDD].Should().Be(InstructionSet.NoSingleByteOpcode);

        void Legacy(InstructionSet set, byte[] bytes, string mnemonic, int length)
        {
            set.TryDecode(bytes, out int legacy, out int size).Should().BeTrue();
            set.TryDecode(bytes, nativeWide, out int explicitMode, out int explicitSize).Should().BeTrue();
            set.MnemonicName(set.GetEncoding(legacy).Mnemonic).Should().Be(mnemonic);
            explicitMode.Should().Be(legacy);
            explicitSize.Should().Be(length);
            size.Should().Be(length);
        }
    }

    /// <summary>
    ///  A state-only size query does not omit encoded extension words or guess a postbyte's selected bytes.
    /// </summary>
    [TestMethod]
    public void StatefulSizeDoesNotGuessEncodedBytes()
    {
        byte[] moveLong = [0x23, 0xFC, 0x12, 0x34, 0x56, 0x78, 0x00, 0xFF, 0x00, 0x00];
        M68000Isa.InstructionSet.TryDecode(moveLong, state: default, out int move, out int moveSize).Should().BeTrue();
        moveSize.Should().Be(10);
        M68000Isa.InstructionSet.Size(move, state: default).Should().BeNull();

        M6809Isa.InstructionSet.TryDecode([0xA6, 0x84], state: default, out int indexed, out int indexedSize)
            .Should().BeTrue();

        indexedSize.Should().Be(2);
        M6809Isa.InstructionSet.Size(indexed, state: default).Should().BeNull();
    }

    /// <summary>
    ///  Each instruction set applies its own address width to formatting metadata and global vector validation.
    /// </summary>
    [TestMethod]
    public void PerSetWidthsControlAddressDigitsAndVectorValidation()
    {
        const string Header = """
            [isa]
            address-bits 24
            address-bits in Narrow 16
            [Wide]
            [Narrow]
            """;

        IsaDescription description = IsaParser.Parse(Header);
        description.InstructionSets["Wide"].AddressDigits.Should().Be(6);
        description.InstructionSets["Narrow"].AddressDigits.Should().Be(4);

        string invalid = Header.Replace(
            "[Wide]",
            "native-vectors TEST=123456\n[Wide]",
            StringComparison.Ordinal);

        Action narrowVector = () => IsaParser.Parse(invalid);
        narrowVector.Should().Throw<FormatException>().WithMessage("*wider than address-bits 16*");
    }

    /// <summary>
    ///  Malformed descriptions name the offending line.
    /// </summary>
    [TestMethod]
    public void ErrorsNameTheLine()
    {
        Action parse = () => IsaParser.Parse("[isa]\nendian sideways\n");
        parse.Should().Throw<FormatException>().WithMessage("Line 2:*");
    }

    /// <summary>
    ///  A register alias cannot begin before its backing register.
    /// </summary>
    [TestMethod]
    public void RegisterAliasRejectsNegativeOffset()
    {
        Action parse = () => IsaParser.Parse("""
            [isa]
            registers A:16
            register-alias Bad A -1 8
            [forms]
            Implied ""
            [Cpu]
            EA NOP Implied
            """);

        parse.Should().Throw<FormatException>().WithMessage("Line 3:*");
    }

    // The flow classes the disassembler hard-coded before the description declared them.
    private static InstructionFlow ExpectedFlow(OpCode opcode) => opcode.Instruction switch
    {
        Instruction.BBR
            or Instruction.BBS
            or Instruction.BCC
            or Instruction.BCS
            or Instruction.BEQ
            or Instruction.BMI
            or Instruction.BNE
            or Instruction.BPL
            or Instruction.BVC
            or Instruction.BVS => InstructionFlow.ConditionalBranch,
        Instruction.BRA => InstructionFlow.Jump,
        Instruction.JMP => opcode.AddressMode == AddressMode.Absolute ? InstructionFlow.Jump : InstructionFlow.IndirectJump,
        Instruction.JSR => InstructionFlow.Call,
        Instruction.RTS or Instruction.RTI => InstructionFlow.Return,
        Instruction.BRK => InstructionFlow.Break,
        Instruction.WAI => InstructionFlow.Wait,
        Instruction.STP or Instruction.JAM => InstructionFlow.Stop,
        _ => InstructionFlow.Next
    };

    // The undocumented encodings the disassembler hard-coded before the description marked them.
    private static bool ExpectedUndocumented(ProcessorVariant variant, OpCode opcode) =>
        variant == ProcessorVariant.Mos6502
            && ((byte)opcode.Instruction >= (byte)Instruction.JAM
                || (opcode.Instruction == Instruction.NOP && opcode.Code != InstructionEncoding.OfficialNop)
                || (opcode.Instruction == Instruction.SBC && opcode.Code == InstructionEncoding.UndocumentedImmediateSbc));
}
