// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.W65C816;
using Retrocore.Debug;
using Retrocore.Hosting;
using System.Reflection;
using System.Text.Json.Nodes;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The DAP disassembly of mapped W65C816 program memory before a machine target is available.
/// </summary>
[TestClass]
public sealed partial class W65C816DisassemblyTests
{
    /// <summary>
    ///  A physical mapping request preserves the selected bus bank and returns window-relative runs.
    /// </summary>
    /// <param name="address">The last address of the memory view's bank.</param>
    [TestMethod]
    [DataRow(0x12FFFF)]
    [DataRow(0xFFFFFF)]
    public void MemoryMapUsesTheSelectedPhysicalBank(int address)
    {
        using DapTestClient client = new();
        BankedTarget target = Attach(client, 0x8000, status: 0x04, emulation: false);
        JsonArray areas = client.Request("retro/memory/map", new JsonObject { ["memoryReference"] = $"0x{address:X6}" })
            .Array("areas") ?? throw new AssertFailedException("Expected memory map areas.");

        areas.Should().HaveCount(2);
        JsonObject first = areas[0].Should().BeOfType<JsonObject>().Which;
        JsonObject last = areas[1].Should().BeOfType<JsonObject>().Which;
        first.Int("start").Should().Be(0);
        first.Int("length").Should().Be(0xFFFF);
        last.Int("start").Should().Be(0xFFFF);
        last.Int("length").Should().Be(1);
        last.String("kind").Should().Be("rom");
        target.MappingReads.Should().HaveCount(0x10000);
        target.MappingReads[0].Should().Be((uint)address & 0xFF0000);
        target.MappingReads[^1].Should().Be((uint)address);
        target.Reads.Should().BeEmpty();
    }

    /// <summary>
    ///  The memory inspector decodes the stopped opcode with its live width and reads its operands within PBR.
    /// </summary>
    /// <param name="pc">The program address at a bank seam.</param>
    /// <param name="atBoundary">Whether the stopped state can supply a width.</param>
    [TestMethod]
    [DataRow(0x12FFFF, true)]
    [DataRow(0x00FFFF, true)]
    [DataRow(0xFFFFFF, true)]
    [DataRow(0x12FFFF, false)]
    public void InspectorUsesLiveWidthOnlyAtABankedInstructionBoundary(int pc, bool atBoundary)
    {
        using DapTestClient client = new();
        BankedTarget target = Attach(client, (uint)pc, status: 0x04, emulation: false);
        target.AtBoundary = atBoundary;
        target.Fill = 0xDB;
        uint bank = (uint)pc & 0xFF0000;
        target.Bytes[(uint)pc] = 0xA9;
        target.Bytes[bank] = 0x34;
        target.Bytes[bank + 1] = 0x12;

        JsonObject result = client.Request("retro/memory/inspect", new JsonObject
        {
            ["memoryReference"] = $"0x{pc:X6}",
            ["address"] = 0xFFFF
        });

        result.Int("address").Should().Be(0xFFFF);
        if (atBoundary)
        {
            JsonObject instruction = result.Object("instruction") ?? throw new AssertFailedException("Expected a decoded instruction.");
            instruction.String("text").Should().Be("LDA #$1234");
            instruction.Int("size").Should().Be(3);
        }
        else
        {
            result["instruction"].Should().BeNull();
        }

        target.Reads.Should().OnlyContain(address => (address & 0xFF0000) == bank);
    }

    /// <summary>
    ///  The banked inspector's reference analysis uses the live width and drops it when the CPU is mid-instruction.
    /// </summary>
    [TestMethod]
    public void InspectorReferencesUseTheStoppedModeWithoutStaleResults()
    {
        using DapTestClient client = new();
        BankedTarget target = Attach(client, 0x128000, status: 0x04, emulation: false);
        target.Fill = 0xDB;
        ReadOnlySpan<byte> code = [0xA9, 0x34, 0xDB, 0x8F, 0x00, 0xA0, 0x12, 0xDB];
        for (int offset = 0; offset < code.Length; offset++) { target.Bytes[0x128000u + (uint)offset] = code[offset]; }

        JsonObject InspectWriteTarget() => client.Request("retro/memory/inspect", new JsonObject
        {
            ["memoryReference"] = "0x12A000",
            ["address"] = 0xA000
        });

        JsonObject wide = InspectWriteTarget();
        wide.Int("referenceCount").Should().Be(1);
        JsonArray references = wide.Array("references") ?? throw new AssertFailedException("Expected write references.");
        references.Should().ContainSingle().Which.Should().BeOfType<JsonObject>().Which.Int("address").Should().Be(0x8003);
        target.State = target.State with { Status = 0x24 };
        InspectWriteTarget().Int("referenceCount").Should().Be(0);

        target.State = target.State with { Status = 0x04, ProgramCounter = 0x8003 };
        target.AtBoundary = false;
        InspectWriteTarget().Int("referenceCount").Should().Be(0);
    }

    /// <summary>
    ///  An explicit decode start reserves its operand across the bank seam ahead of an inferred stopped start.
    /// </summary>
    [TestMethod]
    public void DecodeFromHereKeepsWrappedOperandAtTheStoppedAddress()
    {
        using DapTestClient client = new();
        BankedTarget target = Attach(client, 0x120000, status: 0x04, emulation: false);
        target.Fill = 0xDB;
        target.Bytes[0x12FFFF] = 0x80;
        target.Bytes[0x120000] = 0xEA;
        JsonObject Inspect(int address) => client.Request("retro/memory/inspect", new JsonObject
        {
            ["memoryReference"] = "0x12FFFF",
            ["address"] = address,
            ["starts"] = new JsonArray(0xFFFF)
        });

        JsonObject instruction = Inspect(0xFFFF).Object("instruction") ?? throw new AssertFailedException("Expected the explicit branch.");
        instruction.String("text").Should().Be("BRA $12FFEB");
        instruction.Int("size").Should().Be(2);
        Inspect(0)["instruction"].Should().BeNull();
        Inspect(0xFFEB).Int("referenceCount").Should().Be(1);
    }

    /// <summary>
    ///  Matching wrapped source bytes do not make a ROM module apply to the bank's RAM.
    /// </summary>
    [TestMethod]
    public void InspectorDoesNotPinSourceDataWhereItsModuleDoesNotApply()
    {
        using DapTestClient client = new();
        BankedTarget target = Attach(client, 0x120000, status: 0x04, emulation: false);
        target.Fill = 0xDB;
        target.Bytes[0x12FFFF] = 0x01;
        target.Bytes[0x120000] = 0x80;
        target.Bytes[0x120001] = 0x0E;
        string path = Path.Join(AppContext.BaseDirectory, "banked-rom-data.s");
        AssemblyOptions options = new(W65C816Isa.Name, 0x12FFFF, 3, allowPcWrap: true);
        AssemblyParseResult parsed = NativeAssembler.Parse(new AssemblySource("    .byte $01, $80, $0E\n", path), options);
        parsed.Diagnostics.Should().BeEmpty();
        AssemblyResult result = new NativeAssembler().AssembleWithLoadRanges(parsed.Project, options);
        result.Diagnostics.Should().BeEmpty();
        DebugInfo info = SessionField("_debug").GetValue(client.Session) as DebugInfo
            ?? throw new AssertFailedException("No debug information.");

        info.Add(new SourceMapModule(result, area: BankedArea.Rom));
        JsonObject inspected = client.Request("retro/memory/inspect", new JsonObject
        {
            ["memoryReference"] = "0x120000",
            ["address"] = 0
        });

        inspected["path"].Should().BeNull();
        JsonObject instruction = inspected.Object("instruction") ?? throw new AssertFailedException("Expected code in RAM.");
        instruction.String("text").Should().Be("BRA $120010");
    }

    /// <summary>
    ///  Wrapped data still applies to RAM at the bank head when its original start is mapped as ROM.
    /// </summary>
    [TestMethod]
    public void InspectorPinsWrappedDataWhenOnlyTheSecondRangeApplies()
    {
        using DapTestClient client = new();
        BankedTarget target = Attach(client, 0x120010, status: 0x04, emulation: false);
        target.Fill = 0xDB;
        target.Bytes[0x12FFFF] = 0x01;
        target.Bytes[0x120000] = 0x80;
        target.Bytes[0x120001] = 0x3E;
        target.Bytes[0x120010] = 0xD0;
        target.Bytes[0x120011] = 0xEE;
        string path = Path.Join(AppContext.BaseDirectory, "banked-ram-data.s");
        AssemblyOptions options = new(W65C816Isa.Name, 0x12FFFF, 3, allowPcWrap: true);
        AssemblyParseResult parsed = NativeAssembler.Parse(new AssemblySource("    .byte $01, $80, $3E\n", path), options);
        parsed.Diagnostics.Should().BeEmpty();
        AssemblyResult result = new NativeAssembler().AssembleWithLoadRanges(parsed.Project, options);
        result.Diagnostics.Should().BeEmpty();
        DebugInfo info = SessionField("_debug").GetValue(client.Session) as DebugInfo
            ?? throw new AssertFailedException("No debug information.");

        info.Add(new SourceMapModule(result, area: BankedArea.Ram));
        JsonObject inspected = client.Request("retro/memory/inspect", new JsonObject
        {
            ["memoryReference"] = "0x120040",
            ["address"] = 0x40
        });

        inspected["instruction"].Should().BeNull();
        inspected.Int("referenceCount").Should().Be(0);
    }

    /// <summary>
    ///  Adjacent ROM and RAM source coverage keeps its data even where their statements overlap.
    /// </summary>
    [TestMethod]
    public void InspectorKeepsTheMappedPartsOfOverlappingDataStatements()
    {
        using DapTestClient client = new();
        BankedTarget target = Attach(client, 0x12FFF0, status: 0x04, emulation: false);
        target.Fill = 0xDB;
        target.Bytes[0x12FFF0] = 0xD0;
        target.Bytes[0x12FFF1] = 0x0B;
        target.Bytes[0x12FFFD] = 0x80;
        target.Bytes[0x12FFFE] = 0x41;
        target.Bytes[0x12FFFF] = 0x01;
        target.Bytes[0x120000] = 0x02;
        DebugInfo info = SessionField("_debug").GetValue(client.Session) as DebugInfo
            ?? throw new AssertFailedException("No debug information.");

        void Add(uint origin, int size, string source, BankedArea area)
        {
            string path = Path.Join(AppContext.BaseDirectory, $"banked-data-{area}.s");
            AssemblyOptions options = new(W65C816Isa.Name, (int)origin, size, allowPcWrap: true);
            AssemblyParseResult parsed = NativeAssembler.Parse(new AssemblySource(source, path), options);
            parsed.Diagnostics.Should().BeEmpty();
            AssemblyResult result = new NativeAssembler().AssembleWithLoadRanges(parsed.Project, options);
            result.Diagnostics.Should().BeEmpty();
            info.Add(new SourceMapModule(result, area));
        }

        Add(0x12FFFF, 2, "    .byte $01, $02\n", BankedArea.Rom);
        Add(0x12FFFD, 3, "    .byte $80, $41, $01\n", BankedArea.Ram);
        JsonObject inspected = client.Request("retro/memory/inspect", new JsonObject
        {
            ["memoryReference"] = "0x120040",
            ["address"] = 0x40
        });

        inspected["instruction"].Should().BeNull();
        inspected.Int("referenceCount").Should().Be(0);
    }

    /// <summary>
    ///  Wrapped data and the preceding label belong to the source bank, not the next bank's live instruction.
    /// </summary>
    [TestMethod]
    public void InspectorIgnoresWrappedDataAndNearbyLabelsFromThePreviousBank()
    {
        using DapTestClient client = new();
        BankedTarget target = Attach(client, 0x130000, status: 0x04, emulation: false);
        target.Fill = 0xDB;
        target.Bytes[0x12FFFF] = 0x01;
        target.Bytes[0x120000] = 0x02;
        target.Bytes[0x120001] = 0x03;
        target.Bytes[0x130000] = 0x80;
        target.Bytes[0x130001] = 0x0E;
        string path = Path.Join(AppContext.BaseDirectory, "banked-data-seam.s");
        AssemblyOptions options = new(W65C816Isa.Name, 0x12FFFF, 3, allowPcWrap: true);
        AssemblyParseResult parsed = NativeAssembler.Parse(new AssemblySource("Tail:\n    .byte 1, 2, 3\n", path), options);
        parsed.Diagnostics.Should().BeEmpty();
        AssemblyResult result = new NativeAssembler().AssembleWithLoadRanges(parsed.Project, options);
        result.Diagnostics.Should().BeEmpty();
        DebugInfo info = SessionField("_debug").GetValue(client.Session) as DebugInfo
            ?? throw new AssertFailedException("No debug information.");

        info.Add(new SourceMapModule(result, area: null));
        JsonObject Inspect(int address) => client.Request("retro/memory/inspect", new JsonObject
        {
            ["memoryReference"] = "0x130000",
            ["address"] = address
        });

        JsonObject start = Inspect(0);
        start["label"].Should().BeNull();
        JsonObject instruction = start.Object("instruction") ?? throw new AssertFailedException("Expected a decoded branch.");
        instruction.String("text").Should().Be("BRA $130010");
        JsonArray references = Inspect(0x10).Array("references") ?? throw new AssertFailedException("Expected branch references.");
        JsonObject branch = references.Should().ContainSingle().Which.Should().BeOfType<JsonObject>().Which;
        branch.Int("address").Should().Be(0);
        branch["label"].Should().BeNull();
    }

    /// <summary>
    ///  The instruction at PC uses the stopped width and wraps operand reads within PBR, not the listing.
    /// </summary>
    /// <param name="pc">The program address at a bank seam.</param>
    /// <param name="emulation">Whether E overrides the widths.</param>
    /// <param name="status">The value of P.</param>
    /// <param name="opcode">Which width the immediate needs.</param>
    /// <param name="text">The decoded instruction.</param>
    /// <param name="bytes">The encoded bytes shown in the listing.</param>
    [TestMethod]
    [DataRow(0x12FFFF, false, 0x04, 0xA9, "LDA #$1234", "A9 34 12")]
    [DataRow(0xFFFFFF, false, 0x24, 0xA9, "LDA #$34", "A9 34")]
    [DataRow(0x12FFFF, false, 0x04, 0xA2, "LDX #$1234", "A2 34 12")]
    [DataRow(0x12FFFF, false, 0x14, 0xA2, "LDX #$34", "A2 34")]
    [DataRow(0x12FFFF, true, 0x04, 0xA9, "LDA #$34", "A9 34")]
    public void StoppedInstructionFetchWrapsWithinTheProgramBank(
        int pc, bool emulation, int status, int opcode, string text, string bytes)
    {
        using DapTestClient client = new();
        BankedTarget target = Attach(client, (uint)pc, (byte)status, emulation);
        uint bank = (uint)pc & 0xFF0000;
        target.Bytes[(uint)pc] = (byte)opcode;
        target.Bytes[bank] = 0x34;
        bool wide = bytes.Length > 5;
        if (wide) { target.Bytes[bank + 1] = 0x12; }

        JsonObject[] list = Disassemble(client, (uint)pc - 1, count: 2, offset: 1);
        list.Should().HaveCount(2);
        JsonObject instruction = list[0];
        instruction.String("address").Should().Be($"0x{pc:X6}");
        instruction.String("instruction").Should().Be(text);
        instruction.String("instructionBytes").Should().Be(bytes);
        list[1].String("presentationHint").Should().Be("invalid");
        uint[] expected = wide ? [(uint)pc, bank, bank + 1] : [(uint)pc, bank];
        target.Reads.Should().Equal(expected);
    }

    /// <summary>
    ///  Live mode is not used in another bank, mid-instruction, or during a run.
    /// </summary>
    /// <param name="atBoundary">Whether the CPU is between instructions.</param>
    /// <param name="running">Whether the session has an active run.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    public void UnknownWidthDoesNotInventInstructionStarts(bool atBoundary, bool running)
    {
        using CancellationTokenSource run = new();
        using DapTestClient client = new();
        BankedTarget target = Attach(client, 0x128000, status: 0x04, emulation: false);
        target.AtBoundary = atBoundary;
        if (running) { SessionField("_run").SetValue(client.Session, run); }
        uint start = atBoundary && !running ? 0x138000u : 0x128000u;
        target.Bytes[start] = 0xA9;

        client.Fails("retro/memory/listing", new JsonObject { ["memoryReference"] = $"0x{start:X6}" })
            .Should().Contain("banked W65C816");

        JsonObject[] list = Disassemble(client, start, count: 3);
        list.Should().HaveCount(3);
        list[0].String("address").Should().Be($"0x{start:X6}");
        list.Should().OnlyContain(row => row.String("presentationHint") == "invalid");
        target.Reads.Should().Equal(start);
    }

    /// <summary>
    ///  A byte offset can select the next program bank. Earlier unproven starts are unavailable, not wrapped.
    /// </summary>
    [TestMethod]
    public void ByteOffsetSelectsTheBankBeforeInstructionOffsetsAreApplied()
    {
        using DapTestClient client = new();
        BankedTarget target = Attach(client, 0x12FFFF, status: 0x04, emulation: false);
        target.Bytes[0x130000] = 0xEA;
        target.Bytes[0x130001] = 0xEA;

        JsonObject[] list = Disassemble(client, 0x12FFFF, count: 2, offset: 1, instructionOffset: -1);
        list.Should().HaveCount(2);
        list[0].String("presentationHint").Should().Be("invalid");
        list[1].String("address").Should().Be("0x130000");
        list[1].String("instruction").Should().Be("NOP");
        target.Reads.Should().Equal(0x130000u);

        target.Reads.Clear();
        list = Disassemble(client, 0x12FFFF, count: 1, offset: 1, instructionOffset: 1);
        list.Should().HaveCount(1);
        list[0].String("address").Should().Be("0x130001");
        target.Reads.Should().Equal(0x130000u, 0x130001u);

        target.Reads.Clear();
        list = Disassemble(client, 0x130000, count: 2, instructionOffset: int.MinValue);
        list.Should().HaveCount(2);
        list.Should().OnlyContain(row => row.String("presentationHint") == "invalid");
        target.Reads.Should().BeEmpty();
    }

    /// <summary>
    ///  The stopped mode carries from the program counter through the instructions that follow it, as they change it,
    ///  and is unknown again where the code before does not lead.
    /// </summary>
    /// <param name="code">The code at the program counter, whose P is $30, in hex.</param>
    /// <param name="emulation">Whether the CPU is in emulation mode there.</param>
    /// <param name="expected">The last instruction, or null when its width is unknown.</param>
    [TestMethod]
    [DataRow("EA A9 34", false, "LDA #$34")]
    [DataRow("C2 20 A9 34 12", false, "LDA #$1234")]
    [DataRow("C2 20 A2 34", false, "LDX #$34")]
    [DataRow("C2 30 A2 34 12", false, "LDX #$1234")]
    [DataRow("C2 30 E2 20 A9 34", false, "LDA #$34")]
    [DataRow("C2 30 E2 20 A2 34 12", false, "LDX #$1234")]
    [DataRow("C2 30 20 00 80 A9 34 12", false, "LDA #$1234")]
    [DataRow("C2 30 A9 34", true, "LDA #$34")]
    [DataRow("18 FB C2 30 A9 34 12", true, "LDA #$1234")]
    [DataRow("C2 30 18 FB A9 34 12", false, "LDA #$1234")]
    [DataRow("C2 30 38 FB A9 34", false, "LDA #$34")]
    [DataRow("C2 30 38 FB 18 FB A9 34", false, "LDA #$34")]
    [DataRow("C2 30 18 EA FB A9 34", false, null)]
    [DataRow("C2 30 28 A9 34", false, null)]
    [DataRow("C2 30 28 E2 20 A9 34", false, "LDA #$34")]
    [DataRow("28 C2 30 A9 34 12", false, "LDA #$1234")]
    [DataRow("28 C2 30 A9 34", true, "LDA #$34")]
    [DataRow("C2 30 60 A9 34", false, null)]
    [DataRow("C2 30 80 02 A2 34", false, null)]
    [DataRow("C2 30 5C 00 80 12 A9 34", false, null)]
    public void LiveModeCarriesThroughTheCodeThatFollows(string code, bool emulation, string? expected)
    {
        using DapTestClient client = new();
        BankedTarget target = Attach(client, 0x128000, status: 0x30, emulation);
        target.Fill = 0xDB;
        byte[] bytes = Convert.FromHexString(code.Replace(" ", ""));
        for (int offset = 0; offset < bytes.Length; offset++)
        {
            target.Bytes[0x128000u + (uint)offset] = bytes[offset];
        }

        JsonObject[] list = [.. Disassemble(client, 0x128000, count: 10)
            .TakeWhile(row => row.String("presentationHint") != "invalid" && row.String("instruction") != "STP")];

        if (expected is not null)
        {
            list[^1].String("instruction").Should().Be(expected);
            return;
        }

        list.Should().NotContain(row => (row.String("instruction") ?? "").Contains("34"));
        JsonObject skipped = Disassemble(client, 0x128000, count: 1, instructionOffset: list.Length).Single();
        skipped.String("presentationHint").Should().Be("invalid");
    }

    /// <summary>
    ///  The row's source and symbol use the same wrapped operand as the decoder, not bytes in the following bank.
    /// </summary>
    [TestMethod]
    public void WrappedInstructionKeepsItsSourceAndSymbol()
    {
        using DapTestClient client = new();
        BankedTarget target = Attach(client, 0x12FFFF, status: 0x04, emulation: false);
        client.Request("retro/devices", []).Object("configuration").Should().NotBeNull();
        target.Bytes[0x12FFFF] = 0x80;
        target.Bytes[0x120000] = 0x00;
        target.Bytes[0x130000] = 0xEA;
        string path = Path.Join(AppContext.BaseDirectory, "banked-seam.s");
        AssemblyOptions options = new(W65C816Isa.Name, 0x12FFFF, 2, allowPcWrap: true);
        AssemblyParseResult parsed = NativeAssembler.Parse(new AssemblySource("Seam:\n    .byte $80, $00\n", path), options);
        parsed.Diagnostics.Should().BeEmpty();
        AssemblyResult result = new NativeAssembler().AssembleWithLoadRanges(parsed.Project, options);
        result.Diagnostics.Should().BeEmpty();
        DebugInfo info = SessionField("_debug").GetValue(client.Session) as DebugInfo
            ?? throw new AssertFailedException("No debug information.");

        info.Add(new SourceMapModule(result, area: null));
        JsonObject row = Disassemble(client, 0x12FFFF, count: 1).Should().ContainSingle().Which;
        row.String("instructionBytes").Should().Be("80 00");
        row.String("symbol").Should().Be("Seam");
        (row.Object("location")?.String("path")).Should().Be(path);
        row.Int("line").Should().Be(2);
        target.Reads.Should().Equal(0x12FFFFu, 0x120000u, 0x12FFFFu, 0x120000u);
    }

    /// <summary>
    ///  Two rows of one wrapped statement verify its bytes only once per request.
    /// </summary>
    [TestMethod]
    public void BankedRowsShareStatementFindingsForOneRequest()
    {
        const int BankSize = 0x10000;
        using DapTestClient client = new();
        BankedTarget target = Attach(client, 0xFF0000, status: 0x04, emulation: false);
        for (uint offset = 0; offset < BankSize; offset++) { target.Bytes[0xFF0000 | offset] = 0xEA; }
        AssemblyOptions options = new(W65C816Isa.Name, 0xFFFFFF, BankSize, allowPcWrap: true);
        string path = Path.Join(AppContext.BaseDirectory, "banked-fill.s");
        AssemblyParseResult parsed = NativeAssembler.Parse(new AssemblySource("    .res $10000, $EA\n", path), options);
        parsed.Diagnostics.Should().BeEmpty();
        AssemblyResult result = new NativeAssembler().AssembleWithLoadRanges(parsed.Project, options);
        result.Diagnostics.Should().BeEmpty();
        DebugInfo info = SessionField("_debug").GetValue(client.Session) as DebugInfo
            ?? throw new AssertFailedException("No debug information.");

        info.Add(new SourceMapModule(result, area: null));
        JsonObject[] list = Disassemble(client, 0xFF0000, count: 2);
        list.Should().HaveCount(2).And.OnlyContain(row => row.Int("line") == 1);
        target.Reads.Should().HaveCount(BankSize + 2, "one statement check and two opcode reads");

        target.Reads.Clear();
        target.Bytes[0xFFFFFF] = 0x00;
        list = Disassemble(client, 0xFF0000, count: 2);
        list.Should().AllSatisfy(row => row["line"].Should().BeNull("another request must check the changed bytes again"));
    }

    private static JsonObject[] Disassemble(
        DapTestClient client, uint reference, int count, int offset = 0, int instructionOffset = 0)
    {
        JsonArray list = client.Request("disassemble", new JsonObject
        {
            ["memoryReference"] = $"0x{reference:X6}",
            ["offset"] = offset,
            ["instructionOffset"] = instructionOffset,
            ["instructionCount"] = count
        }).Array("instructions") ?? throw new AssertFailedException("No disassembly listing.");

        return [.. list.Select(row => row as JsonObject ?? throw new AssertFailedException("Invalid instruction row."))];
    }

    private static BankedTarget Attach(DapTestClient client, uint pc, byte status, bool emulation)
    {
        client.Request("initialize", []).Bool("supportsDisassembleRequest").Should().BeTrue();
        IDebugTarget target = DispatchProxy.Create<IProcessorTarget, BankedTarget>();
        BankedTarget probe = (BankedTarget)target;
        probe.State = new(0, 0, 0, 0x01FF, 0, 0, (byte)(pc >> 16), unchecked((ushort)pc), status, emulation);
        SessionField("_target").SetValue(client.Session, target);
        return probe;
    }

    private static FieldInfo SessionField(string name) =>
        typeof(DebugSession).GetField(name, BindingFlags.Instance | BindingFlags.NonPublic)
            ?? throw new AssertFailedException($"No debugger field named {name}.");
}
