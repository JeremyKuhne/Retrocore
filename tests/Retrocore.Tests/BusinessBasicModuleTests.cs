// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Apple3;
using Retrocore.Media;
using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the sources of Business BASIC's invokable modules, and the <c>.INV</c> files built from them.
/// </summary>
/// <remarks>
///  <para>
///   A source assembles a module as BASIC has it in memory, except its attribute tables, which are empty. The digests are
///   of Apple's files loaded that way at $3000, so the source is checked with no disk. The disk
///   (<c>RETROCORE_APPLE3_DISKS</c>) adds the files' own check.
///  </para>
/// </remarks>
[TestClass]
public sealed class BusinessBasicModuleTests
{
    private const int Origin = 0x3000;
    private const int WindowStart = 0x2000;
    private const int BlockSize = 512;
    private const int RecordSize = 16;
    private const int ReferenceRecord = 2;
    private const int DefinitionRecord = 6;
    private const int ProcedureRecord = 11;
    private const int FunctionRecord = 12;
    private const int CodeFileType = 2;
    private const int BasicThread = 2;
    private const ushort GraphicsMemoryPages = 0x1907;

    /// <summary>
    ///  Each source assembles without diagnostics to Apple's code.
    /// </summary>
    /// <param name="source">The source.</param>
    /// <param name="size">The code's size, with its attribute tables and dictionary.</param>
    /// <param name="digest">The SHA-256 of Apple's code at $3000, its attribute tables cleared.</param>
    [TestMethod]
    [DataRow("ReadCrt", 82, "CF85B896D14C154F9B0FABB6D8DF739CC7053D56510DAA863AEE3B3EF69BCAC6")]
    [DataRow("TimeSet", 206, "7BDA96ED380E03D0BC7C517089AAB4364E6835B8E9320BDA2A88C762AA14AC00")]
    [DataRow("Volumes", 790, "259253007B6E334EFEB71729E15E3D44756DD9DE243F43842E9FD376B244CD15")]
    [DataRow("Request", 1184, "32AC97592152B94D1EFA3AE3844796F3241571ACA4FE5C89E9038F30EF4C692E")]
    [DataRow("Bgraf", 3442, "F5C24EA34E35C87825528285D371AC8D95C842A9A287A38CB0F224EB854C30A8")]
    [DataRow("Renumber", 4694, "00001F9A9BAFE1B894CE22288F28D0AFDC2FC1D41F59B87D298C2651FAE6E5EB")]
    [DataRow("Download", 750, "6077DCA191B75B3DC3AD861BF7A72B1975AC4A61E50EBD8DD6D155EC1BE93AD8")]
    public void SourceMatchesItsDigest(string source, int size, string digest)
    {
        byte[] code = Assemble(source, Origin);
        code.Should().HaveCount(size);
        Convert.ToHexString(SHA256.HashData(code)).Should().Be(digest);
    }

    /// <summary>
    ///  A built file, relocated as <c>INVOKE</c> does it, is the source assembled at that address.
    /// </summary>
    /// <param name="source">The source.</param>
    [TestMethod]
    [DataRow("ReadCrt")]
    [DataRow("TimeSet")]
    [DataRow("Volumes")]
    [DataRow("Download")]
    [DataRow("Request")]
    [DataRow("Bgraf")]
    [DataRow("Renumber")]
    public void BuiltFileRelocates(string source)
    {
        byte[] file = BusinessBasicModule.Build(SourcePath(source));
        foreach (int origin in (int[])[Origin, 0x23AE, 0x9000])
        {
            Load(file, origin).Code.Should().Equal(Assemble(source, origin), $"at ${origin:X4}");
        }
    }

    /// <summary>
    ///  A source that isn't in a module's shape is refused, and the message says why.
    /// </summary>
    /// <param name="from">What to replace in <c>ReadCrt.asm</c>.</param>
    /// <param name="to">What to put there.</param>
    /// <param name="message">What the message says.</param>
    [TestMethod]
    [DataRow(".proc ReadCharacter", "    nop\n.proc ReadCharacter", "code before its first procedure")]
    [DataRow("EndProcedure 7", "EndProcedure 6", "7 words to relocate")]
    [DataRow("EndDictionary 1", "EndDictionary 2", "dictionary has another count")]
    [DataRow("    rts\n", "    lda #<ReadCharacter\n    rts\n", "not in a word")]
    [DataRow("LinkerRecords:", "Records:", "has no LinkerRecords")]
    public void BadSourceIsRefused(string from, string to, string message)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-module-").FullName;
        try
        {
            string text = File.ReadAllText(SourcePath("ReadCrt")).ReplaceLineEndings("\n");
            text.Should().Contain(from);
            string path = Path.Join(folder, "ReadCrt.asm");
            File.WriteAllText(path, text.Replace(from, to));
            File.Copy(SourcePath("ModuleCalls"), Path.Join(folder, "ModuleCalls.asm"));
            Action build = () => BusinessBasicModule.Build(path);
            build.Should().Throw<InvalidDataException>().WithMessage($"*{message}*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With Apple's disk, its files load as the built ones do, with the same procedures.
    /// </summary>
    /// <param name="source">The source.</param>
    /// <param name="name">Apple's file.</param>
    [TestMethod]
    [DataRow("ReadCrt", "READCRT.INV")]
    [DataRow("TimeSet", "TIMESET.INV")]
    [DataRow("Volumes", "VOLUMES.INV")]
    [DataRow("Download", "DOWNLOAD.INV")]
    [DataRow("Request", "REQUEST.INV")]
    [DataRow("Bgraf", "BGRAF.INV")]
    [DataRow("Renumber", "RENUMBER.INV")]
    public void BuiltFileMatchesTheDisk(string source, string name)
    {
        (byte[] Code, string[] Procedures) apple = Load(SosVolumeTests.Volume("Apple3BusBasic1.23.dsk").ReadFile(name), Origin);
        (byte[] Code, string[] Procedures) built = Load(BusinessBasicModule.Build(SourcePath(source)), Origin);
        built.Code.Should().Equal(apple.Code);
        built.Procedures.Should().Equal(apple.Procedures);
    }

    /// <summary>
    ///  The modules' names for BASIC's memory have the addresses BASIC's source gives them, in each version.
    /// </summary>
    [TestMethod]
    public void ModuleNamesAreBasics()
    {
        string interpreter = Path.Join(Path.GetDirectoryName(SourcePath("ReadCrt")), "..", "BusinessBasic.asm");
        IReadOnlyDictionary<string, long> basic = Apple3SdkModules.AssembleBusinessBasic(interpreter).Symbols;
        IReadOnlyDictionary<string, long> first = Apple3SdkModules.AssembleBusinessBasic11(interpreter).Symbols;
        IReadOnlyDictionary<string, long> second = Apple3SdkModules.AssembleBusinessBasic12(interpreter).Symbols;
        IReadOnlyDictionary<string, long> last = Apple3SdkModules.AssembleBusinessBasic13(interpreter).Symbols;
        IReadOnlyDictionary<string, long> module = Apple3SdkModules.Assemble(SourcePath("Request"), Origin, 0x1000).Symbols;
        string[] names =
        [
            "SubscriptMode", "Pointer1", "Pointer1XByte", "AssignedVariable", "AssignedVariableXByte", "SourceStart",
            "SourceStartXByte", "FacMantissa3", "StringPointer", "StringPointerXByte", "ForVariableType", "TextPointer",
            "TextPointerXByte", "ModuleCallJump", "ModuleRoutineNumber", "ReferencePointers", "ReferencePointersXByte",
            "ValueType", "VALUE_TYPE_STRING",
            "MoveDistance", "MoveDistanceXByte", "ProgramStart", "ProgramStartXByte", "CurrentLine", "StoppedText",
            "DataPointer", "OnErrorText", "ErrorText", "SegmentStart", "SegmentStartXByte", "POINTER_PAGE_FIRST",
            "POINTER_PAGE_LIMIT", "SOS_OPEN", "SOS_SET_MARK",
            "FacMantissa3XByte", "FileControlBlocks", "FILE_CONTROL_BLOCK_SIZE", "ERROR_ILLEGAL_QUANTITY",
            "SOS_NEWLINE", "SOS_WRITE", "X_BYTE_OFFSET", "ERROR_OUT_OF_DATA", "ERROR_BAD_SUBSCRIPT", "ERROR_TYPE_MISMATCH", "SOS_READ", "SOS_CLOSE",
            "LineNumber", "DestinationEnd", "SourceEnd", "DestinationEndXByte", "SourceEndXByte", "OutputRecordLength",
            "ERROR_OUT_OF_MEMORY", "ERROR_UNDEFINED_STATEMENT", "ERROR_RANGE", "ERROR_STRING_TOO_LONG",
            "ERROR_DUPLICATE_FILE", "TOKEN_GOTO", "TOKEN_GOSUB", "TOKEN_ELSE", "TOKEN_ESCAPE", "TOKEN_TO", "TOKEN_USING",
            "TOKEN_THEN", "CHARACTER_RETURN", "CHARACTER_LINE_FEED", "FILE_TYPE_TEXT", "FILE_TYPE_BASIC_PROGRAM",
            "SOS_FIND_SEGMENT", "SOS_RELEASE_SEGMENT", "SOS_CREATE", "SOS_GET_FILE_INFO", "SOS_GET_MARK",
            "SOS_SET_LEVEL", "SOS_GET_LEVEL", "SOS_ERROR_FILE_NOT_FOUND", "SOS_ERROR_OUT_OF_MEMORY",
            "SOS_ERROR_NOT_BLOCK_DEVICE"
        ];

        foreach (string name in names)
        {
            module[name].Should().Be(basic[name], name);
            module[name].Should().Be(first[name], $"{name} in 1.1");
            module[name].Should().Be(second[name], $"{name} in 1.2");
            module[name].Should().Be(last[name], $"{name} in 1.3");
        }
    }

    /// <summary>
    ///  The sources pass the documentation lint as the editor runs it.
    /// </summary>
    /// <param name="source">The source.</param>
    [TestMethod]
    [DataRow("ReadCrt")]
    [DataRow("TimeSet")]
    [DataRow("Volumes")]
    [DataRow("Download")]
    [DataRow("Request")]
    [DataRow("Bgraf")]
    [DataRow("Renumber")]
    public void DocumentationIsClean(string source)
    {
        SourceAnalysis analysis = SourceAnalysis.Assemble(SourcePath(source), _ => null);
        analysis.Result.Diagnostics.Should().BeEmpty();
        DocumentationResolver resolver = new(
            analysis.Documentation,
            [],
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        string[] problems = [.. resolver.Lint().Select(problem => $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Text}")];
        problems.Should().BeEmpty($"the lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  Business BASIC, booted from a disk built from the SDK's sources, invokes four built modules and performs their
    ///  procedures.
    /// </summary>
    [TestMethod]
    public void BasicPerformsTheProcedures()
    {
        // A font file whose bytes tell their places.
        byte[] font = [.. Enumerable.Range(0, 0x400).Select(index => (byte)(index ^ (index >> 8)))];
        SosVolumeBuilder disk = BasicDisk("ReadCrt", "TimeSet", "Volumes", "Download");
        disk.Add("MY.FONT", fileType: 7, auxType: 0, font);

        // READC reads the Z, INITVOLUMES starts the devices again, GETVOLUMES ends with OUT OF DATA, and a font takes
        // 512 integers, high byte first. The console takes a new character set over some frames, after the program's
        // end.
        string[] rows = Run(
            disk,
            machine => machine.Video.CharacterRam.SequenceEqual(font),
            "10 INVOKE\"READCRT.INV\",\"TIMESET.INV\",\"VOLUMES.INV\",\"DOWNLOAD.INV\"",
            "20 HOME:PRINT\"QZ\":HPOS=2:VPOS=1:PERFORM READC(@V%):VPOS=3:HPOS=1:PRINT\"READ \";V%",
            "30 PERFORM GETVOLUMES(@A$):PERFORM INITVOLUMES:ON ERR GOTO 60",
            "40 PERFORM GETVOLUMES(@A$):PRINT\"[\";A$;\"]\"",
            "50 GOTO 40",
            "60 OFF ERR:PRINT\"ERROR \";ERR",
            "70 DIM F%(511):N$=CHR$(34)+\"MY.FONT\"+CHR$(34):R$=\"F%\":PERFORM GETFONT(@N$,@R$)",
            "80 PRINT F%(0);\" \";F%(1);\" \";F%(511):PERFORM LOADFONT(@R$)",
            "90 PERFORM TIMSET(%2052,%258,%515,%1,%1,%515):PRINT DATE$;\" \";TIME$:PRINT\"DONE\"");

        rows[..10].Should().Equal(
            "QZ",
            "",
            "READ 90",
            $"[.D1            BASIC            {disk.TotalBlocks - disk.BlocksUsed,6} BLOCKS FREE      ]",
            "[.CONSOLE       Device Open                              ]",
            "ERROR 4",
            "1 515 -516",
            "84/12/23 01:23:00",
            "DONE",
            ")");
    }

    /// <summary>
    ///  <c>REQUEST.INV</c>, built from its source, makes device requests, and writes and reads an array.
    /// </summary>
    [TestMethod]
    public void BasicPerformsTheRequests()
    {
        // The file is a text file, whose reads BASIC has end at a carriage return. The array's second byte is one, and
        // must not end the read. The last read is short. $E1 is the built-in drives' type, and the console's request 12
        // sets and tells a flag, $80 as BASIC runs.
        string[] rows = Run(
            BasicDisk("Request"),
            _ => true,
            "10 INVOKE\"REQUEST.INV\":HOME:DIM A%(9),B%(9):FOR I=0 TO 9:A%(I)=I*300+13:NEXT",
            "20 A$=\"A%\":B$=\"B%\":OPEN#1,\"OUT\":PRINT#1;\"TEXT\":CLOSE#1:OPEN#1,\"OUT\":PERFORM FILWRITE(%1,@A$,%20):CLOSE#1",
            "30 OPEN#1,\"OUT\":PERFORM FILREAD(%1,@B$,%18,@C%):PRINT C%;\" \";B%(0);\" \";B%(8);\" \";B%(9)",
            "40 PERFORM FILREAD(%1,@B$,%20,@C%):PRINT C%;\" \";B%(0);\" \";B%(1):CLOSE#1",
            "50 PERFORM DEVINFO(@I$) \".D1\":PRINT LEN(I$);\" \";ASC(MID$(I$,3,1))",
            "60 PERFORM STATUS(%12,@S$) \".CONSOLE\":PRINT LEN(S$);\" \";ASC(S$)",
            "70 C$=CHR$(0):PERFORM CONTROL(%12,@C$) \".CONSOLE\"",
            "80 PERFORM STATUS(%12,@S$) \".CONSOLE\":PRINT ASC(S$)",
            "90 C$=CHR$(128):PERFORM CONTROL(%12,@C$) \".CONSOLE\"",
            "100 ON ERR GOTO 120",
            "110 PERFORM FILREAD(%11,@B$,%2,@C%)",
            "120 OFF ERR:PRINT\"ERROR \";ERR:PRINT\"DONE\"");

        rows[..9].Should().Equal("18 13 2413 0", "2 2713 313", "11 225", "255 128", "0", "ERROR 5", "DONE", ")", "");
    }

    /// <summary>
    ///  <c>BGRAF.INV</c>, built from its source, draws through the .GRAFIX driver, moves the program for its memory and
    ///  gives it back, and saves and loads the screen.
    /// </summary>
    [TestMethod]
    public void BasicDraws()
    {
        string[] rows = Run(
            BasicDisk(["Console", "Grafix"], ["Bgraf"]),
            machine => machine.Bus.Peek(GraphicsMemoryPages) == 0,
            "10 INVOKE\"BGRAF.INV\":HOME:A%=1234:DIM B%(3):B%(3)=77:PERFORM GRAFIXMODE(%3,%1):PERFORM INITGRAFIX",
            "20 PERFORM PENCOLOR(%5):PERFORM FILLCOLOR(%2):PERFORM FILLPORT:PERFORM DOTAT(%10,%20):GOSUB 200",
            "30 PERFORM MOVEREL(%5,%-3):GOSUB 200:PERFORM LINEREL(%4,%0):GOSUB 200",
            "40 PERFORM MOVETO(%-1,%0):GOSUB 200:P$=\"PIC\":PERFORM GSAVE.P$",
            "50 PERFORM GRAFIXMODE(%0,%1):PERFORM RELEASE:PERFORM FILLPORT:PERFORM GLOAD.P$",
            "60 PERFORM MOVETO(%17,%17):GOSUB 200:PRINT A%;\" \";B%(3)",
            "70 PERFORM RELEASE:PERFORM RELEASE:PRINT\"DONE\":END",
            "200 PRINT EXFN%.XYCOLOR;\" \";EXFN%.XLOC;\" \";EXFN%.YLOC:RETURN");

        rows[..9].Should().Equal("5 10 20", "2 15 17", "5 19 17", "-1 -1 0", "5 17 17", "1234 77", "DONE", ")", "");
    }

    /// <summary>
    ///  A breakpoint stops at its line after <c>PERFORM GRAFIXMODE</c> has moved the program, and after
    ///  <c>PERFORM RELEASE</c> at the prompt has, though the debugger looked at the program in the middle of each move, when
    ///  its lines aren't where BASIC's pointer to them says.
    /// </summary>
    [TestMethod]
    public void ABreakpointFollowsAProgramThatGraphicsMove()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-").FullName;
        try
        {
            string disk = Path.Join(folder, "basic.dsk");
            File.WriteAllBytes(disk, BasicDisk(["Console", "Grafix"], ["Bgraf"]).Build(proDosOrder: false));
            string program = Path.Join(folder, "graphics.business.bas");
            File.WriteAllText(program, "10 INVOKE\"BGRAF.INV\"\n20 PERFORM GRAFIXMODE(%3,%1)\n30 A=1\n40 A=2\n");

            using DapTestClient client = new();
            client.Request("initialize", []);

            // A client can set breakpoints before there is a machine.
            client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = program },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 3 })
            });

            client.Request("launch", new()
            {
                ["machine"] = DebugMachines.Apple3,
                ["roms"] = "sdk",
                ["sdkRoms"] = SosBootDiskTests.SdkDirectory,
                ["disks"] = new JsonArray(disk),
                ["basic"] = program,
                ["speed"] = "max",
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            Stop("entry");
            JsonObject found = client.Request("retro/basic/document", new() { ["base"] = "retrocore-basic://apple3/" });
            client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = found.String("uri") },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 4 })
            });

            client.Request("next", new() { ["threadId"] = BasicThread });
            Stop("step").Should().Be("20: PERFORM GRAFIXMODE(%3,%1)");
            SetFunctionBreakpoints(new JsonObject { ["name"] = "OpenGap" });
            Continue();
            Stop("function breakpoint");
            SetFunctionBreakpoints();
            Continue();
            Stop("breakpoint").Should().Be("30: A=1");
            Continue();
            Stop("breakpoint").Should().Be("40: A=2");

            // A statement typed at the prompt moves it back down.
            SetFunctionBreakpoints(new JsonObject { ["name"] = "CloseGap" });
            Continue();
            client.Request("retro/type", new() { ["text"] = "PERFORM RELEASE\r" });
            Stop("function breakpoint");
            SetFunctionBreakpoints();
            Continue();
            client.Request("retro/type", new() { ["text"] = "GOTO 40\r" });
            Stop("breakpoint").Should().Be("40: A=2");

            void Continue() => client.Request("continue", new() { ["threadId"] = BasicThread });

            void SetFunctionBreakpoints(params JsonNode[] breakpoints) =>
                client.Request("setFunctionBreakpoints", new() { ["breakpoints"] = new JsonArray(breakpoints) });

            // Waits for a stop, and gets where BASIC is.
            string? Stop(string reason)
            {
                client.Event("stopped", TimeSpan.FromSeconds(60)).String("reason").Should().Be(reason);
                JsonObject stack = client.Request("stackTrace", new() { ["threadId"] = BasicThread });
                return stack["stackFrames"]?[0]?["name"]?.GetValue<string>();
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>RENUMBER.INV</c>, built from its source, renumbers a program, and BASIC runs and lists what it wrote. The
    ///  number after <c>RUN</c> stays as it was.
    /// </summary>
    [TestMethod]
    public void BasicRenumbers()
    {
        string[] rows = Run(
            BasicDisk("Renumber"),
            _ => true,
            "10 GOTO 30",
            "20 PRINT\"DONE\":LIST:END",
            "30 GOSUB 50:X=2:ON X GOTO 10,20",
            "40 REM GOTO 10",
            "45 RUN 20:IF X THEN GOTO 20:LIST 10-20,30 TO 40:DEL 10,20:PRINT USING 50;X",
            "50 PRINT\"GOTO 10\":RETURN",
            "SAVE P",
            "NEW",
            "1 INVOKE\"RENUMBER.INV\":HOME:I$=\"P\":O$=\"Q\":C$=\".CONSOLE\"",
            "2 PERFORM RENUM(@I$,@O$,%10,%100,%100,%5):PERFORM XLIST(@O$,@C$):RUN O$");

        Printed(rows)[..16].Should().Equal(
            "100     110 120 120",
            "105     110 120 120 120",
            "110     100 120",
            "115     120",
            "120",
            "125     110 120",
            "GOTO 10",
            "DONE",
            " 100   GOTO 110",
            " 105   PRINT\"DONE\":LIST:END",
            " 110   GOSUB 125:X=2:ON X GOTO 100,105",
            " 115   REM GOTO 10",
            " 120   RUN 20:IF X THEN GOTO 105:LIST 100-105,110 TO 115:DEL 100,105:PRINT USIN",
            "       G 125;X",
            " 125   PRINT\"GOTO 10\":RETURN",
            ")");
    }

    /// <summary>
    ///  <c>RESEQNCE</c> moves lines, up to the ending number but not its line, and <c>XREF</c> lists a program's
    ///  references, those to no line last.
    /// </summary>
    [TestMethod]
    public void BasicMovesLines()
    {
        string[] rows = Run(
            BasicDisk("Renumber"),
            _ => true,
            "10 PRINT\"DONE\":LIST:END",
            "20 GOTO 30",
            "30 GOTO 10",
            "SAVE P",
            "NEW",
            "15 GOTO 40:GOTO 15",
            "SAVE R",
            "NEW",
            "1 INVOKE\"RENUMBER.INV\":HOME:I$=\"P\":O$=\"Q\":R$=\"R\":C$=\".CONSOLE\"",
            "2 PERFORM RESEQNCE(@I$,@O$,%10,%20,%200,%5):PERFORM XREF(@R$,@C$):RUN O$");

        Printed(rows)[..7].Should().Equal(
            "15      15",
            "?       40",
            "DONE",
            " 20   GOTO 30",
            " 30   GOTO 200",
            " 200   PRINT\"DONE\":LIST:END",
            ")");
    }

    /// <summary>
    ///  <c>APPEND</c> joins the program in memory, which has no name, and another, and <c>MERGE</c> mixes two. A
    ///  first program in a new file the module wrote, with 255 its last line, can't be merged: its end counts as line
    ///  65535, as the second's does.
    /// </summary>
    [TestMethod]
    public void BasicJoinsPrograms()
    {
        string[] rows = Run(
            BasicDisk("Renumber"),
            _ => true,
            "10 GOTO 20",
            "20 REM",
            "SAVE P",
            "NEW",
            "15 GOTO 10",
            "30 REM",
            "SAVE R",
            "NEW",
            "1 INVOKE\"RENUMBER.INV\":HOME:N$=\"\":I$=\"P\":R$=\"R\":O$=\"Q\":S$=\"S\":T$=\"T\":C$=\".CONSOLE\"",
            "2 PERFORM MERGE(@I$,@R$,@O$):PERFORM XLIST(@O$,@C$):PRINT\"--\"",
            "3 PERFORM APPEND(@N$,@O$,@T$):PERFORM XLIST(@T$,@C$):PRINT\"--\"",
            "4 PERFORM RENUM(@I$,@S$,%0,%100,%254,%1):PERFORM MERGE(@S$,@R$,@T$)");

        Printed(rows)[..16].Should().Equal(
            "10      15",
            "15",
            "20      10",
            "30",
            "--",
            "1",
            "2",
            "3",
            "4",
            "10      15",
            "15",
            "20      10",
            "30",
            "--",
            "?RANGE ERROR IN 4",
            ")");
    }

    // The rows with something on them: a list ends its lines with a line feed too on the console.
    private static string[] Printed(string[] rows) => [.. rows.Where(row => row.Length > 0)];

    // A SOS disk with Business BASIC 1.23 and modules, all built from the SDK's sources.
    private static SosVolumeBuilder BasicDisk(params string[] sources) => BasicDisk(["Console"], sources);

    // The same, with a choice of drivers.
    private static SosVolumeBuilder BasicDisk(string[] drivers, string[] sources)
    {
        string sdk = SosBootDiskTests.SdkDirectory;
        string interpreter = Path.Join(Apple3SdkModules.Directory(sdk), "BusinessBasic", "BusinessBasic.asm");
        SosInterpreterFile code = SosInterpreterFile.Read(Apple3SdkModules.AssembleBusinessBasic(interpreter).Sections[0].Bytes.ToArray());
        SosVolumeBuilder disk = Apple3SdkModules.BuildSosBootDisk(sdk, "BASIC", code.LoadAddress, code.Code, drivers: drivers);
        foreach (string source in sources)
        {
            disk.Add($"{source.ToUpperInvariant()}.INV", CodeFileType, 0, BusinessBasicModule.Build(SourcePath(source)));
        }

        return disk;
    }

    // Boots a disk to BASIC's prompt, types a program that ends by printing DONE, runs it, and waits for a condition too.
    // Returns the screen's rows.
    private static string[] Run(SosVolumeBuilder disk, Func<Apple3Machine, bool> done, params string[] program)
    {
        Apple3Machine machine = Apple3MachineTests.Machine();
        Apple3DebugTarget target = new(machine);
        machine.Drives[0].Insert(SectorDiskConverter.Convert(disk.Build(proDosOrder: false), proDosOrder: false).Writable(), "sdk", "DSK");
        Wait(() => Rows().Any(row => row.StartsWith(')')), 90, "BASIC's prompt");
        foreach (string line in program)
        {
            // Waits for the next prompt, as the console holds only 128 keys while BASIC uses the disk.
            Type(line);
            Wait(() => !AtPrompt(), 10, "the line's first character");
            Wait(AtPrompt, 60, $"the prompt after {line}");
        }

        Type("RUN");

        // Stops at an error too, for the screen to tell it.
        Wait(() => Ended(Rows()), 60, "the program's end");
        return Rows();

        void Type(string line)
        {
            foreach (char key in $"{line}\r") { target.Key(key).Should().BeTrue(); }
        }

        bool AtPrompt() => Rows().LastOrDefault(row => row.Length > 0) == ")";

        bool Ended(string[] rows)
        {
            int end = Array.FindIndex(rows, row => row == "DONE" || row.StartsWith('?'));
            return end >= 0 && rows.AsSpan(end + 1).Contains(")") && (rows[end] != "DONE" || done(machine));
        }

        string[] Rows() => [.. machine.ReadTextScreen().Select(row => row.TrimEnd())];

        void Wait(Func<bool> met, int seconds, string what) =>
            MediaRun.Until(target, met, (ulong)seconds * (ulong)target.ClockHertz, what);
    }

    // The module's code as BASIC has it in memory, with its attribute tables empty.
    private static byte[] Assemble(string source, int origin)
    {
        AssemblyResult result = Apple3SdkModules.Assemble(SourcePath(source), origin, 0x2000);
        result.Diagnostics.Should().BeEmpty();
        return result.Sections[0].Bytes[..(int)(result.Symbols["LinkerRecords"] - origin)].ToArray();
    }

    // Loads a file as INVOKE does: relocates each procedure from its attribute table, turns the dictionary's pointers
    // into addresses, and links the references. The tables are then cleared, as BASIC doesn't read them again.
    private static (byte[] Code, string[] Procedures) Load(byte[] file, int origin)
    {
        int size = Word(file, 6);
        byte[] code = file[BlockSize..(BlockSize + size)];
        int[] starts = new int[code[^1]];
        List<(int First, int End)> tables = [];
        for (int procedure = 0; procedure < starts.Length; procedure++)
        {
            int entry = size - 4 - (2 * procedure);
            int table = entry - Word(code, entry);
            int start = table - 2 - Word(code, table - 2);
            Word(code, table).Should().Be(0, "it is assembled code");
            starts[procedure] = start;
            Set(entry, origin + start - WindowStart);

            // The lists: relative to the base, the segment, the procedure and the interpreter.
            int at = table - 4;
            foreach (int? target in (int?[])[null, origin, origin + start, null])
            {
                int count = Word(code, at);
                if (target is null) { count.Should().Be(0, "BASIC can't relocate such a word"); }
                for (int index = 0; index < count; index++)
                {
                    at -= 2;
                    Add(at - Word(code, at), target ?? 0);
                }

                at -= 2;
            }

            tables.Add((at + 2, table + 2));
        }

        foreach ((int first, int end) in tables) { code.AsSpan(first..end).Clear(); }

        List<string> procedures = [];
        Dictionary<string, int> definitions = [];
        List<(string Name, int Offset)> references = [];
        int record = BlockSize + ((size + BlockSize - 1) / BlockSize * BlockSize);
        while (file[record + 8] is not 0 and byte type)
        {
            string name = Encoding.ASCII.GetString(file, record, 8);
            int value = Word(file, record + 10);
            int extra = Word(file, record + 12);
            record += RecordSize;
            switch (type)
            {
                case ProcedureRecord or FunctionRecord:
                    procedures.Add($"{name} {type} {value} {extra}");
                    break;
                case DefinitionRecord:
                    definitions[name] = starts[value - 1] + extra;
                    break;
                case ReferenceRecord:
                    for (int index = 0; index < extra; index++)
                    {
                        references.Add((name, Word(file, record + (2 * index))));
                    }

                    record += (extra + 7) / 8 * RecordSize;
                    break;
            }
        }

        foreach ((string name, int offset) in references) { Add(offset, definitions[name]); }
        return (code, [.. procedures]);

        void Add(int offset, int value) => Set(offset, Word(code, offset) + value);

        void Set(int offset, int value) => BinaryPrimitives.WriteUInt16LittleEndian(code.AsSpan(offset), (ushort)value);
    }

    private static int Word(byte[] bytes, int offset) => BinaryPrimitives.ReadUInt16LittleEndian(bytes.AsSpan(offset));

    private static string SourcePath(string name) =>
        Path.GetFullPath(Path.Join(Apple3SdkModules.Directory(SosBootDiskTests.SdkDirectory), "BusinessBasic", "Modules", $"{name}.asm"));
}
