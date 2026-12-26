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
    [DataRow(ProcessorVariant.Ncr65C02)]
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
    public void RegisterAliasesRejectNegativeOffsets()
    {
        Action parse = () => IsaParser.Parse("""
            [isa]
            registers A:16
            register-alias Bad A -1 8
            [Cpu]
            """);

        parse.Should().Throw<FormatException>().WithMessage("Line 3:*register-alias*");
    }

    /// <summary>
    ///  An encoded restart vector cannot be reinterpreted as a bank-qualified operand.
    /// </summary>
    /// <param name="field">The restart field's kind.</param>
    [TestMethod]
    [DataRow("rst")]
    [DataRow("rstn")]
    public void RestartFormsRejectBankQualifiers(string field)
    {
        string text = $$"""
            [isa]
            flow call RST
            [forms]
            Restart "{}" fields={{field}}
            [Cpu]
            C7 RST Restart
            """;

        IsaParser.Parse(text).InstructionSets["Cpu"].Encodings.Should().ContainSingle();
        Action qualified = () => IsaParser.Parse(text.Replace($"fields={field}", $"fields={field} bank=dbr", StringComparison.Ordinal));
        qualified.Should().Throw<FormatException>().WithMessage("Line 4:*bank qualifier*restart*");
    }

    /// <summary>
    ///  A bank qualifier cannot ambiguously name both a memory operand and a branch target.
    /// </summary>
    [TestMethod]
    public void MultiFieldRelativeFormsRejectBankQualifiers()
    {
        const string Text = """
            [isa]
            address-bits 24
            pc-wrap-bits 16
            flow branch BRANCH
            [forms]
            MemoryRelative "{},{}" fields=byte,rel8 memory
            [Cpu]
            0F BRANCH MemoryRelative
            """;

        IsaParser.Parse(Text).InstructionSets["Cpu"].Encodings.Should().ContainSingle();
        Action qualified = () => IsaParser.Parse(Text.Replace("rel8 memory", "rel8 memory bank=zero", StringComparison.Ordinal));
        qualified.Should().Throw<FormatException>().WithMessage("Line 6:*bank qualifier*relative field*");
    }

    /// <summary>
    ///  Contradictory bank or role declarations cannot make operand interpretation depend on token order.
    /// </summary>
    /// <param name="modifiers">The form's address metadata.</param>
    /// <param name="qualifier">The conflicting qualifier, if any.</param>
    [TestMethod]
    [DataRow("bank=dbr bank=pbr", "bank=")]
    [DataRow("bank=pbr bank=dbr", "bank=")]
    [DataRow("pointer pointer-bank=dbr pointer-bank=pbr", "pointer-bank=")]
    [DataRow("bank=pbr bank=pbr", null)]
    [DataRow("memory pointer pointer-bank=pbr", "memory")]
    [DataRow("pointer memory pointer-bank=pbr", "memory")]
    [DataRow("pointer pointer pointer-bank=pbr", null)]
    public void ConflictingAddressQualifiersAreRejected(string modifiers, string? qualifier)
    {
        string text = $$"""
            [isa]
            [forms]
            Relative "{}" fields=rel8 {{modifiers}}
            [Cpu]
            10 JMP Relative
            """;

        if (qualifier is null)
        {
            IsaParser.Parse(text).InstructionSets["Cpu"].Encodings.Should().ContainSingle();
        }
        else
        {
            Action parse = () => IsaParser.Parse(text);
            parse.Should().Throw<FormatException>().WithMessage($"Line 3:*'{qualifier}'*");
        }
    }

    /// <summary>
    ///  The byte that carries a signature cannot be interpreted as a memory address.
    /// </summary>
    /// <param name="qualifier">The form's requested address interpretation.</param>
    [TestMethod]
    [DataRow("pointer")]
    [DataRow("memory")]
    [DataRow("bank=pbr")]
    public void SignatureFieldsDoNotDescribeAddresses(string qualifier)
    {
        Action parse = () => IsaParser.Parse($$"""
            [isa]
            [forms]
            Signature "{}" fields=signature {{qualifier}}
            [Cpu]
            10 SIG Signature
            """);

        parse.Should().Throw<FormatException>().WithMessage("Line 3:*signature*address*");
    }

    /// <summary>
    ///  A single PC-relative field cannot also depend on an unavailable index register.
    /// </summary>
    /// <param name="modifier">The register-dependence modifier, if any.</param>
    /// <param name="supported">Whether the declared relative address is statically known.</param>
    [TestMethod]
    [DataRow("", true)]
    [DataRow("indexed", false)]
    [DataRow("register-relative", false)]
    public void SingleRelativeFieldsCannotDependOnARegister(string modifier, bool supported)
    {
        string text = $$"""
            [isa]
            address-bits 24
            pc-wrap-bits 16
            flow jump JMP
            [forms]
            Relative "{}" fields=rel8 bank=pbr {{modifier}}
            Implied ""
            [Cpu]
            10 JMP Relative
            20 NOP Implied
            """;

        if (supported)
        {
            InstructionSet set = IsaParser.Parse(text).InstructionSets["Cpu"];
            DisassemblyResult result = Disassembler.Analyze(new([0x10, 0x01, 0x20, 0x20], 0x120000, set));
            result.Instructions.Select(instruction => instruction.Address).Should().Equal(0x120000u, 0x120003u);
        }
        else
        {
            Action parse = () => IsaParser.Parse(text);
            parse.Should().Throw<FormatException>().WithMessage("Line 6:*relative field*register*");
        }
    }

    /// <summary>
    ///  An indexed address can precede a separate relative target, but cannot itself supply one.
    /// </summary>
    /// <param name="leadingRelative">Whether the first field is the relative target.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void IndexedOperandsCannotSupplyTheLeadingRelativeTarget(bool leadingRelative)
    {
        string fields = leadingRelative ? "\"{},X,#{}\" fields=rel8,long" : "\"{},X,{}\" fields=byte,rel8";
        string text = $$"""
            [isa]
            address-bits 24
            pc-wrap-bits 16
            flow jump JMP
            [forms]
            Relative {{fields}} memory indexed
            Implied ""
            [Cpu]
            10 JMP Relative
            20 NOP Implied
            """;

        if (leadingRelative)
        {
            Action parse = () => IsaParser.Parse(text);
            parse.Should().Throw<FormatException>().WithMessage("Line 6:*relative field*register*");
        }
        else
        {
            InstructionSet set = IsaParser.Parse(text).InstructionSets["Cpu"];
            DisassemblyResult result = Disassembler.Analyze(new([0x10, 0x42, 0x01, 0x20, 0x20], 0x120000, set));
            result.Instructions.Select(instruction => instruction.Address).Should().Equal(0x120000u, 0x120004u);
        }
    }

    /// <summary>
    ///  A mode-dependent form cannot set the fixed narrowing threshold for another set.
    /// </summary>
    /// <param name="wide">The field kind of the wider form.</param>
    /// <param name="narrow">The field kind of the narrower form.</param>
    /// <param name="supported">Whether both forms have fixed widths.</param>
    [TestMethod]
    [DataRow("word", "m", false)]
    [DataRow("x", "byte", false)]
    [DataRow("word", "byte", true)]
    public void NarrowingLinksRequireFixedWidths(string wide, string narrow, bool supported)
    {
        string text = $$"""
            [isa]
            [forms]
            WideImm "#{}" fields={{wide}}
            NarrowImm "#{}" fields={{narrow}} narrow-of=WideImm
            [Flat]
            10 LOAD WideImm
            [Sibling]
            10 LOAD NarrowImm
            """;

        if (supported)
        {
            IsaDescription description = IsaParser.Parse(text);
            OperandForm wideForm = description.Forms.Single(form => form.Name == "WideImm");
            wideForm.Narrow.Should().Be(description.Forms.Single(form => form.Name == "NarrowImm").Id);
        }
        else
        {
            Action parse = () => IsaParser.Parse(text);
            parse.Should().Throw<FormatException>().WithMessage("Line 4:*narrow-of*fixed-width*");
        }
    }

    /// <summary>
    ///  Overrides and entry points have the same scope, while unscoped vectors must fit every set.
    /// </summary>
    [TestMethod]
    public void AddressWidthAndEntryPointsFollowSetInheritance()
    {
        const string Text = """
            [isa]
            address-bits 16
            address-bits in Wide 24
            entry-points in Wide 123456
            native-vectors START=FFFC
            [Wide]
            [Child : Wide]
            [Flat]
            """;

        IsaDescription description = IsaParser.Parse(Text);
        description.InstructionSets["Wide"].AddressDigits.Should().Be(6);
        description.InstructionSets["Child"].AddressMask.Should().Be(0xFFFFFFu);
        description.InstructionSets["Child"].EntryPoints.Should().Equal(0x123456u);
        description.InstructionSets["Flat"].AddressDigits.Should().Be(4);
        description.InstructionSets["Flat"].EntryPoints.Should().BeEmpty();
        description.NativeVectors["START"].Should().Be(0xFFFCu);

        Action oversizedVector = () => IsaParser.Parse(Text.Replace("START=FFFC", "START=10000", StringComparison.Ordinal));
        oversizedVector.Should().Throw<FormatException>().WithMessage("Line 5:*address-bits 16*'Flat'*");
        Action narrowChild = () => IsaParser.Parse(Text.Replace("native-vectors START=FFFC", "address-bits in Child 16", StringComparison.Ordinal));
        narrowChild.Should().Throw<FormatException>().WithMessage("Line 4:*address-bits 16*'Child'*");
        Action oversizedPc = () => IsaParser.Parse(Text.Replace("native-vectors START=FFFC", "pc-wrap-bits 24", StringComparison.Ordinal));
        oversizedPc.Should().Throw<FormatException>().WithMessage("Line 5:*PC wrap width*address-bits 16*'Flat'*");
    }

    /// <summary>
    ///  A fixed target must fit only the sets with encodings that select it, after form overrides.
    /// </summary>
    /// <param name="encoding">The instruction and form used in Narrow.</param>
    /// <param name="target">Its selected target, or -1 if it has none.</param>
    /// <param name="errorLine">The expected target error's line, or zero when it is valid.</param>
    [TestMethod]
    [DataRow("NOP Implied", -1, 0)]
    [DataRow("TRAP Near", 0x0040, 0)]
    [DataRow("TRAP Implied", 0x123456, 4)]
    [DataRow("TRAP Far", 0x654321, 6)]
    public void FixedTargetsMustFitOnlyTheEncodingsThatSelectThem(string encoding, int target, int errorLine)
    {
        string text = $$"""
            [isa]
            address-bits 16
            address-bits in Wide 24
            target TRAP 123456
            target TRAP:Near 0040
            target TRAP:Far 654321
            [forms]
            Implied ""
            Near "NEAR"
            Far "FAR"
            [Narrow]
            00 {{encoding}}
            [Wide]
            10 TRAP Implied
            """;

        if (errorLine != 0)
        {
            Action parse = () => IsaParser.Parse(text);
            string message = $"Line {errorLine}: Address {target:X} is wider than address-bits 16 of instruction set 'Narrow'.";
            parse.Should().Throw<FormatException>().WithMessage(message);
            return;
        }

        IsaDescription description = IsaParser.Parse(text);
        description.InstructionSets["Narrow"].Encodings[0].FixedTarget.Should().Be(target < 0 ? null : (uint)target);
        description.InstructionSets["Wide"].Encodings[0].FixedTarget.Should().Be(0x123456u);
    }

    /// <summary>
    ///  An implied target cannot become a fallback for an unresolved operand in a derived set.
    /// </summary>
    /// <param name="selector">The mnemonic or mnemonic/form that declares the fixed target.</param>
    /// <param name="operand">The child form's syntax and address metadata.</param>
    /// <param name="flow">The transfer's flow kind.</param>
    /// <param name="valid">Whether only the implied form selects the fixed target.</param>
    [TestMethod]
    [DataRow("GO", "\"{}\" fields=word memory bank=dbr", "jump", false)]
    [DataRow("GO:Near", "\"{}\" fields=word memory bank=dbr", "jump", false)]
    [DataRow("GO:Implied", "\"{}\" fields=word memory bank=dbr", "jump", true)]
    [DataRow("GO", "\"[X]\" pointer pointer-bank=zero bank=pointer indexed", "call", false)]
    [DataRow("GO:Near", "\"[X]\" pointer", "call", false)]
    [DataRow("GO", "\"[X]\" indexed", "call", false)]
    [DataRow("GO:Implied", "\"[X]\" pointer pointer-bank=zero bank=pointer indexed", "call", true)]
    public void FixedTargetsRequireImpliedDestinations(string selector, string operand, string flow, bool valid)
    {
        string text = $$"""
            [isa]
            address-bits 24
            pc-wrap-bits 16
            flow {{flow}} GO
            target {{selector}} 121006
            [forms]
            Implied ""
            Near {{operand}}
            [Parent]
            10 GO Implied
            20 NOP Implied
            [Child : Parent]
            10 GO Near
            """;

        if (!valid)
        {
            Action parse = () => IsaParser.Parse(text);
            parse.Should().Throw<FormatException>().WithMessage("Line 5:*fixed target*operand-free*'Child'*");
            return;
        }

        IsaDescription description = IsaParser.Parse(text);
        bool call = flow == "call";
        byte[] image = call ? [0x10, 0x20, 0x20, 0x20, 0x20, 0x20, 0x20] : [0x10, 0x09, 0x10, 0x20, 0x20, 0x20, 0x20];
        DisassemblyResult Analyze(string cpu)
        {
            AnalysisProject project = new(image, 0x121000, description.InstructionSets[cpu]);
            project.Calls.Add(0x121006, AnalysisCall.NoReturn);
            return Disassembler.Analyze(project);
        }

        DisassemblyResult parent = Analyze("Parent");
        parent.Instructions.Select(instruction => instruction.Address).Should().Equal(0x121000u, 0x121006u);
        DisassemblyReferenceKind kind = call ? DisassemblyReferenceKind.Call : DisassemblyReferenceKind.Jump;
        parent.References.Should().Equal(new DisassemblyReference(0x121000, 0x121006, kind));

        DisassemblyResult child = Analyze("Child");
        child.Instructions[0].DirectTarget.Should().BeNull();
        child.References.Should().BeEmpty();
        if (call)
        {
            child.Instructions.Should().Contain(instruction => instruction.Address == 0x121001);
        }
        else
        {
            child.Instructions.Should().ContainSingle();
        }
    }

    /// <summary>
    ///  Supplied mode bits neither change flat opcodes nor replace extension words or postbytes.
    /// </summary>
    [TestMethod]
    public void StatefulSizePreservesFixedAndByteDependentEncodings()
    {
        IsaDecodeState state = new(E: false, M: false, X: false);
        Check(M6502Isa.Get(ProcessorVariant.Mos6502), [0xA9], 2, 2);
        Check(Retrocore.Cpu.Z80.Z80Isa.InstructionSet, [0xDD, 0xCB, 0x7E, 0x46], 4, 4);
        Check(M6809Isa.InstructionSet, [0xA6, 0x84], 2, lengthWithoutBytes: null);
        Check(M68000Isa.InstructionSet, [0x23, 0xFC, 0x12, 0x34, 0x56, 0x78, 0x00, 0xFF, 0x00, 0x00], 10, lengthWithoutBytes: null);

        void Check(InstructionSet set, byte[] bytes, int length, int? lengthWithoutBytes)
        {
            set.TryDecode(bytes, out int legacy, out int size).Should().BeTrue();
            set.TryDecode(bytes, state, out int encoding, out int stateSize).Should().BeTrue();
            (encoding, stateSize).Should().Be((legacy, length));
            size.Should().Be(length);
            set.Size(encoding, state).Should().Be(lengthWithoutBytes);
        }
    }

    /// <summary>
    ///  Mode-dependent fields cannot share an operand list or precede the end of an opcode.
    /// </summary>
    /// <param name="field">The declared field list.</param>
    /// <param name="opcode">The opcode description.</param>
    /// <param name="message">The expected diagnostic.</param>
    [TestMethod]
    [DataRow("m,byte", "10", "*only operand field*")]
    [DataRow("m", "CB * 10", "*mode-independent operand widths*")]
    [DataRow("x", "0000_0000_0000_0001", "*mode-independent operand widths*")]
    public void MalformedModeDependentFieldsAreRejected(string field, string opcode, string message)
    {
        Action parse = () => IsaParser.Parse($$"""
            [isa]
            [forms]
            Operand "{}" fields={{field}}
            [Cpu]
            {{opcode}} LOAD Operand
            """);

        parse.Should().Throw<FormatException>().WithMessage(message);
    }

    /// <summary>
    ///  Selected postbyte forms must match the codec's whole-operand layout.
    /// </summary>
    /// <param name="fields">The declared field list.</param>
    /// <param name="opcode">The opcode description.</param>
    /// <param name="message">The rejection diagnostic, or null for a supported form.</param>
    /// <param name="hex">The complete supported instruction in wire order, if any.</param>
    [TestMethod]
    [DataRow("indexed,long", "A6", "*only operand field*", null)]
    [DataRow("long,indexed", "A6", "*only operand field*", null)]
    [DataRow("pair,byte", "A6", "*only operand field*", null)]
    [DataRow("indexed", "CB * A6", "*contiguous byte opcode*", null)]
    [DataRow("indexed", "0000_0000_0000_0001", "*contiguous byte opcode*", null)]
    [DataRow("indexed", "A6", null, "A6891234")]
    [DataRow("indexed", "CB A6", null, "CBA6891234")]
    public void SelectedPostbyteFieldsRequireACompatibleLayout(string fields, string opcode, string? message, string? hex)
    {
        string text = $$"""
            [isa]
            endian big
            [forms]
            Operand "{}" fields={{fields}}
            [Cpu]
            {{opcode}} LOAD Operand
            """;

        IsaDescription Parse() => IsaParser.Parse(text, _ => Retrocore.Cpu.M6809.M6809PostbyteCodec.Instance);
        if (message is not null)
        {
            Action parse = () => Parse();
            parse.Should().Throw<FormatException>().WithMessage(message);
        }
        else
        {
            byte[] bytes = Convert.FromHexString(hex ?? throw new InvalidOperationException("The supported row needs bytes."));
            InstructionSet set = Parse().InstructionSets["Cpu"];
            set.TryDecode(bytes, out _, out int size).Should().BeTrue();
            size.Should().Be(bytes.Length);
        }
    }

    /// <summary>
    ///  A mode-sized opcode must not be hidden by another encoding or hide it.
    /// </summary>
    /// <param name="modeOpcode">The opcode whose size depends on CPU mode.</param>
    /// <param name="otherOpcode">The competing opcode or a disjoint control.</param>
    /// <param name="fields">The other form's fields, if any.</param>
    /// <param name="hex">The other instruction's bytes when the set is valid.</param>
    [TestMethod]
    [DataRow("42", "42 E0", "", null)]
    [DataRow("42 E0", "42", "", null)]
    [DataRow("42 E0", "42 E0 12", "", null)]
    [DataRow("CB 22", "CB * 11", "fields=byte", null)]
    [DataRow("42 4E 12", "42 46", "fields=bit", null)]
    [DataRow("42 11", "42 E0", "", "42E0")]
    [DataRow("42", "43 * E0", "fields=byte", "437FE0")]
    public void ModeSizedOpcodesDoNotOverlapOtherEncodings(string modeOpcode, string otherOpcode, string fields, string? hex)
    {
        string pattern = fields.Length == 0 ? "" : "{}";
        string text = $$"""
            [isa]
            [forms]
            Mode "#{}" fields=m
            Other "{{pattern}}" {{fields}}
            [Cpu]
            {{modeOpcode}} LOAD Mode
            {{otherOpcode}} HALT Other
            """;

        if (hex is null)
        {
            Action parse = () => IsaParser.Parse(text);
            parse.Should().Throw<FormatException>().WithMessage("*mode-sized opcode*overlaps*");
        }
        else
        {
            InstructionSet set = IsaParser.Parse(text).InstructionSets["Cpu"];
            byte[] bytes = Convert.FromHexString(hex);
            set.TryDecode(bytes, new(E: true, M: null, X: null), out int encoding, out int size).Should().BeTrue();
            set.MnemonicName(set.Encodings[encoding].Mnemonic).Should().Be("HALT");
            size.Should().Be(bytes.Length);
        }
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
