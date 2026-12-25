// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;
using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  Decoded instructions of a CPU with wide addresses and long instructions, as the 68000 is: ten bytes, and
///  addresses and relative targets that wrap at the instruction set's address width rather than 16 bits.
/// </summary>
[TestClass]
public class WideDisassemblyTests
{
    private const string ModeIsa = """
        [isa]
        endian big
        [forms]
        Accumulator "#{}" fields=m
        Index "#{}" fields=x
        Implied ""
        [Cpu]
        10 LOAD Accumulator
        20 NOP Implied
        CB 11 LOAD Index
        """;

    /// <summary>
    ///  A ten-byte instruction keeps every byte, at a 24-bit address.
    /// </summary>
    [TestMethod]
    public void TenByteInstructionsKeepEveryByte()
    {
        // MOVE.L #$12345678,$00FF0000.
        byte[] bytes = [0x23, 0xFC, 0x12, 0x34, 0x56, 0x78, 0x00, 0xFF, 0x00, 0x00];
        Disassembler.TryDecode(bytes, 0xFC0100, M68000Isa.InstructionSet, out DisassembledInstruction instruction)
            .Should().BeTrue();

        instruction.Size.Should().Be(10);
        instruction.Address.Should().Be(0xFC0100u);
        instruction.Mnemonic.Should().Be("MOVE.L");
        for (int index = 0; index < bytes.Length; index++) { instruction.GetByte(index).Should().Be(bytes[index]); }
        Action past = () => instruction.GetByte(10);
        past.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  A stream's addresses wrap at the set's address width.
    /// </summary>
    [TestMethod]
    public void StreamAddressesWrapAtTheAddressWidth()
    {
        // NOP, then MOVEQ #1,D0, from the top of the 68000's 16MB.
        byte[] bytes = [0x4E, 0x71, 0x70, 0x01];
        DisassembledInstruction[] instructions = new DisassembledInstruction[2];
        Disassembler.Decode(bytes, 0xFFFFFE, M68000Isa.InstructionSet, instructions, out int read, out int written)
            .Should().Be(OperationStatus.Done);

        read.Should().Be(4);
        written.Should().Be(2);
        instructions[0].Address.Should().Be(0xFFFFFEu);
        instructions[1].Address.Should().Be(0u);
    }

    /// <summary>
    ///  A branch crossing the PC seam and the next instruction both stay in the original bank.
    /// </summary>
    [TestMethod]
    public void StreamAndRelativeTargetsWrapWithinTheProgramBank()
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            address-bits 16
            address-bits in Banked 24
            pc-wrap-bits 16
            flow branch BACK
            [forms]
            Implied ""
            Relative "{}" fields=rel8 bank=pbr
            [Banked]
            10 BACK Relative
            20 NOP Implied
            """).InstructionSets["Banked"];

        DisassembledInstruction[] instructions = new DisassembledInstruction[3];
        Disassembler.Decode([0x20, 0x10, 0xFE, 0x20], 0xAB12FFFE, set, instructions, out int read, out int written)
            .Should().Be(OperationStatus.Done);

        read.Should().Be(4);
        written.Should().Be(3);
        instructions[0].Address.Should().Be(0x12FFFEu);
        instructions[1].Address.Should().Be(0x12FFFFu);
        instructions[1].DirectTarget.Should().Be(0x12FFFFu);
        instructions[1].ToString().Should().Be("BACK $12FFFF");
        instructions[2].Address.Should().Be(0x120001u);
    }

    /// <summary>
    ///  File order follows the PC window, while a flat set continues linearly across a 16-bit boundary.
    /// </summary>
    /// <param name="origin">The start of the two-byte image.</param>
    /// <param name="pcBits">The width of sequential address arithmetic on the 24-bit bus.</param>
    /// <param name="mode">The analysis strategy.</param>
    /// <param name="next">The expected address of the second byte.</param>
    [TestMethod]
    [DataRow(0x12FFFF, 16, DisassemblyMode.Flow, 0x120000)]
    [DataRow(0x12FFFF, 16, DisassemblyMode.Linear, 0x120000)]
    [DataRow(0x12FFFE, 16, DisassemblyMode.Flow, 0x12FFFF)]
    [DataRow(0x12FFFF, 24, DisassemblyMode.Flow, 0x130000)]
    public void AnalysisPlacesImagesUsingTheSetsPcGeometry(int origin, int pcBits, DisassemblyMode mode, int next)
    {
        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            address-bits 24
            pc-wrap-bits {{pcBits}}
            flow repeat LOOP
            [forms]
            Implied ""
            [Cpu]
            10 LOOP Implied
            20 NOP Implied
            """).InstructionSets["Cpu"];

        AnalysisProject project = new([0x10, 0x20], origin, set) { Mode = mode };
        DisassemblyResult result = Disassembler.Analyze(project);
        result.Diagnostics.Should().BeEmpty();
        result.TryGetInstruction((uint)origin, out DisassembledInstruction first).Should().BeTrue();
        first.Mnemonic.Should().Be("LOOP");
        result.TryGetInstruction((uint)next, out DisassembledInstruction second).Should().BeTrue();
        second.Mnemonic.Should().Be("NOP");
    }

    /// <summary>
    ///  Reversing operand bytes is independent of the opcode word's byte order.
    /// </summary>
    /// <param name="endian">The byte order of the opcode word.</param>
    /// <param name="bytes">The instruction bytes in wire order.</param>
    [TestMethod]
    [DataRow("big", new byte[] { 0x00, 0x01, 0x12, 0x34 })]
    [DataRow("little", new byte[] { 0x01, 0x00, 0x12, 0x34 })]
    public void PatternOpcodesDecodeReversedFields(string endian, byte[] bytes)
    {
        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            endian {{endian}}
            [forms]
            Reversed "{},{}" fields=byte,byte reverse-fields
            [Cpu]
            0000_0000_0000_0001 MOVE Reversed
            """).InstructionSets["Cpu"];

        Disassembler.TryDecode(bytes, 0, set, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.ToString().Should().Be("MOVE $34,$12");
        set.TryGetFieldBytes(instruction.EncodingId, 0, bytes, out int offset, out int size).Should().BeTrue();
        (offset, size).Should().Be((3, 1));
    }

    /// <summary>
    ///  A 24-bit field consumes three bytes, while the signature is always one byte.
    /// </summary>
    /// <param name="endian">The byte order of the set.</param>
    /// <param name="bytes">The instruction bytes in wire order.</param>
    [TestMethod]
    [DataRow("big", new byte[] { 0x4E, 0x71, 0x12, 0x34, 0x56, 0xA5 })]
    [DataRow("little", new byte[] { 0x71, 0x4E, 0x56, 0x34, 0x12, 0xA5 })]
    public void PatternOpcodesDecodeLongAndSignatureOperands(string endian, byte[] bytes)
    {
        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            endian {{endian}}
            [forms]
            Mixed "{},{}" fields=long,signature
            [Cpu]
            0100_1110_0111_0001 TEST Mixed
            """).InstructionSets["Cpu"];

        Disassembler.TryDecode(bytes, 0, set, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.Size.Should().Be(6);
        instruction.ToString().Should().Be("TEST $123456,$A5");
    }

    /// <summary>
    ///  The selected set's bus masks the target but not the bytes as shown in disassembly.
    /// </summary>
    /// <param name="pattern">Whether a bit pattern rather than a byte specifies the opcode.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DirectTargetsAreBusAddressesWithoutChangingTheRawOperand(bool pattern)
    {
        string opcode = pattern ? "0100_1110_0111_0001" : "5C";
        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            endian little
            address-bits 24
            address-bits in Narrow 16
            flow jump FAR
            [forms]
            Long "{}" fields=long bank=encoded
            [Wide]
            {{opcode}} FAR Long
            [Narrow : Wide]
            """).InstructionSets["Narrow"];

        byte[] bytes = pattern ? [0x71, 0x4E, 0x56, 0x34, 0x12] : [0x5C, 0x56, 0x34, 0x12];
        Disassembler.TryDecode(bytes, 0x8000, set, out DisassembledInstruction jump).Should().BeTrue();
        jump.Operand.Should().Be(0x123456u);
        jump.DirectTarget.Should().Be(0x3456u);
        jump.ToString().Should().Be("FAR $123456");
    }

    /// <summary>
    ///  Program words inherit the bank but indirect operands remain pointers, not resolved targets.
    /// </summary>
    [TestMethod]
    public void NearTargetsKeepTheirProgramBank()
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            address-bits 24
            pc-wrap-bits 16
            flow jump NEAR
            flow indirect-jump INDIRECT
            [forms]
            Local "{}" fields=word memory bank=pbr
            Pointer "({})" fields=word pointer pointer-bank=pbr bank=pointer
            [Cpu]
            10 NEAR Local
            11 INDIRECT Pointer
            """).InstructionSets["Cpu"];

        Disassembler.TryDecode([0x10, 0x34, 0x12], 0x56FFFF, set, out DisassembledInstruction near).Should().BeTrue();
        near.DirectTarget.Should().Be(0x561234u);
        near.ToString().Should().Be("NEAR $1234");

        Disassembler.TryDecode([0x11, 0x34, 0x12], 0x56FFFF, set, out DisassembledInstruction indirect).Should().BeTrue();
        indirect.DirectTarget.Should().BeNull();
        indirect.ToString().Should().Be("INDIRECT ($1234)");
    }

    /// <summary>
    ///  Pointer bank metadata needs the pointer role, so an indirect form never becomes a direct edge.
    /// </summary>
    [TestMethod]
    public void PointerBanksRequireThePointerRole()
    {
        const string Text = """
            [isa]
            address-bits 24
            pc-wrap-bits 16
            flow jump JUMP
            [forms]
            Indirect "({})" fields=word pointer pointer-bank=zero bank=pbr
            [Cpu]
            10 JUMP Indirect
            """;

        InstructionSet set = IsaParser.Parse(Text).InstructionSets["Cpu"];
        Disassembler.TryDecode([0x10, 0x34, 0x12], 0x56FFFF, set, out DisassembledInstruction jump).Should().BeTrue();
        jump.DirectTarget.Should().BeNull();
        jump.ToString().Should().Be("JUMP ($1234)");

        Action pointerBank = () => IsaParser.Parse(Text.Replace(" pointer pointer-bank", " pointer-bank", StringComparison.Ordinal));
        pointerBank.Should().Throw<FormatException>().WithMessage("Line 6:*'pointer'*");
        Action finalBank = () => IsaParser.Parse(Text.Replace("pointer pointer-bank=zero bank=pbr", "bank=pointer", StringComparison.Ordinal));
        finalBank.Should().Throw<FormatException>().WithMessage("Line 6:*'pointer'*");
    }

    /// <summary>
    ///  Absolute and relative memory references use the declared bank, not an unknown bank or register offset.
    /// </summary>
    [TestMethod]
    public void QualifiedMemoryReferencesUseTheirDeclaredBanks()
    {
        IsaDescription description = IsaParser.Parse("""
            [isa]
            address-bits 24
            pc-wrap-bits 16
            access write PUT PUTREL
            [forms]
            Program "{}" fields=word memory bank=pbr
            Zero "{}" fields=word memory bank=zero
            RelativeProgram "{}" fields=rel8 memory bank=pbr
            RelativeZero "{}" fields=rel8 memory bank=zero
            Data "{}" fields=word memory bank=dbr
            Register "{}" fields=word memory register-relative bank=zero
            [Cpu]
            10 GET Program
            11 PUT Zero
            12 GETREL RelativeProgram
            13 PUTREL RelativeZero
            14 UNKNOWN Data
            15 OFFSET Register
            """);

        byte[] image = Convert.FromHexString("10341211341212021300143412153412");
        DisassemblyResult result = Disassembler.Analyze(new(image, 0x121000, description.InstructionSets["Cpu"]));

        result.References.Should().Equal(
            new DisassemblyReference(0x121008, 0x00100A, DisassemblyReferenceKind.Write),
            new DisassemblyReference(0x121003, 0x001234, DisassemblyReferenceKind.Write),
            new DisassemblyReference(0x121006, 0x12100A, DisassemblyReferenceKind.Read),
            new DisassemblyReference(0x121000, 0x121234, DisassemblyReferenceKind.Read));

        string source = result.ExportSource();
        source.Should().Contain("PUTREL D_00100A");
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  A pointer and branch can name the same cell without changing the equal-valued middle operand.
    /// </summary>
    [TestMethod]
    public void PointerValueAndBranchFieldsStayDistinctAtTheSameAddress()
    {
        IsaDescription description = IsaParser.Parse("""
            [isa]
            address-bits 24
            pc-wrap-bits 16
            flow branch BRA
            [forms]
            Test "({}),{}" fields=word,byte pointer pointer-bank=zero bank=pbr
            Relative "{}" fields=rel8 bank=zero
            [Cpu]
            10 TEST Test
            20 BRA Relative
            """);

        byte[] image = [0x10, 0x38, 0, 0x38, 0x20, 2];
        AnalysisProject project = new(image, 0x120030, description.InstructionSets["Cpu"]);
        project.Symbols[0x38] = "Cell";
        DisassemblyResult result = Disassembler.Analyze(project);

        result.References.Should().Equal(
            new DisassemblyReference(0x120030, 0x38, DisassemblyReferenceKind.Read),
            new DisassemblyReference(0x120034, 0x38, DisassemblyReferenceKind.Branch));

        string source = result.ExportSource();
        source.Should().Contain("TEST (Cell),$38").And.Contain("BRA Cell");
        NativeAssembler assembler = new(description.InstructionSets);
        AssemblyResult original = assembler.Assemble(new AssemblySource(source), result.Options);
        original.Diagnostics.Should().BeEmpty();
        original.Sections[0].Bytes.ToArray().Should().Equal(image);

        string edited = source.Replace("Cell = $000038", "Cell = $000039", StringComparison.Ordinal);
        AssemblyResult moved = assembler.Assemble(new AssemblySource(edited), result.Options);
        moved.Diagnostics.Should().BeEmpty();
        moved.Sections[0].Bytes.ToArray().Should().Equal(0x10, 0x39, 0, 0x38, 0x20, 3);
    }

    /// <summary>
    ///  A relative call only produces a reference when its effective bank is known.
    /// </summary>
    /// <param name="modifiers">The relative form's address metadata.</param>
    /// <param name="target">The direct call target, if one is known.</param>
    /// <param name="pointer">The pointer cell, if known.</param>
    /// <param name="native">The native spelling, or null if only raw bytes can preserve this encoding.</param>
    [TestMethod]
    [DataRow("pointer pointer-bank=pbr bank=pointer", null, 0x120004u, null)]
    [DataRow("pointer pointer-bank=dbr bank=pointer", null, null, null)]
    [DataRow("pointer pointer-bank=zero bank=pbr", null, 0x000004u, "CALL D_000004")]
    [DataRow("", 0x120004u, null, null)]
    [DataRow("bank=pbr", 0x120004u, null, "CALL L_120004")]
    [DataRow("bank=zero", 0x000004u, null, "CALL L_000004")]
    [DataRow("bank=dbr", null, null, null)]
    [DataRow("bank=encoded", null, null, null)]
    public void RelativeCallsOnlyReferenceKnownAddresses(string modifiers, uint? target, uint? pointer, string? native)
    {
        IsaDescription description = IsaParser.Parse($$"""
            [isa]
            address-bits 24
            pc-wrap-bits 16
            flow call CALL
            [forms]
            Relative "{}" fields=rel8 {{modifiers}}
            [Cpu]
            10 CALL Relative
            """);

        byte[] image = [0x10, 0x04];
        DisassemblyResult result = Disassembler.Analyze(new AnalysisProject(image, 0x12FFFE, description.InstructionSets["Cpu"]));
        result.Success.Should().BeTrue();
        DisassembledInstruction call = result.Instructions.Should().ContainSingle().Which;
        call.RelativeTarget.Should().Be(0x120004u);
        call.DirectTarget.Should().Be(target);
        if ((target ?? pointer) is uint address)
        {
            result.References.Should().Equal(new DisassemblyReference(
                0x12FFFE, address, pointer.HasValue ? DisassemblyReferenceKind.Read : DisassemblyReferenceKind.Call));
        }
        else
        {
            result.References.Should().BeEmpty();
        }

        string source = result.ExportSource();
        source.Should().Contain($"\n    {native ?? ".byte $10, $04"}\n");
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  Banked pointers and vectors require a known layout; an unknown destination bank is not followed.
    /// </summary>
    /// <param name="pcBits">The width of sequential address arithmetic on the 24-bit bus.</param>
    /// <param name="bank">The indirect form's bank metadata.</param>
    /// <param name="vector">Whether the pointer is a declared vector rather than an indirect operand.</param>
    /// <param name="origin">The start of the image.</param>
    /// <param name="pointer">The expected address of the pointer cell.</param>
    /// <param name="follow">Whether to expect a reference to the stored target.</param>
    [TestMethod]
    [DataRow(16, "pointer-bank=zero bank=pbr", false, 0x1000, 0x1003u, true)]
    [DataRow(16, "pointer-bank=pbr bank=pbr", false, 0x121000, 0x121003u, true)]
    [DataRow(16, "pointer-bank=zero bank=pbr", false, 0x121000, 0x1003u, false)]
    [DataRow(16, "pointer-bank=zero bank=dbr", false, 0x1000, 0x1003u, false)]
    [DataRow(24, "pointer-bank=zero", false, 0x1000, 0x1003u, false)]
    [DataRow(16, "", true, 0x1000, 0x1003u, true)]
    public void PointerCellsAndTargetsUseSeparateBankSources(int pcBits, string bank, bool vector, int origin, uint pointer, bool follow)
    {
        string vectors = vector ? "vectors 1003" : "";
        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            address-bits 24
            pc-wrap-bits {{pcBits}}
            {{vectors}}
            entry-points 1005
            flow indirect-jump JMP
            [forms]
            Implied ""
            Pointer "({})" fields=word pointer {{bank}}
            [Cpu]
            10 JMP Pointer
            20 NOP Implied
            EA NOP Implied
            """).InstructionSets["Cpu"];

        AnalysisProject project = new([0x10, 0x03, 0x10, 0x05, 0x10, 0x20, 0xEA], origin, set);
        if (vector) { project.EntryPoints.Clear(); }
        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().BeEmpty();
        uint target = (uint)origin + 5;
        if (!vector && pcBits == 16)
        {
            result.References.Should().Contain(new DisassemblyReference((uint)origin, pointer, DisassemblyReferenceKind.IndirectJump));
        }

        if (follow)
        {
            result.References.Should().Contain(new DisassemblyReference(pointer, target, DisassemblyReferenceKind.Vector));
            result.TryGetInstruction(target, out _).Should().BeTrue();
            result.Regions.Should().ContainSingle(region => region.Kind == AnalysisRegionKind.Data)
                .Which.Address.Should().Be(pointer);
        }
        else
        {
            result.References.Should().NotContain(reference => reference.Kind == DisassemblyReferenceKind.Vector);
            result.Regions.Should().NotContain(region => region.Kind == AnalysisRegionKind.Data);
        }
    }

    /// <summary>
    ///  Only an address-bearing operand can supply an indirect jump's pointer cell.
    /// </summary>
    /// <param name="fields">The field kind and its modifiers.</param>
    /// <param name="follow">Whether the encoded byte is a concrete pointer address.</param>
    [TestMethod]
    [DataRow("byte pointer register-relative", false)]
    [DataRow("disp8 pointer", false)]
    [DataRow("byte pointer", true)]
    public void IndirectJumpsOnlyFollowAddressOperands(string fields, bool follow)
    {
        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            flow indirect-jump JMP
            [forms]
            Pointer "({})" fields={{fields}}
            Implied ""
            [Cpu]
            10 JMP Pointer
            20 NOP Implied
            """).InstructionSets["Cpu"];

        DisassemblyResult result = Disassembler.Analyze(new([0x10, 0x42, 0x44, 0x00, 0x20], 0x0040, set));

        result.Instructions.Select(instruction => instruction.Address)
            .Should().Equal(follow ? [0x0040u, 0x0044u] : [0x0040u]);

        if (follow)
        {
            result.References.Should().Contain(reference => reference.Kind == DisassemblyReferenceKind.Vector);
        }
        else
        {
            result.References.Should().BeEmpty();
            result.Regions.Should().NotContain(region => region.Kind == AnalysisRegionKind.Data);
        }
    }

    /// <summary>
    ///  A pointer fetch and its outgoing reference use the same masked bus address.
    /// </summary>
    /// <param name="high">The encoded byte outside the 16-bit bus.</param>
    [TestMethod]
    [DataRow((byte)0x00)]
    [DataRow((byte)0x7F)]
    public void LongPointerSourcesUseTheCpuBusWidth(byte high)
    {
        IsaDescription description = IsaParser.Parse("""
            [isa]
            address-bits 16
            flow indirect-jump JMP
            flow stop STOP
            [forms]
            Pointer "({})" fields=long pointer
            Implied ""
            [Cpu]
            10 JMP Pointer
            20 STOP Implied
            """);

        byte[] image = [0x10, 0x58, 0x34, high, 0, 0, 0, 0, 0x5A, 0x34, 0x20];
        DisassemblyResult result = Disassembler.Analyze(new(image, 0x3450, description.InstructionSets["Cpu"]));
        result.Instructions.Select(instruction => instruction.Address).Should().Equal(0x3450u, 0x345Au);
        result.Instructions[0].Operand.Should().Be(((uint)high << 16) | 0x3458u);
        result.References.Should().Equal(
            new DisassemblyReference(0x3450, 0x3458, DisassemblyReferenceKind.IndirectJump),
            new DisassemblyReference(0x3458, 0x345A, DisassemblyReferenceKind.Vector));

        AssemblyResult assembled = new NativeAssembler(description.InstructionSets)
            .Assemble(new AssemblySource(result.ExportSource()), result.Options);

        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  A memory access can use a displacement without naming a static cell.
    /// </summary>
    /// <param name="field">The kind of memory operand.</param>
    /// <param name="operand">The expected exported operand text.</param>
    /// <param name="isAddress">Whether the operand names the cell directly.</param>
    [TestMethod]
    [DataRow("byte", "At80", true)]
    [DataRow("disp8", "-$80", false)]
    public void MemoryDisplacementsDoNotCreateStaticReferences(string field, string operand, bool isAddress)
    {
        IsaDescription description = IsaParser.Parse($$"""
            [isa]
            [forms]
            Memory "{}" fields={{field}} memory
            [Cpu]
            10 LOAD Memory
            """);

        byte[] image = [0x10, 0x80];
        AnalysisProject project = new(image, 0x1000, description.InstructionSets["Cpu"]);
        project.Symbols.Add(0x0080, "At80");
        DisassemblyResult result = Disassembler.Analyze(project);
        result.References.Should().Equal(isAddress ? [new(0x1000, 0x0080, DisassemblyReferenceKind.Read)] : []);
        string source = result.ExportSource();
        source.Should().Contain($"\n    LOAD {operand}\n");
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  The first field's memory or pointer role does not stand in for a later branch target.
    /// </summary>
    /// <param name="role">The leading operand's role.</param>
    /// <param name="patterns">Whether the opcodes are bit patterns.</param>
    [TestMethod]
    [DataRow("pointer", false)]
    [DataRow("memory", false)]
    [DataRow("pointer", true)]
    [DataRow("memory", true)]
    public void BranchAfterAnAddressFieldKeepsBothReferences(string role, bool patterns)
    {
        string entries = patterns ? "0000_0000_0000_0001 TEST Branch\n0000_0000_0000_0010 STOP Implied"
            : "10 TEST Branch\n20 STOP Implied";

        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            endian big
            flow branch TEST
            flow stop STOP
            [forms]
            Branch "{},{}" fields=byte,rel8 {{role}}
            Implied ""
            [Cpu]
            {{entries}}
            """).InstructionSets["Cpu"];

        byte[] image = patterns ? [0x00, 0x01, 0x42, 0x02, 0x00, 0x02, 0x00, 0x02] : [0x10, 0x42, 0x01, 0x20, 0x20];
        uint fallThrough = patterns ? 0x1004u : 0x1003u;
        uint target = patterns ? 0x1006u : 0x1004u;
        DisassemblyResult result = Disassembler.Analyze(new(image, 0x1000, set));
        result.Instructions.Select(instruction => instruction.Address).Should().Equal(0x1000u, fallThrough, target);
        result.References.Should().Equal(
            new DisassemblyReference(0x1000, 0x0042, DisassemblyReferenceKind.Read),
            new DisassemblyReference(0x1000, target, DisassemblyReferenceKind.Branch));
    }

    /// <summary>
    ///  Analysis distinguishes a pointer fetch in PBR from a direct target and an unknown DBR address.
    /// </summary>
    /// <param name="opcode">The opcode using the encoded word $0004.</param>
    /// <param name="text">The readable instruction with its encoded operand.</param>
    /// <param name="kind">The reference kind, if the bank is known.</param>
    [TestMethod]
    [DataRow((byte)0x10, "JMP ($0004)", DisassemblyReferenceKind.IndirectJump)]
    [DataRow((byte)0x11, "STORE $0004", null)]
    [DataRow((byte)0x12, "NEAR $0004", DisassemblyReferenceKind.Jump)]
    public void BankQualifiedOperandsDoNotGuessAbsoluteReferences(byte opcode, string text, DisassemblyReferenceKind? kind)
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            address-bits 24
            pc-wrap-bits 16
            flow indirect-jump JMP
            flow jump NEAR
            access write STORE
            [forms]
            Pointer "({})" fields=word pointer pointer-bank=pbr bank=pointer
            Store "{}" fields=word memory bank=dbr
            Near "{}" fields=word bank=pbr
            [Cpu]
            10 JMP Pointer
            11 STORE Store
            12 NEAR Near
            """).InstructionSets["Cpu"];

        DisassemblyResult result = Disassembler.Analyze(new([opcode, 0x04, 0x00], 0x560000, set));
        DisassembledInstruction instruction = result.Instructions.Should().ContainSingle().Which;
        instruction.Operand.Should().Be(4u);
        instruction.ToString().Should().Be(text);
        instruction.DirectTarget.Should().Be(kind == DisassemblyReferenceKind.Jump ? 0x560004u : null);
        if (kind is { } reference)
        {
            result.References.Should().Equal(new DisassemblyReference(0x560000, 0x560004, reference));
        }
        else
        {
            result.References.Should().BeEmpty();
        }
    }

    /// <summary>
    ///  Source uses the selected set's width for addresses without changing the image bytes.
    /// </summary>
    /// <param name="cpu">The selected instruction set.</param>
    /// <param name="origin">The expected origin literal.</param>
    /// <param name="external">The expected external address literal.</param>
    [TestMethod]
    [DataRow("Flat", "$1000", "$0080")]
    [DataRow("Wide", "$001000", "$000080")]
    public void ExportUsesSelectedSetAddressWidth(string cpu, string origin, string external)
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            address-bits 16
            address-bits in Wide 24
            flow return RET
            [forms]
            Implied ""
            [Flat]
            20 RET Implied
            [Wide : Flat]
            """).InstructionSets[cpu];

        AnalysisProject project = new([0x20, 0xAE, 0xF5], 0x1000, set);
        project.Symbols.Add(0x80, "External");
        DisassemblyResult result = Disassembler.Analyze(project);

        result.ExportSource().Should().Be(
            $".cpu {cpu}\nExternal = {external}\n.org {origin}\n    RET\n    .byte $AE, $F5\n");
    }

    /// <summary>
    ///  Export uses the bank-qualified target's label only when the original encoding can keep all its bits.
    /// </summary>
    /// <param name="hex">The jump's encoding in wire order, after an immediate load.</param>
    /// <param name="pcBits">The width of the program-bank offset.</param>
    /// <param name="origin">The start of the image.</param>
    /// <param name="target">The decoded external jump target, if the bank is known.</param>
    /// <param name="exported">The exact native instruction or byte directive expected from export.</param>
    [TestMethod]
    [DataRow("5C800000", 16, 0x001000, 0x000080, "FAR l:L_000080")]
    [DataRow("4C8000", 16, 0x121000, 0x120080, "NEAR a:L_120080")]
    [DataRow("4D8000", 16, 0x121000, 0x000080, "ZERO a:L_000080")]
    [DataRow("4C8012", 8, 0x121000, 0x121080, ".byte $4C, $80, $12")]
    [DataRow("4D8012", 8, 0x121000, 0x000080, ".byte $4D, $80, $12")]
    [DataRow("4E80", 16, 0x121000, 0x120080, "SHORTNEAR L_120080")]
    [DataRow("4F80", 16, 0x121000, 0x000080, "SHORTZERO L_000080")]
    [DataRow("5080", 16, 0x121000, null, "SHORTDATA $80")]
    [DataRow("51801234", 8, 0x121000, 0x000080, ".byte $51, $80, $12, $34")]
    public void ExportKeepsBankQualifiedDirectEncodingBytes(string hex, int pcBits, int origin, int? target, string exported)
    {
        IsaDescription description = IsaParser.Parse($$"""
            [isa]
            address-bits 16
            address-bits in Wide 24
            pc-wrap-bits {{pcBits}}
            flow jump FAR NEAR ZERO SHORTNEAR SHORTZERO SHORTDATA LONGZERO
            [forms]
            Immediate "#{}" fields=byte
            Near "{}" fields=word bank=pbr
            Zero "{}" fields=word bank=zero
            Far "{}" fields=long bank=encoded
            ShortNear "{}" fields=byte bank=pbr
            ShortZero "{}" fields=byte bank=zero
            ShortData "{}" fields=byte bank=dbr
            LongZero "{}" fields=long bank=zero
            [Wide]
            A9 LOAD Immediate
            4C NEAR Near
            4D ZERO Zero
            4E SHORTNEAR ShortNear
            4F SHORTZERO ShortZero
            50 SHORTDATA ShortData
            51 LONGZERO LongZero
            5C FAR Far
            """);

        byte[] image = Convert.FromHexString("A980" + hex);
        AnalysisProject project = new(image, origin, description.InstructionSets["Wide"]);
        DisassemblyResult result = Disassembler.Analyze(project);
        result.Instructions[1].DirectTarget.Should().Be((uint?)target);
        string source = result.ExportSource();
        string equate = target is { } address ? $"L_{address:X6} = ${address:X6}\n" : "";
        source.Should().Be($".cpu Wide\n{equate}.org ${origin:X6}\n    LOAD #$80\n    {exported}\n");

        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  An encoded address supplies the bank only when it carries the full bus address.
    /// </summary>
    /// <param name="field">The absolute operand's field kind.</param>
    /// <param name="bits">The address bus width.</param>
    /// <param name="origin">The start of the image.</param>
    /// <param name="hex">The jump and the bytes it can reach.</param>
    /// <param name="known">Whether the operand carries the full address.</param>
    [TestMethod]
    [DataRow("byte", 8, 0x0010, "1014202020", true)]
    [DataRow("word", 16, 0x1200, "100512202020", true)]
    [DataRow("word", 24, 0x1200, "100512202020", false)]
    public void EncodedTargetsRequireFullBusWidth(string field, int bits, int origin, string hex, bool known)
    {
        IsaDescription description = IsaParser.Parse($$"""
            [isa]
            address-bits {{bits}}
            pc-wrap-bits 8
            flow jump JMP
            [forms]
            Target "{}" fields={{field}} bank=encoded
            Implied ""
            [Cpu]
            10 JMP Target
            20 NOP Implied
            """);

        byte[] image = Convert.FromHexString(hex);
        uint start = (uint)origin;
        uint target = start + (uint)(image.Length - 1);
        DisassemblyResult result = Disassembler.Analyze(new(image, origin, description.InstructionSets["Cpu"]));
        result.Instructions[0].DirectTarget.Should().Be(known ? target : null);
        result.Instructions.Select(instruction => instruction.Address).Should().Equal(known ? [start, target] : [start]);
        result.References.Should().Equal(known ? [new(start, target, DisassemblyReferenceKind.Jump)] : []);
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets)
            .Assemble(new AssemblySource(result.ExportSource()), result.Options);

        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  A plain relative field can decode exactly even when the native 16-bit relative encoder cannot reproduce it.
    /// </summary>
    /// <param name="field">The relative field's kind.</param>
    /// <param name="hex">The encoded branch in wire order.</param>
    /// <param name="pcBits">The width of sequential address arithmetic on the 24-bit bus.</param>
    /// <param name="origin">The start of the image.</param>
    /// <param name="target">The decoded address of the branch target.</param>
    [TestMethod]
    [DataRow("rel8", "10FE", 16, 0x121000, 0x121000)]
    [DataRow("rel16", "10FDFF", 16, 0x121000, 0x121000)]
    [DataRow("rel16", "10FDFF", 24, 0x121000, 0x121000)]
    [DataRow("rel8", "10FE", 24, 0x001000, 0x001000)]
    [DataRow("rel8", "1001", 8, 0x0010FE, 0x001001)]
    public void ExportPreservesRelativeBytesOutsideNativeGeometry(string field, string hex, int pcBits, int origin, int target)
    {
        IsaDescription description = IsaParser.Parse($$"""
            [isa]
            address-bits 16
            address-bits in Wide 24
            pc-wrap-bits {{pcBits}}
            flow jump BRA
            [forms]
            Relative "{}" fields={{field}}
            [Wide]
            10 BRA Relative
            """);

        byte[] image = Convert.FromHexString(hex);
        DisassemblyResult result = Disassembler.Analyze(new(image, origin, description.InstructionSets["Wide"]));
        result.Instructions.Should().ContainSingle().Which.DirectTarget.Should().Be((uint)target);
        result.Symbols[(uint)target].Should().Be($"L_{target:X6}");
        string source = result.ExportSource();
        string data = string.Join(", ", image.Select(value => $"${value:X2}"));
        source.Should().Contain($"\n    .byte {data}\n");

        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  The native relative emitter must not turn a low target into a branch in another bank.
    /// </summary>
    /// <param name="bits">The selected set's flat address width.</param>
    /// <param name="origin">The start address of the branch.</param>
    [TestMethod]
    [DataRow(16, 0xFFFE)]
    [DataRow(24, 0x010000)]
    public void NativePlainRelativeAssemblyRequiresFlat16BitGeometry(int bits, int origin)
    {
        IsaDescription description = IsaParser.Parse($$"""
            [isa]
            address-bits 16
            address-bits in Cpu {{bits}}
            flow jump BRA
            [forms]
            Relative "{}" fields=rel8
            [Cpu]
            10 BRA Relative
            """);

        DisassemblyResult analysis = Disassembler.Analyze(new([0x10, 0x04], origin, description.InstructionSets["Cpu"]));
        AssemblySource source = new($".cpu Cpu\n.org ${origin:X}\nBRA $000004\n");
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(source, analysis.Options);
        if (bits == 16)
        {
            assembled.Diagnostics.Should().BeEmpty();
            assembled.Sections[0].Bytes.ToArray().Should().Equal(0x10, 0x04);
        }
        else
        {
            assembled.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("cannot be assembled");
        }
    }

    /// <summary>
    ///  Native export preserves bytes when matching the emitted operand would select another form.
    /// </summary>
    /// <param name="bankedPattern">The competing bank-qualified form's syntax.</param>
    /// <param name="flatPattern">The decoded fixed form's syntax.</param>
    /// <param name="cpu">The set whose encodings are available to the assembler.</param>
    /// <param name="line">The expected native text or raw bytes.</param>
    [TestMethod]
    [DataRow("{}", "{}", "Mixed", ".byte $20, $34, $12")]
    [DataRow("{}", "{}", "Plain", "LOAD D_1234")]
    [DataRow("{}", "({})", "Plain", ".byte $20, $34, $12")]
    [DataRow("#{}", "({})", "Plain", "LOAD (D_1234)")]
    [DataRow("({})", "{}", "Mixed", "LOAD D_1234")]
    public void ExportChecksWhichFormNativeSyntaxSelects(string bankedPattern, string flatPattern, string cpu, string line)
    {
        IsaDescription description = IsaParser.Parse($$"""
            [isa]
            [forms]
            Banked "{{bankedPattern}}" fields=long memory bank=encoded
            Flat "{{flatPattern}}" fields=word memory
            [Mixed]
            10 LOAD Banked
            20 LOAD Flat
            [Plain]
            20 LOAD Flat
            """);

        byte[] image = [0x20, 0x34, 0x12];
        DisassemblyResult result = Disassembler.Analyze(new(image, 0x1000, description.InstructionSets[cpu]));
        string source = result.ExportSource();
        source.Should().Contain($"\n    {line}\n");
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  Exported width selection uses the actual scalar layout expression, not a decoded field's stored bits.
    /// </summary>
    /// <param name="pattern">The syntax of both widths.</param>
    /// <param name="field">The first field's narrow representation.</param>
    /// <param name="hex">The narrow instruction's bytes.</param>
    /// <param name="cpu">The instruction set, with or without a wide encoding.</param>
    /// <param name="line">The expected native text or raw bytes.</param>
    [TestMethod]
    [DataRow("{},{}", "disp8", "207F55", "Both", "OP +$7F,$55")]
    [DataRow("{},{}", "disp8", "208055", "Both", ".byte $20, $80, $55")]
    [DataRow("{},{}", "disp8", "208055", "NarrowOnly", "OP -$80,$55")]
    [DataRow("{},{}", "byte", "203455", "NarrowOnly", "OP $34,$55")]
    [DataRow("{}", "byte", "203455", "Both", ".byte $20, $34, $55")]
    [DataRow("{}", "byte", "203455", "NarrowOnly", ".byte $20, $34, $55")]
    public void ExportUsesLayoutExpressionForWidthSelection(string pattern, string field, string hex, string cpu, string line)
    {
        IsaDescription description = IsaParser.Parse($$"""
            [isa]
            [forms]
            Wide "{{pattern}}" fields=word,byte
            Narrow "{{pattern}}" fields={{field}},byte narrow-of=Wide
            [Both]
            10 OP Wide
            20 OP Narrow
            [NarrowOnly]
            20 OP Narrow
            """);

        byte[] image = Convert.FromHexString(hex);
        DisassemblyResult result = Disassembler.Analyze(new(image, 0x1000, description.InstructionSets[cpu]));
        string source = result.ExportSource();
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
        source.Should().Contain($"\n    {line}\n");
    }

    /// <summary>
    ///  A forward label must not force a wider encoding before the assembler can resolve it.
    /// </summary>
    /// <param name="qualification">The wide form's optional bank qualifier.</param>
    /// <param name="cpu">The set whose widths are available.</param>
    /// <param name="origin">The image's start address.</param>
    /// <param name="forward">Whether the load precedes its target.</param>
    /// <param name="operand">The expected symbolic operand.</param>
    [TestMethod]
    [DataRow("bank=dbr", "Both", 0x10, true, "z:D_0012")]
    [DataRow("bank=dbr", "NearOnly", 0x10, true, "D_0012")]
    [DataRow("bank=dbr", "Both", 0x10, false, "D_0010")]
    [DataRow("", "Both", 0xFD, true, "z:D_00FF")]
    public void ExportPreservesWidthBeforeForwardLabelsResolve(string qualification, string cpu, int origin, bool forward, string operand)
    {
        IsaDescription description = IsaParser.Parse($$"""
            [isa]
            [forms]
            Wide "{}" fields=word memory {{qualification}}
            Near "{}" fields=byte memory narrow-of=Wide
            Implied ""
            [Both]
            10 LOAD Wide
            20 LOAD Near
            30 NOP Implied
            [NearOnly]
            20 LOAD Near
            30 NOP Implied
            """);

        byte[] image = forward ? [0x20, (byte)(origin + 2), 0x30] : [0x30, 0x20, (byte)origin];
        DisassemblyResult result = Disassembler.Analyze(new(image, origin, description.InstructionSets[cpu]));
        string source = result.ExportSource();
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
        source.Should().Contain($"\n    LOAD {operand}\n");
    }

    /// <summary>
    ///  Export uses fixed-width C1 encodings but leaves unknown mode widths as data.
    /// </summary>
    /// <param name="form">The operand syntax and field layout.</param>
    /// <param name="operandHex">The raw operand bytes.</param>
    /// <param name="decoded">The decoded instruction text, or null when mode state is required.</param>
    /// <param name="exported">The expected exported instruction or byte directive.</param>
    [TestMethod]
    [DataRow("\"{}\" fields=long memory bank=encoded", "563400", "LOAD $003456", "LOAD l:D_003456")]
    [DataRow("\"{}\" fields=word memory bank=dbr", "5634", "LOAD $3456", "LOAD a:$3456")]
    [DataRow("\"#{}\" fields=long", "563412", "LOAD #$123456", "LOAD #$123456")]
    [DataRow("\"{}\" fields=signature", "9A", "LOAD $9A", "LOAD $9A")]
    [DataRow("\"{},{}\" fields=byte,byte reverse-fields", "1234", "LOAD $34,$12", "LOAD $34,$12")]
    [DataRow("\"#{}\" fields=m", "56", null, ".byte $AF, $56")]
    public void ExportUsesExactFixedWidthBankedAssemblyForms(string form, string operandHex, string? decoded, string exported)
    {
        IsaDescription description = IsaParser.Parse($$"""
            [isa]
            address-bits 24
            pc-wrap-bits 16
            [forms]
            Operand {{form}}
            [Cpu]
            AF LOAD Operand
            """);

        byte[] image = Convert.FromHexString("AF" + operandHex);
        DisassemblyResult result = Disassembler.Analyze(new(image, 0x1000, description.InstructionSets["Cpu"]));
        if (decoded is null)
        {
            result.Instructions.Should().BeEmpty();
        }
        else
        {
            result.Instructions.Should().ContainSingle().Which.ToString().Should().Be(decoded);
        }

        string source = result.ExportSource();
        source.Should().Contain($"\n    {exported}\n");
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);

        if (decoded is null)
        {
            string native = source.Replace(exported, "LOAD #$56", StringComparison.Ordinal);
            AssemblyResult nativeAssembly = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(native), result.Options);
            nativeAssembly.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("M/X CPU mode");
        }
    }

    /// <summary>
    ///  Banked export cannot spell a distinct byte opcode with a suffix the assembler treats as a width.
    /// </summary>
    [TestMethod]
    public void BankedExportPreservesOpcodesCollidingWithNativeWidthSuffixes()
    {
        IsaDescription description = IsaParser.Parse("""
            [isa]
            address-bits 24
            pc-wrap-bits 16
            [forms]
            Cell "{}" fields=word memory bank=pbr
            [Cpu]
            10 LOAD.W Cell
            11 LOAD Cell
            """);

        byte[] image = [0x10, 0x34, 0x12, 0x11, 0x34, 0x12];
        DisassemblyResult result = Disassembler.Analyze(new(image, 0x121000, description.InstructionSets["Cpu"]));

        result.Instructions.Select(instruction => instruction.Mnemonic).Should().Equal("LOAD.W", "LOAD");
        string source = result.ExportSource();
        source.Should().Contain("\n    .byte $10, $34, $12\n").And.NotContain("    LOAD.W ");
        source.Should().Contain("\n    LOAD a:D_121234\n");
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  A byte-sized PBR target must name the current bank and fit before narrowing; a following byte is data.
    /// </summary>
    /// <param name="operand">The native operand text.</param>
    /// <param name="expected">The expected encoding or diagnostic.</param>
    /// <param name="rejects">Whether the operand must be rejected.</param>
    [TestMethod]
    [DataRow("$04", "1004", false)]
    [DataRow("$120004", "1004", false)]
    [DataRow("$000004", "outside the current PBR bank", true)]
    [DataRow("$120104", "outside the byte range", true)]
    [DataRow("$120004,$000055", "115504", false)]
    public void BankedByteTargetKeepsTheProgramBank(string operand, string expected, bool rejects)
    {
        IsaDescription description = IsaParser.Parse("""
            [isa]
            address-bits 24
            pc-wrap-bits 16
            flow jump JMP
            [forms]
            WithValue "{},{}" fields=byte,byte bank=pbr reverse-fields
            Near "{}" fields=byte bank=pbr
            [Cpu]
            10 JMP Near
            11 JMP WithValue
            """);

        AssemblyResult result = new NativeAssembler(description.InstructionSets).Assemble(
            new AssemblySource($"JMP {operand}"), new("Cpu", 0x120000, rejects ? 3 : expected.Length / 2));

        if (rejects)
        {
            result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain(expected);
        }
        else
        {
            result.Diagnostics.Should().BeEmpty();
            result.Sections[0].Bytes.ToArray().Should().Equal(Convert.FromHexString(expected));
        }
    }

    /// <summary>
    ///  Narrowing a banked address depends on the address field, not the following value byte.
    /// </summary>
    /// <param name="operand">The source address and value.</param>
    /// <param name="hex">The expected encoding.</param>
    [TestMethod]
    [DataRow("$34,$55", "203455")]
    [DataRow("$1234,$55", "10341255")]
    public void BankedWidthSelectionFitsOnlyTheAddressField(string operand, string hex)
    {
        IsaDescription description = IsaParser.Parse("""
            [isa]
            address-bits 24
            pc-wrap-bits 16
            [forms]
            Wide "{},{}" fields=word,byte bank=dbr
            Narrow "{},{}" fields=byte,byte bank=dbr narrow-of=Wide
            [Cpu]
            10 OP Wide
            20 OP Narrow
            """);

        AssemblyResult result = new NativeAssembler(description.InstructionSets).Assemble(
            new AssemblySource($"OP {operand}"), new("Cpu", 0x120000, hex.Length / 2));

        result.Diagnostics.Should().BeEmpty();
        result.Sections[0].Bytes.ToArray().Should().Equal(Convert.FromHexString(hex));
    }

    /// <summary>
    ///  An opcode pattern can decode a plain field that its native emitter cannot assemble.
    /// </summary>
    /// <param name="fields">The form's field and optional role.</param>
    /// <param name="hex">The complete instruction as encoded.</param>
    /// <param name="target">The direct target, or -1 when the field does not name one.</param>
    /// <param name="raw">Whether export must preserve the instruction as bytes.</param>
    [TestMethod]
    [DataRow("rel8", "0001FD", 0x1000, true)]
    [DataRow("byte", "000156", -1, true)]
    [DataRow("word memory", "00011234", 0x1234, false)]
    public void PatternExportUsesOnlyEmittableFields(string fields, string hex, int target, bool raw)
    {
        IsaDescription description = IsaParser.Parse($$"""
            [isa]
            endian big
            flow jump BRA
            [forms]
            Relative "{}" fields={{fields}}
            [Cpu]
            0000_0000_0000_0001 BRA Relative
            """);

        byte[] image = Convert.FromHexString(hex);
        DisassemblyResult result = Disassembler.Analyze(new(image, 0x1000, description.InstructionSets["Cpu"]));
        result.Instructions.Should().ContainSingle().Which.DirectTarget.Should().Be(target < 0 ? null : (uint)target);
        string source = result.ExportSource();
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);

        string data = string.Join(", ", image.Select(value => $"${value:X2}"));
        source.Should().Contain(raw ? $"\n    .byte {data}\n" : "\n    BRA L_1234\n");
    }

    /// <summary>
    ///  A plain PC-relative operand gives one reference of the appropriate kind in both opcode layouts.
    /// </summary>
    /// <param name="opcode">The byte or bit-pattern opcode.</param>
    /// <param name="hex">The complete instruction in wire order.</param>
    /// <param name="target">The address of the referenced cell.</param>
    /// <param name="jump">Whether the operand is itself a direct jump target.</param>
    [TestMethod]
    [DataRow("0A", "0A05", 0x121007, false)]
    [DataRow("0000_0000_0000_1010", "000A05", 0x121008, false)]
    [DataRow("0A", "0A05", 0x121007, true)]
    [DataRow("0000_0000_0000_1010", "000A05", 0x121008, true)]
    public void PlainRelativeOperandKeepsItsBankAndReferenceKind(string opcode, string hex, int target, bool jump)
    {
        string flow = jump ? "flow jump LOAD" : "";
        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            endian big
            address-bits 24
            pc-wrap-bits 16
            {{flow}}
            [forms]
            Relative "{}" fields=rel8 memory bank=pbr
            [Cpu]
            {{opcode}} LOAD Relative
            """).InstructionSets["Cpu"];

        DisassemblyResult result = Disassembler.Analyze(new(Convert.FromHexString(hex), 0x121000, set));
        result.Instructions.Should().ContainSingle().Which.DirectTarget.Should().Be(jump ? (uint)target : null);
        DisassemblyReferenceKind kind = jump ? DisassemblyReferenceKind.Jump : DisassemblyReferenceKind.Read;
        result.References.Should().Equal(new DisassemblyReference(0x121000, (uint)target, kind));
    }

    /// <summary>
    ///  A codec operand keeps its data or pointer-fetch reference when a separate branch uses the same address.
    /// </summary>
    /// <param name="address">The low byte of the separate reference address.</param>
    /// <param name="role">The role of the leading codec operand.</param>
    /// <param name="kind">The kind of reference to that operand.</param>
    [TestMethod]
    [DataRow((byte)0x07, "", DisassemblyReferenceKind.Write)]
    [DataRow((byte)0x09, "", DisassemblyReferenceKind.Write)]
    [DataRow((byte)0x07, "pointer", DisassemblyReferenceKind.Read)]
    public void ExtensionReferenceAndBranchCanNameTheSameAddress(byte address, string role, DisassemblyReferenceKind kind)
    {
        InstructionSet set = IsaParser.Parse(
            $$"""
            [isa]
            endian big
            address-bits 24
            flow branch TEST
            access write TEST
            [forms]
            Mixed "{},{}" fields=ext,rel8 {{role}}
            [Cpu]
            0100_1110_11mmmmmm TEST Mixed $1=m:all.w
            """,
            extensions: _ => M68000ExtensionCodec.Instance).InstructionSets["Cpu"];

        DisassemblyResult result = Disassembler.Analyze(new([0x4E, 0xF8, 0x10, address, 0x02], 0x1000, set));
        result.References.Should().BeEquivalentTo(
        [
            new DisassemblyReference(0x1000, 0x1007, DisassemblyReferenceKind.Branch),
            new DisassemblyReference(0x1000, 0x1000u + address, kind)
        ]);
    }

    /// <summary>
    ///  A leading codec operand marked as a pointer describes a fetch, never the direct destination.
    /// </summary>
    /// <param name="flow">The transfer's declared flow kind.</param>
    /// <param name="kind">How analysis reports the pointer fetch.</param>
    [TestMethod]
    [DataRow("jump", DisassemblyReferenceKind.Read)]
    [DataRow("indirect-jump", DisassemblyReferenceKind.IndirectJump)]
    public void ExtensionPointersDoNotBecomeDirectTargets(string flow, DisassemblyReferenceKind kind)
    {
        InstructionSet set = IsaParser.Parse(
            $$"""
            [isa]
            endian big
            address-bits 24
            flow {{flow}} TEST
            access write TEST
            [forms]
            Pointer "{}" fields=ext pointer
            [Cpu]
            0100_1110_11mmmmmm TEST Pointer $1=m:all.w
            """,
            extensions: _ => M68000ExtensionCodec.Instance).InstructionSets["Cpu"];

        DisassemblyResult result = Disassembler.Analyze(new([0x4E, 0xF8, 0x10, 0x07], 0x1000, set));
        result.Instructions.Should().ContainSingle().Which.DirectTarget.Should().BeNull();
        result.References.Should().Equal(new DisassemblyReference(0x1000, 0x1007, kind));
    }

    /// <summary>
    ///  Flow promotion and pointer traversal agree on whether a postbyte names a cell or a destination.
    /// </summary>
    /// <param name="role">The operand's explicit role, if any.</param>
    /// <param name="hex">The jump, its pointer bytes, and its destination.</param>
    /// <param name="pointer">Whether the operand names a pointer cell.</param>
    [TestMethod]
    [DataRow("pointer", "6E8C010010070020", true)]
    [DataRow("", "6E9F100410070020", true)]
    [DataRow("", "6E8C010010070020", false)]
    public void ExplicitPostbytePointersKeepIndirectFlow(string role, string hex, bool pointer)
    {
        InstructionSet set = IsaParser.Parse(
            $$"""
            [isa]
            endian big
            flow indirect-jump FETCH
            flow stop STOP
            [forms]
            Indexed "{}" fields=indexed {{role}}
            Implied ""
            [Cpu]
            6E FETCH Indexed
            20 STOP Implied
            """,
            _ => Retrocore.Cpu.M6809.M6809PostbyteCodec.Instance).InstructionSets["Cpu"];

        byte[] image = Convert.FromHexString(hex);
        Disassembler.TryDecode(image, 0x1000, set, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.Flow.Should().Be(pointer ? DisassemblyFlow.IndirectJump : DisassemblyFlow.Jump);
        instruction.DirectTarget.Should().Be(pointer ? null : 0x1004u);
        if (pointer)
        {
            DisassemblyResult result = Disassembler.Analyze(new(image, 0x1000, set));
            result.Instructions.Select(decoded => decoded.Address).Should().Equal(0x1000u, 0x1007u);
            result.References.Should().Contain(new DisassemblyReference(0x1000, 0x1004, DisassemblyReferenceKind.IndirectJump));
        }
    }

    /// <summary>
    ///  An unavailable extension codec does not shadow a fixed form or crash layout and export.
    /// </summary>
    /// <param name="hasCodec">Whether the competing extension form is available.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void PatternExportMatchesOnlyAvailableExtensionForms(bool hasCodec)
    {
        IsaDescription description = IsaParser.Parse(
            """
            [isa]
            address-bits 24
            endian big
            [forms]
            Ext "{}" fields=ext
            Word "{}" fields=word memory
            [Cpu]
            0110_0000_dddddddd OP Ext $1=d:branch
            0000_0000_0000_0001 OP Word
            0110_0001_dddddddd EXT Ext $1=d:branch
            """,
            extensions: hasCodec ? _ => M68000ExtensionCodec.Instance : null);

        byte[] image = [0x00, 0x01, 0x12, 0x34];
        DisassemblyResult result = Disassembler.Analyze(new(image, 0x1000, description.InstructionSets["Cpu"]));
        string source = result.ExportSource();
        NativeAssembler assembler = new(description.InstructionSets);
        AssemblyResult assembled = assembler.Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
        source.Should().Contain(hasCodec ? "\n    .byte $00, $01, $12, $34\n" : "\n    OP $1234\n");

        if (!hasCodec)
        {
            AssemblyResult missing = assembler.Assemble(new AssemblySource(".cpu Cpu\nEXT $1234\n"), result.Options);
            missing.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("codec");
        }
    }

    /// <summary>
    ///  Pattern operand normalization must not rebind an exported target to a different equate. Only a CPU with an A7
    ///  register reads SP as A7; elsewhere a symbol of that name is like any other.
    /// </summary>
    /// <param name="name">The original target's symbol.</param>
    /// <param name="operand">The exact exported operand.</param>
    /// <param name="hasCodec">Whether the CPU has the 68000's codec, and so its registers.</param>
    [TestMethod]
    [DataRow("SP", "$1234", true)]
    [DataRow("SPARE", "SPARE", true)]
    [DataRow("SP", "SP", false)]
    [DataRow("SPARE", "SPARE", false)]
    public void PatternExportDoesNotRebindNormalizedSymbols(string name, string operand, bool hasCodec)
    {
        IsaDescription description = IsaParser.Parse("""
            [isa]
            address-bits 24
            endian big
            flow jump OP
            [forms]
            Word "{}" fields=word memory
            [Cpu]
            0000_0000_0000_0001 OP Word
            """,
            extensions: hasCodec ? _ => M68000ExtensionCodec.Instance : null);

        byte[] image = [0x00, 0x01, 0x12, 0x34];
        AnalysisProject project = new(image, 0x1000, description.InstructionSets["Cpu"]);
        project.Symbols.Add(0x1234, name);
        project.Symbols.Add(0x1236, "A7");
        DisassemblyResult result = Disassembler.Analyze(project);
        string source = result.ExportSource();
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
        source.Should().Contain($"\n    OP {operand}\n");
    }

    /// <summary>
    ///  The MC6809's fixed postbyte pointer is not a data-bank-qualified address.
    /// </summary>
    [TestMethod]
    public void SelectedPostbyteFormsCannotQualifyThePointerBank()
    {
        const string Text = """
            [isa]
            endian big
            address-bits 16
            flow indirect-jump JMP
            flow call CALL
            [forms]
            Indexed "{}" fields=indexed memory indexed
            Banked "{}" fields=indexed pointer pointer-bank=dbr
            Near "{}" fields=word bank=pbr
            [Cpu]
            6E JMP Indexed
            20 CALL Near
            """;

        static IsaDescription Parse(string text) => IsaParser.Parse(text, _ => Retrocore.Cpu.M6809.M6809PostbyteCodec.Instance);

        InstructionSet set = Parse(Text).InstructionSets["Cpu"];
        DisassemblyResult result = Disassembler.Analyze(new([0x6E, 0x9F, 0x12, 0x34], 0x1000, set));
        result.References.Should().Equal(new DisassemblyReference(0x1000, 0x1234, DisassemblyReferenceKind.IndirectJump));
        Disassembler.TryDecode([0x20, 0x12, 0x34], 0x1000, set, out DisassembledInstruction call).Should().BeTrue();
        call.DirectTarget.Should().Be(0x001234u);

        Action qualified = () => Parse(Text.Replace("6E JMP Indexed", "6E JMP Banked", StringComparison.Ordinal));
        qualified.Should().Throw<FormatException>().WithMessage("*'Cpu'*bank-qualified form 'Banked'*codec*");
    }

    /// <summary>
    ///  An unqualified extension-word branch still exports natively; a bank qualifier cannot override its codec.
    /// </summary>
    [TestMethod]
    public void SelectedExtensionFormsCannotQualifyTheBank()
    {
        const string Text = """
            [isa]
            endian big
            address-bits 24
            flow jump BRA
            [forms]
            Branch "{}" fields=ext
            Banked "{}" fields=ext bank=dbr
            [Cpu]
            0110_0000_dddddddd BRA Branch $1=d:branch
            """;

        static IsaDescription Parse(string text) => IsaParser.Parse(text, extensions: _ => M68000ExtensionCodec.Instance);

        IsaDescription description = Parse(Text);
        byte[] image = [0x60, 0xFE];
        DisassemblyResult result = Disassembler.Analyze(new(image, 0x121000, description.InstructionSets["Cpu"]));
        result.Instructions.Should().ContainSingle().Which.DirectTarget.Should().Be(0x121000u);
        string source = result.ExportSource();
        source.Should().Contain("\n    BRA L_121000\n");
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets).Assemble(new AssemblySource(source), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);

        Action qualified = () => Parse(Text.Replace("BRA Branch", "BRA Banked", StringComparison.Ordinal));
        qualified.Should().Throw<FormatException>().WithMessage("*'Cpu'*bank-qualified form 'Banked'*codec*");
    }

    /// <summary>
    ///  A codec computes its own targets across the whole bus, so its set cannot wrap the PC more narrowly.
    /// </summary>
    /// <param name="postbyte">Whether the codec is a postbyte codec rather than an extension-word codec.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void CodecBackedSetsRejectANarrowerPcWrap(bool postbyte)
    {
        string text = postbyte
            ? """
                [isa]
                address-bits 16
                pc-wrap-bits 8
                flow jump JMP
                [forms]
                Indexed "{}" fields=indexed
                [Cpu]
                6E JMP Indexed
                """
            : """
                [isa]
                endian big
                address-bits 24
                pc-wrap-bits 16
                [forms]
                Branch "{}" fields=ext
                [Cpu]
                0110_0000_dddddddd BRA Branch $1=d:branch
                """;

        Action parse = () => IsaParser.Parse(
            text,
            postbyte ? _ => Retrocore.Cpu.M6809.M6809PostbyteCodec.Instance : null,
            postbyte ? null : _ => PatternTestCodec.Instance);

        parse.Should().Throw<FormatException>().WithMessage($"Line {(postbyte ? 3 : 4)}:*codec*'Cpu'*");
    }

    /// <summary>
    ///  A set using a native codec needs both its family width and the codec's required width.
    /// </summary>
    /// <param name="postbyte">Whether the set uses the MC6809 rather than the 68000 codec.</param>
    /// <param name="familyBits">The width declared by the family.</param>
    /// <param name="bits">The selected set width.</param>
    /// <param name="supported">Whether the widths agree with the codec's geometry.</param>
    [TestMethod]
    [DataRow(true, 16, 8, false)]
    [DataRow(true, 16, 16, true)]
    [DataRow(true, 16, 24, false)]
    [DataRow(true, 24, 24, false)]
    [DataRow(false, 24, 16, false)]
    [DataRow(false, 24, 24, true)]
    [DataRow(false, 24, 32, false)]
    [DataRow(false, 16, 16, false)]
    public void CodecBackedSetsKeepTheirAddressWidth(bool postbyte, int familyBits, int bits, bool supported)
    {
        string text = postbyte
            ? $$"""
                [isa]
                endian big
                address-bits {{familyBits}}
                address-bits in Cpu {{bits}}
                [forms]
                Indexed "{}" fields=indexed
                [Cpu]
                6E JMP Indexed
                """
            : $$"""
                [isa]
                endian big
                address-bits {{familyBits}}
                address-bits in Cpu {{bits}}
                [forms]
                Branch "{}" fields=ext
                [Cpu]
                0110_0000_dddddddd BRA Branch $1=d:branch
                """;

        IsaDescription Parse() => IsaParser.Parse(
            text,
            postbyte ? _ => Retrocore.Cpu.M6809.M6809PostbyteCodec.Instance : null,
            postbyte ? null : _ => M68000ExtensionCodec.Instance);

        if (supported)
        {
            Parse().InstructionSets["Cpu"].AddressBits.Should().Be(bits);
        }
        else
        {
            Action parse = () => Parse();
            parse.Should().Throw<FormatException>().WithMessage("*'Cpu'*address-bits*codec*");
        }
    }

    /// <summary>
    ///  Either mode-controlled field resolves only when its width is unambiguous, including after a prefix.
    /// </summary>
    [TestMethod]
    public void ModeDependentOperandsDoNotGuessWidths()
    {
        InstructionSet set = IsaParser.Parse(ModeIsa).InstructionSets["Cpu"];
        byte[] accumulator = [0x10, 0x12, 0x34];
        byte[] index = [0xCB, 0x11, 0x12, 0x34];
        set.FirstByteMap[0x10].Should().Be(InstructionSet.NoSingleByteOpcode);
        set.TryDecode(accumulator, out int unknown, out int unknownSize).Should().BeFalse();
        (unknown, unknownSize).Should().Be((-1, 0));
        Disassembler.TryDecode(accumulator, 0, set, out _).Should().BeFalse();
        Disassembler.TryDecode(accumulator, 0, set, new(E: null, M: false, X: null), out _).Should().BeFalse();
        Disassembler.TryDecode(index, 0, set, new(E: false, M: true, X: null), out _).Should().BeFalse();

        Check(accumulator, new(E: false, M: false, X: true), 3, "LOAD #$1234");
        Check(accumulator, new(E: true, M: false, X: false), 2, "LOAD #$12");
        Check(index, new(E: null, M: null, X: true), 3, "LOAD #$12");
        Check(index, new(E: false, M: true, X: false), 4, "LOAD #$1234");

        void Check(byte[] bytes, IsaDecodeState state, int length, string text)
        {
            set.TryDecode(bytes, state, out int encoding, out int size).Should().BeTrue();
            size.Should().Be(length);
            set.Size(encoding, state).Should().Be(length);
            set.Size(encoding, state: default).Should().BeNull();
            Action stateless = () => set.Size(encoding);
            stateless.Should().Throw<InvalidOperationException>();
            Disassembler.TryDecode(bytes, 0, set, state, out DisassembledInstruction instruction).Should().BeTrue();
            instruction.Size.Should().Be(length);
            instruction.ToString().Should().Be(text);
            Disassembler.TryDecode(bytes.AsSpan(0, length - 1), 0, set, state, out _).Should().BeFalse();
        }
    }

    /// <summary>
    ///  A stream knows its exact progress at a mode-dependent instruction or a truncated operand.
    /// </summary>
    [TestMethod]
    public void ModeDependentStreamStopsWithoutConsumingAnIncompleteInstruction()
    {
        InstructionSet set = IsaParser.Parse(ModeIsa).InstructionSets["Cpu"];
        DisassembledInstruction[] instructions = new DisassembledInstruction[3];
        byte[] bytes = [0x20, 0x10, 0x12, 0x34, 0x20];
        IsaDecodeState wide = new(E: false, M: false, X: null);

        Disassembler.Decode(bytes, 0x1000, set, instructions, out int read, out int written)
            .Should().Be(OperationStatus.NeedMoreData);

        (read, written).Should().Be((1, 1));
        Disassembler.Decode(bytes.AsSpan(0, 3), 0x1000, set, wide, instructions, out read, out written)
            .Should().Be(OperationStatus.NeedMoreData);

        (read, written).Should().Be((1, 1));
        Disassembler.Decode(bytes, 0x1000, set, wide, instructions, out read, out written)
            .Should().Be(OperationStatus.Done);

        (read, written).Should().Be((5, 3));
        instructions[1].ToString().Should().Be("LOAD #$1234");
        instructions[2].Address.Should().Be(0x1004u);
    }

    /// <summary>
    ///  Analysis preserves the undecoded tail without confusing unknown mode with a missing operand byte.
    /// </summary>
    /// <param name="hex">The complete or truncated instruction bytes.</param>
    /// <param name="code">The expected diagnostic.</param>
    [TestMethod]
    [DataRow("10", "RCDIS006")]
    [DataRow("1012", "RCDIS012")]
    [DataRow("CB111234", "RCDIS012")]
    public void AnalysisDistinguishesUnavailableModeFromTruncation(string hex, string code)
    {
        IsaDescription description = IsaParser.Parse(ModeIsa);
        byte[] image = Convert.FromHexString(hex);
        DisassemblyResult result = Disassembler.Analyze(new(image, 0x1000, description.InstructionSets["Cpu"]));
        result.Success.Should().BeTrue();
        result.Diagnostics.Should().ContainSingle().Which.Code.Should().Be(code);
        result.Instructions.Should().BeEmpty();
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets)
            .Assemble(new AssemblySource(result.ExportSource()), result.Options);

        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  An ISA with mode-dependent widths can use hints without declaring an emulation register.
    /// </summary>
    [TestMethod]
    public void AnalysisAcceptsModesWithoutEmulationRegisterMetadata()
    {
        IsaDescription description = IsaParser.Parse(ModeIsa);
        byte[] image = [0x10, 0x12, 0x34, 0x20];
        AnalysisProject project = new(image, 0x1000, description.InstructionSets["Cpu"]);
        project.DecodeModes[0x1000] = new(E: false, M: false, X: null);

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().BeEmpty();
        result.Instructions.Select(instruction => instruction.Address).Should().Equal(0x1000u, 0x1003u);
        AssemblyResult assembled = new NativeAssembler(description.InstructionSets)
            .Assemble(new AssemblySource(result.ExportSource()), result.Options);

        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  A relative target wraps at the set's address width, and is formatted with as many digits as an address.
    /// </summary>
    [TestMethod]
    public void RelativeTargetsWrapAtTheAddressWidth()
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            endian big
            address-bits 24
            flow branch BNE
            [forms]
            Relative "{}" fields=rel16
            [Cpu]
            66 BNE Relative
            """).InstructionSets["Cpu"];

        // Back 6 from the end at $000003: $FFFFFD.
        Disassembler.TryDecode([0x66, 0xFF, 0xFA], 0, set, out DisassembledInstruction back).Should().BeTrue();
        back.RelativeTarget.Should().Be(0xFFFFFDu);
        back.DirectTarget.Should().Be(0xFFFFFDu);
        back.ToString().Should().Be("BNE $FFFFFD");

        // Forward past the top wraps to the bottom.
        Disassembler.TryDecode([0x66, 0x00, 0x10], 0xFFFFF0, set, out DisassembledInstruction forward).Should().BeTrue();
        forward.RelativeTarget.Should().Be(0x000003u);
        forward.ToString().Should().Be("BNE $000003");
    }

    /// <summary>
    ///  A 16-bit set's targets still wrap at 16 bits, and print with four digits.
    /// </summary>
    [TestMethod]
    public void SixteenBitTargetsStillWrapAtSixteenBits()
    {
        Disassembler.TryDecode([0xD0, 0xFC], 0x0000, ProcessorVariant.Mos6502, out DisassembledInstruction branch)
            .Should().BeTrue();

        branch.RelativeTarget.Should().Be(0xFFFEu);
        branch.ToString().Should().Be("BNE $FFFE");
    }

    /// <summary>
    ///  A fourteen-byte encoding, as long as a decoded instruction holds, keeps every byte.
    /// </summary>
    [TestMethod]
    public void FourteenByteEncodingsKeepEveryByte()
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            [forms]
            Long "{} {} {} {} {} {} {}" fields=word,word,word,word,word,word,byte
            [Cpu]
            01 LONG Long
            """).InstructionSets["Cpu"];

        byte[] bytes = [0x01, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13];
        Disassembler.TryDecode(bytes, 0, set, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.Size.Should().Be(DisassembledInstruction.MaximumSize);
        for (int index = 0; index < bytes.Length; index++) { instruction.GetByte(index).Should().Be(bytes[index]); }
        Action past = () => instruction.GetByte(14);
        past.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  An encoding longer than a decoded instruction holds is refused rather than losing bytes.
    /// </summary>
    [TestMethod]
    public void EncodingsLongerThanFourteenBytesAreRefused()
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            [forms]
            Long "{} {} {} {} {} {} {}" fields=word,word,word,word,word,word,word
            [Cpu]
            01 LONG Long
            """).InstructionSets["Cpu"];

        byte[] bytes = [0x01, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14];

        Action single = () =>
        {
            Disassembler.TryDecode(bytes, 0, set, out _);
        };

        single.Should().Throw<InvalidOperationException>().WithMessage("*15-byte*");

        Action stream = () =>
        {
            Disassembler.Decode(bytes, 0, set, new DisassembledInstruction[1], out _, out _);
        };

        stream.Should().Throw<InvalidOperationException>().WithMessage("*15-byte*");
    }
}
