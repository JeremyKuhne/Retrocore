// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Cpu.Z80;
using Retrocore.Debug;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the debug host's command-line tools for agents and people: reading a DOS disk's files, and
///  disassembling a program with the machine's names from the SDK sources.
/// </summary>
[TestClass]
public sealed class DisassembleCommandTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    // A program that clears the screen, prints from a table until a zero, and returns:
    //   $0800 JSR HOME; LDX #0; loop: LDA $0810,X; BEQ done; JSR COUT; INX; BNE loop; done: RTS; table "HI", 0
    private static readonly byte[] s_program =
    [
        0x20, 0x58, 0xFC, 0xA2, 0x00, 0xBD, 0x10, 0x08, 0xF0, 0x06, 0x20, 0xED, 0xFD, 0xE8, 0xD0, 0xF5,
        0xC8, 0xC9, 0x00
    ];

    /// <summary>
    ///  A disk's files read back as they were written, from DOS order and ProDOS order, with a binary file's
    ///  address and length and a program's length taken apart.
    /// </summary>
    [TestMethod]
    public void DiskFilesReadBack()
    {
        byte[] dos = new byte[DosDisk.DosTrackCount * 16 * DosDisk.SectorSize];
        DosFile binary = DosFile.Binary("PRINT HI", 0x0800, s_program);
        DosFile program = DosFile.AppleSoft("HELLO", [0x00, 0x00]);
        byte[] disk = DosDisk.Create(dos, [binary, program with { Locked = true }]);

        IReadOnlyList<DosFile> files = DosDisk.ReadFiles(disk);
        files.Select(file => file.Name).Should().Equal("PRINT HI", "HELLO");
        files[1].Locked.Should().BeTrue();
        files[0].TryGetBinary(out int address, out ReadOnlyMemory<byte> data).Should().BeTrue();
        address.Should().Be(0x0800);
        data.ToArray().Should().Equal(s_program);
        files[1].TryGetProgram(out ReadOnlyMemory<byte> basic).Should().BeTrue();
        basic.ToArray().Should().Equal([0x00, 0x00]);
        files[1].TryGetBinary(out _, out _).Should().BeFalse("it is not a binary file");

        DosDisk.ReadFiles(ProDosOrder(disk), proDosOrder: true).Select(file => file.Name).Should().Equal("PRINT HI", "HELLO");
    }

    /// <summary>
    ///  The disassembly names the Monitor's routines, keeps the hints' names, comments and data, and assembles back
    ///  to the program's bytes.
    /// </summary>
    [TestMethod]
    public void DisassemblyNamesTheMachineAndReassembles()
    {
        string directory = Directory.CreateTempSubdirectory("retrocore-disassemble-").FullName;
        try
        {
            string input = Path.Join(directory, "print.bin");
            string hints = Path.Join(directory, "hints.json");
            string output = Path.Join(directory, "print.asm");
            File.WriteAllBytes(input, s_program);
            File.WriteAllText(hints, """
                {
                  "names": { "$0805": "PrintLoop", "$0810": "Message" },
                  "comments": { "$0800": "Prints the message." },
                  "data": [{ "start": "$0810", "end": "$0812" }]
                }
                """);

            DisassembleCommand.Run([input, output, "--origin", "$0800", "--hints", hints, "--sdk-roms", s_inputs]).Should().Be(0);
            string source = File.ReadAllText(output);
            source.Should().Contain("; From Monitor.asm.").And.Contain("Home = $FC58").And.Contain("CharacterOut = $FDED");
            source.Should().Contain("JSR Home").And.Contain("JSR CharacterOut").And.Contain("PrintLoop:").And.Contain("LDA Message,X");
            source.Should().Contain("; Prints the message.");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  <c>--case lower</c> writes the instructions in lowercase, as the SDK's sources are, keeping the names' case,
    ///  and the source still assembles back to the program's bytes.
    /// </summary>
    [TestMethod]
    public void LowercaseKeepsNamesAndBytes()
    {
        string directory = Directory.CreateTempSubdirectory("retrocore-disassemble-").FullName;
        try
        {
            string input = Path.Join(directory, "print.bin");
            string hints = Path.Join(directory, "hints.json");
            string output = Path.Join(directory, "print.asm");
            File.WriteAllBytes(input, s_program);
            File.WriteAllText(hints, """
                {
                  "names": { "$0805": "PrintLoop", "$0810": "Message" },
                  "data": [{ "start": "$0810", "end": "$0812" }]
                }
                """);

            DisassembleCommand.Run([input, output, "--origin", "$0800", "--hints", hints, "--sdk-roms", s_inputs, "--case", "lower"])
                .Should().Be(0);

            string source = File.ReadAllText(output);
            source.Should().Contain("jsr Home").And.Contain("jsr CharacterOut").And.Contain("lda Message,x").And.Contain("PrintLoop:");
            source.Should().NotContain("JSR").And.NotContain("LDA");
            DisassembleCommand.Lowercase("    ASL A\n    LDA (Pointer),Y\n    STA TABLE,X ; KEEP").Should()
                .Be("    asl a\n    lda (Pointer),y\n    sta TABLE,x ; KEEP");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  A Monitor routine in a family scope keeps its qualified name: the source calls it by that name and defines
    ///  it inside its scopes, each opened once, and assembles back to the program's bytes. A page-zero byte the
    ///  Monitor shares takes its shared name, not the name one routine gives it ($2E) or a value that equals it ($3A),
    ///  and a .set variable's last value ($A0C0, MnemonicBits) names nothing. The Monitor's Equates.asm holds
    ///  locations, which are kept ($25 CV, $C100 DispatchFunction); the II Plus has no IIe firmware, so only the
    ///  Monitor names those.
    /// </summary>
    [TestMethod]
    public void DisassemblyNamesScopedRoutines()
    {
        // $0800 JSR $F800 (LowRes::Plot); JSR $F832 (LowRes::Clear); JSR $F88C (Disassembler::Decode);
        // JSR $F88E (Disassembler::Decode::Opcode); JSR $FDED (CharacterOut); LDA $2E; LDA $3A; LDA $A0C0; LDA $25;
        // JSR $C100; RTS
        byte[] program =
        [
            0x20, 0x00, 0xF8, 0x20, 0x32, 0xF8, 0x20, 0x8C, 0xF8, 0x20, 0x8E, 0xF8, 0x20, 0xED, 0xFD, 0xA5, 0x2E, 0xA5,
            0x3A, 0xAD, 0xC0, 0xA0, 0xA5, 0x25, 0x20, 0x00, 0xC1, 0x60
        ];

        string directory = Directory.CreateTempSubdirectory("retrocore-disassemble-").FullName;
        try
        {
            string input = Path.Join(directory, "plot.bin");
            string output = Path.Join(directory, "plot.asm");
            File.WriteAllBytes(input, program);

            string[] args = [input, output, "--origin", "$0800", "--machine", "iiplus", "--sdk-roms", s_inputs];
            DisassembleCommand.Run(args).Should().Be(0);
            string source = File.ReadAllText(output);
            source.Should().Contain("JSR LowRes::Plot").And.Contain("JSR LowRes::Clear").And.Contain("JSR CharacterOut");
            source.Should().Contain("JSR Disassembler::Decode\n").And.Contain("JSR Disassembler::Decode::Opcode");
            source.Should().Contain("""
                .scope Disassembler
                Decode = $F88C
                .scope Decode
                Opcode = $F88E
                .endscope
                .endscope
                .scope LowRes
                Clear = $F832
                Plot = $F800
                .endscope
                """.ReplaceLineEndings("\n"));

            source.Should().Contain("LDA PlotMask").And.Contain("LDA ProgramCounter").And.NotContain("MnemonicBits");
            source.Should().Contain("LDA CV").And.Contain("JSR DispatchFunction");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  A hint's name that looks like a scoped name's stand-in keeps its own address: the stand-ins are chosen apart
    ///  from the hints' and the machine's names.
    /// </summary>
    [TestMethod]
    public void HintNamedLikeAStandInKeepsItsAddress()
    {
        // $0800 STA $0300 (the hint's Scoped__0); JSR $F800 (LowRes::Plot); RTS
        byte[] program = [0x8D, 0x00, 0x03, 0x20, 0x00, 0xF8, 0x60];
        string directory = Directory.CreateTempSubdirectory("retrocore-disassemble-").FullName;
        try
        {
            string input = Path.Join(directory, "store.bin");
            string hints = Path.Join(directory, "hints.json");
            string output = Path.Join(directory, "store.asm");
            File.WriteAllBytes(input, program);
            File.WriteAllText(hints, """{ "names": { "$0300": "Scoped__0" } }""");

            string[] args = [input, output, "--origin", "$0800", "--hints", hints, "--sdk-roms", s_inputs];
            DisassembleCommand.Run(args).Should().Be(0);
            string source = File.ReadAllText(output);
            source.Should().Contain("STA Scoped__0").And.Contain("Scoped__0 = $0300").And.Contain("JSR LowRes::Plot");
            source.Should().Contain(".scope LowRes\nPlot = $F800\n.endscope\n");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  A scope two files' names share is opened in the first file's group and continued in the second's, so the
    ///  source assembles, calling each by its qualified name.
    /// </summary>
    [TestMethod]
    public void ScopeSharedByTwoFilesIsContinued()
    {
        string exported = ".cpu Mos6502\nScoped__0 = $F800\nScoped__1 = $C100\n.org $0800\n    JSR Scoped__0\n    JSR Scoped__1";
        Dictionary<string, string> files = new(StringComparer.Ordinal)
        {
            ["Scoped__0"] = "Monitor.asm",
            ["Scoped__1"] = "Firmware.asm"
        };

        ScopedNames scoped = new([]);
        scoped.StandInFor("Escape::A").Should().Be("Scoped__0");
        scoped.StandInFor("Escape::B").Should().Be("Scoped__1");

        string source = DisassembleCommand.Arrange(exported, "A test.", files, [], scoped);

        source.Should().Contain("; From Firmware.asm.\n.scope Escape\nB = $C100\n.endscope\n");
        source.Should().Contain("; From Monitor.asm.\n.scope Escape continued\nA = $F800\n.endscope\n");
        source.Should().Contain("JSR Escape::A\n    JSR Escape::B");
        AssemblyOptions options = new(ProcessorVariant.Mos6502, 0x0800, 6);
        AssemblyResult result = new Retrocore.Assembler.Assembler().Assemble(new AssemblySource(source, "shared.asm"), options);
        result.Diagnostics.Should().BeEmpty();
        result.Sections[0].Bytes.ToArray().Should().Equal(0x20, 0x00, 0xF8, 0x20, 0x00, 0xC1);
    }

    /// <summary>
    ///  A Z80 program disassembles with <c>--cpu Z80</c>, with no Apple II names, and its text at the restart addresses
    ///  stays data when the hints turn the CPU's vectors off; the source assembles back to the same bytes. An Apple II
    ///  machine with the Z80 is an error, and so is a hint past its 16 bits.
    /// </summary>
    [TestMethod]
    public void Z80ProgramDisassemblesAndReassembles()
    {
        // $0000 JP $0010; $0003 "HELLO, WORLD!"; $0010 LD HL,$0003; loop: LD A,[HL]; OR A; RET Z; INC HL; JR loop
        byte[] program =
        [
            0xC3, 0x10, 0x00, .. "HELLO, WORLD!"u8, 0x21, 0x03, 0x00, 0x7E, 0xB7, 0xC8, 0x23, 0x18, 0xFA
        ];

        string directory = Directory.CreateTempSubdirectory("retrocore-disassemble-").FullName;
        try
        {
            string input = Path.Join(directory, "hello.bin");
            string hints = Path.Join(directory, "hints.json");
            string output = Path.Join(directory, "hello.asm");
            File.WriteAllBytes(input, program);
            File.WriteAllText(hints, """
                {
                  "names": { "$0003": "Message", "$0013": "PrintLoop" },
                  "vectors": false
                }
                """);

            DisassembleCommand.Run([input, output, "--origin", "$0000", "--cpu", "Z80", "--hints", hints]).Should().Be(0);
            string source = File.ReadAllText(output);
            source.Should().Contain("Message:").And.Contain("PrintLoop:").And.Contain("JR PrintLoop");
            source.Should().NotContain("RST").And.NotContain("Monitor.asm");

            Retrocore.Assembler.Assembler assembler = new();
            AssemblyOptions options = new(Z80Isa.Name, 0x0000, program.Length);
            AssemblyResult result = assembler.Assemble(new AssemblySource(source, output), options);
            result.Diagnostics.Should().BeEmpty();
            result.Sections[0].Bytes.ToArray().Should().Equal(program);

            // An Apple II's names are for 6502 code, so asking for one with the Z80 is an error.
            string[] apple = [input, output, "--origin", "$0000", "--cpu", "Z80", "--machine", "iiplus", "--sdk-roms", s_inputs];
            DisassembleCommand.Run(apple).Should().NotBe(0);

            // A hint past the Z80's 16 bits is an error, not a hint left out.
            File.WriteAllText(hints, """{ "entries": ["$10000"] }""");
            DisassembleCommand.Run([input, output, "--origin", "$0000", "--cpu", "Z80", "--hints", hints]).Should().NotBe(0);
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  A 68000 program in ROM at <c>$FE0000</c> disassembles with <c>--cpu M68000</c>: its hints name addresses past
    ///  16 bits and pin its vectors as data; a return address it loads before a jump is an entry the hints give; an
    ///  instruction whose index word has bits the 68000 ignores stays bytes; and the source assembles back to the
    ///  same bytes.
    /// </summary>
    [TestMethod]
    public void M68000ProgramDisassemblesAndReassembles()
    {
        byte[] program = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource("""
                .cpu M68000
                .org $FE0000
                Vectors: .byte $00, $00, $04, $80, $00, $FE, $00, $08
                Start:  LEA [Back,PC],A4
                        BRA Routine
                Back:   MOVE.B #$01,[$FCDD81]
                Done:   BRA Done
                Routine:
                        JMP [A4]
                Odd:    .byte $30, $30, $01, $00
                """),
            new AssemblyOptions(M68000Isa.Name, 0xFE0000, 0x30)).Sections[0].Bytes.ToArray();

        string directory = Directory.CreateTempSubdirectory("retrocore-disassemble-").FullName;
        try
        {
            string input = Path.Join(directory, "rom.bin");
            string hints = Path.Join(directory, "hints.json");
            string output = Path.Join(directory, "rom.asm");
            File.WriteAllBytes(input, program);

            // Odd is MOVE.W [$00,A0,D0.W],D0 with bit 8 of its index word set, reached from no code but an entry.
            File.WriteAllText(hints, """
                {
                  "entries": ["$FE0008", "$FE000E", "$FE001A"],
                  "data": [{ "start": "$FE0000", "length": 8 }],
                  "names": { "$FE0008": "Start", "$FCDD81": "KeyboardVia" }
                }
                """);

            string[] arguments = [input, output, "--origin", "$FE0000", "--cpu", "M68000", "--hints", hints];
            DisassembleCommand.Run(arguments).Should().Be(0);
            string source = File.ReadAllText(output);
            source.Should().Contain("KeyboardVia = $FCDD81").And.Contain(".org $FE0000").And.Contain("Start:");
            source.Should().Contain("MOVE.B #$01,[KeyboardVia]").And.Contain("JMP [A4]");
            source.Should().Contain("$30, $30, $01, $00", "the index word's bit 8 has no syntax");

            AssemblyOptions options = new(M68000Isa.Name, 0xFE0000, program.Length);
            AssemblyResult result = new Retrocore.Assembler.Assembler().Assemble(new AssemblySource(source, output), options);
            result.Diagnostics.Should().BeEmpty();
            result.Sections[0].Bytes.ToArray().Should().Equal(program);
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  With the 1980 System Master, MASTER CREATE comes straight off the disk, names DOS's and the Monitor's
    ///  addresses, and assembles back to the same bytes.
    /// </summary>
    [TestMethod]
    public void MasterCreateDisassemblesFromTheSystemMaster()
    {
        string disk = Path.Join(ExternalTestData.Root, "iie-disks", "DOS 3.3 System Master - 680-0051-01 (1980).dsk");
        if (!File.Exists(disk)) { Assert.Inconclusive($"The DOS 3.3 System Master ({disk}) is missing."); }

        string directory = Directory.CreateTempSubdirectory("retrocore-disassemble-").FullName;
        try
        {
            string output = Path.Join(directory, "MasterCreate.asm");
            string[] args = ["--disk", disk, "--file", "MASTER CREATE", output, "--dos", "3.3-1980", "--sdk-roms", s_inputs];
            DisassembleCommand.Run(args).Should().Be(0);
            File.ReadAllText(output).Should().Contain("JSR GetLine").And.Contain("STA SoftEntryCheck");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  A definition in a module's part, in a folder beside the module's main file, is named as the module's when a
    ///  disassembly picks between names at one address; a file with no such main file is its own module.
    /// </summary>
    [TestMethod]
    public void PartsInAModuleFolderBelongToTheModule()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-module").FullName;
        try
        {
            File.WriteAllText(Path.Join(folder, "Monitor.asm"), ".include \"Monitor/Screen.asm\"\n");
            string part = Path.Join(Directory.CreateDirectory(Path.Join(folder, "Monitor")).FullName, "Screen.asm");
            File.WriteAllText(part, "    rts\n");
            string other = Path.Join(Directory.CreateDirectory(Path.Join(folder, "Other")).FullName, "Lone.asm");
            File.WriteAllText(other, "    rts\n");

            MachineSymbols.ModuleFile(part).Should().Be("Monitor.asm");
            MachineSymbols.ModuleFile(other).Should().Be("Lone.asm");
            MachineSymbols.ModuleFile(Path.Join(folder, "Monitor.asm")).Should().Be("Monitor.asm");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // The same disk with each track's sectors in ProDOS's order.
    private static byte[] ProDosOrder(byte[] disk)
    {
        byte[] reordered = new byte[disk.Length];
        for (int track = 0; track < DosDisk.TrackCount; track++)
        {
            for (int physical = 0; physical < 16; physical++)
            {
                int dos = physical == 15 ? 15 : physical * 7 % 15;
                int proDos = physical == 15 ? 15 : physical * 8 % 15;
                disk.AsSpan(((track * 16) + dos) * DosDisk.SectorSize, DosDisk.SectorSize)
                    .CopyTo(reordered.AsSpan(((track * 16) + proDos) * DosDisk.SectorSize));
            }
        }

        return reordered;
    }
}
