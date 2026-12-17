// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  Analysis of a 68000 program at 24-bit addresses: flow follows its branches, jumps and calls and its exception
///  vectors' long words, its effective addresses name the addresses they use, and the exported source, with
///  six-digit names, assembles back to the same bytes.
/// </summary>
[TestClass]
public sealed class M68000AnalysisTests
{
    private const int RomOrigin = 0xFE0000;

    /// <summary>
    ///  A program in ROM at <c>$FE0000</c> is traced from its entry through a call and a branch, leaving its table
    ///  data; its references name the PC-relative table, the called routine and an absolute I/O address, each with
    ///  a six-digit name; and its source assembles back to its bytes.
    /// </summary>
    [TestMethod]
    public void AProgramInRomIsTracedAndExported()
    {
        byte[] image = Assemble("""
            .cpu M68000
            .org $FE0000
            Start:  LEA [Table,PC],A0
                    JSR [Routine]
                    MOVE.B D0,[$FCDD81]
            Done:   BRA Done
            Routine:
                    MOVE.B [A0]+,D0
                    RTS
            Table:  .byte $12, $34, $56, $78
            """, RomOrigin);

        DisassemblyResult result = Disassembler.Analyze(new AnalysisProject(image, RomOrigin, M68000Isa.InstructionSet));

        result.Success.Should().BeTrue();
        result.Diagnostics.Should().BeEmpty();
        result.Instructions.Select(instruction => instruction.Mnemonic).Should().Equal(
            "LEA", "JSR", "MOVE.B", "BRA", "MOVE.B", "RTS");

        uint routine = result.Instructions[4].Address;
        uint table = routine + 4;
        AnalysisRegion unexplored = result.Regions.Single(region => region.Kind == AnalysisRegionKind.Unexplored);
        unexplored.Address.Should().Be(table, "the table is never run");
        Kinds(result, table).Should().Equal(DisassemblyReferenceKind.Read);
        Kinds(result, routine).Should().Equal(DisassemblyReferenceKind.Call);
        // The 68000's description does not say yet which operand an instruction writes, so every address is a read.
        Kinds(result, 0xFCDD81).Should().Equal(DisassemblyReferenceKind.Read);
        result.Symbols[routine].Should().Be($"L_{routine:X6}");
        result.Symbols[0xFCDD81].Should().Be("D_FCDD81");

        string source = result.ExportSource();
        source.Should().Contain("D_FCDD81 = $FCDD81").And.Contain(".org $FE0000");
        source.Should().Contain($"LEA [D_{table:X6},PC],A0").And.Contain($"JSR [L_{routine:X6}]");
        Assemble(source, RomOrigin).Should().Equal(image);
    }

    /// <summary>
    ///  A program at address zero is entered through its exception vectors' long words, reset's program counter and
    ///  the handlers', each pinned as data; its stack pointer and the reserved vectors stay unexplored.
    /// </summary>
    [TestMethod]
    public void ExceptionVectorsAreFollowed()
    {
        byte[] image = new byte[0xC0 + 8];
        WriteLong(image, 0x000000, 0x00000400);
        WriteLong(image, 0x000004, 0x0000C0);
        for (int vector = 0x08; vector < 0xC0; vector += 4) { WriteLong(image, vector, 0x0000C4); }
        // $C0: BRA.S $C0, then a NOP nothing reaches; $C4: RTE, then two bytes nothing reaches.
        image[0xC0] = 0x60;
        image[0xC1] = 0xFE;
        image[0xC2] = 0x4E;
        image[0xC3] = 0x71;
        image[0xC4] = 0x4E;
        image[0xC5] = 0x73;

        AnalysisProject project = new(image, 0, M68000Isa.InstructionSet);
        project.EntryPoints.Clear();
        DisassemblyResult result = Disassembler.Analyze(project);

        result.Instructions.Select(instruction => instruction.Address).Should().Equal(0xC0u, 0xC4u);
        result.Instructions.Select(instruction => instruction.Mnemonic).Should().Equal("BRA", "RTE");
        result.GetReferencesTo(0xC0).ToArray().Should().Contain(new DisassemblyReference(4, 0xC0, DisassemblyReferenceKind.Vector));
        result.GetReferencesTo(0xC4).ToArray().Should().Contain(new DisassemblyReference(0x80, 0xC4, DisassemblyReferenceKind.Vector));
        result.GetReferencesTo(0xC4).ToArray().Should().NotContain(reference => reference.Source == 0x30, "reserved");
        (uint, int, AnalysisRegionKind)[] regions =
        [
            (0u, 4, AnalysisRegionKind.Unexplored),
            (4u, 0x2C, AnalysisRegionKind.Data),
            (0x30u, 0x0C, AnalysisRegionKind.Unexplored)
        ];

        result.Regions.Take(3).Select(region => (region.Address, region.Length, region.Kind)).Should().Equal(regions);
        Assemble(result.ExportSource(), 0, image.Length).Should().Equal(image);
    }

    /// <summary>
    ///  A displacement from an address register stays a number in the exported source, even when it equals an
    ///  address the instruction names, as <c>$0010</c> does here; the address itself takes its name.
    /// </summary>
    [TestMethod]
    public void ADisplacementIsNotNamed()
    {
        byte[] image = Assemble("""
            .cpu M68000
            .org $FE0000
                    MOVE.W [$0010,A0],[$000010]
                    MOVE.W [-$0010,A0],[$000010]
            Done:   BRA Done
            """, RomOrigin, 0x20);

        string source = Disassembler.Analyze(new AnalysisProject(image, RomOrigin, M68000Isa.InstructionSet)).ExportSource();
        source.Should().Contain("MOVE.W [$0010,A0],[D_000010]").And.Contain("MOVE.W [-$0010,A0],[D_000010]");
        Assemble(source, RomOrigin, 0x20).Should().Equal(image);
    }

    /// <summary>
    ///  A substituted symbol must not change the codec's addressing mode within the same form.
    /// </summary>
    /// <param name="symbol">The name at the absolute jump target.</param>
    /// <param name="fallback">Whether the native syntax would change the bytes.</param>
    [TestMethod]
    [DataRow("A0", true)]
    [DataRow("A7", true)]
    [DataRow("Routine", false)]
    public void ExportDoesNotTurnAnAbsoluteJumpIntoARegisterJump(string symbol, bool fallback)
    {
        byte[] image = [0x4E, 0xF9, 0x00, 0x12, 0x34, 0x56];
        AnalysisProject project = new(image, RomOrigin, M68000Isa.InstructionSet);
        project.Symbols.Add(0x123456, symbol);
        string source = Disassembler.Analyze(project).ExportSource();
        Assemble(source, RomOrigin, image.Length).Should().Equal(image);
        source.Should().Contain(fallback ? ".byte $4E, $F9, $00, $12, $34, $56" : $"JMP [{symbol}]");
    }

    /// <summary>
    ///  A symbol or subroutine hint at an address the CPU does not have is refused.
    /// </summary>
    [TestMethod]
    public void NamesMustBeAtTheCpusAddresses()
    {
        AnalysisProject project = new([0x4E, 0x75], RomOrigin, M68000Isa.InstructionSet);
        project.Symbols[0x100_0000] = "Beyond";
        project.Calls[0x100_0002] = AnalysisCall.NoReturn;
        DisassemblyResult result = Disassembler.Analyze(project);
        result.Success.Should().BeFalse();
        result.Diagnostics.Select(diagnostic => diagnostic.Code).Should().BeEquivalentTo(["RCDIS002", "RCDIS010"]);
    }

    /// <summary>
    ///  A project's origin and image must fit the CPU's address space.
    /// </summary>
    [TestMethod]
    public void TheImageMustFitTheAddressSpace()
    {
        Action past = () => _ = new AnalysisProject([0x4E, 0x71], 0x100_0000, M68000Isa.InstructionSet);
        past.Should().Throw<ArgumentOutOfRangeException>().WithParameterName("origin");
        Action over = () => _ = new AnalysisProject([0x4E, 0x71, 0x4E, 0x71], 0xFF_FFFE, M68000Isa.InstructionSet);
        over.Should().Throw<ArgumentOutOfRangeException>().WithParameterName("image");
        new AnalysisProject([0x4E, 0x71], 0xFF_FFFE, M68000Isa.InstructionSet).Origin.Should().Be(0xFF_FFFEu);
    }

    // The kinds of the references to an address.
    private static DisassemblyReferenceKind[] Kinds(DisassemblyResult result, uint address) =>
        [.. result.GetReferencesTo(address).ToArray().Select(reference => reference.Kind)];

    // Assembles a source to an image of a size.
    private static byte[] Assemble(string source, int origin, int size = 0x40)
    {
        AssemblyOptions options = new(M68000Isa.Name, origin, size);
        AssemblyResult result = new NativeAssembler().Assemble(new AssemblySource(source), options);
        result.Diagnostics.Should().BeEmpty();
        return result.Sections[0].Bytes.ToArray();
    }

    private static void WriteLong(byte[] image, int address, uint value)
    {
        for (int index = 0; index < 4; index++) { image[address + index] = (byte)(value >> (24 - (8 * index))); }
    }
}
