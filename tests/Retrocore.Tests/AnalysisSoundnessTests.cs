// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Isa;
using Retrocore.Machines;

namespace Retrocore.Tests;

/// <summary>
///  The routine analysis never claims what the code does not do: a register kept that a path changes, a branch
///  fixed that can go the other way, or a return the stack does not allow. Each case is code that once fooled it.
/// </summary>
[TestClass]
public class AnalysisSoundnessTests
{
    /// <summary>
    ///  Stateless analysis cannot match a partial variable-width frame as if it were the complete frame.
    /// </summary>
    /// <param name="effect">An optional mode-dependent addition to a fixed push or pull.</param>
    /// <param name="incompleteAt">Where analysis must stop, or null for a fixed frame.</param>
    [TestMethod]
    [DataRow("", null)]
    [DataRow("effects :Save reads A S writes S push m", 0x1000)]
    [DataRow("effects :Restore reads S writes A S pull x", 0x1001)]
    public void UnknownStackWidthsDoNotProveAReturn(string effect, int? incompleteAt)
    {
        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            registers A:8 S:16 P:8
            flags P Z=1
            stack S
            flow return RET
            effects SAVE reads A S writes S push 1
            effects RESTORE reads S writes A S pull 1
            effects RET reads S writes S pull 2
            {{effect}}
            [forms]
            Save ""
            Restore ""
            Implied ""
            [Cpu]
            10 SAVE Save
            11 RESTORE Restore
            12 RET Implied
            """).InstructionSets["Cpu"];

        AnalysisRoutineSummary summary = AnalyzeEffects(set, [0x10, 0x11, 0x12]);
        if (incompleteAt is { } address)
        {
            summary.Incomplete.Should().Contain("CPU mode");
            summary.IncompleteAt.Should().Be((ushort)address);
            summary.Returns.Should().BeFalse();
            summary.ChangesCallerStack.Should().BeTrue();
        }
        else
        {
            summary.Incomplete.Should().BeNull();
            summary.Returns.Should().BeTrue();
            summary.ChangesCallerStack.Should().BeFalse();
        }
    }

    /// <summary>
    ///  An explicitly sized effect part can overwrite a byte saved at the next address.
    /// </summary>
    /// <param name="bits">The register's declared width.</param>
    /// <param name="offset">The low byte of the store below the saved byte at $0100.</param>
    /// <param name="alias">Whether the width is declared as an alias rather than a register.</param>
    /// <param name="kept">Whether the byte was outside the store.</param>
    [TestMethod]
    [DataRow(16, (byte)0xFF, true, false)]
    [DataRow(24, (byte)0xFE, true, false)]
    [DataRow(16, (byte)0xFF, false, false)]
    [DataRow(16, (byte)0xFE, true, true)]
    public void StoresUseExplicitEffectRegisterWidths(int bits, byte offset, bool alias, bool kept)
    {
        string storage = alias ? "W:32" : $"Stored:{bits}";
        string part = alias ? $"register-alias Stored W 0 {bits}\nregister-alias High W {bits} {32 - bits}\nparts W=Stored,High" : "";
        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            registers A:8 {{storage}} P:8
            flags P Z=1
            {{part}}
            access write SAVE STORE
            access read LOAD
            flow return RET
            effects SAVE reads A
            effects STORE reads Stored
            effects LOAD writes A
            effects RET none
            [forms]
            Address "{}" fields=word memory
            Implied ""
            [Cpu]
            10 SAVE Address
            11 STORE Address
            12 LOAD Address
            20 RET Implied
            """).InstructionSets["Cpu"];

        AnalysisRoutineSummary summary = AnalyzeEffects(set, [0x10, 0x00, 0x01, 0x11, offset, 0x00, 0x12, 0x00, 0x01, 0x20]);
        summary.Returns.Should().BeTrue();
        summary.Incomplete.Should().BeNull();
        ((summary.KeptRegisters & set.Description.RegisterMask("A")) != 0).Should().Be(kept);
    }

    /// <summary>
    ///  A bank-dependent store cannot verify a register saved at a fixed address.
    /// </summary>
    /// <param name="addressing">The store's address layout.</param>
    [TestMethod]
    [DataRow("direct")]
    [DataRow("displacement")]
    [DataRow("banked")]
    [DataRow("wrapped")]
    [DataRow("wide")]
    public void RoutineStoresDoNotTreatUnsupportedAddressesAsFixed(string addressing)
    {
        string geometry = addressing switch
        {
            "wrapped" => "pc-wrap-bits 8",
            "wide" => "address-bits 24",
            _ => ""
        };

        string operand = addressing switch
        {
            "banked" => "byte memory bank=dbr",
            "displacement" => "disp8 memory",
            _ => "word memory"
        };

        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            {{geometry}}
            registers A:8 B:8 P:8
            flags P Z=1
            access write SAVE STORE
            access read LOAD
            flow return RET
            effects SAVE reads A
            effects STORE reads B
            effects LOAD writes A
            effects RET none
            [forms]
            Address "{}" fields=word memory
            Store "{}" fields={{operand}}
            Implied ""
            [Cpu]
            10 SAVE Address
            11 STORE Store
            12 LOAD Address
            20 RET Implied
            """).InstructionSets["Cpu"];

        byte[] image = addressing is "banked" or "displacement"
            ? [0x10, 0x80, 0x30, 0x11, 0x80, 0x12, 0x80, 0x30, 0x20]
            : [0x10, 0x80, 0x30, 0x11, 0x80, 0x30, 0x12, 0x80, 0x30, 0x20];

        AnalysisRoutineSummary summary = AnalyzeEffects(set, image);
        (summary.KeptRegisters & set.Description.RegisterMask("A")).Should().Be(0);
        if (addressing is "direct" or "displacement")
        {
            summary.Incomplete.Should().BeNull();
            summary.Returns.Should().BeTrue();
        }
        else
        {
            summary.Incomplete.Should().Contain("flat 16-bit");
            summary.Returns.Should().BeFalse();
            summary.ChangesCallerStack.Should().BeTrue();
        }
    }

    /// <summary>
    ///  The patch scan must not invent a fixed 16-bit write from unsupported addressing.
    /// </summary>
    /// <param name="geometry">The address or PC geometry, if overridden.</param>
    /// <param name="fields">The store operand's field and bank qualifier.</param>
    /// <param name="hex">The complete encoded store.</param>
    /// <param name="address">The first byte known to be written, or zero when unknown.</param>
    /// <param name="count">The statically reported footprint.</param>
    [TestMethod]
    [DataRow("", "word", "108030", 0x3080, 2)]
    [DataRow("", "word bank=dbr", "108030", 0, 0)]
    [DataRow("pc-wrap-bits 8", "word", "108030", 0, 0)]
    [DataRow("address-bits 24", "long", "10563412", 0, 0)]
    public void PatchScanDoesNotInventFixedWrites(string geometry, string fields, string hex, int address, int count)
    {
        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            {{geometry}}
            access write STORE
            [forms]
            Address "{}" fields={{fields}} memory
            [Cpu]
            10 STORE Address
            """).InstructionSets["Cpu"];

        Disassembler.TryDecode(Convert.FromHexString(hex), 0x1000, set, out DisassembledInstruction store).Should().BeTrue();
        AnalysisRoutineEngine engine = new(set, new byte[0x10000], new bool[0x10000], _ => null, _ => null);
        engine.StoredBytes(store).Should().Be((address, count, false));
    }

    /// <summary>
    ///  One pull does not balance an instruction that may push repeatedly.
    /// </summary>
    /// <param name="repeats">Whether the push can execute more than once.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ARepeatDoesNotProveAStackBalancedReturn(bool repeats)
    {
        string repeat = repeats ? "flow repeat SAVE" : "";
        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            registers A:8 S:16 P:8
            flags P Z=1
            stack S
            {{repeat}}
            flow return RET
            effects SAVE reads A S writes S push 1
            effects RESTORE reads S writes A S pull 1
            effects RET reads S writes S pull 2
            [forms]
            Implied ""
            [Cpu]
            10 SAVE Implied
            11 RESTORE Implied
            12 RET Implied
            """).InstructionSets["Cpu"];

        AnalysisRoutineSummary summary = AnalyzeEffects(set, [0x10, 0x11, 0x12]);
        if (repeats)
        {
            summary.Incomplete.Should().Contain("repeat");
            summary.IncompleteAt.Should().Be(0x1000);
            summary.Returns.Should().BeFalse();
            summary.ChangesCallerStack.Should().BeTrue();
        }
        else
        {
            summary.Incomplete.Should().BeNull();
            summary.Returns.Should().BeTrue();
            summary.ChangesCallerStack.Should().BeFalse();
        }
    }

    /// <summary>
    ///  A caller cannot trust its saved frame across a repeated store through its stack.
    /// </summary>
    /// <param name="repeats">Whether the callee can execute the access repeatedly.</param>
    /// <param name="writes">Whether the callee can write through the stack pointer.</param>
    /// <param name="wrapper">Whether a frameless routine calls the callee.</param>
    [TestMethod]
    [DataRow(false, true, false)]
    [DataRow(true, true, false)]
    [DataRow(true, false, false)]
    [DataRow(true, true, true)]
    [DataRow(true, false, true)]
    [DataRow(false, false, true)]
    public void RepeatedStoresDoNotPreserveTheCallersStack(bool repeats, bool writes, bool wrapper)
    {
        IsaDescription description = AccessRoutineIsa(repeats, writes, Retrocore.Cpu.M6809.M6809PostbyteCodec.Instance);
        InstructionSet set = description.InstructionSets["Cpu"];
        byte postbyte = wrapper ? (byte)0x64 : (byte)0x62;
        AnalysisRoutineSummary summary = AnalyzeAccessCaller(set, wrapper, postbyte);

        bool incompleteStack = writes || repeats;
        summary.ChangesCallerStack.Should().Be(incompleteStack);
        summary.Returns.Should().Be(!incompleteStack);
    }

    /// <summary>
    ///  An unexamined continuation can write the caller's stack even after a read-only instruction.
    /// </summary>
    /// <param name="prefixKind">The instruction before the store.</param>
    /// <param name="wrapper">Whether a frameless wrapper calls the routine.</param>
    [TestMethod]
    [DataRow("repeat", false)]
    [DataRow("repeat", true)]
    [DataRow("mode", true)]
    [DataRow("plain", false)]
    public void AnUnexaminedContinuationDoesNotPreserveTheCallersStack(string prefixKind, bool wrapper)
    {
        IsaDescription description = AccessRoutineIsa(
            repeats: false,
            writes: true,
            Retrocore.Cpu.M6809.M6809PostbyteCodec.Instance,
            repeatPrefix: prefixKind == "repeat");

        ReadOnlySpan<byte> prefix = prefixKind == "mode" ? [0x15, 0x00, 0x00] : [0x16, 0x84];
        byte postbyte = wrapper ? (byte)0x64 : (byte)0x62;
        AnalysisRoutineSummary summary = AnalyzeAccessCaller(description.InstructionSets["Cpu"], wrapper, postbyte, prefix);
        summary.ChangesCallerStack.Should().BeTrue();
        summary.Returns.Should().BeFalse();
    }

    /// <summary>
    ///  A documented leaf still carries an unbounded stack effect through a frameless wrapper.
    /// </summary>
    /// <param name="repeats">Whether the leaf's store has an unexamined continuation.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void DocumentedCalleesRetainUnboundedStackEffects(bool repeats)
    {
        IsaDescription description = AccessRoutineIsa(repeats, writes: repeats, Retrocore.Cpu.M6809.M6809PostbyteCodec.Instance);
        const string Path = "DocumentedStackEffect.asm";
        const string Source = """
            .cpu Cpu
            .org $1000
            ;; Saves and restores the caller's accumulator.
            ;; Keeps: A
            Outer:
                SAVE
                CALL Wrapper
                RESTORE
                RET
            Wrapper:
                CALL Leaf
                RET
            ;; Accesses a cell on the stack.
            ;; Keeps: B
            Leaf:
                ACCESS 4,S
                RET
            """;

        AssemblyResult result = new Retrocore.Assembler.Assembler(description.InstructionSets)
            .Assemble(new AssemblySource(Source, Path), new AssemblyOptions("Cpu", 0x1000, 0x20));

        result.Diagnostics.Should().BeEmpty();
        DocumentationSet docs = DocumentationSet.Create([DocumentationParser.Parse(Source, Path)], result);
        AnalysisContracts contracts = new(result, docs, description.InstructionSets["Cpu"]);
        contracts.Check();
        AnalysisRoutineSummary summary = contracts.Analyzed(0x1000) ?? throw new AssertFailedException("No outer summary.");
        summary.ChangesCallerStack.Should().Be(repeats);
        summary.Returns.Should().Be(!repeats);
    }

    /// <summary>
    ///  A decoded stack-pointer postincrement with missing effects cannot certify a caller's saved frame.
    /// </summary>
    /// <param name="repeats">Whether the access can repeat.</param>
    /// <param name="otherEffects">Whether the codec can describe other postbytes.</param>
    [TestMethod]
    [DataRow(true, true)]
    [DataRow(true, false)]
    [DataRow(false, true)]
    public void MissingPostbyteEffectsDoNotPreserveTheCallersStack(bool repeats, bool otherEffects)
    {
        IsaDescription description = AccessRoutineIsa(repeats, writes: false, new SparseM6809EffectsCodec(otherEffects));
        InstructionSet set = description.InstructionSets["Cpu"];
        AnalysisRoutineSummary summary = AnalyzeAccessCaller(set, wrapper: true, postbyte: 0xE0);
        summary.ChangesCallerStack.Should().BeTrue();
        summary.Returns.Should().BeFalse();

        byte[] image = [0x14, 0xE0];
        Disassembler.TryDecode(image, 0x1000, set, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.Effects.IsKnown.Should().BeFalse();
        InstructionDocs.FlagsOf(in instruction).Should().Be("unknown");
        Disassembler.TryDecode([0x14, 0x84], 0x1000, set, out DisassembledInstruction other).Should().BeTrue();
        other.Effects.IsKnown.Should().Be(otherEffects);

        DisassemblyResult result = Disassembler.Analyze(new(image, 0x1000, set));
        AssemblyResult assembled = new Retrocore.Assembler.Assembler(description.InstructionSets)
            .Assemble(new AssemblySource(result.ExportSource()), result.Options);

        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    private static IsaDescription AccessRoutineIsa(bool repeats, bool writes, PostbyteCodec codec, bool repeatPrefix = false)
    {
        string repeat = repeats ? "flow repeat ACCESS" : repeatPrefix ? "flow repeat READ" : "";
        string access = writes ? "write" : "read";
        return IsaParser.Parse(
            $$"""
            [isa]
            endian big
            registers A:8 B:8 S:16 CC:8
            flags CC Z=2
            stack S
            {{repeat}}
            flow call CALL
            flow return RET
            access {{access}} ACCESS
            effects SAVE reads A S writes S push 1
            effects RESTORE reads S writes A S pull 1
            effects CALL reads S writes S push 2
            effects RET reads S writes S pull 2
            effects ACCESS reads A
            effects MODE writes A
            effects READ reads A
            [forms]
            Implied ""
            Indexed "{}" fields=indexed memory indexed
            Address "{}" fields=word memory
            Immediate "#{}" fields=m
            [Cpu]
            10 SAVE Implied
            11 CALL Address
            12 RESTORE Implied
            13 RET Implied
            14 ACCESS Indexed
            15 MODE Immediate
            16 READ Indexed
            """,
            _ => codec);
    }

    private static AnalysisRoutineSummary AnalyzeAccessCaller(
        InstructionSet set,
        bool wrapper,
        byte postbyte,
        ReadOnlySpan<byte> prefix = default)
    {
        byte[] image = wrapper
            ? [0x10, 0x11, 0x10, 0x06, 0x12, 0x13, 0x11, 0x10, 0x0A, 0x13, .. prefix, 0x14, postbyte, 0x13]
            : [0x10, 0x11, 0x10, 0x06, 0x12, 0x13, .. prefix, 0x14, postbyte, 0x13];

        return AnalyzeEffects(set, image, calleeAddress: 0x1006, nestedCalleeAddress: wrapper ? (ushort)0x100A : null);
    }

    private static AnalysisRoutineSummary AnalyzeEffects(
        InstructionSet set,
        ReadOnlySpan<byte> image,
        ushort? calleeAddress = null,
        ushort? nestedCalleeAddress = null)
    {
        const ushort Origin = 0x1000;
        byte[] memory = new byte[0x10000];
        bool[] defined = new bool[memory.Length];
        image.CopyTo(memory.AsSpan(Origin));
        Array.Fill(defined, value: true, Origin, image.Length);
        AnalysisRoutineEngine? engine = null;
        AnalysisRoutineSummary? Callee(ushort address) => address == calleeAddress || address == nestedCalleeAddress
            ? (engine ?? throw new InvalidOperationException("The routine engine is not initialized.")).Analyze(address)
            : null;

        engine = new AnalysisRoutineEngine(set, memory, defined, Callee, _ => null);
        return engine.Analyze(Origin);
    }

    /// <summary>
    ///  A store through a pointer may change any byte of memory, as the Z80's <c>LD [HL],B</c> does.
    /// </summary>
    [TestMethod]
    public void StoresThroughPointersForgetMemory()
    {
        const string Source = """
            ;; Saves A in memory, then stores B over it through HL.
            ;; Keeps: A
            Pointer:
                ld [$4000],a
                ld hl,$4000
                ld [hl],b
                ld a,[$4000]
                ret
            """;

        NotKept(Source, "Z80", "A");
    }

    /// <summary>
    ///  An indexed store may land on any byte from its base, not just the base.
    /// </summary>
    [TestMethod]
    public void IndexedStoresAreNotFixed()
    {
        const string Source = """
            ;; Saves A at $11, then stores Y at $10 plus X, which may be $11.
            ;; Keeps: A
            Indexed:
                sta $11
                sty $10,x
                lda $11
                rts
            """;

        NotKept(Source, "Mos6502", "A");
    }

    /// <summary>
    ///  An MC6800 indexed store can patch code even though its operand is only an offset.
    /// </summary>
    [TestMethod]
    public void M6800IndexedStoresCannotVerifyPatchedCode()
    {
        const string Source = """
            ;; Replaces the following NOP with CLC.
            ;; Keeps: carry
            PatchCode:
                ldx #Patch
                ldaa #$0C
                staa 0,x
            Patch:
                nop
                rts
            """;

        foreach (MemoryMap? map in new MemoryMap?[] { MemoryMap.AllRam, null })
        {
            (AnalysisContracts contracts, _) = Analyze(Source, "M6800", map);
            AnalysisRoutineSummary summary = contracts.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.");
            summary.Incomplete.Should().NotBeNull();
        }

        (AnalysisContracts rom, _) = Analyze(Source, "M6800", MemoryMap.Uniform(MemoryKind.Rom));
        (rom.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.")).Incomplete.Should().BeNull();
    }

    /// <summary>
    ///  An indexed store can patch a separately documented routine before it is called.
    /// </summary>
    [TestMethod]
    public void M6800IndexedWritesCanPatchAnotherRoutine()
    {
        const string Source = """
            ;; Keeps B across the call.
            ;; Keeps: B
            Entry:
                ldx #Work
                ldaa #$5F
                staa 0,x
                bsr Work
                rts

            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            """;

        foreach (MemoryMap? map in new MemoryMap?[] { MemoryMap.AllRam, null })
        {
            (_, AnalysisContractReport report) = Analyze(Source, "M6800", map);
            report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
            report.Checked.Should().Be(0);
        }

        (_, AnalysisContractReport rom) = Analyze(Source, "M6800", MemoryMap.Uniform(MemoryKind.Rom));
        rom.Checked.Should().Be(2);
    }

    /// <summary>
    ///  Adding or removing an indexed writer invalidates cached analyses of code it may patch.
    /// </summary>
    /// <param name="writer">A writer with a known target or an unknown index.</param>
    [TestMethod]
    [DataRow("ldx #Work\n    staa 0,x")]
    [DataRow("ldx #Work\n    .byte $A7,$00")]
    [DataRow("ldx #(Work-1)\n    stx 1,x")]
    [DataRow("staa 0,x")]
    [DataRow("inc 0,x")]
    public void M6800IndexedWriterInvalidatesOtherRoutineCache(string writer)
    {
        const string Source = """
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            """;

        AnalysisRoutineCache cache = new();
        cache.Begin();
        (_, AnalysisContractReport first) = Analyze(Source, "M6800", map: null, cache);
        cache.End();
        first.Checked.Should().Be(1);

        cache.Begin();
        (_, AnalysisContractReport second) = Analyze(Source + $"\nWriter:\n    {writer}\n    rts\n", "M6800", map: null, cache);
        cache.End();
        second.Checked.Should().Be(0);
        second.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));

        cache.Begin();
        (_, AnalysisContractReport third) = Analyze(Source, "M6800", map: null, cache);
        cache.End();
        third.Checked.Should().Be(1);
    }

    /// <summary>
    ///  A second writer can change the instruction that was used to prove an indexed target.
    /// </summary>
    [TestMethod]
    public void M6800PatchedIndexLoadCannotConstrainAnotherWrite()
    {
        const string Source = """
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            Writer:
                ldx #$4000
                staa 0,x
                rts
            Patcher:
                ldx #(Writer+1)
                staa 0,x
                rts
            """;

        (_, AnalysisContractReport report) = Analyze(Source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(0);
        report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  A writer in one of two overlapping code images can still patch a routine outside the overlap.
    /// </summary>
    [TestMethod]
    public void M6800OverlappingIndexedWriterCannotBeIgnored()
    {
        const string Source = """
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            .logicalorg $2000
            Writer:
                staa 0,x
            .logicalorg $2000
            Other:
                nop
            """;

        (_, AnalysisContractReport report) = Analyze(Source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(0);
        report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Identical stores in overlapping images cannot take X from the other image's different load.
    /// </summary>
    [TestMethod]
    public void M6800OverlappingIndexLoadsCannotConstrainAWritingImage()
    {
        const string Source = """
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            .logicalorg $2000
                ldx #$4000
                staa 0,x
                rts
            .logicalorg $2000
                ldx #Work
                staa 0,x
                rts
            """;

        (_, AnalysisContractReport report) = Analyze(Source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(0);
        report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Code can execute an indexed store assembled as bytes, but a table and an immediate operand are not stores.
    /// </summary>
    [TestMethod]
    public void M6800ByteEmittedIndexedWritersAreFollowedAsCode()
    {
        const string Work = """
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            """;

        const string Writer = """
            Writer:
                ldx #Work
                ldaa #$5F
                .byte $A7,$00
                bsr Work
                rts
            """;

        foreach (MemoryMap? map in new MemoryMap?[] { MemoryMap.AllRam, null })
        {
            (_, AnalysisContractReport report) = Analyze(Work + "\n" + Writer, "M6800", map);
            report.Checked.Should().Be(0);
            report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
        }

        const string Table = """
            Table:
                .byte $A7,$00
            """;

        (_, AnalysisContractReport table) = Analyze(Work + "\n" + Table, "M6800", MemoryMap.AllRam);
        table.Checked.Should().Be(1);

        const string Immediate = """
            Other:
                nop
                .byte $86,$A7
                rts
            """;

        (_, AnalysisContractReport immediate) = Analyze(Work + "\n" + Immediate, "M6800", MemoryMap.AllRam);
        immediate.Checked.Should().Be(1);

        const string Documented = """
            ;; May write through X.
            ;; Keeps: B
            .proc RawWriter
                .byte $A7,$00
                rts
            .endproc
            """;

        (_, AnalysisContractReport documented) = Analyze(Work + "\n" + Documented, "M6800", MemoryMap.AllRam);
        documented.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));

        const string Branch = """
            Writer:
                bra Raw
            Raw:
                .byte $A7,$00
                rts
            """;

        (_, AnalysisContractReport branch) = Analyze(Work + "\n" + Branch, "M6800", MemoryMap.AllRam);
        branch.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  A hardware vector can enter a handler made entirely of byte directives.
    /// </summary>
    /// <param name="vector">The MC6800 vector pointing to the handler.</param>
    /// <param name="split">Whether the vector bytes are assembled by separate directives.</param>
    [TestMethod]
    [DataRow("$FFF8", false)]
    [DataRow("$FFF8", true)]
    [DataRow("$FFFA", false)]
    [DataRow("$FFFC", false)]
    [DataRow("$FFFE", false)]
    public void M6800VectorsCanReachByteEmittedWriters(string vector, bool split)
    {
        string pointer = split ? ".byte >Handler\n    .byte <Handler" : ".dbyt Handler";
        string source = $$"""
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            Handler:
                .byte $CE, >Work, <Work, $86, $5F, $A7, $00, $3B
            .logicalorg {{vector}}
                {{pointer}}
            """;

        (_, AnalysisContractReport ram) = Analyze(source, "M6800", MemoryMap.AllRam);
        ram.Checked.Should().Be(0);
        ram.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));

        MemoryMap protectedWork = MemoryMap.FromRanges([(0, 0xFFFF, MemoryKind.Ram), (0x1000, 0x1001, MemoryKind.Rom)]);
        (_, AnalysisContractReport rom) = Analyze(source, "M6800", protectedWork);
        rom.Checked.Should().Be(1);

        (_, AnalysisContractReport table) = Analyze(source.Replace(vector, "$2000", StringComparison.Ordinal), "M6800", MemoryMap.AllRam);
        table.Checked.Should().Be(1);
    }

    /// <summary>
    ///  Changing a vector may redirect an interrupt to a writer that was not previously reachable.
    /// </summary>
    [TestMethod]
    public void M6800PatchedVectorsCanReachByteEmittedWriters()
    {
        const string Source = """
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            Patcher:
                ldaa #$21
                staa $FFF8
                rts
            .logicalorg $2000
            SafeHandler:
                .byte $3B
            .logicalorg $2100
            Writer:
                .byte $CE, >Work, <Work, $86, $5F, $A7, $00, $3B
            .logicalorg $FFF8
                .dbyt SafeHandler
            """;

        (_, AnalysisContractReport report) = Analyze(Source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(0);
        report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  A program can install an interrupt handler even when its source does not initialize the vector.
    /// </summary>
    /// <param name="write">The store that changes one of the hardware vector pairs.</param>
    [TestMethod]
    [DataRow("stx $FFF8")]
    [DataRow("stx $FFFA")]
    [DataRow("stx $FFFC")]
    [DataRow("stx $FFFE")]
    [DataRow("staa $FFF9")]
    [DataRow("ldx #$FFF8\n    staa 0,x")]
    public void M6800CanInstallAnUnassembledVector(string write)
    {
        string source = $$"""
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            Installer:
                ldx #Handler
                {{write}}
                wai
                bsr Work
                rts
            Handler:
                .byte $CE, >Work, <Work, $86, $5F, $A7, $00, $3B
            """;

        (_, AnalysisContractReport ram) = Analyze(source, "M6800", MemoryMap.AllRam);
        ram.Checked.Should().Be(0);
        ram.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));

        MemoryMap protectedWork = MemoryMap.FromRanges([(0, 0xFFFF, MemoryKind.Ram), (0x1000, 0x1001, MemoryKind.Rom)]);
        (_, AnalysisContractReport rom) = Analyze(source, "M6800", protectedWork);
        rom.Checked.Should().Be(1);
    }

    /// <summary>
    ///  Conflicting vector images cannot prove that the active handler is harmless.
    /// </summary>
    [TestMethod]
    public void M6800OverlappingVectorsCannotHideAWriter()
    {
        const string Source = """
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            .logicalorg $2000
            SafeHandler:
                .byte $3B
            .logicalorg $2100
            Writer:
                .byte $CE, >Work, <Work, $86, $5F, $A7, $00, $3B
            .logicalorg $FFF8
                .dbyt SafeHandler
            .logicalorg $FFF8
                .dbyt Writer
            """;

        (_, AnalysisContractReport report) = Analyze(Source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(0);
        report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Code that overlays vector data in the logical image cannot hide a different loaded vector.
    /// </summary>
    /// <param name="overlay">The code or data occupying the vector's logical address.</param>
    /// <param name="first">Whether the overlay is assembled before the vector.</param>
    [TestMethod]
    [DataRow("bra $FFFA", false)]
    [DataRow("bra $FFFA", true)]
    [DataRow(".byte $20,$00", false)]
    public void M6800CodeOverlaysCannotHideAVector(string overlay, bool first)
    {
        string initial = first ? overlay : ".dbyt Writer";
        string later = first ? ".dbyt Writer" : overlay;
        string source = $$"""
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            .logicalorg $2100
            Writer:
                .byte $CE, >Work, <Work, $86, $5F, $A7, $00, $3B
            .logicalorg $FFF8
                {{initial}}
            .logicalorg $FFF8
                {{later}}
            """;

        (_, AnalysisContractReport report) = Analyze(source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(0);
        report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  A vector may reach one of several different handler images at the same logical address.
    /// </summary>
    /// <param name="address">The logical address overlaid by the second image.</param>
    /// <param name="overlay">The conflicting data or instruction.</param>
    [TestMethod]
    [DataRow("$2100", ".byte $3B")]
    [DataRow("$2101", ".byte $00")]
    [DataRow("$2100", "rti")]
    public void M6800AmbiguousVectorHandlersCannotHideAWriter(string address, string overlay)
    {
        string source = $$"""
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            .section HANDLER, $2100, $100
            Handler:
                .byte $CE, >Work, <Work, $86, $5F, $A7, $00, $3B
            .section OVERLAY, $3000, $100
            .logicalorg {{address}}
                {{overlay}}
            .logicalorg
            .section VECTOR, $FFF8, 2
                .dbyt Handler
            """;

        (_, AnalysisContractReport separate) = Analyze(
            source.Replace($".logicalorg {address}", ".logicalorg $2200", StringComparison.Ordinal), "M6800", MemoryMap.AllRam);

        separate.Checked.Should().Be(0);

        (_, AnalysisContractReport ram) = Analyze(source, "M6800", MemoryMap.AllRam);
        ram.Checked.Should().Be(0);
        ram.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));

        MemoryMap protectedWork = MemoryMap.FromRanges([(0, 0xFFFF, MemoryKind.Ram), (0x1000, 0x1001, MemoryKind.Rom)]);
        (_, AnalysisContractReport rom) = Analyze(source, "M6800", protectedWork);
        rom.Checked.Should().Be(1);
    }

    /// <summary>
    ///  An indexed call or jump can reach a writer made entirely of byte directives.
    /// </summary>
    /// <param name="transfer">The indexed call or jump.</param>
    [TestMethod]
    [DataRow("jsr 0,x")]
    [DataRow("jmp 0,x")]
    public void M6800IndexedTransfersCanReachByteEmittedWriters(string transfer)
    {
        string source = $$"""
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            Dispatch:
                ldx #RawWriter
                {{transfer}}
                rts
            RawWriter:
                .byte $CE, >Work, <Work, $86, $5F, $A7, $00, $39
            """;

        (_, AnalysisContractReport report) = Analyze(source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(0);
        report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));

        string safe = source.Replace(
            ".byte $CE, >Work, <Work, $86, $5F, $A7, $00, $39", ".byte $39", StringComparison.Ordinal);

        (_, AnalysisContractReport harmless) = Analyze(safe, "M6800", MemoryMap.AllRam);
        harmless.Checked.Should().Be(1);
    }

    /// <summary>
    ///  A transfer can enter a store after the load used to infer its X value, even without a label there.
    /// </summary>
    /// <param name="transfer">The call or jump to the equated store address.</param>
    [TestMethod]
    [DataRow("jsr $80,x")]
    [DataRow("jmp $80,x")]
    [DataRow(".byte $BD\n    .byte >Store\n    .byte <Store")]
    public void M6800TransfersCannotBypassAnIndexProof(string transfer)
    {
        string source = $$"""
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            Writer:
                ldx #$4000
            Store = *
                staa Work-Store+$80,x
                rts
            Dispatch:
                ldx #(Store-$80)
                ldaa #$5F
                {{transfer}}
                rts
            """;

        (_, AnalysisContractReport report) = Analyze(source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(0);
        report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  A later-discovered entry invalidates an indexed transfer resolved earlier in the scan.
    /// </summary>
    [TestMethod]
    public void M6800IndexedTransferProofsAreRecheckedAfterDiscoveringEntries()
    {
        const string Source = """
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            .logicalorg $2000
            First:
                ldx #$4000
            Call = *
                jsr 0,x
                rts
            Second:
                ldx #(Call-$80)
                jmp $80,x
            .logicalorg Call-$80
            Writer:
                .byte $CE, >Work, <Work, $86, $5F, $A7, $00, $39
            """;

        (_, AnalysisContractReport report) = Analyze(Source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(0);
        report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  An unknown indexed transfer may reach code that changes writable routines, but cannot change ROM.
    /// </summary>
    /// <param name="transfer">The indexed call or jump.</param>
    [TestMethod]
    [DataRow("jsr 0,x")]
    [DataRow("jmp 0,x")]
    public void M6800UnknownIndexedTransfersLeaveWritableCodeUnverified(string transfer)
    {
        string source = $$"""
            ;; Preserves B.
            ;; Keeps: B
            Work:
                nop
                rts
            Dispatch:
                {{transfer}}
                rts
            """;

        (_, AnalysisContractReport ram) = Analyze(source, "M6800", MemoryMap.AllRam);
        ram.Checked.Should().Be(0);
        ram.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));

        MemoryMap protectedWork = MemoryMap.FromRanges([(0, 0xFFFF, MemoryKind.Ram), (0x1000, 0x1001, MemoryKind.Rom)]);
        (_, AnalysisContractReport rom) = Analyze(source, "M6800", protectedWork);
        rom.Checked.Should().Be(1);
    }

    /// <summary>
    ///  A store that changes an instruction's opcode may create another indexed writer.
    /// </summary>
    /// <param name="store">An indexed or direct store to the opcode.</param>
    [TestMethod]
    [DataRow("staa 0,x")]
    [DataRow("staa WriteSite")]
    [DataRow(".byte $B7, >WriteSite, <WriteSite")]
    public void M6800PatchedOpcodesCanCreateIndexedWriters(string store)
    {
        string source = $$"""
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            Patcher:
                ldx #WriteSite
                ldaa #$A7
                {{store}}
                ldx #Work
                ldaa #$5F
                bsr WriteSite
                bsr Work
                rts
            WriteSite:
                ldaa 0,x
                rts
            """;

        (_, AnalysisContractReport ram) = Analyze(source, "M6800", MemoryMap.AllRam);
        ram.Checked.Should().Be(0);
        ram.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));

        MemoryMap protectedWork = MemoryMap.FromRanges([(0, 0xFFFF, MemoryKind.Ram), (0x1000, 0x1001, MemoryKind.Rom)]);
        (_, AnalysisContractReport rom) = Analyze(source, "M6800", protectedWork);
        rom.Checked.Should().Be(1);
    }

    /// <summary>
    ///  A byte store to data just before code leaves the code unchanged; a word store reaches it.
    /// </summary>
    /// <param name="store">A byte or word store to the data.</param>
    /// <param name="checkedCount">Whether the routine remains verifiable.</param>
    [TestMethod]
    [DataRow("staa Data", 1)]
    [DataRow("sts Data", 0)]
    public void M6800DirectStoresRespectTheirWidth(string store, int checkedCount)
    {
        string source = $$"""
            Data:
                .byte 0
            ;; Preserves B.
            ;; Keeps: B
            Work:
                nop
                rts
            Writer:
                {{store}}
                rts
            """;

        (_, AnalysisContractReport report) = Analyze(source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(checkedCount);
    }

    /// <summary>
    ///  A different CPU's bytes cannot supply an X-load proof to an MC6800 store.
    /// </summary>
    [TestMethod]
    public void M6800IndexProofStopsAtAnotherCpu()
    {
        const string Source = """
            .cpu M6800
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            .cpu Mos6502
                dec a:$0040
            .cpu M6800
                staa 0,x
                rts
            """;

        (_, AnalysisContractReport report) = Analyze(Source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(0);
        report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  A transfer into foreign-CPU code cannot prove that the code after it leaves a routine intact.
    /// </summary>
    [TestMethod]
    public void M6800ForeignCpuTransferCanReachByteEmittedWriters()
    {
        const string Source = """
            .cpu M6800
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            Dispatch:
                jsr Handler
                rts
            .cpu M6809
            Handler:
                lda #$5F
                .byte $CE, >Work, <Work, $A7, $00, $39
            """;

        (_, AnalysisContractReport ram) = Analyze(Source, "M6800", MemoryMap.AllRam);
        ram.Checked.Should().Be(0);
        ram.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));

        (_, AnalysisContractReport rom) = Analyze(Source, "M6800", MemoryMap.Uniform(MemoryKind.Rom));
        rom.Checked.Should().Be(1);
    }

    /// <summary>
    ///  A byte-emitted instruction may take its operands from another CPU's instructions.
    /// </summary>
    [TestMethod]
    public void M6800ByteInstructionCannotCrossIntoForeignCpuCode()
    {
        const string Source = """
            .cpu M6800
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            Dispatch:
                nop
                .byte $BD
            .cpu M6809
                nop
                sync
            .logicalorg $1213
            Writer:
                .byte $CE, >Work, <Work, $86, $5F, $A7, $00, $39
            """;

        (_, AnalysisContractReport report) = Analyze(Source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(0);
        report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  A routine cannot follow another CPU's instruction, even when its bytes are unchanged between checks.
    /// </summary>
    /// <param name="cpu">The CPU of the routine.</param>
    /// <param name="localInstruction">An instruction in that CPU.</param>
    /// <param name="otherCpu">The CPU whose instruction shares its opcode.</param>
    /// <param name="foreignInstruction">The other CPU's instruction.</param>
    /// <param name="returnInstruction">The routine's return instruction.</param>
    [TestMethod]
    [DataRow("M6800", "tpa", "Z80", "rlca", "rts")]
    [DataRow("Z80", "rlca", "M6800", "tpa", "ret")]
    public void CpuSwitchStopsRoutineAnalysisAndInvalidatesItsCache(
        string cpu, string localInstruction, string otherCpu, string foreignInstruction, string returnInstruction)
    {
        string source = $$"""
            .cpu {{cpu}}
            ;; Preserves B.
            ;; Keeps: B
            Work:
                nop
                {BLOCK}
                .cpu {{cpu}}
                {{returnInstruction}}
            """;

        string local = source.Replace("{BLOCK}", $".cpu {cpu}\n    {localInstruction}", StringComparison.Ordinal);
        string foreign = source.Replace("{BLOCK}", $".cpu {otherCpu}\n    {foreignInstruction}", StringComparison.Ordinal);
        AnalysisRoutineCache cache = new();
        cache.Begin();
        (_, AnalysisContractReport first) = Analyze(local, cpu, map: null, cache);
        cache.End();
        first.Checked.Should().Be(1);

        cache.Begin();
        (_, AnalysisContractReport second) = Analyze(foreign, cpu, map: null, cache);
        cache.End();
        second.Checked.Should().Be(0);
        second.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));

        cache.Begin();
        (_, AnalysisContractReport third) = Analyze(local, cpu, map: null, cache);
        cache.End();
        third.Checked.Should().Be(1);
    }

    /// <summary>
    ///  Compatible instructions assembled under another CPU directive can still patch a routine.
    /// </summary>
    /// <param name="cpu">The CPU whose routine is checked.</param>
    /// <param name="otherCpu">The CPU used to assemble the writer.</param>
    /// <param name="register">The register the routine keeps.</param>
    /// <param name="returnInstruction">The return for the checked CPU.</param>
    /// <param name="writer">The compatible code that patches the routine.</param>
    [TestMethod]
    [DataRow("Wdc65C02", "Mos6502", "X", "rts", "lda #$AA\n    sta Work\n    rts")]
    [DataRow("Rockwell65C02", "65SC02", "X", "rts", "lda #$AA\n    sta Work\n    rts")]
    [DataRow("Mos6502", "Wdc65C02", "X", "rts", "lda #$AA\n    sta Work\n    rts")]
    [DataRow("Z80", "I8080", "B", "ret", "mvi a,$04\n    sta Work\n    ret")]
    [DataRow("I8085", "I8080", "B", "ret", "mvi a,$04\n    sta Work\n    ret")]
    [DataRow("M6800", "M6809", "B", "rts", "lda #$5F\n    sta Work\n    rts")]
    [DataRow("M6809", "M6800", "B", "rts", "ldaa #$5F\n    staa Work\n    rts")]
    public void CompatibleCpuStoresCannotVerifyPatchedCode(
        string cpu, string otherCpu, string register, string returnInstruction, string writer)
    {
        string source = $$"""
            .cpu {{cpu}}
            ;; Preserves the register unless patched.
            ;; Keeps: {{register}}
            Work:
                nop
                {{returnInstruction}}
            .cpu {{otherCpu}}
            Writer:
                {{writer}}
            """;

        (_, AnalysisContractReport ram) = Analyze(source, cpu, MemoryMap.AllRam);
        ram.Checked.Should().Be(0);
        ram.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));

        (_, AnalysisContractReport rom) = Analyze(source, cpu, MemoryMap.Uniform(MemoryKind.Rom));
        rom.Checked.Should().Be(1);
    }

    /// <summary>
    ///  Identically encoded MC6800 and MC6809 direct stores do not necessarily use the same page.
    /// </summary>
    /// <param name="cpu">The CPU whose routine is checked.</param>
    /// <param name="otherCpu">The CPU used to assemble the writer.</param>
    /// <param name="address">The logical address of the routine to patch.</param>
    /// <param name="writer">The compatible direct-page writer.</param>
    [TestMethod]
    [DataRow("M6800", "M6809", 0x1234, "lda #$12\n    tfr a,dp\n    lda #$5F\n    sta <$34\n    rts")]
    [DataRow("M6809", "M6800", 0x0034, "ldaa #$5F\n    staa $34\n    rts")]
    [DataRow("M6800", "M6809", 0x1300, "lda #$12\n    tfr a,dp\n    ldx #$015F\n    stx <$FF\n    rts")]
    public void CompatibleMotorolaDirectStoresRespectTheSourcePage(
        string cpu, string otherCpu, int address, string writer)
    {
        string source = $$"""
            .cpu {{cpu}}
            .logicalorg ${{address:X4}}
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            .logicalorg $2000
            .cpu {{otherCpu}}
            Writer:
                {{writer}}
            """;

        (_, AnalysisContractReport ram) = Analyze(source, cpu, MemoryMap.AllRam);
        ram.Checked.Should().Be(0);
        ram.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));

        MemoryMap protectedWork = MemoryMap.FromRanges(
            [(0, 0xFFFF, MemoryKind.Ram), (checked((ushort)address), checked((ushort)(address + 1)), MemoryKind.Rom)]);

        (_, AnalysisContractReport rom) = Analyze(source, cpu, protectedWork);
        rom.Checked.Should().Be(1);

        MemoryMap protectedVectors = MemoryMap.FromRanges([(0, 0xFFFF, MemoryKind.Ram), (0xFFF8, 0xFFFF, MemoryKind.Rom)]);
        string nearby = source.Replace($".logicalorg ${address:X4}", $".logicalorg ${address + 1:X4}", StringComparison.Ordinal);
        (_, AnalysisContractReport unaffected) = Analyze(nearby, cpu, protectedVectors);
        unaffected.Checked.Should().Be(1);
    }

    /// <summary>
    ///  A call or an alternate entry between an X load and a write can supply a different index.
    /// </summary>
    /// <param name="writer">The writer and the other way its index may change.</param>
    [TestMethod]
    [DataRow("ldx #$4000\n    bsr SetIndex\n    staa 0,x\n    rts\nSetIndex:\n    ldx #Work\n    rts")]
    [DataRow("ldx #$4000\nStore:\n    staa 0,x\n    rts\nOther:\n    ldx #Work\n    jmp Store")]
    public void M6800IndexProofDoesNotCrossCallsOrEntries(string writer)
    {
        string source = $$"""
            ;; Preserves B unless patched.
            ;; Keeps: B
            Work:
                nop
                rts
            Writer:
                {{writer}}
            """;

        (_, AnalysisContractReport report) = Analyze(source, "M6800", MemoryMap.AllRam);
        report.Checked.Should().Be(0);
        report.Skipped.Should().Contain(item => item.StartsWith("Work ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  An unknown indexed writer cannot modify ROM, and an indexed read cannot modify RAM.
    /// </summary>
    [TestMethod]
    public void M6800GlobalIndexedWritesRespectReadOnlyCodeAndReads()
    {
        const string Source = """
            ;; Preserves B.
            ;; Keeps: B
            Work:
                nop
                rts
            Other:
                staa 0,x
                rts
            """;

        MemoryMap map = MemoryMap.FromRanges([(0, 0xFFFF, MemoryKind.Ram), (0x1000, 0x1001, MemoryKind.Rom)]);
        (_, AnalysisContractReport protectedCode) = Analyze(Source, "M6800", map);
        protectedCode.Checked.Should().Be(1);

        (_, AnalysisContractReport readOnly) = Analyze(Source.Replace("staa", "tst"), "M6800", MemoryMap.AllRam);
        readOnly.Checked.Should().Be(1);
    }

    /// <summary>
    ///  A callee, or its callee, may patch an instruction the caller executes after the call.
    /// </summary>
    [TestMethod]
    public void M6800IndexedCodePatchesPropagateToCallers()
    {
        const string Source = """
            ;; Saves B around a call.
            ;; Keeps: B
            Caller:
                pshb
                bsr Helper
                pulb
            Patch:
                nop
                rts
            Helper:
                bsr PatchCode
                rts
            PatchCode:
                ldx #Patch
                ldaa #$5F
                staa 0,x
                rts
            """;

        NotKept(Source, "M6800", "B");
        NotKept(Source.Replace("PatchCode:", ";; Patches the caller.\n;; Keeps: B\nPatchCode:"), "M6800", "B");
    }

    /// <summary>
    ///  A known indexed write outside the assembly does not prevent a caller from being checked.
    /// </summary>
    [TestMethod]
    public void M6800SafeIndexedCalleeDoesNotBlockItsCaller()
    {
        const string Source = """
            ;; Saves B around a call.
            ;; Keeps: B
            Caller:
                pshb
                bsr Store
                pulb
                rts
            Store:
                ldx #$4000
                staa 0,x
                rts
            """;

        foreach (MemoryMap? map in new MemoryMap?[] { MemoryMap.AllRam, null })
        {
            (AnalysisContracts contracts, _) = Analyze(Source, "M6800", map);
            AnalysisRoutineSummary summary = contracts.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.");
            summary.Incomplete.Should().BeNull();
            summary.Returns.Should().BeTrue();
            (summary.KeptRegisters & CpuCatalog.Get("M6800").Description.RegisterMask("B")).Should().NotBe(0);
        }
    }

    /// <summary>
    ///  Unknown callees and recursive paths cannot promise that later instructions still have their original bytes.
    /// </summary>
    /// <param name="call">An unknown indexed call or a recursive call.</param>
    [TestMethod]
    [DataRow("jsr 0,x")]
    [DataRow("bsr Store")]
    public void M6800UnfollowedCallsCannotVerifyTheCaller(string call)
    {
        string source = $$"""
            ;; Saves B around a call.
            ;; Keeps: B
            Caller:
                pshb
                bsr Store
                pulb
                rts
            Store:
                bne Done
                {{call}}
            Done:
                rts
            """;

        NotKept(source, "M6800", "B");
    }

    /// <summary>
    ///  Read-only assembled bytes remain safe even when the indexed write or call target is unknown.
    /// </summary>
    /// <param name="call">A call to an indexed writer or an unknown indexed call.</param>
    [TestMethod]
    [DataRow("bsr Store")]
    [DataRow("jsr 0,x")]
    public void M6800ReadOnlyCodeRemainsAnalyzable(string call)
    {
        string source = $$"""
            ;; Saves B around a call.
            ;; Keeps: B
            Caller:
                pshb
                {{call}}
                pulb
                rts
            Store:
                staa 0,x
                rts
            """;

        (AnalysisContracts contracts, _) = Analyze(source, "M6800", MemoryMap.Uniform(MemoryKind.Rom));
        AnalysisRoutineSummary summary = contracts.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.");
        summary.Incomplete.Should().BeNull();
        summary.Returns.Should().BeTrue();
        (summary.KeptRegisters & CpuCatalog.Get("M6800").Description.RegisterMask("B")).Should().NotBe(0);
    }

    /// <summary>
    ///  Even when code is in ROM, an unknown indexed transfer may enter a conditional instruction with different flags.
    /// </summary>
    /// <param name="transfer">The unknown call or jump.</param>
    [TestMethod]
    [DataRow("jmp 0,x")]
    [DataRow("jsr 0,x")]
    public void M6800UnknownIndexedTransfersCannotFixConditionsInRom(string transfer)
    {
        string source = $$"""
            ;; Reaches Shared with zero set.
            ;; Keeps: B
            Start:
                clra
                bra Shared
            Shared:
                bne Change
                rts
            Change:
                clrb
                rts
            Other:
                ldaa #1
                {{transfer}}
            """;

        MemoryMap rom = MemoryMap.Uniform(MemoryKind.Rom);
        (_, AnalysisContractReport unknown) = Analyze(source, "M6800", rom);
        unknown.FixedConditions.Should().NotContainKey(0x1003);

        (_, AnalysisContractReport noTransfer) = Analyze(source.Replace(transfer, "rts", StringComparison.Ordinal), "M6800", rom);
        noTransfer.FixedConditions.Should().ContainKey(0x1003);
    }

    /// <summary>
    ///  Cached analyses are invalidated when an indexed write's known target becomes assembled code.
    /// </summary>
    /// <param name="store">A byte or word store to an address outside the image.</param>
    /// <param name="target">The address later assembled.</param>
    [TestMethod]
    [DataRow("ldx #$4000\n    staa 0,x", "$4000")]
    [DataRow("ldx #$4000\n    stx 0,x", "$4001")]
    public void M6800IndexedWriteCacheTracksItsTarget(string store, string target)
    {
        string source = $$"""
            ;; Saves B around a call.
            ;; Keeps: B
            Caller:
                pshb
                bsr Store
                pulb
                rts
            Store:
                {{store}}
                rts
            """;

        AnalysisRoutineCache cache = new();
        cache.Begin();
        (AnalysisContracts first, _) = Analyze(source, "M6800", map: null, cache);
        cache.End();
        (first.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.")).Incomplete.Should().BeNull();

        cache.Begin();
        _ = Analyze(source, "M6800", map: null, cache);
        cache.End();
        cache.Reused.Should().BeGreaterThan(0);

        cache.Begin();
        (AnalysisContracts second, _) = Analyze(source + $"\n.logicalorg {target}\nTarget:\n    nop\n", "M6800", map: null, cache);
        cache.End();
        (second.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.")).Incomplete.Should().NotBeNull();

        cache.Begin();
        (AnalysisContracts third, _) = Analyze(source, "M6800", map: null, cache);
        cache.End();
        (third.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.")).Incomplete.Should().BeNull();
    }

    /// <summary>
    ///  Joined and unknown index values remain conservative, but a known write outside the image need not stop.
    /// </summary>
    [TestMethod]
    public void M6800IndexedWritesAccountForJoinsAndKnownAddresses()
    {
        const string Joined = """
            ;; One path points X at code.
            ;; Keeps: carry
            Routine:
                bne ChangeCode
                ldx #$4000
                bra Store
            ChangeCode:
                ldx #Patch
            Store:
                staa 0,x
            Patch:
                nop
                rts
            """;

        (AnalysisContracts joined, _) = Analyze(Joined, "M6800", MemoryMap.AllRam);
        (joined.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.")).Incomplete.Should().NotBeNull();

        const string Unknown = """
            ;; X may point at this routine.
            ;; Keeps: carry
            Routine:
                staa 0,x
                rts
            """;

        (AnalysisContracts unknown, _) = Analyze(Unknown, "M6800", MemoryMap.AllRam);
        (unknown.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.")).Incomplete.Should().NotBeNull();

        const string Data = """
            ;; X points outside the image.
            ;; Keeps: carry
            Routine:
                ldx #$4000
                staa 0,x
                rts
            """;

        (AnalysisContracts data, _) = Analyze(Data, "M6800", MemoryMap.AllRam);
        (data.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.")).Incomplete.Should().BeNull();
    }

    /// <summary>
    ///  A wide indexed write wraps at $FFFF, so its second byte may change code at $0000.
    /// </summary>
    [TestMethod]
    public void M6800IndexedWideWritesWrapAcrossTheAddressSpace()
    {
        const string Source = """
            .logicalorg $0000
            Patch:
                nop
                rts
            .logicalorg $1000
            ;; Writes across the end of memory, then jumps to the overwritten byte.
            ;; Keeps: carry
            Routine:
                ldx #$FFFE
                stx 1,x
                jmp Patch
            """;

        MemoryMap map = MemoryMap.FromRanges([(0, 0xFFFF, MemoryKind.Ram), (0xFFFF, 0xFFFF, MemoryKind.Rom)]);
        (AnalysisContracts contracts, _) = Analyze(Source, "M6800", map);
        (contracts.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.")).Incomplete.Should().NotBeNull();

        (AnalysisContracts byteStore, _) = Analyze(Source.Replace("stx 1,x", "staa 1,x", StringComparison.Ordinal), "M6800", map);
        (byteStore.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.")).Incomplete.Should().BeNull();
    }

    /// <summary>
    ///  Interrupt instructions can resume after an unobserved handler and do not leave ordinary pushed data.
    /// </summary>
    /// <param name="instruction">The interrupt instruction.</param>
    [TestMethod]
    [DataRow("swi")]
    [DataRow("wai")]
    public void M6800InterruptContinuationIsIncomplete(string instruction)
    {
        string source = $$"""
            ;; May change carry after an interrupt handler.
            ;; Keeps: carry
            Interrupt:
                {{instruction}}
                clc
                rts
            """;

        (AnalysisContracts contracts, _) = Analyze(source, "M6800", MemoryMap.AllRam);
        AnalysisRoutineSummary summary = contracts.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.");
        summary.Incomplete.Should().NotBeNull();
        summary.ChangesCallerStack.Should().BeFalse();
    }

    /// <summary>
    ///  A 16-bit store writes two bytes, and a 16-bit load reads two.
    /// </summary>
    [TestMethod]
    public void WideStoresWriteTwoBytes()
    {
        NotKept("""
            ;; Saves A at $2011, then stores X over it at $2010.
            ;; Keeps: A
            Wide:
                sta $2011
                stx $2010
                lda $2011
                rts
            """, "M6809", "A");

        NotKept("""
            ;; Saves A at $4001, then stores HL over it at $4000.
            ;; Keeps: A
            Wide:
                ld [$4001],a
                ld [$4000],hl
                ld a,[$4001]
                ret
            """, "Z80", "A");

        // The 6809 stores X high byte first: $2000 holds $12, so A is $12 and BEQ is never taken; were the bytes the
        // other way round, A would be $34 and BEQ always taken.
        (AnalysisContracts contracts, _) = Analyze("""
            ;; Stores X and compares its first byte with the low byte.
            ;; Keeps: B
            BigEndian:
                ldx #$1234
                stx $2000
                lda $2000
                cmpa #$34
                beq Change
                rts
            Change:
                ldb #0
                rts
            """, "M6809", MemoryMap.AllRam);

        Fixed(contracts, 0x1000).Should().Contain(new KeyValuePair<ushort, bool>(0x100B, value: false));
    }

    /// <summary>
    ///  The HD6309's own ways to write memory change what was saved there: in place, a bit, a block, and four bytes from
    ///  below.
    /// </summary>
    /// <param name="change">The instruction.</param>
    [TestMethod]
    [DataRow("oim #$80,$2000")]
    [DataRow("aim #$7F,,x")]
    [DataRow("stbt b,0,$00,0")]
    [DataRow("tfm x+,y+")]
    [DataRow("stq $1FFD")]
    public void HD6309WritesChangeWhatWasSaved(string change) => NotKept($$"""
        ;; Saves A at $2000 and changes it there.
        ;; Keeps: A
        Changed:
            sta $2000
            ldb #$20
            tfr b,dp
            {{change}}
            lda $2000
            rts
        """, "HD6309", "A");

    /// <summary>
    ///  The HD6309's <c>STQ</c> may patch the four bytes at its address, not two.
    /// </summary>
    [TestMethod]
    public void HD6309StoresOfFourBytesPatchAllFour() => NotKept("""
        ;; Stores Q over two bytes of data and the two instructions after them.
        ;; Keeps: X
        Patcher:
            stq >Data
            bra Go
        Data: .byte 0, 0
        Go: nop
            nop
            rts
        """, "HD6309", "X");

    /// <summary>
    ///  Paths that meet with different stacks lose the stack, whichever arrives first.
    /// </summary>
    [TestMethod]
    public void StacksThatDifferLoseTheStack()
    {
        NotKept("""
            ;; Pushes A on one path only, then pulls it.
            ;; Keeps: A
            Joiner:
                bcs Push
                jmp Join
            Push:
                pha
            Join:
                pla
                rts
            """, "Mos6502", "A");
    }

    /// <summary>
    ///  A pull of other bytes than the push saved does not return normally.
    /// </summary>
    [TestMethod]
    public void PullsOfOtherBytesLoseTheStack()
    {
        NotKept("""
            ;; Pushes A and B but pulls only A.
            ;; Keeps: B
            Short:
                pshs a,b
                puls a
                rts
            """, "M6809", "B");

        NotKept("""
            ;; Pushes A but pulls A and B.
            ;; Keeps: X
            Long:
                pshs a
                puls a,b
                rts
            """, "M6809", "X");
    }

    /// <summary>
    ///  A write into stacked data changes what a pull restores.
    /// </summary>
    [TestMethod]
    public void WritesIntoTheStackChangeWhatIsPulled()
    {
        NotKept("""
            ;; Pushes A, stores B over it, and pulls it.
            ;; Keeps: A
            Over:
                pshs a
                stb ,s
                puls a
                rts
            """, "M6809", "A");

        NotKept("""
            ;; Pushes BC, swaps HL into its place, and pulls it.
            ;; Keeps: BC
            Swap:
                push bc
                ex [sp],hl
                pop bc
                ret
            """, "Z80", "B");

        NotKept("""
            ;; Swaps HL with the return address.
            ;; Keeps: A
            Return:
                ex [sp],hl
                ret
            """, "Z80", "A");
    }

    /// <summary>
    ///  A block move runs until BC is 0, not once.
    /// </summary>
    [TestMethod]
    public void BlockInstructionsAreNotOneStep()
    {
        (AnalysisContracts contracts, _) = Analyze("""
            ;; Moves three bytes, then tests P/V, which LDIR leaves clear.
            ;; Keeps: B
            Move:
                xor a
                ld hl,$5000
                ld de,$6000
                ld bc,3
                ldir
                jp pe,Change
                ret
            Change:
                ld b,0
                ret
            """, "Z80", MemoryMap.AllRam);

        Fixed(contracts, 0x1000).Should().NotContainKey(0x100C);
    }

    /// <summary>
    ///  A callee the analysis could not follow to its end keeps nothing it can vouch for.
    /// </summary>
    [TestMethod]
    public void IncompleteCalleesKeepNothing()
    {
        NotKept("""
            ;; Calls a helper that may jump anywhere.
            ;; Keeps: A
            Caller:
                jsr Helper
                rts
            Helper:
                bcc Ok
                jmp ($0300)
            Ok:
                rts
            """, "Mos6502", "A");
    }

    /// <summary>
    ///  Code that stores into the code after it changes what that code does.
    /// </summary>
    [TestMethod]
    public void PatchedCodeIsNotItsAssembledBytes()
    {
        (AnalysisContracts contracts, _) = Analyze("""
            ;; Stores A into the operand of the load after it, so the load loads A.
            ;; Keeps: X
            Patcher:
                sta Patch+1
                lda Patch+1
            Patch:
                lda #0
                beq Done
                ldx #0
            Done:
                rts
            """, "Mos6502", MemoryMap.AllRam);

        Fixed(contracts, 0x1000).Should().BeEmpty();
    }

    /// <summary>
    ///  An instruction a store changes is not the one assembled: storing CLC's opcode over SEC leaves carry clear,
    ///  through a fixed address, or through an index that reaches past the base.
    /// </summary>
    [TestMethod]
    public void PatchedInstructionsAreNotTheirAssembledEffects()
    {
        NotKept("""
            ;; Stores CLC over the SEC below, so BCS is not taken.
            ;; Keeps: X
            Holder:
                lda #$18
                sta Patch
            Patch:
                sec
                bcs Done
                ldx #0
            Done:
                rts
            """, "Mos6502", "X");

        NotKept("""
            ;; Stores CLC over the SEC two bytes on through an index, and goes straight there.
            ;; Keeps: X
            Holder:
                ldy #2
                lda #$18
                sta Patch,y
                jmp Patch+2
            Patch:
                nop
                nop
                sec
                bcs Done
                ldx #0
            Done:
                rts
            """, "Mos6502", "X");
    }

    /// <summary>
    ///  Code a table points into may be entered there with any flags.
    /// </summary>
    [TestMethod]
    public void TablesEnterCodeAnywhere()
    {
        (_, AnalysisContractReport report) = Analyze("""
            ;; Loads 1 and branches on it, but a vector enters at Inner.
            ;; Keeps: X
            Routine:
                lda #1
            Inner:
                bne Skip
                ldx #0
            Skip:
                rts
            Vector:
                .word Inner
            """, "Mos6502", MemoryMap.AllRam);

        report.FixedConditions.Should().BeEmpty();

        // A table naming a local label reaches every label of that name, whichever scope the name means.
        (_, report) = Analyze("""
            .proc Other
            Loop:
                rts
            .endproc

            ;; Loads 1 and branches on it, but its own table enters at Loop.
            ;; Keeps: X
            .proc Routine
                lda #1
            Loop:
                bne Skip
                ldx #0
            Skip:
                rts
            Vector:
                .word Loop
            .endproc
            """, "Mos6502", MemoryMap.AllRam);

        report.FixedConditions.Should().BeEmpty();
    }

    /// <summary>
    ///  A write of the program counter other than a return is a jump the analysis cannot see, as the 6809's
    ///  <c>TFR X,PC</c>, or its <c>PULU PC</c> through the user stack.
    /// </summary>
    [TestMethod]
    public void WritesOfThePcAreJumps()
    {
        NotKept("""
            ;; Jumps through X to the change.
            ;; Keeps: B
            Transfer:
                ldx #Change
                tfr x,pc
                rts
            Change:
                ldb #0
                rts
            """, "M6809", "B");

        NotKept("""
            ;; Jumps through the user stack.
            ;; Keeps: B
            UserStack:
                pulu pc
            """, "M6809", "B");
    }

    /// <summary>
    ///  A pointer worked out from the stack pointer addresses the stack, as the Z80's <c>ADD HL,SP</c>, also where a
    ///  callee works it out or steps one it is given, or a callee, called or gone on into, writes through one.
    /// </summary>
    [TestMethod]
    public void PointersFromTheStackPointerWriteTheStack()
    {
        NotKept("""
            ;; Saves BC, then clears its low byte on the stack through HL.
            ;; Keeps: BC
            Slot:
                push bc
                ld hl,0
                add hl,sp
                ld [hl],0
                pop bc
                ret
            """, "Z80", "BC");

        NotKept("""
            ;; Saves A, then writes over it a byte above S.
            ;; Keeps: A
            Above:
                pha
                tsx
                inx
                lda #0
                sta $0100,x
                pla
                rts
            """, "Mos6502", "A");

        // A callee that leaves such an address, as one returning SP plus 2, the caller's pushed C.
        NotKept("""
            ;; Saves BC, then clears its low byte through the address a helper gives.
            ;; Keeps: BC
            Caller:
                push bc
                call Helper
                ld [hl],0
                pop bc
                ret
            Helper:
                ld hl,2
                add hl,sp
                ret
            """, "Z80", "BC");

        // And one that adjusts an address the caller passes, as INX on the X that TSX gave.
        NotKept("""
            ;; Saves A, then clears it on the stack through the X a helper steps.
            ;; Keeps: A
            Caller:
                pha
                tsx
                jsr Bump
                lda #0
                sta $0100,x
                pla
                rts
            Bump:
                inx
                rts
            """, "Mos6502", "A");

        // And a callee that writes through an address in the caller's stack it is given.
        NotKept("""
            ;; Saves A, then has a helper clear it on the stack through X.
            ;; Keeps: A
            Caller:
                pha
                tsx
                inx
                jsr Clobber
                pla
                rts
            Clobber:
                lda #0
                sta $0100,x
                rts
            """, "Mos6502", "A");

        // A tail call into such a routine too: the write lands on the return address.
        NotReturning("""
            ;; Has a routine clear a byte of its return address through X.
            ;; Keeps: Y
            Caller:
                tsx
                inx
                jmp Clobber

            ;; Clears the byte at $0100 plus X.
            ;; Keeps: Y
            Clobber:
                lda #0
                sta $0100,x
                rts
            """, "Mos6502");
    }

    /// <summary>
    ///  A write into the stack with data pushed may land under it, on the return address, as
    ///  <c>PHA; TSX; INC $0102,X</c> does to skip inline data.
    /// </summary>
    [TestMethod]
    public void WritesUnderPushedDataChangeTheReturn()
    {
        NotReturning("""
            ;; Saves A and writes over the return address under it.
            ;; Keeps: Y
            Under:
                pha
                tsx
                lda #$FF
                sta $0103,x
                pla
                rts
            """, "Mos6502");

        NotReturning("""
            ;; Saves A and writes over the return address under it.
            ;; Keeps: Y
            Under:
                pshs a
                stb 2,s
                puls a
                rts
            """, "M6809");
    }

    /// <summary>
    ///  The 6809 pulls a list in its own order, CC first, so a pull of other registers than were pushed gives each
    ///  another's value: after <c>PSHS A,DP</c>, <c>PULS A,CC</c> puts A in CC and DP in A.
    /// </summary>
    [TestMethod]
    public void PullsOfOtherListsRestoreNothing()
    {
        NotKept("""
            ;; Pushes A and DP and pulls A and CC.
            ;; Keeps: A
            Lists:
                pshs a,dp
                puls a,cc
                rts
            """, "M6809", "A");
    }

    /// <summary>
    ///  A call to an <c>Entry:</c> label takes what the code from there does, not from the routine's start, and the
    ///  routine's <c>Keeps:</c> is checked from there too.
    /// </summary>
    [TestMethod]
    public void EntriesAreTheirOwnCode()
    {
        NotKept("""
            ;; Calls the second entry.
            ;; Keeps: X
            Caller:
                jsr Alternate
                rts

            ;; Copies X to A, or from Alternate clears X.
            ;; Keeps: Y
            ;; Entry: Alternate = clears X first
            Main:
                txa
                jmp Common
            Alternate:
                ldx #0
            Common:
                rts
            """, "Mos6502", "X");

        // And the routine's Keeps: holds from each entry: X is kept from the start, but not from Alternate.
        (_, AnalysisContractReport report) = Analyze("""
            ;; Copies X to A, or from Alternate clears X.
            ;; Keeps: X
            ;; Entry: Alternate = clears X first
            Main:
                txa
                jmp Common
            Alternate:
                ldx #0
            Common:
                rts
            """, "Mos6502", MemoryMap.AllRam);

        report.Findings.Should().ContainSingle().Which.ToString().Should().Contain("Keeps: X");
        report.Checked.Should().Be(1);
    }

    // The routine at $1000 is not reported to return normally to its caller.
    private static void NotReturning(string source, string cpu)
    {
        (AnalysisContracts contracts, _) = Analyze(source, cpu, MemoryMap.AllRam);
        AnalysisRoutineSummary summary = contracts.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.");
        bool claimed = summary is { Returns: true, Incomplete: null, ChangesCallerStack: false };
        claimed.Should().BeFalse("the stack under the return address changes, but the analysis returns normally");
    }

    /// <summary>
    ///  Code after a <c>.logicalorg</c> runs at the address it assembles for, not where its bytes load: an Apple III
    ///  driver's code runs past its comment record, and the bytes there are the record's.
    /// </summary>
    [TestMethod]
    public void CodeIsReadAtItsLogicalAddress()
    {
        const string Source = """
                .byte $60
            .logicalorg * - 1
            ;; Changes X.
            ;; Keeps: X
            Code:
                ldx #1
                rts
            """;

        NotKept(Source, "Mos6502", "X");
    }

    /// <summary>
    ///  Two images of code at one address, as two banks that share their addresses, are neither followed: which one
    ///  runs is not in the source, so the routine that goes there neither keeps X nor surely changes it.
    /// </summary>
    [TestMethod]
    public void CodeInTwoBanksIsNotFollowed()
    {
        const string Source = """
            ;; Goes on into the shared bank.
            ;; Keeps: X
            Code:
                jmp Shared
            Shared:
                rts
            .logicalorg Shared
                ldx #1
                rts
            """;

        NotKept(Source, "Mos6502", "X");
        Analyze(Source, "Mos6502", map: null).Report.Findings.Should().BeEmpty();
    }

    /// <summary>
    ///  Code takes the place of data at one address whatever comes before it, two different tables among them: the
    ///  routine there is followed, and its change of X found.
    /// </summary>
    [TestMethod]
    public void CodeTakesThePlaceOfDataInAnyOrder()
    {
        const string Source = """
                .byte $60
            .logicalorg * - 1
                .byte $EA
            .logicalorg * - 1
            ;; Changes X.
            ;; Keeps: X
            Code:
                ldx #1
                rts
            """;

        Analyze(Source, "Mos6502", map: null).Report.Findings.Should().ContainSingle()
            .Which.ToString().Should().Contain("Keeps: X");
    }

    // The routine at $1000 is not reported complete with the register kept.
    private static void NotKept(string source, string cpu, string register)
    {
        (AnalysisContracts contracts, _) = Analyze(source, cpu, MemoryMap.AllRam);
        AnalysisRoutineSummary summary = contracts.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.");
        uint mask = CpuCatalog.Get(cpu).Description.RegisterMask(register);
        bool claimed = summary is { Returns: true, Incomplete: null } && (summary.KeptRegisters & mask) == mask;
        claimed.Should().BeFalse($"{register} is not kept, but the analysis says so");

        (contracts, _) = Analyze(source, cpu, map: null);
        summary = contracts.Analyzed(0x1000) ?? throw new AssertFailedException("No analysis.");
        claimed = summary is { Returns: true, Incomplete: null } && (summary.KeptRegisters & mask) == mask;
        claimed.Should().BeFalse($"{register} is not kept, but the analysis without a map says so");
    }

    private static IReadOnlyDictionary<ushort, bool> Fixed(AnalysisContracts contracts, ushort address) =>
        (contracts.Analyzed(address) ?? throw new AssertFailedException("No analysis.")).FixedConditions;

    private static (AnalysisContracts Contracts, AnalysisContractReport Report) Analyze(
        string source, string cpu, MemoryMap? map, AnalysisRoutineCache? cache = null)
    {
        string path = Path.Join(AppContext.BaseDirectory, $"Soundness.{cpu}.asm");
        AssemblyResult result = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource(source, path),
            new AssemblyOptions(cpu, 0x1000, 0x100));

        result.Diagnostics.Should().BeEmpty();
        DocumentationSet documentation = DocumentationSet.Create([DocumentationParser.Parse(source, path)], result);
        AnalysisContracts contracts = new(result, documentation, CpuCatalog.Get(cpu), map: map) { Cache = cache };
        return (contracts, contracts.Check());
    }
}
