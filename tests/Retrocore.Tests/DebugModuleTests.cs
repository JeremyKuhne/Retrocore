// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Cpu.W65C816;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  Verifies debug modules read from source maps and the memory areas that decide where they apply.
/// </summary>
[TestClass]
public sealed partial class DebugModuleTests
{
    private const string MacroSource = """
        .macro inner v
          lda #v
          sta $10
        .endmacro
        .macro outer v
          inner v
          inx
        .endmacro
        start: outer 5
          inner 7
          nop
        .macro one
          iny
        .endmacro
          one

        """;

    /// <summary>
    ///  Reads report the storage the memory map selects: RAM banks, language-card banks, and internal or slot ROM.
    /// </summary>
    [TestMethod]
    public void ReadAreaFollowsTheMemoryMap()
    {
        Apple2Bus bus = new(new Apple2Roms(new byte[16384], new byte[4096]), new BlockDevice());
        bus.ReadArea(0x6000).Should().Be(Apple2MemoryArea.MainRam);
        bus.ReadArea(0xC050).Should().Be(Apple2MemoryArea.Io);
        bus.ReadArea(0xD000).Should().Be(Apple2MemoryArea.SystemRom);
        bus.ReadArea(0xC300).Should().Be(Apple2MemoryArea.SystemRom);
        bus.ReadArea(0xC500).Should().Be(Apple2MemoryArea.None);
        bus.ReadArea(0xC700).Should().Be(Apple2MemoryArea.Slot7Rom);

        bus.Read(0xC080);
        bus.ReadArea(0xD000).Should().Be(Apple2MemoryArea.MainLanguageCard);
        bus.Read(0xC088);
        bus.ReadArea(0xD000).Should().Be(Apple2MemoryArea.MainLanguageCardBank1);
        bus.ReadArea(0xE000).Should().Be(Apple2MemoryArea.MainLanguageCard);

        bus.Write(0xC009, 0);
        bus.ReadArea(0xD000).Should().Be(Apple2MemoryArea.AuxiliaryLanguageCardBank1);
        bus.ReadArea(0x0080).Should().Be(Apple2MemoryArea.AuxiliaryRam);
        bus.ReadArea(0x6000).Should().Be(Apple2MemoryArea.MainRam);
        bus.Write(0xC003, 0);
        bus.ReadArea(0x6000).Should().Be(Apple2MemoryArea.AuxiliaryRam);

        bus.Write(0xC007, 0);
        bus.ReadArea(0xC700).Should().Be(Apple2MemoryArea.SystemRom);
    }

    /// <summary>
    ///  Each address has its macro chain, innermost first, with the invocations that start there counted, and a
    ///  line's entries are each start of its code.
    /// </summary>
    [TestMethod]
    public void SourceMapModulesKeepMacroChains()
    {
        string directory = Directory.CreateTempSubdirectory("retrocore-module-").FullName;
        try
        {
            (string path, Apple2Bus bus, AssemblyResult result) = Load(directory);
            SourceMapModule module = new(result, Apple2MemoryArea.MainRam);

            DebugPosition first = At(module, bus, 0x6000);
            first.Chain.Should().Equal(
                new SourceLine(path, 2, "inner v"),
                new SourceLine(path, 6, "start: outer 5"),
                new SourceLine(path, 9));

            first.EntryDepth.Should().Be(2);
            At(module, bus, 0x6002).Chain[0].Should().Be(new SourceLine(path, 3, "inner v"));
            At(module, bus, 0x6002).EntryDepth.Should().Be(0);
            At(module, bus, 0x6004).Chain.Should().Equal(new SourceLine(path, 7, "start: outer 5"), new SourceLine(path, 9));
            At(module, bus, 0x6005).EntryDepth.Should().Be(1);
            At(module, bus, 0x6009).Chain.Should().Equal(new SourceLine(path, 11));
            At(module, bus, 0x600A).Chain.Should().Equal(new SourceLine(path, 13, "one"), new SourceLine(path, 15));

            module.Entries(path, 2).Should().Equal(0x6000, 0x6005);
            module.Entries(path, 9).Should().Equal(0x6000);
            module.Entries(path, 6).Should().Equal(0x6000);
            module.Entries(path, 10).Should().Equal(0x6005);
            module.TryResolve("start", out long start).Should().BeTrue();
            start.Should().Be(0x6000);
            module.Label(0x6004).Should().Be("start");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  Collapsed single-statement macros debug as their call line, as MACRO-10 instruction macros will.
    /// </summary>
    [TestMethod]
    public void SingleStatementMacrosCanDebugAsTheirCallLine()
    {
        string directory = Directory.CreateTempSubdirectory("retrocore-module-").FullName;
        try
        {
            (string path, Apple2Bus bus, AssemblyResult result) = Load(directory);
            SourceMapModule module = new(result, Apple2MemoryArea.MainRam, collapseSingleStatementMacros: true);

            At(module, bus, 0x600A).Chain.Should().Equal(new SourceLine(path, 15));
            At(module, bus, 0x600A).EntryDepth.Should().Be(0);
            At(module, bus, 0x6000).Chain.Should().HaveCount(3);
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  Source applies only where memory holds the code it assembled to, and only in the module's memory area.
    /// </summary>
    [TestMethod]
    public void SourceAppliesOnlyToItsOwnCode()
    {
        string directory = Directory.CreateTempSubdirectory("retrocore-module-").FullName;
        try
        {
            (_, Apple2Bus bus, AssemblyResult result) = Load(directory);
            DebugInfo debug = new();
            debug.Add(new SourceMapModule(result, Apple2MemoryArea.MainRam));

            debug.Position(new Apple2TestMemory(bus), 0x6009).Should().NotBeNull();
            bus.SetRam(auxiliary: false, 0x6009, 0x00);
            debug.Position(new Apple2TestMemory(bus), 0x6009).Should().BeNull();

            bus.Write(0xC003, 0);
            debug.Position(new Apple2TestMemory(bus), 0x6000).Should().BeNull();
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  A statement spanning a page boundary follows the live operand and the bank it is read from.
    /// </summary>
    [TestMethod]
    public void SourceAcrossPagesFollowsLiveOverlayAndBank()
    {
        const ushort Opcode = 0x60FF;
        const ushort Operand = 0x6100;
        string main = Path.Join(AppContext.BaseDirectory, "main.s");
        string auxiliary = Path.Join(AppContext.BaseDirectory, "auxiliary.s");
        AssemblyOptions options = new(ProcessorVariant.Mos6502, Opcode, 0x100);
        AssemblyResult mainCode = new NativeAssembler().Assemble(
            new AssemblySource("lda #1\n.logicalorg $60FF\nlda #2", main), options);

        AssemblyResult auxCode = new NativeAssembler().Assemble(new AssemblySource("lda #2", auxiliary), options);
        mainCode.Diagnostics.Should().BeEmpty();
        auxCode.Diagnostics.Should().BeEmpty();

        Apple2Bus bus = new(new Apple2Roms(new byte[16384], new byte[4096]));
        Apple2TestMemory memory = new(bus);
        DebugInfo debug = new();
        SourceMapModule mainModule = new(mainCode, Apple2MemoryArea.MainRam);
        debug.Add(mainModule);
        debug.Add(new SourceMapModule(auxCode, Apple2MemoryArea.AuxiliaryRam));
        bus.SetRam(auxiliary: false, Opcode, 0xA9);
        bus.SetRam(auxiliary: true, Opcode, 0xA9);
        bus.SetRam(auxiliary: true, Operand, 2);

        mainModule.Covers(Opcode - 1).Should().BeFalse();
        mainModule.Covers(Opcode).Should().BeTrue();
        mainModule.Covers(Operand).Should().BeTrue();
        mainModule.Covers(Operand + 1).Should().BeFalse();
        mainModule.Covers(0x6200).Should().BeFalse();

        SourceLine? LineAt(ushort address) => debug.Position(memory, address)?.Chain[0];
        bus.SetRam(auxiliary: false, Operand, 2);
        LineAt(Opcode).Should().Be(new SourceLine(main, 3));
        LineAt(Operand).Should().Be(new SourceLine(main, 3));
        bus.SetRam(auxiliary: false, Operand, 1);
        LineAt(Opcode).Should().Be(new SourceLine(main, 1));
        LineAt(Operand).Should().Be(new SourceLine(main, 1));
        bus.SetRam(auxiliary: false, Operand, 3);
        LineAt(Opcode).Should().BeNull();
        bus.SetRam(auxiliary: false, Operand, 2);
        bus.Write(0xC003, 0);
        LineAt(Opcode).Should().Be(new SourceLine(auxiliary, 1));
        bus.Write(0xC002, 0);
        LineAt(Opcode).Should().Be(new SourceLine(main, 3));
    }

    /// <summary>
    ///  The first module added that describes an address applies, including modules added after the address was
    ///  looked up.
    /// </summary>
    [TestMethod]
    public void ModulesApplyInTheOrderAdded()
    {
        string directory = Directory.CreateTempSubdirectory("retrocore-module-").FullName;
        try
        {
            (string path, Apple2Bus bus, AssemblyResult result) = Load(directory);
            Apple2TestMemory memory = new(bus);
            DebugInfo debug = new();
            debug.Position(memory, 0x600A).Should().BeNull();

            debug.Add(new SourceMapModule(result, Apple2MemoryArea.MainRam, collapseSingleStatementMacros: true));
            debug.Position(memory, 0x600A)?.Chain.Should().Equal(new SourceLine(path, 15));
            debug.Add(new SourceMapModule(result, Apple2MemoryArea.MainRam));
            debug.Position(memory, 0x600A)?.Chain.Should().Equal(new SourceLine(path, 15));
            debug.Position(memory, 0x6000)?.Chain.Should().HaveCount(3);
            debug.Position(memory, 0x6100).Should().BeNull();
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  The SDK's Retrocore Block Controller firmware source describes the slot's ROM while it is mapped, and not
    ///  internal ROM.
    /// </summary>
    [TestMethod]
    public void BlockControllerSourceDescribesTheSlotRom()
    {
        string source = Path.Join(AppContext.BaseDirectory, "Inputs", "Apple2", "BlockController.rom.asm");
        Apple2Bus bus = new(new Apple2Roms(new byte[16384], new byte[4096]), new BlockDevice());
        DebugInfo debug = new();
        debug.Add(new SourceMapModule(SdkModules.AssembleRom(source), Apple2MemoryArea.Slot7Rom));

        DebugPosition? entry = debug.Position(new Apple2TestMemory(bus), 0xC700);
        entry.Should().NotBeNull();
        entry?.Chain[0].Path.Should().Be(Path.GetFullPath(source));
        debug.Resolve("BlockControllerDriver").Should().BeInRange(0xC700, 0xC7FF);

        bus.Write(0xC007, 0);
        debug.Position(new Apple2TestMemory(bus), 0xC700).Should().BeNull();
    }

    /// <summary>
    ///  A 68000 program's source map covers its addresses above 64K, where its bytes are, and not the same low 16 bits;
    ///  its lines' entries and its labels are the full addresses, and a label resolves to its full address.
    /// </summary>
    [TestMethod]
    public void WideSourceMapCoversItsAddresses()
    {
        const uint Origin = 0xFE_0010;
        string path = Path.Join(AppContext.BaseDirectory, "wide.s");
        string text = """
            Start:  MOVEQ #1,D0
                    NOP
            Done:   BRA Done
            """;

        AssemblySource source = new(text, path);
        AssemblyOptions options = new(M68000Isa.Name, (int)Origin, 6);
        AssemblyResult result = new NativeAssembler().Assemble(source, options);
        result.Diagnostics.Should().BeEmpty();
        SourceMapModule module = new(result, area: null);
        WideTestMemory memory = new();
        DebugInfo debug = new() { AddressMask = M68000Isa.InstructionSet.AddressMask };
        debug.Add(module);

        module.Covers(Origin).Should().BeTrue();
        module.Covers(Origin + 5).Should().BeTrue();
        module.Covers(Origin & 0xFFFF).Should().BeFalse("the low 16 bits are another address");
        module.Position(memory, Origin).Should().BeNull("memory doesn't hold the program yet");
        result.Sections[0].Bytes.Span.CopyTo(memory.Bytes.AsSpan((int)Origin));
        DebugPosition nop = module.Position(memory, Origin + 2) ?? throw new AssertFailedException("No source at the NOP.");
        nop.Chain[0].Line.Should().Be(2);
        nop.Start.Should().Be(Origin + 2);
        DebugPosition done = debug.Position(memory, Origin + 4) ?? throw new AssertFailedException("No source at Done.");
        done.Chain[0].Line.Should().Be(3);
        module.Entries(path, 3).Should().Equal(Origin + 4);
        module.Label(Origin + 3).Should().Be("Start");
        debug.Resolve("Done", memory).Should().Be(Origin + 4);
    }

    /// <summary>
    ///  A program's variable keeps its name once its value has changed, though a later module has a label of that name
    ///  in a scope, and an earlier one that is not in memory defines the name too. A later module's symbol outside any
    ///  scope takes the name then.
    /// </summary>
    /// <param name="scoped">Whether the later module's label is in a scope.</param>
    /// <param name="local">Whether the program's variable is in a scope.</param>
    [TestMethod]
    [DataRow(true, false)]
    [DataRow(true, true)]
    [DataRow(false, false)]
    [DataRow(false, true)]
    public void ChangedVariableKeepsItsNameFromInnerLabels(bool scoped, bool local)
    {
        const uint Program = 0x6000, Rom = 0x7000;
        string label = scoped ? ".proc Copy\n    nop\nLengths:\n    rts\n.endproc" : "    nop\nLengths:\n    rts";
        string program = "    lda Lengths\n    rts\nLengths:\n    .byte 0, 0, 0";
        if (local) { program = $".proc Main\n{program}\n.endproc"; }
        (DebugInfo debug, WideTestMemory memory) = ProgramAndRom(program, label);

        debug.Resolve("Lengths", memory).Should().Be(Program + 4);
        memory.Bytes[Program + 4] = 1;
        debug.Resolve("Lengths", memory).Should().Be(scoped ? Program + 4 : Rom + 1);
    }

    /// <summary>
    ///  A later module's inner label has its name when an earlier module only gives a constant outside its code that
    ///  name, or is not in memory: the Monitor's routines, while DOS is not loaded.
    /// </summary>
    /// <param name="constant">Whether the earlier module's symbol is a constant.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void InnerLabelHasItsNameWithoutAnEarlierRoutineInMemory(bool constant)
    {
        const uint Program = 0x6000, Rom = 0x7000;
        string program = constant ? "Uppercase = $6800\n    lda #1\n    rts" : "Uppercase:\n    lda #1\n    rts";
        const string Monitor = ".proc GetLine\n    nop\nUppercase:\n    rts\n.endproc";
        (DebugInfo debug, WideTestMemory memory) = ProgramAndRom(program, Monitor);
        if (!constant)
        {
            debug.Resolve("Uppercase", memory).Should().Be(Program);
            memory.Bytes.AsSpan((int)Program, 3).Clear();
        }

        debug.Resolve("Uppercase", memory).Should().Be(Rom + 1);
    }

    // Debug information for a program at $6000 and a ROM at $7000, both in memory, after one that is not.
    private static (DebugInfo Debug, WideTestMemory Memory) ProgramAndRom(string program, string rom)
    {
        WideTestMemory memory = new();
        DebugInfo debug = new();

        // Another program's code, which is not in memory.
        debug.Add(Module("    nop\nLengths:\n    rts", 0x5000));
        memory.Bytes.AsSpan(0x5000, 2).Clear();
        debug.Add(Module(program, 0x6000));
        debug.Add(Module(rom, 0x7000));
        return (debug, memory);

        SourceMapModule Module(string text, uint origin)
        {
            AssemblyResult result = new NativeAssembler().Assemble(
                new AssemblySource(text, Path.Join(AppContext.BaseDirectory, $"{origin:X}.s")),
                new(ProcessorVariant.Mos6502, (int)origin, 0x10));

            result.Diagnostics.Should().BeEmpty();
            result.Sections[0].Bytes.Span.CopyTo(memory.Bytes.AsSpan((int)origin));
            return new(result, area: null);
        }
    }

    /// <summary>
    ///  The source map verifies wrapped bytes in the original bank and an explicit origin gap in linear order.
    /// </summary>
    /// <param name="wrap">Whether the statement uses the program bank's wrap instead of an origin gap.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void BankedSourceMapChecksTheStatementsRunRanges(bool wrap)
    {
        const uint Origin = 0x12FFFF;
        uint second = wrap ? 0x120000u : 0x130000u;
        uint wrongBank = wrap ? 0x130000u : 0x120000u;
        string text = wrap ? "Seam:\n    .byte $80, $42\n" : ".org $130001\n    nop\n";
        AssemblyOptions options = new(W65C816Isa.Name, (int)Origin, wrap ? 2 : 3, allowPcWrap: true);
        AssemblyParseResult parsed = NativeAssembler.Parse(new AssemblySource(text, Path.Join(AppContext.BaseDirectory, "banked.s")), options);
        parsed.Diagnostics.Should().BeEmpty();
        AssemblyResult result = new NativeAssembler().AssembleWithLoadRanges(parsed.Project, options);
        result.Diagnostics.Should().BeEmpty();
        SourceMapModule module = new(result, area: null);
        WideTestMemory memory = new();
        memory.Bytes[Origin] = wrap ? (byte)0x80 : (byte)0;
        memory.Bytes[second] = wrap ? (byte)0x42 : (byte)0;
        memory.Bytes[wrongBank] = 0xFF;

        module.Covers(second).Should().BeTrue();
        module.Covers(wrongBank).Should().BeFalse();
        (module.Position(memory, Origin)?.Start).Should().Be(Origin);
        (module.Position(memory, second)?.Start).Should().Be(Origin);

        memory.Bytes[second] ^= 0xFF;
        module.Position(memory, Origin).Should().BeNull();
        module.Position(memory, second).Should().BeNull();
    }

    private static DebugPosition At(SourceMapModule module, Apple2Bus bus, ushort address) =>
        module.Position(new Apple2TestMemory(bus), address) ?? throw new AssertFailedException($"No source at ${address:X4}.");

    private static (string Path, Apple2Bus Bus, AssemblyResult Result) Load(string directory)
    {
        string path = Path.Join(directory, "main.s");
        File.WriteAllText(path, MacroSource);
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(File.ReadAllText(path), path),
            new(ProcessorVariant.Mos6502, 0x6000, 0x100));

        result.Diagnostics.Should().BeEmpty();
        Apple2Bus bus = new(new Apple2Roms(new byte[16384], new byte[4096]));
        ReadOnlySpan<byte> bytes = result.Sections[0].Bytes.Span;
        for (int index = 0; index < bytes.Length; index++)
        {
            bus.SetRam(auxiliary: false, (ushort)(0x6000 + index), bytes[index]);
        }

        return (path, bus, result);
    }
}
