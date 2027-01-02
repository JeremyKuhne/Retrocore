// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68030;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  Analysis of a 68030 program at 32-bit addresses.
/// </summary>
[TestClass]
public sealed class M68030AnalysisTests
{
    private const int RomOrigin = 0x40800000;

    /// <summary>
    ///  A program in the Macintosh SE/30's ROM space is traced through a long call and a jump, its references name
    ///  addresses on both sides of it with eight digits, and its source assembles back to its bytes.
    /// </summary>
    [TestMethod]
    public void AProgramAt32BitAddressesIsTracedAndExported()
    {
        byte[] image = Assemble("""
            .cpu M68030
            .org $40800000
            Start:  LEA [Table,PC],A0
                    BSR.L Routine
                    MOVE.B D0,[$50F00000]
                    MOVE.B [$00000CFC],D1
                    MOVE.B [$FE000000],D1
            Done:   BRA Done
            Routine:
                    BFEXTU [A0]{4:8},D0
                    RTD #4
            Table:  .byte $12, $34, $56, $78
            """);

        DisassemblyResult result = Disassembler.Analyze(new AnalysisProject(image, RomOrigin, M68030Isa.InstructionSet));

        result.Success.Should().BeTrue();
        result.Diagnostics.Should().BeEmpty();
        result.Instructions.Select(instruction => instruction.Mnemonic).Should().Equal(
            "LEA", "BSR.L", "MOVE.B", "MOVE.B", "MOVE.B", "BRA", "BFEXTU", "RTD");

        uint routine = result.Instructions[6].Address;
        result.Symbols[routine].Should().Be($"L_{routine:X8}");
        result.References.Select(reference => reference.Target).Should().BeEquivalentTo(
            [routine + 8, routine, 0x50F00000u, 0xCFCu, 0xFE000000u, result.Instructions[5].Address]);

        string source = result.ExportSource();
        source.Should().Contain("$FE000000").And.Contain(".org $40800000");
        Assemble(source).Should().Equal(image);
    }

    private static byte[] Assemble(string source)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(source),
            new AssemblyOptions(M68030Isa.Name, RomOrigin, 0x100));

        result.Diagnostics.Should().BeEmpty();
        return [.. result.Sections[0].Bytes.Span];
    }
}
