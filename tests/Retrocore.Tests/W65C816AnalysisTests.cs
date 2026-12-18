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
///  Single-bank image analysis and export using the injected W65C816S descriptor (WDC data sheet,
///  addressing modes in section 3 and opcodes in section 6).
/// </summary>
[TestClass]
public sealed partial class W65C816AnalysisTests
{
    private static readonly NativeAssembler s_assembler = new(
        new Dictionary<string, InstructionSet> { [W65C816Isa.Name] = W65C816Isa.Set });

    /// <summary>
    ///  Analysis, mapped loads, and debug addresses agree on both sides of the PC seam.
    /// </summary>
    /// <param name="origin">The start of the image.</param>
    /// <param name="wrapped">The address after PC wraps.</param>
    [TestMethod]
    [DataRow(0x12FFFE, 0x120000)]
    [DataRow(0xFFFFFE, 0xFF0000)]
    public void WrappedAnalysisAgreesWithLoadAndDebugAddresses(int origin, int wrapped)
    {
        AnalysisProject project = new([0xEA, 0xEA, 0xDB], origin, W65C816Isa.Set);
        project.Symbols[(uint)wrapped] = "Finished";
        project.Comments[(uint)wrapped] = "After the PC wraps.";

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().BeEmpty();
        result.Instructions.Select(instruction => instruction.Address).Should().Equal((uint)wrapped, (uint)origin, (uint)origin + 1);
        result.Regions.Select(region => (region.Address, region.Length, region.Kind))
            .Should().Equal(((uint)origin, 2, AnalysisRegionKind.Code), ((uint)wrapped, 1, AnalysisRegionKind.Code));

        result.TryGetInstruction((uint)wrapped, out DisassembledInstruction stop).Should().BeTrue();
        stop.Mnemonic.Should().Be("STP");
        result.TryGetInstruction((uint)wrapped - 1, out _).Should().BeFalse();
        result.ExportSource().Should().Contain("; After the PC wraps.\nFinished:\n    STP\n").And.NotContain("Finished =");

        AssemblyResult assembly = Reassemble(result);
        SourceBuild.Emitted(assembly).Select(range => (range.Address, range.Bytes.Length)).Should().Equal((origin, 2), (wrapped, 1));
        assembly.SourceMap.Where(entry => entry.Size != 0).Select(entry => (entry.Offset, entry.Address))
            .Should().Equal((0, origin), (1, origin + 1), (2, wrapped));

        SymbolTable debug = new();
        debug.LoadDebugInfo(SourceBuild.DebugInfo(assembly).Split('\n'), Directory.GetCurrentDirectory());
        debug.Span((uint)origin).Should().Be(((uint)origin, 1));
        debug.Span((uint)origin + 1).Should().Be(((uint)origin + 1, 1));
        debug.Span((uint)wrapped).Should().Be(((uint)wrapped, 1));
    }

    /// <summary>
    ///  A branch at the bank end may fall through to bank offset zero, but only when that byte is mapped.
    /// </summary>
    /// <param name="full">Whether the bank is fully mapped.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void ExactBankEndFallsThroughOnlyToMappedBytes(bool full)
    {
        int origin = full ? 0x120000 : 0x120001;
        byte[] image = new byte[full ? 0x10000 : 0xFFFF];
        image[0x120001 - origin] = 0xDB; // taken: $120001
        if (full) { image[0] = 0xDB; } // not taken: $120000
        image[^2] = 0xD0;
        image[^1] = 0x01;
        AnalysisProject project = new(image, origin, W65C816Isa.Set) { CpuVectors = false };
        project.EntryPoints.Clear();
        project.EntryPoints.Add(0x12FFFE);

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().BeEmpty();
        result.TryGetInstruction(0x120000, out _).Should().Be(full);
        result.TryGetInstruction(0x120001, out _).Should().BeTrue();
        result.References.Should().Equal(new DisassemblyReference(0x12FFFE, 0x120001, DisassemblyReferenceKind.Branch));
    }

    /// <summary>
    ///  Only a complete bank can supply an operand from the opposite end of the image.
    /// </summary>
    /// <param name="full">Whether the bank is fully mapped.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void OperandCrossesStorageEndOnlyForACompleteBank(bool full)
    {
        byte[] image = new byte[full ? 0x10000 : 0xFFFF];
        image[^1] = 0x80; // BRA. File byte zero is its displacement only if the entire bank is mapped.
        image[1] = 0xDB;
        uint branch = full ? 0x127FFFu : 0x127FFEu;
        AnalysisProject project = new(image, 0x128000, W65C816Isa.Set) { CpuVectors = false };
        project.EntryPoints.Clear();
        project.EntryPoints.Add(branch);

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Success.Should().BeTrue();
        result.TryGetInstruction(branch, out DisassembledInstruction instruction).Should().Be(full);
        result.TryGetInstruction(0x128001, out _).Should().Be(full);
        if (full)
        {
            instruction.DirectTarget.Should().Be(0x128001);
            result.TryGetInstruction(0x128000, out _).Should().BeFalse();
            result.ExportSource().Should().NotContain("    BRA ");
            Reassemble(result);
        }
        else
        {
            result.Diagnostics.Should().ContainSingle().Which.Code.Should().Be("RCDIS006");
        }
    }

    /// <summary>
    ///  A linear pin cannot claim any unmapped byte, even with mapped endpoints.
    /// </summary>
    /// <param name="origin">The start of the image.</param>
    /// <param name="size">The byte count of the image.</param>
    /// <param name="address">The first address of the pin.</param>
    /// <param name="length">The number of bytes pinned.</param>
    [TestMethod]
    [DataRow(0x12FFFF, 2, 0x12FFFF, 2)]
    [DataRow(0x128000, 0xFFFE, 0x127FFD, 4)]
    public void LinearPinsCannotCrossABankOrBridgeAnUnmappedGap(int origin, int size, int address, int length)
    {
        AnalysisProject project = new(new byte[size], origin, W65C816Isa.Set) { CpuVectors = false };
        project.EntryPoints.Clear();
        project.Regions.Add(new(address, length, AnalysisRegionKind.Data));

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().ContainSingle().Which.Code.Should().Be("RCDIS004");
        result.Success.Should().BeFalse();
    }

    /// <summary>
    ///  Explicit data remains data when an inferred edge crosses the PC seam.
    /// </summary>
    [TestMethod]
    public void DataPinProtectsABranchDestinationAcrossThePcSeam()
    {
        AnalysisProject project = new([0x80, 0x00, 0xDB], 0x12FFFE, W65C816Isa.Set);
        project.Regions.Add(new(0x120000, 1, AnalysisRegionKind.Data));

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Success.Should().BeTrue();
        result.References.Should().Equal(new DisassemblyReference(0x12FFFE, 0x120000, DisassemblyReferenceKind.Jump));
        result.Instructions.Should().ContainSingle().Which.Address.Should().Be(0x12FFFE);
        result.Diagnostics.Should().ContainSingle().Which.Address.Should().Be(0x120000);
        (result.Regions[1].Address, result.Regions[1].Kind).Should().Be((0x120000u, AnalysisRegionKind.Data));
        Reassemble(result);
    }

    /// <summary>
    ///  An instruction pinned across the storage seam takes precedence over an inferred pointer.
    /// </summary>
    [TestMethod]
    public void ACodeRangeCanSpanTheStorageSeamAndDefeatAPointer()
    {
        byte[] image = new byte[0x10000];
        image[^1] = 0xA5; // LDA dp at $7FFF; its operand is at the start of the image.
        image[0] = 0x02;
        new byte[] { 0x6C, 0xFF, 0x7F }.CopyTo(image, 0x10); // JMP ($7FFF)
        AnalysisProject project = new(image, 0x8000, W65C816Isa.Set) { CpuVectors = false };
        project.EntryPoints.Clear();
        project.EntryPoints.Add(0x8010);
        project.Regions.Add(new(0x7FFF, 2, AnalysisRegionKind.Code));

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().BeEmpty();
        result.Instructions.Select(instruction => instruction.Address).Should().Equal(0x7FFFu, 0x8010u);
        result.Instructions[0].ToString().Should().Be("LDA $02");
        result.References.Should().Equal(new DisassemblyReference(0x8010, 0x7FFF, DisassemblyReferenceKind.IndirectJump));
        result.Regions.Should().NotContain(region => region.Kind == AnalysisRegionKind.Data);
    }

    /// <summary>
    ///  Inline data can span the storage seam, but an overlapping code pin rejects the whole inference.
    /// </summary>
    /// <param name="reserveCode">Whether to reserve code overlapping the inline arguments.</param>
    /// <param name="terminated">Whether the hint describes a zero-terminated string.</param>
    [TestMethod]
    [DataRow(true, false)]
    [DataRow(false, true)]
    public void InlineArgumentsRespectAStorageSpanningCodeReservation(bool reserveCode, bool terminated)
    {
        byte[] image = new byte[0x10000];
        new byte[] { 0x20, 0x10, 0x80, 0x41 }.CopyTo(image, image.Length - 4); // JSR $8010; first inline byte.
        image[0] = reserveCode ? (byte)0xDB : (byte)0;
        image[1] = 0xDB;
        image[0x10] = 0x60;
        AnalysisProject project = new(image, 0x128000, W65C816Isa.Set) { CpuVectors = false };
        project.EntryPoints.Clear();
        project.EntryPoints.Add(0x127FFC);
        if (reserveCode)
        {
            project.Regions.Add(new(0x127FFC, 3, AnalysisRegionKind.Code));
            project.Regions.Add(new(0x128000, 1, AnalysisRegionKind.Code));
        }

        project.Calls[0x128010] = terminated ? AnalysisCall.InlineZeroTerminated : AnalysisCall.InlineBytes(2);

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Success.Should().BeTrue();
        result.TryGetInstruction(0x127FFC, out _).Should().BeTrue();
        result.TryGetInstruction(0x128000, out _).Should().Be(reserveCode);
        (uint Address, int Length)[] data = result.Regions.Where(region => region.Kind == AnalysisRegionKind.Data)
            .Select(region => (region.Address, region.Length)).ToArray();

        if (reserveCode)
        {
            data.Should().BeEmpty("even the first byte must not be reclassified on conflict");
            result.Diagnostics.Should().ContainSingle().Which.Code.Should().Be("RCDIS007");
        }
        else
        {
            result.Diagnostics.Should().BeEmpty();
            data.Should().Equal((0x128000u, 1), (0x127FFFu, 1));
            result.TryGetInstruction(0x128001, out _).Should().BeTrue();
        }
    }

    /// <summary>
    ///  JMP and JML fetch different widths, neither carrying out of the pointer's bank.
    /// </summary>
    /// <param name="opcode">The indirect jump opcode.</param>
    /// <param name="target">The address fetched from the pointer.</param>
    [TestMethod]
    [DataRow(0x6C, 0x0120)]
    [DataRow(0xDC, 0x130120)]
    public void IndirectJumpsReadTwoOrThreeBytesInThePointerBank(int opcode, int target)
    {
        byte[] image = new byte[0x125];
        // $FFFC: JMP ($FFFF) or JML [$FFFF]. $FFFF/$0000/$0001: low/high/bank.
        new byte[] { (byte)opcode, 0xFF, 0xFF, 0x20, 0x01, 0x13 }.CopyTo(image, 0);
        image[^1] = 0xDB;
        AnalysisProject project = new(image, 0xFFFC, W65C816Isa.Set) { CpuVectors = false };

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().BeEmpty();
        result.GetReferencesTo(0xFFFF).ToArray().Should().Equal(new DisassemblyReference(0xFFFC, 0xFFFF, DisassemblyReferenceKind.IndirectJump));
        result.GetReferencesTo((uint)target).ToArray().Should().Equal(new DisassemblyReference(0xFFFF, (uint)target, DisassemblyReferenceKind.Vector));
        result.TryGetInstruction(0x0120, out _).Should().Be(target == 0x0120);
        result.Regions.Where(region => region.Kind == AnalysisRegionKind.Data).Select(region => (region.Address, region.Length))
            .Should().Equal((0xFFFFu, 1), (0u, target == 0x0120 ? 1 : 2));

        Reassemble(result);
    }

    /// <summary>
    ///  Native and emulation vectors are both candidates, except where callers pinned code.
    /// </summary>
    [TestMethod]
    public void VectorsSeedBothModesWithoutClaimingExplicitCode()
    {
        byte[] image = new byte[0x8000];
        image[0x10] = image[0x20] = 0xDB;
        new byte[] { 0x10, 0x80 }.CopyTo(image, 0x7FFC); // RESET
        new byte[] { 0x20, 0x80 }.CopyTo(image, 0x7FEA); // Native NMI
        image[^2] = 0xEA;
        image[^1] = 0xDB;
        AnalysisProject project = new(image, 0x8000, W65C816Isa.Set);
        project.EntryPoints.Clear();
        project.Regions.Add(new(0xFFFE, 2, AnalysisRegionKind.Code)); // Emulation IRQ/BRK vector cell.

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Instructions.Select(instruction => instruction.Address).Should().Equal(0x8010u, 0x8020u, 0xFFFEu, 0xFFFFu);
        result.References.Should().Contain(new DisassemblyReference(0xFFFC, 0x8010, DisassemblyReferenceKind.Vector));
        result.References.Should().Contain(new DisassemblyReference(0xFFEA, 0x8020, DisassemblyReferenceKind.Vector));
        result.References.Should().NotContain(reference => reference.Source == 0xFFFE);
    }

    /// <summary>
    ///  A single pinned instruction crossing PC zero beats both a vector and a jump's inferred pointer.
    /// </summary>
    [TestMethod]
    public void InstructionPinSpansPcZeroAndStillTracesItsTarget()
    {
        AnalysisProject project = new([0x6C, 0xFF, 0xFF, 0xDB, 0xEA, 0x80, 0, 0xDB], 0xFFFA, W65C816Isa.Set)
        {
            PinnedInstructions = [0xFFFF]
        };

        project.Regions.Add(new(0xFFFA, 3, AnalysisRegionKind.Code));
        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().BeEmpty();
        result.Instructions.Select(instruction => instruction.Address).Should().Equal(1u, 0xFFFAu, 0xFFFFu);
        result.References.Should().Equal(
            new DisassemblyReference(0xFFFF, 1, DisassemblyReferenceKind.Jump),
            new DisassemblyReference(0xFFFA, 0xFFFF, DisassemblyReferenceKind.IndirectJump));

        Reassemble(result);
    }

    /// <summary>
    ///  Banked analysis rejects a second copy of an already represented address.
    /// </summary>
    [TestMethod]
    public void AnImageCannotExceedOneProgramBank()
    {
        Action oversized = () => new AnalysisProject(new byte[0x10001], 0x128000, W65C816Isa.Set);
        oversized.Should().Throw<ArgumentOutOfRangeException>().Which.ParamName.Should().Be("image");
    }

    /// <summary>
    ///  Long read/write operands and a PBR pointer name real cells; unknown bases do not.
    /// </summary>
    [TestMethod]
    public void KnownLongBasesAndProgramPointerDoNotNameUnknownOffsets()
    {
        byte[] image = Convert.FromHexString("AF3412568F341256AD3412A534A334A7347C3412");
        AnalysisProject project = new(image, 0x128000, W65C816Isa.Set);
        project.Symbols[0x0034] = "LowOffset";
        project.Symbols[0x001234] = "ZeroPointer";
        project.Symbols[0x121234] = "ProgramPointer";

        DisassemblyResult result = Disassembler.Analyze(project);

        result.References.Should().Equal(
            new DisassemblyReference(0x128011, 0x121234, DisassemblyReferenceKind.IndirectJump),
            new DisassemblyReference(0x128000, 0x561234, DisassemblyReferenceKind.Read),
            new DisassemblyReference(0x128004, 0x561234, DisassemblyReferenceKind.Write));

        string source = result.ExportSource();
        source.Should().Contain("JMP a:(ProgramPointer,X)").And.Contain("LDA a:$1234").And.NotContain("LDA a:ZeroPointer");
        Reassemble(result);
    }

    /// <summary>
    ///  Export preserves branch, jump, and call bytes until the target label moves.
    /// </summary>
    /// <param name="spelling">The expected symbolic instruction.</param>
    /// <param name="hex">The original instruction and destination.</param>
    [TestMethod]
    [DataRow("BRA Destination", "8000DB")]
    [DataRow("JMP a:Destination", "4C0380DB")]
    [DataRow("JML l:Destination", "5C048012DB")]
    [DataRow("JSR a:Destination", "20038060")]
    [DataRow("JSL l:Destination", "220480126B")]
    public void EditedLabelMovesTheActualControlTarget(string spelling, string hex)
    {
        const int Origin = 0x128000;
        byte[] image = Convert.FromHexString(hex);
        uint target = (uint)(Origin + image.Length - 1);
        AnalysisProject project = new(image, Origin, W65C816Isa.Set);
        project.Symbols[target] = "Destination";
        project.Symbols[target & ushort.MaxValue] = "OtherBank";
        DisassemblyResult result = Disassembler.Analyze(project);

        Reassemble(result);
        string source = result.ExportSource();
        source.Should().Contain(spelling);
        string edited = source.Replace("Destination:\n", "    NOP\nDestination:\n", StringComparison.Ordinal);
        AssemblyResult moved = s_assembler.Assemble(new AssemblySource(edited), new(W65C816Isa.Name, Origin, image.Length + 1));

        moved.Diagnostics.Should().BeEmpty();
        moved.Symbols["Destination"].Should().Be(target + 1);
        byte[] expected = [.. image.AsSpan(0, image.Length - 1), 0xEA, image[^1]];
        expected[1]++;
        moved.Sections[0].Bytes.ToArray().Should().Equal(expected);
        Disassembler.TryDecode(moved.Sections[0].Bytes.Span, Origin, W65C816Isa.Set, out DisassembledInstruction transfer).Should().BeTrue();
        transfer.DirectTarget.Should().Be(target + 1);
    }

    /// <summary>
    ///  A mode hint at the wrapped target can decode its immediate without changing the bytes on export.
    /// </summary>
    /// <param name="knownWidth">Whether a hint specifies the index width at the branch target.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ExportUsesKnownWidthsWithoutRepresentingAStraddlingBranch(bool knownWidth)
    {
        // BRA from $12FFFF takes its operand at $120000. LDX at the target requires X (or E).
        AnalysisProject project = new([0x80, 0, 0xA2, 0xEA, 0xDB], 0x12FFFF, W65C816Isa.Set);
        if (knownWidth) { project.DecodeModes[0x120001] = new(E: null, M: null, X: true); }
        DisassemblyResult result = Disassembler.Analyze(project);

        result.TryGetInstruction(0x12FFFF, out DisassembledInstruction branch).Should().BeTrue();
        branch.DirectTarget.Should().Be(0x120001);
        string source = result.ExportSource();
        source.Should().NotContain("    BRA ");
        if (knownWidth)
        {
            result.Diagnostics.Should().BeEmpty();
            result.TryGetInstruction(0x120001, out DisassembledInstruction load).Should().BeTrue();
            load.Size.Should().Be(2);
            source.Should().Contain(".i8\n    LDX #$EA\n    STP");
        }
        else
        {
            result.Instructions.Should().ContainSingle();
            result.Diagnostics.Should().ContainSingle().Which.Code.Should().Be("RCDIS012");
            source.Should().NotContain("    LDX ").And.NotContain("    STP");
        }

        Reassemble(result);
    }

    /// <summary>
    ///  Sparse analysis follows late jumps in both directions, but a cross-bank data read is not a code entry.
    /// </summary>
    [TestMethod]
    public void SparseBanksFollowCrossBankJumpsWithoutChangingEntryPoints()
    {
        AnalysisProject caller = new([0xAF, 0x00, 0x80, 0x56, 0x5C, 0x01, 0x80, 0x56, 0xDB], 0x128000, W65C816Isa.Set);
        AnalysisProject other = new([0xEA, 0xA9, 0x42, 0x5C, 0x08, 0x80, 0x12], 0x568000, W65C816Isa.Set);
        other.EntryPoints.Clear();
        other.DecodeModes[0x568001] = new(E: true, M: null, X: null);
        Disassembler.Analyze(other).Instructions.Should().BeEmpty();

        IReadOnlyList<DisassemblyResult> results = Disassembler.AnalyzeBanks([caller, other]);

        results.Should().HaveCount(2);
        results[0].Instructions.Select(instruction => instruction.Address).Should().Equal(0x128000u, 0x128004u, 0x128008u);
        results[1].Instructions.Select(instruction => instruction.Address).Should().Equal(0x568001u, 0x568003u);
        results[0].GetReferencesTo(0x568000).ToArray().Should().ContainSingle().Which.Kind.Should().Be(DisassemblyReferenceKind.Read);
        results[1].GetReferencesTo(0x128008).ToArray().Should().ContainSingle().Which.Kind.Should().Be(DisassemblyReferenceKind.Jump);
        caller.EntryPoints.Should().Equal(0x128000u);
        other.EntryPoints.Should().BeEmpty();
        foreach (DisassemblyResult result in results)
        {
            result.Diagnostics.Should().BeEmpty();
            Reassemble(result);
        }
    }

    /// <summary>
    ///  Two projects cannot independently own the same program bank.
    /// </summary>
    [TestMethod]
    public void SparseProjectsRejectDuplicateBanks()
    {
        AnalysisProject first = new([0xDB], 0x128000, W65C816Isa.Set);
        AnalysisProject second = new([0xDB], 0x12FFFF, W65C816Isa.Set);
        Action analyze = () => Disassembler.AnalyzeBanks([first, second]);
        analyze.Should().Throw<ArgumentException>().WithMessage("*program bank*");
    }

    /// <summary>
    ///  Cancellation during discovery of a bank with no entries must not return completed snapshots.
    /// </summary>
    [TestMethod]
    public void SparseProjectsDoNotMaterializeCancelledResults()
    {
        using CancellationTokenSource cancellation = new();
        AnalysisProject first = new([0xEA], 0x128000, W65C816Isa.Set);
        AnalysisProject last = new([0xEA], 0x568000, W65C816Isa.Set);
        last.EntryPoints.Clear();
        CancellingBanks banks = new(cancellation, [first, last]);
        Action analyze = () => Disassembler.AnalyzeBanks(banks, cancellation.Token);

        analyze.Should().Throw<OperationCanceledException>();
    }

    /// <summary>
    ///  A known width can be truncated, and one instruction's mode hint does not establish the next width.
    /// </summary>
    /// <param name="knownWide">Whether the last instruction is known to need a 16-bit operand.</param>
    /// <param name="diagnostic">The reason the last instruction is unavailable.</param>
    [TestMethod]
    [DataRow(false, "RCDIS012")]
    [DataRow(true, "RCDIS006")]
    public void ModeHintsDistinguishUnknownFromTruncated(bool knownWide, string diagnostic)
    {
        AnalysisProject project = new([0xA9, 0xEA, 0xA2, 0xEA], 0x12FFFE, W65C816Isa.Set);
        project.DecodeModes[0x12FFFE] = new(E: true, M: null, X: null);
        if (knownWide) { project.DecodeModes[0x120000] = new(E: false, M: null, X: false); }

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Instructions.Should().ContainSingle().Which.Address.Should().Be(0x12FFFE);
        DisassemblyDiagnostic warning = result.Diagnostics.Should().ContainSingle().Which;
        warning.Address.Should().Be(0x120000);
        warning.Code.Should().Be(diagnostic);
        Reassemble(result);
    }

    /// <summary>
    ///  Reset and IRQ vectors that enter in emulation establish eight-bit immediate widths at the handler.
    /// </summary>
    [TestMethod]
    public void ModeFlowStartsEmulationVectorsInEmulation()
    {
        AnalysisProject project = new(
            [0x00, 0x00, 0x00, 0x00, 0xA9, 0x42, 0xDB], 0xFFFC, W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.EntryPoints.Clear();
        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().BeEmpty();
        result.TryGetInstruction(0, out DisassembledInstruction load).Should().BeTrue();
        load.Size.Should().Be(2);
        result.TryGetInstruction(2, out DisassembledInstruction stop).Should().BeTrue();
        stop.Mnemonic.Should().Be("STP");
        Reassemble(result);
    }

    /// <summary>
    ///  A wide accumulator transfer and a native program-bank push/pull establish direct and data-bank bases.
    /// </summary>
    [TestMethod]
    public void ModeFlowUsesKnownDirectPageAndDataBankForReferences()
    {
        AnalysisProject project = new(
            [0xA9, 0xF0, 0xFF, 0x5B, 0x4B, 0xAB, 0xA5, 0x30, 0xAD, 0x34, 0x12, 0xD4, 0x30, 0xDB],
            0x128000, W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.DecodeModes[0x128000] = new(E: false, M: false, X: null);
        DisassemblyResult result = Disassembler.Analyze(project);

        result.References.Should().Contain(new DisassemblyReference(0x128006, 0x000020, DisassemblyReferenceKind.Read))
            .And.Contain(new DisassemblyReference(0x128008, 0x121234, DisassemblyReferenceKind.Read))
            .And.Contain(new DisassemblyReference(0x12800B, 0x000020, DisassemblyReferenceKind.Read));

        Reassemble(result);
    }

    /// <summary>
    ///  A completed block move selects its destination bank, but conflicting joins must not guess one.
    /// </summary>
    /// <param name="agree">Whether both paths select the same destination bank.</param>
    /// <param name="pinOffset">The reservation's start, as an image offset.</param>
    /// <param name="pinLength">The length of a code reservation on one path, or zero without one.</param>
    [TestMethod]
    [DataRow(true, 0, 0)]
    [DataRow(false, 0, 0)]
    [DataRow(false, 7, 3)]
    [DataRow(false, 7, 2)]
    [DataRow(false, 9, 1)]
    public void ModeFlowJoinsBlockMoveDestinationBanks(bool agree, int pinOffset, int pinLength)
    {
        AnalysisProject project = new(
            [0xD0, 0x05, 0x54, 0x34, 0x56, 0x80, 0x03, 0x44, agree ? (byte)0x34 : (byte)0x35, 0xDB, 0xAD, 0x34, 0x12, 0xDB],
            0x128000, W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        if (pinLength != 0) { project.Regions.Add(new(0x128000 + pinOffset, pinLength, AnalysisRegionKind.Code)); }
        DisassemblyResult result = Disassembler.Analyze(project);

        IEnumerable<uint> loads = result.References
            .Where(reference => reference.Source == 0x12800A && reference.Kind == DisassemblyReferenceKind.Read)
            .Select(reference => reference.Target);

        if (agree) { loads.Should().Equal(0x341234u); }
        else { loads.Should().BeEmpty(); }
        Reassemble(result);
    }

    /// <summary>
    ///  A block move into PBR can replace its next opcode, so not even other address registers are known afterward.
    /// </summary>
    [TestMethod]
    public void ModeFlowDoesNotAssumeTheBankOfASelfOverwritingMove()
    {
        AnalysisProject project = new(
            [0xA9, 0x01, 0x00, 0x5B, 0x54, 0x12, 0x34, 0xA5, 0x30, 0xAD, 0x34, 0x12, 0xDB],
            0x128000, W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.DecodeModes[0x128000] = new(E: false, M: false, X: false);
        DisassemblyResult result = Disassembler.Analyze(project);

        result.References.Should().NotContain(reference =>
            (reference.Source == 0x128007 || reference.Source == 0x128009) && reference.Kind == DisassemblyReferenceKind.Read);

        Reassemble(result);
    }

    /// <summary>
    ///  An unmodeled gap after a reservation can still carry a conflicting register value to a known block.
    /// </summary>
    [TestMethod]
    public void ModeFlowDoesNotAssumeAnUnmodeledReservationExitCannotRejoin()
    {
        AnalysisProject project = new(
            [0xD0, 0x05, 0x54, 0x34, 0x56, 0x80, 0x04, 0x44, 0x35, 0x56, 0xEA, 0xAD, 0x34, 0x12, 0xDB],
            0x128000, W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.Regions.Add(new(0x128007, 3, AnalysisRegionKind.Code));
        DisassemblyResult result = Disassembler.Analyze(project);

        result.TryGetInstruction(0x12800B, out _).Should().BeTrue();
        result.TryGetInstruction(0x12800A, out _).Should().BeFalse();
        result.References.Should().NotContain(reference =>
            reference.Source == 0x12800B && reference.Kind == DisassemblyReferenceKind.Read);

        Reassemble(result);
    }

    /// <summary>
    ///  A reachable path outside the available code can still return with a different data bank.
    /// </summary>
    /// <param name="blockedFallthrough">Whether the blocked edge is fallthrough rather than a branch.</param>
    /// <param name="clip">Whether the missing code is beyond the image rather than marked as data.</param>
    [TestMethod]
    [DataRow(false, true)]
    [DataRow(false, false)]
    [DataRow(true, false)]
    public void ModeFlowWithholdsBankFactsWhenAReachableSuccessorIsUnavailable(bool blockedFallthrough, bool clip)
    {
        byte[] image = blockedFallthrough
            ? [0xD0, 0x05, 0x44, 0x35, 0x56, 0x80, 0x03, 0x54, 0x34, 0x56, 0xAD, 0x34, 0x12, 0xDB]
            : [0xD0, 0x08, 0x54, 0x34, 0x56, 0xAD, 0x34, 0x12, 0xDB, 0xEA, 0x44, 0x35, 0x56, 0x80, 0xF6];

        AnalysisProject project = new(image.AsSpan(0, clip ? 10 : image.Length), 0x128000, W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        if (!clip) { project.Regions.Add(new(blockedFallthrough ? 0x128002 : 0x12800A, 3, AnalysisRegionKind.Data)); }
        uint load = blockedFallthrough ? 0x12800Au : 0x128005u;
        DisassemblyResult result = Disassembler.Analyze(project);

        result.TryGetInstruction(load, out _).Should().BeTrue();
        result.References.Should().NotContain(reference =>
            reference.Source == load && reference.Kind == DisassemblyReferenceKind.Read);

        Reassemble(result);
    }

    /// <summary>
    ///  A reachable software trap can enter a handler outside the snapshot and rejoin with a different data bank.
    /// </summary>
    /// <param name="opcode">The explicit trap or wait on the alternate path.</param>
    [TestMethod]
    [DataRow(0x00)]
    [DataRow(0x02)]
    [DataRow(0xCB)]
    public void ModeFlowWithholdsBankFactsAcrossUnmodeledInterruptPaths(int opcode)
    {
        byte[] image = new byte[0xE8];
        Array.Fill(image, (byte)0xDB);
        ReadOnlySpan<byte> prefix = [0xD0, 0x07, 0x54, 0x34, 0x56, 0xAD, 0x34, 0x12, 0xDB, (byte)opcode, 0xEA];
        prefix.CopyTo(image);
        image[0xE4] = image[0xE6] = 0;
        image[0xE5] = image[0xE7] = 0x80;
        AnalysisProject project = new(image, 0x00FF00, W65C816Isa.Set)
        {
            InferDecodeModes = true,
            CpuVectors = true,
            FollowVectors = true,
            StopOnBreak = false
        };

        project.DecodeModes[0x00FF00] = new(E: false, M: false, X: false);
        DisassemblyResult result = Disassembler.Analyze(project);

        result.TryGetInstruction(0x00FF05, out _).Should().BeTrue();
        result.References.Should().NotContain(reference =>
            reference.Source == 0x00FF05 && reference.Kind == DisassemblyReferenceKind.Read);

        Reassemble(result);
    }

    /// <summary>
    ///  The callee inherits the entry mode, but a call without a summary supplies no mode on its return path.
    /// </summary>
    /// <param name="pinCall">Whether the call instruction has a code reservation.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ModeFlowDoesNotAssumeCallsPreserveTheMode(bool pinCall)
    {
        // Either possible width of the caller's LDA stops before the callee.
        AnalysisProject project = new([0x20, 0x07, 0x80, 0xA9, 0x12, 0xDB, 0xDB, 0xA2, 0x42, 0x60], 0x128000, W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.DecodeModes[0x128000] = new(E: true, M: null, X: null);
        if (pinCall)
        {
            project.Regions.Add(new(0x128000, 3, AnalysisRegionKind.Code));
            project.EntryPoints.Add(0x128003);
        }

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Instructions.Select(instruction => instruction.Address).Should().Equal(0x128000u, 0x128007u, 0x128009u);
        DisassemblyDiagnostic warning = result.Diagnostics.Should().ContainSingle().Which;
        warning.Address.Should().Be(0x128003);
        warning.Code.Should().Be("RCDIS012");
        Reassemble(result);
    }

    /// <summary>
    ///  A computed return can enter an otherwise direct mode join with a different width.
    /// </summary>
    [TestMethod]
    public void StackDirectedReturnLeavesTheJoinUnknown()
    {
        AnalysisProject project = new(
            [0xD0, 0x04, 0xE2, 0x20, 0x80, 0x06, 0xC2, 0x20, 0xF4, 0x0B, 0x80, 0x60, 0xA9, 0x42, 0xDB, 0xDB],
            0x128000,
            W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.DecodeModes[0x128000] = new(E: false, M: null, X: null);
        DisassemblyResult result = Disassembler.Analyze(project);

        result.TryGetInstruction(0x12800C, out _).Should().BeFalse();
        result.Diagnostics.Should().Contain(diagnostic => diagnostic.Address == 0x12800C && diagnostic.Code == "RCDIS012");
        Reassemble(result);
    }

    /// <summary>
    ///  A pinned indexed jump is an opaque path even when another root cannot reach its source.
    /// </summary>
    [TestMethod]
    public void ModeFlowAccountsForOpaqueTransfersInPinnedCode()
    {
        AnalysisProject project = new(
            [0xE2, 0x20, 0xA9, 0x42, 0xDB, 0xDB, 0xC2, 0x20, 0x7C, 0x0B, 0x80, 0x02, 0x80],
            0x128000,
            W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.Regions.Add(new(0x128006, 5, AnalysisRegionKind.Code));
        project.Regions.Add(new(0x12800B, 2, AnalysisRegionKind.Data));
        DisassemblyResult result = Disassembler.Analyze(project);

        result.TryGetInstruction(0x128008, out _).Should().BeTrue();
        result.TryGetInstruction(0x128002, out _).Should().BeFalse();
        Reassemble(result);
    }

    /// <summary>
    ///  Later pinned code can contribute a conflicting mode even if it follows a terminator in address order.
    /// </summary>
    [TestMethod]
    public void ModeFlowJoinsEdgesFromLaterPinnedFragments()
    {
        AnalysisProject project = new(
            [0xE2, 0x20, 0xA9, 0x42, 0xDB, 0xDB, 0xDB, 0xC2, 0x20, 0x4C, 0x02, 0x80],
            0x128000,
            W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.Regions.Add(new(0x128006, 6, AnalysisRegionKind.Code));
        project.DecodeModes[0x128000] = new(E: false, M: null, X: null);
        DisassemblyResult result = Disassembler.Analyze(project);

        result.TryGetInstruction(0x128009, out _).Should().BeTrue();
        result.TryGetInstruction(0x128002, out _).Should().BeFalse();
        result.Diagnostics.Should().Contain(diagnostic => diagnostic.Address == 0x128002 && diagnostic.Code == "RCDIS012");
        Reassemble(result);
    }

    /// <summary>
    ///  A whole code reservation can use the converged widths at its instruction starts.
    /// </summary>
    [TestMethod]
    public void ModeFlowDecodesAWholePinnedRange()
    {
        AnalysisProject project = new([0xE2, 0x20, 0xA9, 0x42, 0xDB], 0x128000, W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.Regions.Add(new(0x128000, 5, AnalysisRegionKind.Code));
        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().BeEmpty();
        result.Instructions.Select(instruction => instruction.Address).Should().Equal(0x128000u, 0x128002u, 0x128004u);
        Reassemble(result);
    }

    /// <summary>
    ///  A pinned fragment reached by a modeled transfer retains that edge's mode or return frame.
    /// </summary>
    /// <param name="hex">The code reservation, including the fragment after a terminator.</param>
    /// <param name="immediate">The address of the immediate whose width is known.</param>
    [TestMethod]
    [DataRow("E2208000A942DB", 0x128004u)]
    [DataRow("200880E220A942DB60", 0x128005u)]
    public void ModeFlowKeepsModeledEdgesIntoLaterPinnedFragments(string hex, uint immediate)
    {
        byte[] image = Convert.FromHexString(hex);
        AnalysisProject project = new(image, 0x128000, W65C816Isa.Set) { InferDecodeModes = true };
        project.Regions.Add(new(0x128000, image.Length, AnalysisRegionKind.Code));

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().BeEmpty();
        result.TryGetInstruction(immediate, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.Size.Should().Be(2);
        Reassemble(result);
    }

    /// <summary>
    ///  Fallthrough from bounded code must not discover the unpinned bytes past the reservation.
    /// </summary>
    [TestMethod]
    public void ModeFlowStopsAtTheEndOfAnUnreachedCodeReservation()
    {
        AnalysisProject project = new(
            [0xEA, 0xE2, 0x20, 0x80, 0x01, 0xDB, 0xA9, 0x42, 0xDB, 0xDB], 0x128000, W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.EntryPoints.Clear();
        project.Regions.Add(new(0x128000, 1, AnalysisRegionKind.Code));
        project.Regions.Add(new(0x128005, 5, AnalysisRegionKind.Code));

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Instructions.Select(instruction => instruction.Address).Should().Equal(0x128000u, 0x128005u);
        result.Diagnostics.Should().Contain(diagnostic => diagnostic.Address == 0x128006 && diagnostic.Code == "RCDIS012");
        Reassemble(result);
    }

    /// <summary>
    ///  A reachable store can change a pointer the ordinary disassembler reads from the image.
    /// </summary>
    [TestMethod]
    public void ModeFlowDoesNotTreatPinnedPointerBytesAsImmutable()
    {
        AnalysisProject project = new(
            [0xD0, 0x02, 0x80, 0x0C, 0xA9, 0x10, 0x8F, 0x14, 0x80, 0, 0xC2, 0x20, 0x6C, 0x14, 0x80, 0xDB, 0xA9, 0x42, 0xDB, 0xDB, 0x0F, 0x80],
            0x8000,
            W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.DecodeModes[0x8000] = new(E: false, M: true, X: null);
        project.Regions.Add(new(0x8014, 2, AnalysisRegionKind.Data));
        DisassemblyResult result = Disassembler.Analyze(project);

        result.TryGetInstruction(0x8010, out _).Should().BeFalse();
        result.Diagnostics.Should().Contain(diagnostic => diagnostic.Address == 0x8010 && diagnostic.Code == "RCDIS012");
        Reassemble(result);
    }

    /// <summary>
    ///  A loop can contribute more than one incoming mode without changing a width set on every iteration.
    /// </summary>
    [TestMethod]
    public void ModeFlowRevisitsLoopsUntilTheirWidthsAgree()
    {
        // REP #$20; LDA #$1234; BRA back to REP.
        AnalysisProject project = new([0xC2, 0x20, 0xA9, 0x34, 0x12, 0x80, 0xF9], 0x128000, W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.DecodeModes[0x128000] = new(E: false, M: null, X: null);
        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().BeEmpty();
        result.Instructions.Select(instruction => instruction.Address).Should().Equal(0x128000u, 0x128002u, 0x128005u);
        result.Instructions[1].Size.Should().Be(3);
        Reassemble(result);
    }

    /// <summary>
    ///  A carry branch can contribute only the widths reachable from its incoming carry.
    /// </summary>
    /// <param name="before">A carry-clearing instruction or an instruction leaving carry unknown.</param>
    /// <param name="branch">The carry branch opcode.</param>
    /// <param name="size">The expected immediate instruction size, or zero when both widths are possible.</param>
    [TestMethod]
    [DataRow(0x18, 0xB0, 3)]
    [DataRow(0x18, 0x90, 2)]
    [DataRow(0xEA, 0xB0, 0)]
    public void ModeFlowUsesKnownCarryAtConditionalEdges(int before, int branch, int size)
    {
        AnalysisProject project = new(
            [(byte)before, (byte)branch, 0x04, 0xC2, 0x20, 0x80, 0x02, 0xE2, 0x20, 0xA9, 0x42, 0xDB, 0xDB],
            0x128000,
            W65C816Isa.Set)
        {
            InferDecodeModes = true
        };

        project.DecodeModes[0x128000] = new(E: false, M: null, X: null);
        DisassemblyResult result = Disassembler.Analyze(project);

        result.TryGetInstruction(0x128009, out DisassembledInstruction instruction).Should().Be(size != 0);
        if (size != 0) { instruction.Size.Should().Be(size); }
        Reassemble(result);
    }

    /// <summary>
    ///  An incomplete code pin does not resolve the next instruction, but a separate pin can start a new trace.
    /// </summary>
    /// <param name="pinSize">The number of immediate-instruction bytes in the first pin.</param>
    /// <param name="pinStop">Whether the last opcode has its own explicit entry boundary.</param>
    [TestMethod]
    [DataRow(2, false)]
    [DataRow(2, true)]
    [DataRow(1, false)]
    [DataRow(1, true)]
    public void LinearAnalysisDoesNotGuessAfterAnUndecodedCodePin(int pinSize, bool pinStop)
    {
        int origin = pinSize == 1 ? 0x12FFFF : 0x12FFFE;
        uint stop = pinSize == 1 ? 0x120002u : 0x120001u;
        AnalysisProject project = new([0xA9, 0xEA, 0xEA, 0xDB], origin, W65C816Isa.Set)
        {
            Mode = DisassemblyMode.Linear
        };

        project.Regions.Add(new(origin, pinSize, AnalysisRegionKind.Code));
        if (pinStop) { project.Regions.Add(new((int)stop, 1, AnalysisRegionKind.Code)); }

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().ContainSingle().Which.Code.Should().Be(pinSize == 1 ? "RCDIS006" : "RCDIS012");
        result.Instructions.Select(instruction => instruction.Address).Should().Equal(pinStop ? [stop] : []);
        result.ExportSource().Should().NotContain("    NOP\n");
        Reassemble(result);
    }

    /// <summary>
    ///  Rejecting an inline hint that conflicts with pinned code does not end linear discovery.
    /// </summary>
    [TestMethod]
    public void LinearAnalysisContinuesAfterAnInlineHintConflictsWithCode()
    {
        AnalysisProject project = new([0x20, 0x00, 0x90, 0xEA, 0xDB, 0xEA], 0x12FFFC, W65C816Isa.Set)
        {
            Mode = DisassemblyMode.Linear
        };

        project.Regions.Add(new(0x12FFFF, 1, AnalysisRegionKind.Code));
        project.Calls[0x129000] = AnalysisCall.InlineBytes(1);

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().ContainSingle().Which.Code.Should().Be("RCDIS007");
        result.Instructions.Select(instruction => instruction.Address).Should()
            .Equal(0x120000u, 0x120001u, 0x12FFFCu, 0x12FFFFu);

        result.Regions.Should().NotContain(region => region.Kind == AnalysisRegionKind.Data);
        Reassemble(result);
    }

    /// <summary>
    ///  An incomplete inline argument supplies no boundary, but cannot undo explicit code ownership.
    /// </summary>
    /// <param name="terminated">Whether a terminator is required.</param>
    /// <param name="pinCode">Whether the caller reserves the entire image as code.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(false, true)]
    [DataRow(true, true)]
    public void IncompleteInlineHintsRespectExplicitCode(bool terminated, bool pinCode)
    {
        AnalysisProject project = new([0x20, 0x00, 0x90, 0xEA, 0xDB], 0x128000, W65C816Isa.Set)
        {
            Mode = pinCode ? DisassemblyMode.Flow : DisassemblyMode.Linear
        };

        project.Calls[0x129000] = terminated ? AnalysisCall.InlineZeroTerminated : AnalysisCall.InlineBytes(3);
        if (pinCode) { project.Regions.Add(new(0x128000, 5, AnalysisRegionKind.Code)); }

        DisassemblyResult result = Disassembler.Analyze(project);

        result.Diagnostics.Should().ContainSingle().Which.Code.Should().Be("RCDIS007");
        result.Instructions.Select(instruction => instruction.Address).Should()
            .Equal(pinCode ? [0x128000u, 0x128003u, 0x128004u] : [0x128000u]);

        if (!pinCode) { result.ExportSource().Should().Contain("\n    .byte $EA, $DB\n"); }
        Reassemble(result);
    }

    private static AssemblyResult Reassemble(DisassemblyResult result)
    {
        result.Success.Should().BeTrue();
        AssemblyResult assembly = s_assembler.AssembleWithLoadRanges(result.ToAssemblyProject(), result.Options);
        assembly.Diagnostics.Should().BeEmpty();
        assembly.Sections.Single().Bytes.ToArray().Should().Equal(result.Image.ToArray());
        return assembly;
    }
}
