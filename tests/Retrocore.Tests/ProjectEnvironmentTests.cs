// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Language;
using Retrocore.Debug.Project;
using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using Retrocore.Machines.Apple1;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Commodore;
using Retrocore.Media.Fat;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Each environment that builds writes its own file and image beside the binary, and they load on the machine as a
///  user would load them: the <c>wozmon</c> hex typed in at the Woz Monitor, and its ACI tape read with <c>C100R</c>.
/// </summary>
[TestClass]
public sealed class ProjectEnvironmentTests
{
    // A program that writes HI through the Woz Monitor's ECHO and goes back to its command line.
    private const string Hello = """
        .include <machine.inc>
        .include <environment.inc>

        Start:
            lda #'H' | KEY_BIT
            jsr CharacterOut
            lda #'I' | KEY_BIT
            jsr CharacterOut
            jmp MonitorCommandLine
        """;

    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), "retrocore-environment-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(_folder);
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        if (Directory.Exists(_folder)) { Directory.Delete(_folder, recursive: true); }
    }

    /// <summary>
    ///  A <c>wozmon</c> target builds at the map's load address and writes its hex, which typed in at the Woz Monitor
    ///  stores the binary's bytes and runs it at its entry, and its ACI tape, which the cassette interface reads back
    ///  into the same bytes. The build record names both.
    /// </summary>
    [TestMethod]
    public void WozmonHexTypesInAndTapeReadsBack()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "hello", "cpu": "6502", "sources": ["hello.s"],
              "targets": { "woz": { "machine": "apple1", "environment": "wozmon" } } }
            """);

        Write("hello.s", Hello);
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("woz"));
        (int start, byte[] bytes) = ProjectBuild.Image(build);
        start.Should().Be(0x0300);
        build.Entry.Should().Be(0x0300);

        string output = Path.Join(_folder, "artifacts", "woz");
        build.Media.Should().Be(new TargetMedia(
            Path.Join(output, "hello.hex"),
            "Woz Monitor hex",
            Path.Join(output, "hello.wav"),
            "ACI tape",
            $"type it at the Woz Monitor's prompt, or play the tape after C100R and 0300.{0x300 + bytes.Length - 1:X4}R, then 0300R"));

        string hex = File.ReadAllText(Path.Join(output, "hello.hex"));
        hex.Should().Be(WozMonitorHex.ToText(bytes, 0x0300, entry: 0x0300));

        // Typed in, line by line, the hex stores the program and its last line runs it.
        Apple1Machine typed = Apple1MachineTests.Boot();
        foreach (string line in hex.Split(WozMonitorHex.NewLine, StringSplitOptions.RemoveEmptyEntries))
        {
            Apple1MachineTests.TypeLine(typed, line);
        }

        Bytes(typed, 0x0300, bytes.Length).Should().Equal(bytes);
        Enumerable.Range(0, Apple1Terminal.Rows).Select(row => typed.Terminal.Line(row).TrimEnd())
            .Should().Contain("0300: A9HI", "R examines the entry, then the program writes HI");

        // The tape reads back into the same bytes.
        Apple1Machine taped = Apple1MachineTests.Boot();
        Apple1CassetteDrive drive = taped.CassetteDrive ?? throw new AssertFailedException("No cassette interface.");
        drive.Play(Apple1Tape.FromWave(File.ReadAllBytes(Path.Join(output, "hello.wav"))), "hello.wav");
        Apple1MachineTests.TypeLine(taped, "C100R");
        Apple1MachineTests.TypeLine(taped, $"0300.{0x300 + bytes.Length - 1:X4}R", seconds: 20);
        Bytes(taped, 0x0300, bytes.Length).Should().Equal(bytes);

        JsonNode record = JsonNode.Parse(File.ReadAllText(Path.Join(_folder, "obj", "woz", "build.json")))
            ?? throw new AssertFailedException("No build record.");

        ((string?)record["environment"]).Should().Be("wozmon");
        ((string?)record["file"]).Should().Be(Path.Join(output, "hello.hex"));
        ((string?)record["image"]).Should().Be(Path.Join(output, "hello.wav"));
    }

    /// <summary>
    ///  With <c>"image": false</c>, a <c>wozmon</c> target writes its hex and no tape, and deletes the tape an earlier
    ///  build wrote; a <c>bare</c> target writes nothing beyond its binary, and deletes the hex and tape a <c>wozmon</c>
    ///  build of it wrote.
    /// </summary>
    [TestMethod]
    public void ImageFalseLeavesTheTapeOut()
    {
        void Project(string woz) => Write("retrocore.json", $$"""
            { "sdk": "1", "name": "hello", "cpu": "6502", "sources": ["hello.s"],
              "targets": { "woz": {{woz}} } }
            """);

        string output = Path.Join(_folder, "artifacts", "woz");
        Write("hello.s", Hello.Replace(".include <environment.inc>", "", StringComparison.Ordinal));
        Project("""{ "machine": "apple1", "environment": "wozmon" }""");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("woz"));
        File.Exists(Path.Join(output, "hello.wav")).Should().BeTrue();

        Project("""{ "machine": "apple1", "environment": "wozmon", "image": false }""");
        TargetBuild woz = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("woz"));
        woz.Media.File.Should().Be(Path.Join(output, "hello.hex"));
        (woz.Media.Image, woz.Media.ImageKind).Should().Be((null, null));
        woz.Media.Note.Should().Be("type it at the Woz Monitor's prompt");
        File.Exists(Path.Join(output, "hello.wav")).Should().BeFalse("the earlier build's tape goes");

        Project("""{ "machine": "apple1", "environment": "wozmon" }""");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("woz"));
        Project("""{ "machine": "apple1", "environment": "bare" }""");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("woz")).Media.Should().Be(TargetMedia.None);
        Directory.GetFiles(output).Select(Path.GetFileName).Should().BeEquivalentTo("hello.bin", "hello.dbg", "hello.map");
    }

    /// <summary>
    ///  A <c>dos33</c> target writes a DOS 3.3 disk: DOS on tracks 0 to 2, <c>HELLO</c> in AppleSoft, which BLOADs the
    ///  program and CALLs its entry, the program as a B file at its load address named for the project, and its
    ///  files, each a B file at its address. With the entry at the first byte, HELLO BRUNs it.
    /// </summary>
    [TestMethod]
    public void Dos33WritesItsDisk()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "my-game", "cpu": "6502", "sources": ["main.s"], "entry": "START",
              "targets": { "dos": { "machine": "apple2-iiplus", "environment": "dos33",
                "files": ["data.bin", { "path": "${obj}/extra.bin", "name": "EXTRA DATA", "address": "$4000" }] } } }
            """);

        Write("main.s", "DATA:\n    .byte 1\nSTART:\n    rts\n");
        Write("data.bin", "AB");
        Write("obj/extra.bin", "XYZ");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        string disk = Path.Join(_folder, "artifacts", "dos", "my-game.dsk");
        build.Media.Should().Be(new TargetMedia(File: null, FileKind: null, disk, "DOS 3.3 disk", "boot the disk, and HELLO starts MYGAME"));

        List<DosFile> files = [.. DosDisk.ReadFiles(File.ReadAllBytes(disk))];
        files.Select(file => (file.Name, file.Type)).Should().Equal(
            ("HELLO", DosFileType.AppleSoft), ("MYGAME", DosFileType.Binary), ("DATA.BIN", DosFileType.Binary), ("EXTRA DATA", DosFileType.Binary));

        files[1].TryGetBinary(out int address, out ReadOnlyMemory<byte> data).Should().BeTrue();
        (address, data.ToArray()).Should().BeEquivalentTo((0x6000, new byte[] { 1, 0x60 }));
        files[2].TryGetBinary(out address, out data).Should().BeTrue();
        (address, data.ToArray()).Should().BeEquivalentTo((0, "AB"u8.ToArray()));
        files[3].TryGetBinary(out address, out data).Should().BeTrue();
        (address, data.ToArray()).Should().BeEquivalentTo((0x4000, "XYZ"u8.ToArray()));
        files[0].TryGetProgram(out ReadOnlyMemory<byte> hello).Should().BeTrue();
        Basic.BasicProgram.FromImage(Basic.BasicDialect.AppleSoft, hello.Span).ToText().Should().Contain("CHR$(4);\"BLOAD MYGAME\": CALL 24577");

        Write("retrocore.json", """
            { "sdk": "1", "name": "my-game", "cpu": "6502", "sources": ["main.s"],
              "targets": { "dos": { "machine": "apple2-iiplus", "environment": "dos33", "image": false } } }
            """);

        TargetBuild first = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        (first.Media.Image, first.Media.Note).Should().Be((null, "the binary is the B file MYGAME, which loads at its first address"));
        File.Exists(disk).Should().BeFalse("the earlier build's disk goes");

        // With no entry, the first byte is the entry, and HELLO BRUNs the program.
        Write("retrocore.json", """
            { "sdk": "1", "name": "my-game", "cpu": "6502", "sources": ["main.s"],
              "targets": { "dos": { "machine": "apple2-iiplus", "environment": "dos33" } } }
            """);

        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        DosDisk.ReadFiles(File.ReadAllBytes(disk))[0].TryGetProgram(out hello).Should().BeTrue();
        Basic.BasicProgram.FromImage(Basic.BasicDialect.AppleSoft, hello.Span).ToText().Should().Contain("CHR$(4);\"BRUN MYGAME\"").And.NotContain("CALL");
    }

    /// <summary>
    ///  A <c>dos33</c> target that names a <c>bootImage</c> has the DOS of the System Master there, known by its tracks
    ///  whatever its files, and fails without one. The SDK's build of each year's master stands for it.
    /// </summary>
    /// <param name="year">Which DOS 3.3.</param>
    [TestMethod]
    [DataRow(1983)]
    [DataRow(1980)]
    public void Dos33TakesDosFromASystemMaster(int year)
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "my-game", "cpu": "6502", "sources": ["main.s"],
              "targets": { "dos": { "machine": "apple2-iiplus", "environment": "dos33", "bootImage": "masters" } } }
            """);

        Write("main.s", "START:\n    rts\n");
        Write("masters/readme.txt", "");
        ProjectTarget target = RetrocoreProject.Load(_folder).Target("dos");
        BootMedia.MissingFirst(SdkModules.SdkDirectory, ["dos33-1983", "dos33-1980"], target.BootImage).Should().StartWith("the DOS 3.3 System Master of 1983, for").And.EndWith("or instead, the DOS 3.3 System Master of 1980");

        // A computer can have a master in the cache, which is then taken.
        if (BootMedia.FindFirst(SdkModules.SdkDirectory, ["dos33-1983", "dos33-1980"], bootImage: null) is null)
        {
            TargetMedia missing = ProjectBuild.Build(target).Media;
            missing.Image.Should().BeNull();
            missing.Missing.Should().StartWith("the DOS 3.3 System Master of 1983, for");
        }

        byte[] tracks = DosDisk.Dos33Tracks(SdkModules.AssembleDos(SdkModules.DosPath("Dos33.asm"), master: true, year).Sections[0].Bytes.Span);
        File.WriteAllBytes(Path.Join(_folder, "masters", "mine.dsk"), DosDisk.Create(tracks, [DosFile.Binary("OTHER", 0x2000, [1, 2, 3])]));
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        build.Media.Missing.Should().BeNull();
        byte[] disk = File.ReadAllBytes(Path.Join(_folder, "artifacts", "dos", "my-game.dsk"));
        disk[..tracks.Length].Should().Equal(tracks);
        DosDisk.ReadFiles(disk).Select(file => file.Name).Should().Equal("HELLO", "MYGAME");
    }

    /// <summary>
    ///  A <c>dos33</c> target puts its BASIC sources on the disk as programs in the machine's BASIC, named for their
    ///  files up to the first dot, and when the project's entry is one, HELLO RUNs it rather than starting the program.
    ///  A source in another dialect, or with errors, fails the build naming it.
    /// </summary>
    [TestMethod]
    public void Dos33TakesBasicSources()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "entry": "menu.applesoft.bas",
              "sources": ["main.s", { "path": "*.bas", "kind": "basic" }],
              "targets": { "dos": { "machine": "apple2-iiplus", "environment": "dos33" } } }
            """);

        Write("main.s", "START:\n    rts\n");
        Write("menu.applesoft.bas", "PRINT CHR$(4);\"BLOAD GAME\"\nCALL 24576\n");
        Write("tools.bas", "10 PRINT \"TOOLS\"\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        build.Media.Note.Should().Be("boot the disk, and HELLO starts MENU");

        List<DosFile> files = [.. DosDisk.ReadFiles(File.ReadAllBytes(Path.Join(_folder, "artifacts", "dos", "game.dsk")))];
        files.Select(file => (file.Name, file.Type)).Should().Equal(
            ("HELLO", DosFileType.AppleSoft), ("GAME", DosFileType.Binary), ("MENU", DosFileType.AppleSoft), ("TOOLS", DosFileType.AppleSoft));

        files[0].TryGetProgram(out ReadOnlyMemory<byte> hello).Should().BeTrue();
        string helloText = Basic.BasicProgram.FromImage(Basic.BasicDialect.AppleSoft, hello.Span).ToText();
        helloText.Should().Contain("CHR$(4);\"RUN MENU\"").And.NotContain("CALL");
        files[2].TryGetProgram(out ReadOnlyMemory<byte> menu).Should().BeTrue();
        Basic.BasicProgram.FromImage(Basic.BasicDialect.AppleSoft, menu.Span).ToText().Should().Contain("20 CALL 24576");

        // With no BASIC entry, HELLO starts the program.
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s", { "path": "*.bas", "kind": "basic" }],
              "targets": { "dos": { "machine": "apple2-iiplus", "environment": "dos33" } } }
            """);

        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos")).Media.Note.Should().Be("boot the disk, and HELLO starts GAME");

        // The Apple II's BASIC is Integer BASIC, which an Applesoft source is not.
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s", { "path": "menu.applesoft.bas", "kind": "basic" }],
              "targets": { "dos": { "machine": "apple2-ii", "environment": "dos33" } } }
            """);

        Action fails = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        fails.Should().Throw<ProjectException>().WithMessage("*menu.applesoft.bas is applesoft, but the apple2-ii's BASIC is integer.");

        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s", { "path": "tools.bas", "kind": "basic" }],
              "targets": { "dos": { "machine": "apple2-iiplus", "environment": "dos33" } } }
            """);

        Write("tools.bas", "10 PRINT \"TOOLS\"\n70000 END\n");
        fails.Should().Throw<ProjectException>().WithMessage($"*tools.bas does not read as applesoft:*{Path.Join(_folder, "tools.bas")}(2): error: Line 70000*");
    }

    /// <summary>
    ///  On the Apple II a BASIC source is Integer BASIC, an I file that HELLO RUNs; a BASIC source whose name another
    ///  file on the disk has, or BASIC sources with <c>"image": false</c>, fail the build, as does an entry naming a
    ///  file that is not one of the target's BASIC sources.
    /// </summary>
    [TestMethod]
    public void Dos33BasicSourcesOnTheIIAndTheirLimits()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "entry": "menu.integer.bas",
              "sources": ["main.s", { "path": "menu.integer.bas", "kind": "basic" }],
              "targets": { "dos": { "machine": "apple2-ii", "environment": "dos33" } } }
            """);

        Write("main.s", "START:\n    rts\n");
        Write("menu.integer.bas", "10 PRINT \"MENU\"\n");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        List<DosFile> files = [.. DosDisk.ReadFiles(File.ReadAllBytes(Path.Join(_folder, "artifacts", "dos", "game.dsk")))];
        files.Select(file => (file.Name, file.Type)).Should().Equal(
            ("HELLO", DosFileType.IntegerBasic), ("GAME", DosFileType.Binary), ("MENU", DosFileType.IntegerBasic));

        files[0].TryGetProgram(out ReadOnlyMemory<byte> hello).Should().BeTrue();
        Basic.BasicProgram.FromImage(Basic.BasicDialect.Integer, hello.Span).ToText().Should().Contain("RUN MENU").And.NotContain("CALL");
        files[2].TryGetProgram(out ReadOnlyMemory<byte> menu).Should().BeTrue();
        Basic.BasicProgram.FromImage(Basic.BasicDialect.Integer, menu.Span).ToText().Should().Contain("PRINT \"MENU\"");

        string Fails(string json)
        {
            Write("retrocore.json", json);
            Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
            return build.Should().Throw<ProjectException>().Which.Message;
        }

        Write("hello.bas", "10 PRINT \"HI\"\n");
        Fails("""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s", { "path": "hello.bas", "kind": "basic" }],
              "targets": { "dos": { "machine": "apple2-iiplus", "environment": "dos33" } } }
            """).Should().EndWith($"two files on the disk are named HELLO, one of them {Path.Join(_folder, "hello.bas")}; rename the BASIC source.");

        Fails("""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s", { "path": "hello.bas", "kind": "basic" }],
              "targets": { "dos": { "machine": "apple2-iiplus", "environment": "dos33", "image": false } } }
            """).Should().EndWith("its basic sources go on its disk, which \"image\": false leaves out.");

        Fails("""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s"], "entry": "hello.bas",
              "targets": { "dos": { "machine": "apple2-iiplus", "environment": "dos33" } } }
            """).Should().EndWith("the entry 'hello.bas' is a file, but not one of the target's basic sources.");
    }

    /// <summary>
    ///  On the Apple II, HELLO is Integer BASIC's, its Ctrl-D in its string, and it CALLs an entry from <c>$8000</c>
    ///  as the negative number Integer BASIC takes for it.
    /// </summary>
    [TestMethod]
    public void Dos33HelloOnTheIIIsIntegerBasic()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s"], "entry": "START",
              "targets": { "dos": { "machine": "apple2-ii", "environment": "dos33", "memoryMap": { "load": "$8000" } } } }
            """);

        Write("main.s", "DATA:\n    .byte 1\nSTART:\n    rts\n");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        DosFile hello = DosDisk.ReadFiles(File.ReadAllBytes(Path.Join(_folder, "artifacts", "dos", "game.dsk")))[0];
        hello.Type.Should().Be(DosFileType.IntegerBasic);
        hello.TryGetProgram(out ReadOnlyMemory<byte> program).Should().BeTrue();
        string text = Basic.BasicProgram.FromImage(Basic.BasicDialect.Integer, program.Span).ToText();
        text.Should().Contain("BLOAD GAME").And.Contain("CALL -32767");
        program.ToArray().Should().Contain(0x84, "Ctrl-D, with its high bit, starts the string");
    }

    /// <summary>
    ///  A file whose name DOS 3.3 cannot take, or that another file on the disk has, fails the build naming it, as does a
    ///  project whose program would be named HELLO.
    /// </summary>
    [TestMethod]
    public void Dos33RefusesBadNames()
    {
        string Fails(string files)
        {
            Write("retrocore.json", $$"""
                { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s"],
                  "targets": { "dos": { "machine": "apple2-iiplus", "environment": "dos33", "files": {{files}} } } }
                """);

            Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
            return build.Should().Throw<ProjectException>().Which.Message;
        }

        Write("main.s", "rts\n");
        Write("a,b.bin", "1");
        Write("1st.bin", "1");
        Write("data.bin", "1");
        Fails("""["a,b.bin"]""").Should().EndWith("'A,B.BIN' is not a DOS 3.3 file name, 1 to 30 characters from a capital letter with no comma; give its file a 'name'.");
        Fails("""["1st.bin"]""").Should().Contain("'1ST.BIN' is not a DOS 3.3 file name");
        Fails("""[{ "path": "data.bin", "name": "GAME" }]""").Should().EndWith("two files on the disk are named GAME.");
        Fails("""[{ "path": "data.bin", "name": "HELLO" }]""").Should().EndWith("two files on the disk are named HELLO.");

        Write("retrocore.json", """
            { "sdk": "1", "name": "hello", "cpu": "6502", "sources": ["main.s"],
              "targets": { "dos": { "machine": "apple2-iiplus", "environment": "dos33" } } }
            """);

        Action hello = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        hello.Should().Throw<ProjectException>().WithMessage("*the program would be HELLO on the disk, the name of the program that starts it; give the project another 'name'.");
    }

    /// <summary>
    ///  A <c>dfs</c> target writes a DFS disk: its title the project's name, the program as <c>$.&lt;NAME&gt;</c> at its
    ///  load address running at its entry, its files at their addresses in their directories, and a <c>!BOOT</c> that
    ///  <c>*RUN</c>s the program, with the boot option to <c>*EXEC</c> it; and a UEF tape of the same files, each named
    ///  <c>D.NAME</c>, or <c>NAME</c> in <c>$</c>.
    /// </summary>
    [TestMethod]
    public void DfsWritesItsDiskAndTape()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "adventure", "cpu": "6502", "sources": ["main.s"], "entry": "START",
              "targets": { "dfs": { "machine": "bbcb", "environment": "dfs",
                "files": ["data.bin", { "path": "${obj}/extra.bin", "name": "G.LEVEL1", "address": "$3000" }] } } }
            """);

        Write("main.s", "DATA:\n    .byte 1\nSTART:\n    rts\n");
        Write("data.bin", "AB");
        Write("obj/extra.bin", "XYZ");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dfs"));
        string output = Path.Join(_folder, "artifacts", "dfs");
        build.Media.Should().Be(new TargetMedia(
            Path.Join(output, "adventure.uef"), "UEF tape, for *TAPE and *RUN", Path.Join(output, "adventure.ssd"), "DFS disk",
            "SHIFT-BREAK boots the disk, and !BOOT runs ADVENTU"));

        AcornDfsDisk disk = AcornDfsDisk.Read(File.ReadAllBytes(Path.Join(output, "adventure.ssd")));
        disk.Title.TrimEnd().Should().Be("ADVENTURE");
        disk.BootOption.Should().Be(AcornBootOption.Exec);
        AcornDfsFile program = disk.Find('$', "ADVENTU")?.File ?? throw new AssertFailedException("No program.");
        (program.LoadAddress, program.ExecutionAddress, program.Data).Should().BeEquivalentTo((0x1900u, 0x1901u, new byte[]
        {
            1, 0x60
        }));

        AcornDfsFile data = disk.Find('$', "DATA")?.File ?? throw new AssertFailedException("No DATA.");
        (data.LoadAddress, data.Data).Should().BeEquivalentTo((0u, "AB"u8.ToArray()));
        AcornDfsFile level = disk.Find('G', "LEVEL1")?.File ?? throw new AssertFailedException("No G.LEVEL1.");
        (level.LoadAddress, level.Data).Should().BeEquivalentTo((0x3000u, "XYZ"u8.ToArray()));
        System.Text.Encoding.ASCII.GetString(disk.Find('$', AcornDfsDisk.BootFileName)?.File.Data ?? []).Should().Be("*RUN ADVENTU\r");

        // The tape is the one the tape builder makes of the same files, each named with its directory but for $'s.
        AcornTape tape = UefFormat.Read(File.ReadAllBytes(Path.Join(output, "adventure.uef")));
        AcornTape expected = AcornTapeBuilder.Build(
        [
            new("ADVENTU", 0x1900, 0x1901, [1, 0x60]),
            new("DATA", 0, 0, "AB"u8.ToArray()),
            new("G.LEVEL1", 0x3000, 0, "XYZ"u8.ToArray())
        ]);

        tape.HalfCycles.Should().Equal(expected.HalfCycles);
    }

    /// <summary>
    ///  A file whose name the DFS cannot take, or that another file on the disk has in any case, fails the build naming
    ///  it, as does a file too long for the disk.
    /// </summary>
    [TestMethod]
    public void DfsRefusesBadNames()
    {
        string Fails(string files)
        {
            Write("retrocore.json", $$"""
                { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s"],
                  "targets": { "dfs": { "machine": "bbcb", "environment": "dfs", "files": {{files}} } } }
                """);

            Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dfs"));
            return build.Should().Throw<ProjectException>().Which.Message;
        }

        Write("main.s", "rts\n");
        Write("data.bin", "1");
        Fails("""[{ "path": "data.bin", "name": "TOOLONGNAME" }]""").Should().EndWith("'TOOLONGNAME' is not a DFS file name, D.NAME or NAME with 1 to 7 printable characters, none a space or . : \" # *; give its file a 'name'.");
        Fails("""[{ "path": "data.bin", "name": "GAME" }]""").Should().EndWith("two files on the disk are named $.GAME.");
        Fails("""[{ "path": "data.bin", "name": "!BOOT" }]""").Should().EndWith("two files on the disk are named $.!BOOT.");
        Fails("""[{ "path": "data.bin", "name": "g.LEVEL" }, { "path": "main.s", "name": "G.level" }]""").Should().EndWith("two files on the disk are named G.LEVEL.");

        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s"],
              "targets": { "dfs": { "machine": "bbcb", "environment": "dfs", "files": [{ "path": "data.bin", "address": "$FFFF" }] } } }
            """);

        File.WriteAllBytes(Path.Join(_folder, "data.bin"), new byte[0x40000]);
        Action big = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dfs"));
        big.Should().Throw<ProjectException>().WithMessage("*its files do not fit on a DFS disk: *");
    }

    /// <summary>
    ///  A <c>basic</c> target writes its PRG: the load address <c>$0401</c>, BASIC's line that SYSes its entry, zeros to
    ///  its load address, <c>$0410</c>, then the program; the TAP tape of it; and a 4040 disk holding it under the
    ///  project's name. The tape is what a launch boots, unless the target's image boots the disk.
    /// </summary>
    [TestMethod]
    public void BasicWritesItsProgramTapeAndDisk()
    {
        void Project(string image) => Write("retrocore.json", $$"""
            { "sdk": "1", "name": "adventure", "cpu": "6502", "sources": ["main.s"], "entry": "START",
              "targets": { "pet": { "machine": "pet4032", "environment": "basic"{{image}} } } }
            """);

        Write("main.s", "DATA:\n    .byte 1\nSTART:\n    rts\n");
        Project("");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("pet"));
        string output = Path.Join(_folder, "artifacts", "pet");
        build.Media.Should().Be(new TargetMedia(
            Path.Join(output, "adventure.prg"), "PRG", Path.Join(output, "adventure.tap"), "PET tape (TAP)",
            "LOAD and RUN from the tape; the 4040 disk is adventure.d64"));

        byte[] prg = File.ReadAllBytes(Path.Join(output, "adventure.prg"));
        byte[] stub = PetSysProgram.Stub(0x0411);
        prg.AsSpan(0, stub.Length).ToArray().Should().Equal(stub);
        prg.AsSpan(stub.Length, 2 + 0x0410 - 0x0401 - stub.Length).ToArray().Should().OnlyContain(value => value == 0);
        prg[(2 + 0x0410 - 0x0401)..].Should().Equal(1, 0x60);

        File.ReadAllBytes(Path.Join(output, "adventure.tap")).Should().Equal(PetSysProgram.ToTap("ADVENTURE", prg));
        CbmDosDisk disk = CbmDosDisk.FromD64(File.ReadAllBytes(Path.Join(output, "adventure.d64")));
        (disk.Name, disk.Id).Should().Be(("ADVENTURE", "RC"));
        disk.Files.Select(file => (file.Name, file.Type)).Should().Equal(("ADVENTURE", CbmDosFileType.Program));
        disk.ReadFile("ADVENTURE").Should().Equal(prg);

        Project(""", "image": { "boot": "disk" }""");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("pet")).Media.Should().Be(new TargetMedia(
            Path.Join(output, "adventure.prg"), "PRG", Path.Join(output, "adventure.d64"), "4040 disk (D64)",
            "LOAD\"ADVENTURE\",8 and RUN, in a 4040 with its ROMs; the tape is adventure.tap"));

        Project(""", "image": false""");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("pet")).Media.Image.Should().BeNull();
        Directory.GetFiles(output).Select(Path.GetFileName).Should().BeEquivalentTo("adventure.bin", "adventure.dbg", "adventure.map", "adventure.prg");
    }

    /// <summary>
    ///  A <c>basic</c> target that boots its disk puts its BASIC sources on it as PRGs in the machine's BASIC, loading
    ///  at BASIC's start and named for their files up to the first dot; the program's own PRG is then its bytes at its
    ///  load address, with no BASIC line, which must be clear of the BASIC programs. A BASIC entry is what the note's
    ///  LOAD names. A tape boot, <c>"image": false</c>, an entry that is not BASIC, a clash of names or a program
    ///  loading over a BASIC program fails the build.
    /// </summary>
    [TestMethod]
    public void BasicTakesBasicSourcesOnItsDisk()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "menu.bas",
              "sources": ["main.s", { "path": "*.bas", "kind": "basic" }],
              "targets": { "c64": { "machine": "c64", "environment": "basic", "image": { "boot": "disk" }, "memoryMap": { "load": "$C000" } } } }
            """);

        Write("main.s", "START:\n    rts\n");
        Write("menu.bas", "IF A=0 THEN A=1:LOAD\"STARS\",8,1\nSYS 49152\n");
        Write("a-long-tools-name-here.bas", "10 PRINT \"TOOLS\"\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("c64"));
        build.Media.Note.Should().Be("LOAD\"MENU\",8 and RUN, in a 1541 with its ROMs");

        string output = Path.Join(_folder, "artifacts", "c64");
        File.ReadAllBytes(Path.Join(output, "stars.prg")).Should().Equal(0x00, 0xC0, 0x60);
        CbmDosDisk disk = CbmDosDisk.FromD64(File.ReadAllBytes(Path.Join(output, "stars.d64")));
        disk.Files.Select(file => file.Name).Should().Equal("STARS", "A-LONG-TOOLS-NAM", "MENU");
        byte[] menu = disk.ReadFile("MENU");
        menu[..2].Should().Equal(0x01, 0x08);
        Basic.BasicProgram.FromImage(Basic.BasicDialect.C64Basic, menu.AsSpan(2)).ToText().Should().Contain("20 SYS 49152");

        string Fails(string json)
        {
            Write("retrocore.json", json);
            Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
            return build.Should().Throw<ProjectException>().Which.Message;
        }

        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "c64", "environment": "basic", "memoryMap": { "load": "$C000" } } } }
            """).Should().EndWith("its basic sources go on its disk, which a launch boots only with \"image\": { \"boot\": \"disk\" }.");

        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "c64", "environment": "basic", "image": false } } }
            """).Should().EndWith("its basic sources go on its disk, which \"image\": false leaves out.");

        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "START", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "c64", "environment": "basic", "image": { "boot": "disk" }, "memoryMap": { "load": "$C000" } } } }
            """).Should().EndWith("its program has no BASIC line with basic sources, so the project's 'entry' must be one of them, which a launch LOADs and RUNs.");

        Fails("""
            { "sdk": "1", "name": "menu", "cpu": "6502", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "c64", "environment": "basic", "image": { "boot": "disk" }, "memoryMap": { "load": "$C000" } } } }
            """).Should().EndWith($"two files on the disk are named MENU, one of them {Path.Join(_folder, "menu.bas")}; rename the BASIC source.");

        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "c64", "environment": "basic", "image": { "boot": "disk" } } } }
            """).Should().Match("*the program loads at $0810, where BASIC keeps MENU, from $0801 to $08*; give the target's memoryMap a load clear of it.");

        // A PET's BASIC 4 reads the source, its disk commands among its keywords, into a PRG at the PET's $0401.
        Write("menu.bas", "10 DIRECTORY\n");
        Write("retrocore.json", """
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "pet4032", "environment": "basic", "image": { "boot": "disk" }, "memoryMap": { "load": "$6000" } } } }
            """);

        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
        byte[] pet = CbmDosDisk.FromD64(File.ReadAllBytes(Path.Join(_folder, "artifacts", "t", "stars.d64"))).ReadFile("MENU");
        pet[..2].Should().Equal(0x01, 0x04);
        Basic.BasicProgram.FromImage(Basic.BasicDialect.PetBasic4, pet.AsSpan(2)).ToText().Should().Contain("DIRECTORY");
    }

    /// <summary>
    ///  A Commodore 64 <c>basic</c> target's PRG loads at the 64's BASIC start, <c>$0801</c>, with the line that SYSes
    ///  its entry, zeros to the map's load address, <c>$0810</c>, then the program; its TAP tape names the 64, and its
    ///  disk is for the 1541.
    /// </summary>
    [TestMethod]
    public void BasicOnThe64LoadsAtItsBasicStart()
    {
        void Project(string image) => Write("retrocore.json", $$"""
            { "sdk": "1", "name": "adventure", "cpu": "6502", "sources": ["main.s"], "entry": "START",
              "targets": { "c64": { "machine": "c64", "environment": "basic"{{image}} } } }
            """);

        Write("main.s", ".include <environment.inc>\n.assert BASIC_START = $0801, \"the 64's\"\nDATA:\n    .byte 1\nSTART:\n    rts\n");
        Project("");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("c64"));
        string output = Path.Join(_folder, "artifacts", "c64");
        build.Media.Should().Be(new TargetMedia(
            Path.Join(output, "adventure.prg"), "PRG", Path.Join(output, "adventure.tap"), "64 tape (TAP)",
            "LOAD and RUN from the tape; the 1541 disk is adventure.d64"));

        byte[] prg = File.ReadAllBytes(Path.Join(output, "adventure.prg"));
        byte[] stub = PetSysProgram.Stub(0x0811, basicStart: 0x0801);
        stub[..2].Should().Equal(0x01, 0x08);
        prg.AsSpan(0, stub.Length).ToArray().Should().Equal(stub);
        prg.AsSpan(stub.Length, 2 + 0x0810 - 0x0801 - stub.Length).ToArray().Should().OnlyContain(value => value == 0);
        prg[(2 + 0x0810 - 0x0801)..].Should().Equal(1, 0x60);

        byte[] tap = TapFormat.Write(PetSysProgram.ToTape("ADVENTURE", prg).Pulses, TapFormat.C64Machine, TapFormat.Ntsc);
        File.ReadAllBytes(Path.Join(output, "adventure.tap")).Should().Equal(tap);
        CbmDosDisk.FromD64(File.ReadAllBytes(Path.Join(output, "adventure.d64"))).ReadFile("ADVENTURE").Should().Equal(prg);

        Project(""", "image": { "boot": "disk" }""");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("c64")).Media.Should().Be(new TargetMedia(
            Path.Join(output, "adventure.prg"), "PRG", Path.Join(output, "adventure.d64"), "1541 disk (D64)",
            "LOAD\"ADVENTURE\",8 and RUN, in a 1541 with its ROMs; the tape is adventure.tap"));
    }

    /// <summary>
    ///  A VIC-20 <c>basic</c> target's PRG loads at the start its RAM gives BASIC, with the line that SYSes its entry,
    ///  zeros to the map's load address, then the program; its TAP tape names the VIC-20 and its video, and its disk is
    ///  for the 1541.
    /// </summary>
    /// <param name="options">The target's options.</param>
    /// <param name="basic">BASIC's start.</param>
    /// <param name="load">The map's load address.</param>
    /// <param name="video">The TAP's video byte.</param>
    [TestMethod]
    [DataRow("{}", 0x1001, 0x1010, TapFormat.Ntsc)]
    [DataRow("{ \"ramExpansion\": \"3k\" }", 0x0401, 0x0410, TapFormat.Ntsc)]
    [DataRow("{ \"ramExpansion\": \"8k\", \"video\": \"pal\" }", 0x1201, 0x1210, TapFormat.Pal)]
    [DataRow("{ \"ramExpansion\": \"16k\" }", 0x1201, 0x1210, TapFormat.Ntsc)]
    [DataRow("{ \"ramExpansion\": \"24k\" }", 0x1201, 0x1210, TapFormat.Ntsc)]
    [DataRow("{ \"ramExpansion\": \"32k\" }", 0x1201, 0x1210, TapFormat.Ntsc)]
    public void BasicOnTheVic20LoadsAtItsBasicStart(string options, int basic, int load, byte video)
    {
        void Project(string image) => Write("retrocore.json", $$"""
            { "sdk": "1", "name": "adventure", "cpu": "6502", "sources": ["main.s"], "entry": "START",
              "targets": { "vic20": { "machine": "vic20", "environment": "basic", "options": {{options}}{{image}} } } }
            """);

        Write("main.s", $".include <environment.inc>\n.assert BASIC_START = ${basic:X4}, \"the VIC-20's\"\nDATA:\n    .byte 1\nSTART:\n    rts\n");
        Project("");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("vic20"));
        build.Entry.Should().Be(load + 1);
        string output = Path.Join(_folder, "artifacts", "vic20");
        build.Media.Should().Be(new TargetMedia(
            Path.Join(output, "adventure.prg"), "PRG", Path.Join(output, "adventure.tap"), "VIC-20 tape (TAP)",
            "LOAD and RUN from the tape; the 1541 disk is adventure.d64"));

        byte[] prg = File.ReadAllBytes(Path.Join(output, "adventure.prg"));
        byte[] stub = PetSysProgram.Stub(load + 1, basicStart: basic);
        stub[..2].Should().Equal((byte)basic, (byte)(basic >> 8));
        prg.AsSpan(0, stub.Length).ToArray().Should().Equal(stub);
        prg.AsSpan(stub.Length, 2 + load - basic - stub.Length).ToArray().Should().OnlyContain(value => value == 0);
        prg[(2 + load - basic)..].Should().Equal(1, 0x60);

        byte[] tap = TapFormat.Write(PetSysProgram.ToTape("ADVENTURE", prg).Pulses, TapFormat.Vic20Machine, video);
        File.ReadAllBytes(Path.Join(output, "adventure.tap")).Should().Equal(tap);
        CbmDosDisk.FromD64(File.ReadAllBytes(Path.Join(output, "adventure.d64"))).ReadFile("ADVENTURE").Should().Equal(prg);

        Project(""", "image": { "boot": "disk" }""");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("vic20")).Media.Should().Be(new TargetMedia(
            Path.Join(output, "adventure.prg"), "PRG", Path.Join(output, "adventure.d64"), "1541 disk (D64)",
            "LOAD\"ADVENTURE\",8 and RUN, in a 1541 with its ROMs; the tape is adventure.tap"));
    }

    /// <summary>
    ///  A VIC-20 <c>basic</c> launch, like the 64's, connects no drive for its tape and a 1541 as device 8 for its disk,
    ///  and refuses the media options it decides; it runs the RAM expansion the program was built for, and refuses
    ///  another.
    /// </summary>
    [TestMethod]
    public void BasicOnTheVic20LaunchesItsOwnMedia()
    {
        void Project(string image) => Write("retrocore.json", $$"""
            { "sdk": "1", "name": "adventure", "cpu": "6502", "sources": ["main.s"],
              "targets": { "vic20": { "machine": "vic20", "environment": "basic"{{image}} } } }
            """);

        Write("main.s", "    rts\n");
        // The target's options go into a launch that does not give them, as ProjectLaunch puts them.
        JsonObject Launch(JsonObject launch)
        {
            ProjectTarget target = RetrocoreProject.Load(_folder).Target("vic20");
            foreach ((string option, JsonNode? value) in target.Options)
            {
                if (!launch.ContainsKey(option)) { launch[option] = value?.DeepClone(); }
            }

            target.Built?.Launch(target, launch);
            return launch;
        }

        Project("");
        Launch([])["diskUnits"]?.AsArray().Should().BeEmpty();
        JsonObject cassette = new()
        {
            ["cassette"] = "x"
        };

        Action given = () => Launch(cassette);
        given.Should().Throw<ProjectException>().WithMessage("*so its options and its launch cannot give 'cassette'.");
        Project(""", "image": { "boot": "disk" }""");
        Launch([])["diskUnits"]?.ToJsonString().Should().Be("[8]");
        JsonObject expanded = new()
        {
            ["ramExpansion"] = "8k"
        };

        Action other = () => Launch(expanded);
        other.Should().Throw<ProjectException>().WithMessage("*built for the VIC-20's 'none' RAM expansion*cannot give another 'ramExpansion'.");
        JsonObject none = new()
        {
            ["ramExpansion"] = null
        };

        Launch(none);

        // A machine file that saved another expansion, which a launch that gives none would run, is refused too.
        string file = Path.Join(_folder, "vic.machine.retrocore");
        MachineFile machine = MachineFile.Create("vic", "vic20");
        machine.Options = new JsonObject
        {
            ["ramExpansion"] = "8k"
        };

        machine.Save(file).Should().BeTrue();
        JsonObject saved = new()
        {
            ["machineFile"] = file
        };

        Action onFile = () => Launch(saved);
        onFile.Should().Throw<ProjectException>().WithMessage("*built for the VIC-20's 'none' RAM expansion*but its machine file runs '8k'*");
        JsonObject relative = new()
        {
            ["machineFile"] = "vic.machine.retrocore",
            ["workspaceFolder"] = _folder
        };

        Action inWorkspace = () => Launch(relative);
        inWorkspace.Should().Throw<ProjectException>().WithMessage("*but its machine file runs '8k'*", "a relative path is the workspace's");

        // A launch's own null is no expansion over the file's, as the program was built for.
        JsonObject overFile = new()
        {
            ["machineFile"] = file,
            ["ramExpansion"] = null
        };

        Launch(overFile);

        Project(""", "options": { "ramExpansion": "8k" }""");
        Launch([])["ramExpansion"]?.GetValue<string>().Should().Be("8k");
        JsonObject onExpanded = new()
        {
            ["machineFile"] = file
        };

        Launch(onExpanded);
        foreach (JsonNode? lesser in (JsonNode?[])["none", null])
        {
            JsonObject fewer = new()
            {
                ["ramExpansion"] = lesser
            };

            Action refused = () => Launch(fewer);
            refused.Should().Throw<ProjectException>().WithMessage("*built for the VIC-20's '8k' RAM expansion*");
        }

        Project(""", "options": { "video": {} }""");
        Action badVideo = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("vic20"));
        badVideo.Should().Throw<ProjectException>().WithMessage("*target vic20: video must be a value*");
    }

    /// <summary>
    ///  A Commodore 64 <c>basic</c> launch connects no drive for its tape and a 1541 as device 8 for its disk, refuses
    ///  the media options it decides, and takes the 1541's ROMs from the target's <c>bootImage</c> only when the folder
    ///  holds them.
    /// </summary>
    [TestMethod]
    public void BasicOnThe64LaunchesItsOwnMedia()
    {
        void Project(string image) => Write("retrocore.json", $$"""
            { "sdk": "1", "name": "adventure", "cpu": "6502", "sources": ["main.s"],
              "targets": { "c64": { "machine": "c64", "environment": "basic"{{image}} } } }
            """);

        Write("main.s", "    rts\n");
        JsonObject Launch(JsonObject launch)
        {
            ProjectTarget target = RetrocoreProject.Load(_folder).Target("c64");
            target.Built?.Launch(target, launch);
            return launch;
        }

        Project("");
        Launch([])["diskUnits"]?.AsArray().Should().BeEmpty();
        foreach (string option in (string[])["cassette", "disks", "diskUnits", "diskModel"])
        {
            JsonObject launch = new()
            {
                [option] = "x"
            };

            Action given = () => Launch(launch);
            given.Should().Throw<ProjectException>().WithMessage($"*so its options and its launch cannot give '{option}'.");
        }

        Project(""", "image": { "boot": "disk" }""");
        JsonObject disk = Launch([]);
        disk["diskUnits"]?.ToJsonString().Should().Be("[8]");
        disk.ContainsKey("driveRomDirectory").Should().BeFalse("the launch finds the 1541's ROMs, or builds the SDK's");

        string empty = Path.Join(_folder, "roms");
        Directory.CreateDirectory(empty);
        Project(", \"image\": { \"boot\": \"disk\" }, \"bootImage\": \"roms\"");
        Action noRoms = () => Launch([]);
        noRoms.Should().Throw<ProjectException>().WithMessage("*its 'bootImage', *roms, does not hold MAME's c1541 set*");
        JsonObject drives = new()
        {
            ["driveRomDirectory"] = empty
        };

        Launch(drives)["driveRomDirectory"]?.GetValue<string>().Should().Be(empty);
    }

    /// <summary>
    ///  A <c>basic</c> program's name on its tape and disk keeps the project name's letters, digits, <c>-</c> and
    ///  <c>.</c>, which CBM DOS takes and the PET types, so a project named with <c>_</c> builds.
    /// </summary>
    [TestMethod]
    public void BasicNamesTheProgramWhatThePetTypes()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "my_game-2.0", "cpu": "6502", "sources": ["main.s"],
              "targets": { "pet": { "machine": "pet4032", "environment": "basic" } } }
            """);

        Write("main.s", "rts\n");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("pet"));
        CbmDosDisk.FromD64(File.ReadAllBytes(Path.Join(_folder, "artifacts", "pet", "my_game-2.0.d64"))).Files.Single().Name
            .Should().Be("MYGAME-2.0");
    }

    /// <summary>
    ///  A <c>basic</c> target takes no <c>files</c>, boots only its tape or its disk, and an environment that boots one
    ///  image takes no <c>boot</c>.
    /// </summary>
    [TestMethod]
    public void ImageBootsAreTheEnvironmentsOwn()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s"],
              "targets": {
                "files": { "machine": "pet4032", "environment": "basic", "files": ["main.s"] },
                "floppy": { "machine": "pet4032", "environment": "basic", "image": { "boot": "floppy" } },
                "dos": { "machine": "apple2-iiplus", "environment": "dos33", "image": { "boot": "disk" } } } }
            """);

        Write("main.s", "rts\n");
        RetrocoreProject project = RetrocoreProject.Load(_folder);
        Action files = project.Target("files").RequireSupported;
        files.Should().Throw<ProjectException>().WithMessage("*the 'basic' environment puts only its program on its tape and disk, so it takes no 'files'.");
        Action floppy = project.Target("floppy").RequireSupported;
        floppy.Should().Throw<ProjectException>().WithMessage("*the 'basic' environment boots 'tape' or 'disk', not 'floppy'.");
        Action dos = project.Target("dos").RequireSupported;
        dos.Should().Throw<ProjectException>().WithMessage("*the 'dos33' environment boots one image, so its image takes no 'boot'.");
    }

    /// <summary>
    ///  A <c>sos</c> target writes its SOS.INTERP, placed at the top of the interpreter's bank to end at or below
    ///  <c>$9FFF</c>, here at <c>$9F00</c>, and a SOS boot disk named for the project
    ///  with SOS.KERNEL, SOS.DRIVER, the interpreter and its files, each a BIN file whose aux type is its address. A
    ///  program whose entry is past its first byte starts with a <c>JMP</c>, or fails the build.
    /// </summary>
    [TestMethod]
    public void SosWritesItsInterpreterAndDisk()
    {
        void Project(string source) => Write("main.s", source);
        Write("retrocore.json", """
            { "sdk": "1", "name": "my-game", "cpu": "6502", "sources": ["main.s"], "entry": "START",
              "targets": { "sos": { "machine": "apple3", "environment": "sos",
                "files": [{ "path": "data.bin", "name": "GAME.DAT", "address": "$4000" }] } } }
            """);

        Write("data.bin", "XYZ");
        Project("    jmp START\nDATA:\n    .byte 1\nSTART:\n    rts\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos"));
        string output = Path.Join(_folder, "artifacts", "sos");
        build.Media.Should().Be(new TargetMedia(
            Path.Join(output, "my-game.interp"), "SOS.INTERP", Path.Join(output, "my-game.dsk"), "SOS boot disk",
            "boot the disk in .D1, and SOS starts the program"));

        byte[] program = [0x4C, 0x04, 0x9F, 1, 0x60];
        SosInterpreterFile interpreter = SosInterpreterFile.Read(File.ReadAllBytes(Path.Join(output, "my-game.interp")));
        (interpreter.LoadAddress, interpreter.Code.ToArray()).Should().BeEquivalentTo((0x9F00, program));

        SosVolume volume = SosVolume.Read(File.ReadAllBytes(Path.Join(output, "my-game.dsk")), proDosOrder: false);
        volume.Name.Should().Be("MYGAME");
        volume.Files.Select(file => file.Name).Should().Contain(["SOS.KERNEL", "SOS.DRIVER", "SOS.INTERP", "GAME.DAT"]);
        SosInterpreterFile.Read(volume.ReadFile("SOS.INTERP")).Code.ToArray().Should().Equal(program);
        SosFileEntry data = volume.Files.Single(file => file.Name == "GAME.DAT");
        (data.FileType, data.AuxType).Should().Be((SosEnvironment.BinaryType, 0x4000));
        volume.ReadFile("GAME.DAT").Should().Equal("XYZ"u8.ToArray());

        Project("DATA:\n    .byte 1\nSTART:\n    rts\n");
        Action late = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos"));
        late.Should().Throw<ProjectException>().WithMessage(
            "*SOS starts an interpreter at its first byte, $9F00, but the entry is $9F01; start the program at its entry, or with jmp on to it.");
    }

    /// <summary>
    ///  A <c>sos</c> target that names a <c>bootImage</c> has the loader, kernel and console driver of the SOS disk there, set
    ///  to one drive, and fails without one.
    /// </summary>
    [TestMethod]
    public void SosTakesSosFromADisk()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "my-game", "cpu": "6502", "sources": ["main.s"],
              "targets": { "sos": { "machine": "apple3", "environment": "sos", "bootImage": "disks" } } }
            """);

        Write("main.s", "START:\n    rts\n");
        Write("disks/readme.txt", "");
        ProjectTarget target = RetrocoreProject.Load(_folder).Target("sos");
        BootMedia.MissingFirst(SdkModules.SdkDirectory, ["sos13-utilities", "sos13-business-basic"], target.BootImage).Should()
            .StartWith("the SOS 1.3 System Utilities' disk, for").And.EndWith("or instead, Business BASIC 1.23's disk, which has SOS 1.3");

        // A computer can have a SOS disk in the cache, which is then taken.
        if (BootMedia.FindFirst(SdkModules.SdkDirectory, ["sos13-utilities", "sos13-business-basic"], bootImage: null) is null)
        {
            ProjectBuild.Build(target).Media.Missing.Should().StartWith("the SOS 1.3 System Utilities' disk, for");
        }

        // A disk of the SDK's build of SOS with more drives and drivers stands for Apple's.
        byte[] system = Apple3SdkModules.BuildSosBootDisk(directory: null, "APPLES", 0x2000, [0x60], drives: 4, ["Printer", "Console"]).Build(proDosOrder: false);
        byte[] expected = Apple3SdkModules.BuildSosBootDisk(directory: null, "MINE", 0x2000, [0x60]).Build(proDosOrder: false);
        string file = Path.Join(_folder, "disks", "system.dsk");
        File.WriteAllBytes(file, system);
        SosEnvironment.OnSystem(file, "MINE", 0x2000, [0x60]).Build(proDosOrder: false).Should().Equal(expected);
    }

    /// <summary>
    ///  A <c>sos</c> program goes on the page boundary that ends it, its uninitialized data included, at or below
    ///  <c>$9FFF</c>, the top of the interpreter's bank, so nothing it declares crosses <c>$A000</c>; its linker
    ///  configuration is made for that address, and the editor's analysis assembles it there too. A target's
    ///  <c>memoryMap</c> can end it elsewhere in free RAM with <c>high</c>, keep it at <c>$2000</c> with <c>high</c>
    ///  false, or at the <c>load</c> it gives; a reserved area leaves it ending with the free RAM below. A program too
    ///  large to go higher, or that grows where it is placed, stays at <c>$2000</c>.
    /// </summary>
    [TestMethod]
    public void SosPlacesItsProgramHigh()
    {
        void Project(string memoryMap = "") => Write("retrocore.json", $$"""
            { "sdk": "1", "name": "high", "cpu": "6502", "sources": ["main.s"],
              "targets": { "sos": { "machine": "apple3", "environment": "sos", "image": false{{memoryMap}} } } }
            """);

        Project();
        Write("main.s", ".section CODE\nStart:\n    jmp Start\n.section RODATA\nText:\n    .byte 1, 2\n.section BSS\nScratch:\n    .res $1FB\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos"));
        build.Result.Symbols["Start"].Should().Be(0x9E00, "5 bytes and $1FB of BSS, $200, end at $9FFF");
        build.Result.Symbols["Text"].Should().Be(0x9E03);
        build.Result.Symbols["Scratch"].Should().Be(0x9E05);
        build.Map?.Load.Should().Be(0x9E00);
        File.ReadAllText(Path.Join(_folder, "obj", "sos", "memory.cfg")).Should().Contain("RAM: start = $9E00,");
        SosInterpreterFile.Read(File.ReadAllBytes(Path.Join(_folder, "artifacts", "sos", "high.interp")))
            .Should().BeEquivalentTo(new SosInterpreterFile(0x9E00, [0x4C, 0x00, 0x9E, 1, 2], []));

        SourceAnalysis analysis = SourceAnalysis.Assemble(ProjectSources.RootFor(RetrocoreProject.Load(_folder).Target("sos")), _ => null);
        analysis.Result.Symbols["Start"].Should().Be(0x9E00, "the editor assembles the program where the build places it");

        // One byte more of BSS takes the page below.
        Write("main.s", ".section CODE\nStart:\n    jmp Start\n.section BSS\n    .res $1FE\n");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos")).Result.Symbols["Start"].Should().Be(0x9D00);

        Project(""", "memoryMap": { "high": "$B7FF" }""");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos")).Result.Symbols["Start"].Should().Be(0xB500, "it may end below the kernel");
        Project(""", "memoryMap": { "reserved": [{ "start": "$9000", "end": "$9FFF", "why": "a buffer" }] }""");
        long split = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos")).Result.Symbols["Start"];
        split.Should().Be(0x8D00, "the map's high ends with the free RAM the target's reserved area leaves");
        Project(""", "memoryMap": { "high": false }""");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos")).Result.Symbols["Start"].Should().Be(0x2000);
        Project(""", "memoryMap": { "load": "$3000" }""");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos")).Result.Symbols["Start"].Should().Be(0x3000);
        Project(""", "memoryMap": { "load": "$3000", "high": "$9FFF" }""");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos")).Result.Symbols["Start"].Should().Be(0x9D00, "with high, load is where it is sized");

        // A link that fails where the program is placed leaves the configuration it used to read.
        Project();
        Write("main.s", ".section CODE\nStart:\n    jmp Start\n.assert Start < $9000, \"low\"\n");
        Action failing = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos"));
        failing.Should().Throw<ProjectException>().WithMessage("*low*");
        File.ReadAllText(Path.Join(_folder, "obj", "sos", "memory.cfg")).Should().Contain("RAM: start = $9F00,");
        Write("main.s", ".section CODE\nStart:\n    jmp Start\n.section BSS\n    .res $1FE\n");
        Project(""", "memoryMap": { "high": 1 }""");
        Action malformed = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos"));
        malformed.Should().Throw<ProjectException>().WithMessage("*'memoryMap' 'high' must be an address such as \"$9FFF\", or false.");
        Project(""", "memoryMap": { "high": "$1FFF" }""");
        malformed.Should().Throw<ProjectException>().WithMessage(
            "*target sos: its program is placed to end at $1FFF, which is not above its load address, $2000, in the same free RAM.");

        Project();
        Write("main.s", ".section CODE\nStart:\n    jmp Start\n    .res $7FFD\n");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos")).Result.Symbols["Start"].Should().Be(0x2000, "it fills $2000-$9FFF");

        // A program that grows where it is placed, past $9FFF, stays at $2000: $44 bytes there, $142 at $9F00.
        Write("main.s", ".section CODE\nStart:\n    jmp Start\n    .res (>Start) * 2\n    rts\n");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos")).Result.Symbols["Start"].Should().Be(0x2000, "linked at $9F00 it would end at $A041");
        SourceAnalysis.Assemble(ProjectSources.RootFor(RetrocoreProject.Load(_folder).Target("sos")), _ => null)
            .Result.Symbols["Start"].Should().Be(0x2000, "the editor keeps it where the build does");
    }

    /// <summary>
    ///  A <c>sos</c> target's files need SOS names, each once on the disk, beside SOS's own files.
    /// </summary>
    [TestMethod]
    public void SosRefusesBadNames()
    {
        string Fails(string files)
        {
            Write("retrocore.json", $$"""
                { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s"],
                  "targets": { "sos": { "machine": "apple3", "environment": "sos", "files": {{files}} } } }
                """);

            Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("sos"));
            return build.Should().Throw<ProjectException>().Which.Message;
        }

        Write("main.s", "rts\n");
        Write("data.bin", "1");
        Fails("""[{ "path": "data.bin", "name": "GAME_DATA" }]""").Should().EndWith(
            "'GAME_DATA' is not a SOS file name, 1 to 15 letters, digits and periods from a letter; give its file a 'name'.");

        Fails("""[{ "path": "data.bin", "name": "sos.kernel" }]""").Should().EndWith("two files on the disk are named SOS.KERNEL.");
    }

    /// <summary>
    ///  A <c>prodos</c> target's disk is ProDOS's own disk's boot blocks and <c>PRODOS</c>, then the program as a SYS
    ///  file loading at <c>$2000</c>, named for the project and cut to eight before <c>.SYSTEM</c>, then its files, each
    ///  a BIN file whose aux type is its address, in ProDOS's block order.
    /// </summary>
    [TestMethod]
    public void ProdosDiskHoldsProDosThenTheProgram()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "my-adventure", "cpu": "6502", "sources": ["main.s"], "entry": "START",
              "targets": { "prodos": { "machine": "apple2-iiplus", "environment": "prodos", "image": false,
                "files": [{ "path": "data.bin", "name": "GAME.DAT", "address": "$4000" }, "notes.txt"] } } }
            """);

        Write("data.bin", "XYZ");
        Write("notes.txt", "N");
        Write("main.s", "    jmp START\nDATA:\n    .byte 1\nSTART:\n    rts\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("prodos"));
        build.Media.Should().Be(new TargetMedia(File: null, FileKind: null, Image: null, ImageKind: null, "the binary is the system file MYADVENT.SYSTEM, which ProDOS loads at $2000"));

        SosVolume volume = SosVolume.Read(ProdosEnvironment.Disk(build, ProDosDisk()), proDosOrder: true);
        volume.Name.Should().Be("MYADVENTURE");
        volume.Block(0).Should().OnlyContain(value => value == 0xB0, "block 0 is ProDOS's boot loader");
        volume.Block(1).Should().OnlyContain(value => value == 0xB1);
        volume.Files.Select(file => (file.Name, file.FileType, file.AuxType)).Should().Equal(
            ("PRODOS", 0xFF, 0), ("MYADVENT.SYSTEM", 0xFF, 0x2000), ("GAME.DAT", 0x06, 0x4000), ("NOTES.TXT", 0x06, 0));

        volume.ReadFile("PRODOS").Should().Equal("SYSTEM"u8.ToArray());
        volume.ReadFile("MYADVENT.SYSTEM").Should().Equal(0x4C, 0x04, 0x20, 1, 0x60);
        volume.ReadFile("GAME.DAT").Should().Equal("XYZ"u8.ToArray());
    }

    /// <summary>
    ///  A <c>prodos</c> target starts at <c>$2000</c>, at its entry or with a <c>JMP</c>, and its files need ProDOS
    ///  names, each once on the disk, beside <c>PRODOS</c> and the program.
    /// </summary>
    [TestMethod]
    public void ProdosRefusesWhatProDosCannotStartOrHold()
    {
        string Fails(string target, string source)
        {
            Write("retrocore.json", $$"""
                { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s"], "entry": "START",
                  "targets": { "prodos": { "machine": "apple2-iie", "environment": "prodos", "image": false{{target}} } } }
                """);

            Write("main.s", source);
            Action build = () => ProdosEnvironment.Disk(ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("prodos")), ProDosDisk());
            return build.Should().Throw<ProjectException>().Which.Message;
        }

        const string Starts = "START:\n    rts\n";
        Write("data.bin", "1");
        Fails("", "DATA:\n    .byte 1\nSTART:\n    rts\n").Should().EndWith(
            "ProDOS starts a system file at its first byte, $2000, but the entry is $2001; start the program at its entry, or with jmp on to it.");

        Fails(""", "memoryMap": { "load": "$4000" }""", Starts).Should().EndWith(
            "ProDOS loads a system file at $2000, but the program starts at $4000; place it at $2000.");

        Fails(""", "files": [{ "path": "data.bin", "name": "GAME_DATA" }]""", Starts).Should().EndWith(
            "'GAME_DATA' is not a ProDOS file name, 1 to 15 letters, digits and periods from a letter; give its file a 'name'.");

        Fails(""", "files": [{ "path": "data.bin", "name": "prodos" }]""", Starts).Should().EndWith("two files on the disk are named PRODOS.");
        Fails(""", "files": [{ "path": "data.bin", "name": "Game.System" }]""", Starts).Should().EndWith("two files on the disk are named GAME.SYSTEM.");
    }

    /// <summary>
    ///  A <c>prodos</c> target whose image boots <c>basic</c> is the BIN form: ProDOS's disk's boot blocks and
    ///  <c>PRODOS</c>, then its <c>BASIC.SYSTEM</c>, the first system file, which ProDOS runs, then <c>STARTUP</c>, the
    ///  AppleSoft program BASIC.SYSTEM runs, which <c>BRUN</c>s the program, a BIN file named for the project and cut
    ///  to 15, whose aux type is its load address, then the target's files. Its map, BASIC.SYSTEM's, loads it at
    ///  <c>$2000</c> and ends its free RAM below HIMEM, <c>$9600</c>; a program whose entry is not its first byte is
    ///  <c>BLOAD</c>ed and called there, and may load elsewhere.
    /// </summary>
    [TestMethod]
    public void ProdosBasicDiskHoldsBasicSystemStartupAndTheProgram()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "my-longer-adventure", "cpu": "6502", "sources": ["main.s"], "entry": "START",
              "targets": {
                "bin": { "machine": "apple2-iiplus", "environment": "prodos", "image": { "boot": "basic" },
                  "files": [{ "path": "data.bin", "name": "GAME.DAT", "address": "$4000" }] },
                "called": { "machine": "apple2-iie", "environment": "prodos", "image": { "boot": "basic" }, "memoryMap": { "load": "$6000" } } } }
            """);

        Write("data.bin", "XYZ");
        Write("main.s", "START:\n    rts\n");
        RetrocoreProject project = RetrocoreProject.Load(_folder);
        TargetBuild build = ProjectBuild.Build(project.Target("bin"));
        MemoryMap map = MemoryMap.Find(project.Target("bin"), Retrocore.Hosting.SdkModules.SdkDirectory) ?? throw new AssertFailedException("prodos has a map");
        (map.Load, map.LoadArea.End).Should().Be((0x2000, 0x95FF), "BASIC.SYSTEM's map loads at $2000, below HIMEM");

        SosVolume volume = SosVolume.Read(ProdosEnvironment.Disk(build, ProDosDisk()), proDosOrder: true);
        volume.Block(0).Should().OnlyContain(value => value == 0xB0, "block 0 is ProDOS's boot loader");
        volume.Files.Select(file => (file.Name, file.FileType, file.AuxType)).Should().Equal(
            ("PRODOS", 0xFF, 0), ("BASIC.SYSTEM", 0xFF, 0x2000), ("STARTUP", 0xFC, 0x0801), ("MYLONGERADVENTU", 0x06, 0x2000),
            ("GAME.DAT", 0x06, 0x4000));

        volume.ReadFile("BASIC.SYSTEM").Should().Equal("BASIC"u8.ToArray());
        volume.ReadFile("MYLONGERADVENTU").Should().Equal(0x60);
        Basic.BasicProgram.FromImage(Basic.BasicDialect.AppleSoft, volume.ReadFile("STARTUP")).ToText().Should().Contain("BRUN MYLONGERADVENTU");

        Write("main.s", "DATA:\n    .byte 1\nSTART:\n    rts\n");
        build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("called"));
        volume = SosVolume.Read(ProdosEnvironment.Disk(build, ProDosDisk()), proDosOrder: true);
        volume.Files.Single(file => file.Name == "MYLONGERADVENTU").AuxType.Should().Be(0x6000);
        Basic.BasicProgram.FromImage(Basic.BasicDialect.AppleSoft, volume.ReadFile("STARTUP")).ToText().Should().Contain("BLOAD MYLONGERADVENTU").And.Contain("CALL 24577");
    }

    /// <summary>
    ///  A <c>prodos</c> target's image boots <c>system</c> or <c>basic</c>, and the BIN form's program cannot take the
    ///  name of a file BASIC.SYSTEM needs.
    /// </summary>
    [TestMethod]
    public void ProdosBasicRefusesWhatItCannotStart()
    {
        Write("main.s", "rts\n");
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s"],
              "targets": { "t": { "machine": "apple2-iie", "environment": "prodos", "image": { "boot": "dos" } } } }
            """);

        Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
        build.Should().Throw<ProjectException>().Which.Message.Should().Contain("the 'prodos' environment boots 'system' or 'basic', not 'dos'");

        Write("retrocore.json", """
            { "sdk": "1", "name": "startup", "cpu": "6502", "sources": ["main.s"],
              "targets": { "t": { "machine": "apple2-iie", "environment": "prodos", "image": { "boot": "basic" } } } }
            """);

        build = () => ProdosEnvironment.Disk(ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t")), ProDosDisk());
        build.Should().Throw<ProjectException>().Which.Message.Should().EndWith(
            "the program would be STARTUP on the disk, a file ProDOS or BASIC.SYSTEM needs; give the project another 'name'.");

        Write("retrocore.json", """
            { "sdk": "1", "name": "prodos", "cpu": "6502", "sources": ["main.s"],
              "targets": { "t": { "machine": "apple2-iie", "environment": "prodos", "image": { "boot": "basic" } } } }
            """);

        build.Should().Throw<ProjectException>().Which.Message.Should().EndWith(
            "the program would be PRODOS on the disk, a file ProDOS or BASIC.SYSTEM needs; give the project another 'name'.");
    }

    /// <summary>
    ///  A <c>prodos</c> target in the BIN form puts its BASIC sources on the disk as BAS files, named for their files up
    ///  to the first dot and cut to 15, and when the project's entry is one, <c>STARTUP</c> RUNs it rather than starting
    ///  the program. The system form, or <c>"image": false</c>, refuses BASIC sources, and a source taking another
    ///  file's name fails the build.
    /// </summary>
    [TestMethod]
    public void ProdosBasicFormTakesBasicSources()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "entry": "menu.applesoft.bas",
              "sources": ["main.s", { "path": "*.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "apple2-iie", "environment": "prodos", "image": { "boot": "basic" } } } }
            """);

        Write("main.s", "START:\n    rts\n");
        Write("menu.applesoft.bas", "PRINT CHR$(4);\"BLOAD GAME\"\nCALL 8192\n");
        Write("a-very-long-tools-name.bas", "10 PRINT \"TOOLS\"\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
        ProdosEnvironment.BasicName(Path.Join(_folder, "menu.applesoft.bas")).Should().Be("MENU");

        SosVolume volume = SosVolume.Read(ProdosEnvironment.Disk(build, ProDosDisk()), proDosOrder: true);
        volume.Files.Select(file => (file.Name, file.FileType, file.AuxType)).Should().Equal(
            ("PRODOS", 0xFF, 0), ("BASIC.SYSTEM", 0xFF, 0x2000), ("STARTUP", 0xFC, 0x0801), ("GAME", 0x06, 0x2000),
            ("AVERYLONGTOOLSN", 0xFC, 0x0801), ("MENU", 0xFC, 0x0801));

        string startup = Basic.BasicProgram.FromImage(Basic.BasicDialect.AppleSoft, volume.ReadFile("STARTUP")).ToText();
        startup.Should().Contain("CHR$(4);\"RUN MENU\"").And.NotContain("BRUN");
        Basic.BasicProgram.FromImage(Basic.BasicDialect.AppleSoft, volume.ReadFile("MENU")).ToText().Should().Contain("20 CALL 8192");

        string Fails(string json)
        {
            Write("retrocore.json", json);
            Action build = () => ProdosEnvironment.Disk(ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t")), ProDosDisk());
            return build.Should().Throw<ProjectException>().Which.Message;
        }

        Fails("""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s", { "path": "menu.applesoft.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "apple2-iie", "environment": "prodos" } } }
            """).Should().EndWith("its basic sources need BASIC.SYSTEM, which its disk has only with \"image\": { \"boot\": \"basic\" }.");

        Fails("""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s", { "path": "menu.applesoft.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "apple2-iie", "environment": "prodos", "image": false } } }
            """).Should().EndWith("its basic sources go on its disk, which \"image\": false leaves out.");

        Write("startup.bas", "10 PRINT \"HI\"\n");
        Fails("""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s", { "path": "startup.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "apple2-iie", "environment": "prodos", "image": { "boot": "basic" } } } }
            """).Should().EndWith($"two files on the disk are named STARTUP, one of them {Path.Join(_folder, "startup.bas")}; rename the BASIC source.");

        // A source with errors fails the build, whether or not ProDOS 2.4.3's disk is found.
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s", { "path": "tools.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "apple2-iie", "environment": "prodos", "image": { "boot": "basic" } } } }
            """);

        Write("tools.bas", "10 PRINT \"TOOLS\"\n70000 END\n");
        Action fails = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
        fails.Should().Throw<ProjectException>().WithMessage($"*tools.bas does not read as applesoft:*{Path.Join(_folder, "tools.bas")}(2): error: Line 70000*");
    }

    /// <summary>
    ///  A <c>prodos</c> target builds its disk when ProDOS 2.4.3's is found by its hash, and otherwise writes the binary
    ///  alone, its note naming the disk it needs and where it was looked for.
    /// </summary>
    [TestMethod]
    public void ProdosBuildsItsDiskOnlyWithProDos()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["main.s"],
              "targets": { "prodos": { "machine": "apple2-iie-enhanced", "environment": "prodos" } } }
            """);

        Write("main.s", "rts\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("prodos"));
        if (build.Media.Image is { } image)
        {
            // ProDOS 2.4.3's disk was found.
            build.Media.ImageKind.Should().Be("ProDOS disk");
            Path.GetFileName(image).Should().Be("game.po");
            SosVolume.Read(File.ReadAllBytes(image), proDosOrder: true).Files.Select(file => file.Name).Should().Equal("PRODOS", "GAME.SYSTEM");
        }
        else
        {
            (build.Media.Missing ?? "").Should().StartWith("ProDOS 2.4.3's disk, for an Apple II prodos target's disk, which takes its boot blocks and its PRODOS file, was not found by its hash in ");
            build.Media.Note.Should().Be("the binary is the system file GAME.SYSTEM, which ProDOS loads at $2000");
            File.Exists(Path.Join(_folder, "artifacts", "prodos", "game.po")).Should().BeFalse();
        }
    }

    /// <summary>
    ///  A <c>level2</c> target links at its map's load address, <c>$4300</c> on the Model I and <c>$4400</c> on the
    ///  Model III, above their ROMs' RAM, and writes its SYSTEM tape under the project's name cut to six, with its entry.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="load">Where its map loads a program.</param>
    [TestMethod]
    [DataRow("trs80-model1-level2", 0x4300)]
    [DataRow("trs80-model3", 0x4400)]
    public void Level2WritesItsSystemTape(string machine, int load)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "2-space-game", "cpu": "z80", "sources": ["main.s"], "entry": "START",
              "targets": { "tape": { "machine": "{{machine}}", "environment": "level2" } } }
            """);

        Write("main.s", "DATA:\n    .byte 1\nSTART:\n    JP START\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("tape"));
        string tape = Path.Join(_folder, "artifacts", "tape", "2-space-game.cas");
        build.Media.Should().Be(new TargetMedia(
            File: null, FileKind: null, tape, "SYSTEM tape (CAS)", "SYSTEM, then SPACEG at the *? prompt, then / once it has loaded"));

        (string name, IReadOnlyList<(int Address, byte[] Bytes)> blocks, int entry) = Retrocore.Media.Trs80.SystemTape.Read(File.ReadAllBytes(tape));
        (name, entry).Should().Be(("SPACEG", load + 1));
        byte[] program = [1, 0xC3, (byte)(load + 1), (byte)((load + 1) >> 8)];
        blocks.Should().ContainSingle();
        (blocks[0].Address, blocks[0].Bytes).Should().BeEquivalentTo((load, program));
        File.ReadAllText(Path.Join(_folder, "obj", "tape", "memory.cfg")).Should().NotContain("ZP:", "the Z80 has no zero page");
    }

    /// <summary>
    ///  A <c>level2</c> target puts its BASIC sources on its tape after the program, the entry first, each as CSAVE
    ///  writes Level II BASIC under its file's first letter; the note gives the MEMORY SIZE that keeps BASIC under the
    ///  program, and on the Model III the restart BREAK makes. A BASIC source needs a BASIC entry, a letter of its own
    ///  and the tape, and the program must load above the BASIC programs.
    /// </summary>
    [TestMethod]
    public void Level2TakesBasicSourcesOnItsTape()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "stars", "cpu": "z80", "entry": "menu.bas",
              "sources": ["main.s", { "path": "*.bas", "kind": "basic" }],
              "targets": {
                "m1": { "machine": "trs80-model1-level2", "environment": "level2", "memoryMap": { "load": "$7000" } },
                "m3": { "machine": "trs80-model3", "environment": "level2", "memoryMap": { "load": "$7000" } } } }
            """);

        Write("main.s", "START:\n    RET\n");
        Write("menu.bas", "X=USR(0)\n");
        Write("a-tool.bas", "10 PRINT \"TOOLS\"\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("m1"));
        build.Media.Note.Should().Be("MEMORY SIZE 28671, SYSTEM, then STARS at the *? prompt, then BREAK and CLOAD\"M\" and RUN");
        byte[] tape = File.ReadAllBytes(Path.Join(_folder, "artifacts", "m1", "stars.cas"));
        byte[] system = Retrocore.Media.Trs80.SystemTape.Write("STARS", 0x7000, [0xC9], 0x7000);
        tape[..system.Length].Should().Equal(system);
        Basic.BasicProgram menu = Basic.BasicTape.Read(tape.AsSpan(system.Length), out char name);
        name.Should().Be('M');
        menu.ToText().Should().Contain("10 X=USR(0)");
        Basic.BasicTape.Read(tape.AsSpan(system.Length + Basic.BasicTape.Write(menu, 'M').Length), out name).ToText().Should().Contain("TOOLS");
        name.Should().Be('A');

        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("m3")).Media.Note.Should().Be(
            "MEMORY SIZE 28671, SYSTEM, then STARS at the *? prompt, then BREAK, which restarts the Model III: Cass? and MEMORY SIZE 28671 again, and CLOAD\"M\" and RUN");

        string Fails(string json)
        {
            Write("retrocore.json", json);
            Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
            return build.Should().Throw<ProjectException>().Which.Message;
        }

        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "z80", "entry": "START", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "trs80-model1-level2", "environment": "level2", "memoryMap": { "load": "$7000" } } } }
            """).Should().EndWith("with basic sources, the project's 'entry' must be one of them, which a launch CLOADs and RUNs.");

        Write("more.bas", "10 END\n");
        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "z80", "entry": "menu.bas", "sources": ["main.s", { "path": "m*.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "trs80-model1-level2", "environment": "level2", "memoryMap": { "load": "$7000" } } } }
            """).Should().EndWith($"two basic sources are named M on the tape, one of them {Path.Join(_folder, "more.bas")}; CLOAD names them by their first letter.");

        Write("1st.bas", "10 END\n");
        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "z80", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }, { "path": "1st.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "trs80-model1-level2", "environment": "level2", "memoryMap": { "load": "$7000" } } } }
            """).Should().EndWith($"the basic source {Path.Join(_folder, "1st.bas")} does not start with a letter, which CLOAD names it by.");

        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "z80", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "trs80-model1-level2", "environment": "level2", "image": false } } }
            """).Should().EndWith("its basic sources go on its tape, which \"image\": false leaves out.");

        // The map's own load address, $4400 on the Model III, leaves BASIC less than its ROM takes.
        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "z80", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "trs80-model3", "environment": "level2" } } }
            """).Should().EndWith(
                "the program loads at $4400, but MEMORY SIZE below it leaves BASIC less than the $4514 it needs; give the target's memoryMap a load of $4517 or above, with room for BASIC's program and variables under it.");

        // A program at $4600 leaves too little room for a BASIC program of more than 482 bytes, from $43E9, and 53
        // bytes of strings and stack.
        Write("menu.bas", string.Concat(Enumerable.Repeat("REM A REMARK THAT MAKES THE PROGRAM LONG ENOUGH\n", 20)));
        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "z80", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "trs80-model3", "environment": "level2", "memoryMap": { "load": "$4600" } } } }
            """).Should().Match("*the program loads at $4600, but BASIC keeps M from $43E9 to $4*, and its strings and stack 53 bytes below the program; give the target's memoryMap a load of $4* or above, with room for BASIC's variables.");
    }

    /// <summary>
    ///  A <c>colorbasic</c> target with BASIC sources writes its tape as the entry, crunched as CSAVE writes it, then
    ///  the program, then the other BASIC sources, each under its file's name up to its first dot, in capitals, cut to
    ///  eight; a <c>diskbasic</c> one writes each as <c>&lt;NAME&gt;.BAS</c> in SAVE's crunched form, beside the program.
    ///  The notes say what a launch types. A BASIC source needs a BASIC entry, a name with a letter that no other file
    ///  there has, and the image, and the program must load 256 bytes above the BASIC programs' end, for their variables.
    /// </summary>
    [TestMethod]
    public void ColorComputerTakesBasicSources()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "stars", "cpu": "6809", "entry": "menu.bas",
              "sources": ["main.s", { "path": "*.bas", "kind": "basic" }],
              "targets": {
                "tape": { "machine": "coco2", "environment": "colorbasic", "memoryMap": { "load": "$3000" } },
                "disk": { "machine": "coco3", "environment": "diskbasic", "memoryMap": { "load": "$3000" } } } }
            """);

        Write("main.s", "START:\n    rts\n");
        Write("menu.bas", "CLOADM\"STARS\":EXEC\n");
        Write("tool-kit.bas", "10 PRINT \"TOOLS\"\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("tape"));
        build.Media.Note.Should().Be("CLOAD\"MENU\", then RUN, which loads STARS with CLOADM");
        build.Entry.Should().Be(0x3000);
        var files = Retrocore.Media.Trs80.CocoTape.ReadFiles(File.ReadAllBytes(Path.Join(_folder, "artifacts", "tape", "stars.cas")));
        files.Select(file => (file.Name, file.Type)).Should().Equal(
            ("MENU", (byte)0),
            ("STARS", (byte)2),
            ("TOOLKIT", (byte)0));

        Basic.BasicProgram.FromImage(Basic.BasicDialect.ColorBasicWith(extended: true, disk: 0), files[0].Bytes).ToText().Should().Contain("10 CLOADM\"STARS\":EXEC");
        files[1].Bytes.Should().Equal(0x39);

        build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("disk"));
        build.Media.Note.Should().Be("RUN\"MENU\" from drive 0, which loads STARS with LOADM");
        var disk = Retrocore.Media.Trs80.RsDosDisk.Read(File.ReadAllBytes(Path.Join(_folder, "artifacts", "disk", "stars.dsk")));
        disk.Select(file => (file.Name, file.Extension, file.Type, file.Ascii)).Should().Equal(
            ("STARS", "BIN", (byte)2, false),
            ("MENU", "BAS", (byte)0, false),
            ("TOOLKIT", "BAS", (byte)0, false));

        disk[1].Bytes[0].Should().Be(0xFF);
        ((disk[1].Bytes[1] << 8) | disk[1].Bytes[2]).Should().Be(disk[1].Bytes.Length - 3);
        Basic.BasicProgram.FromImage(Basic.BasicDialect.SuperExtendedColorBasicWith(11), disk[2].Bytes[3..]).ToText().Should().Contain("10 PRINT \"TOOLS\"");

        string Fails(string environment, string json)
        {
            Write("retrocore.json", json.Replace("ENV", environment, StringComparison.Ordinal));
            Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
            return build.Should().Throw<ProjectException>().Which.Message;
        }

        (string Environment, string Where, string Verb)[] cases = [("colorbasic", "tape", "CLOADs and RUNs"), ("diskbasic", "disk", "RUNs")];
        foreach ((string environment, string where, string verb) in cases)
        {
            Fails(environment, """
                { "sdk": "1", "name": "stars", "cpu": "6809", "entry": "START", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
                  "targets": { "t": { "machine": "coco2", "environment": "ENV", "memoryMap": { "load": "$3000" } } } }
                """).Should().EndWith($"with basic sources, the project's 'entry' must be one of them, which a launch {verb}.");

            Fails(environment, """
                { "sdk": "1", "name": "stars", "cpu": "6809", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
                  "targets": { "t": { "machine": "coco2", "environment": "ENV", "image": false } } }
                """).Should().EndWith($"its basic sources go on its {where}, which \"image\": false leaves out.");

            Write("menu.v2.bas", "10 END\n");
            Fails(environment, """
                { "sdk": "1", "name": "stars", "cpu": "6809", "entry": "menu.bas", "sources": ["main.s", { "path": "menu*.bas", "kind": "basic" }],
                  "targets": { "t": { "machine": "coco2", "environment": "ENV", "memoryMap": { "load": "$3000" } } } }
                """).Should().EndWith($"two basic sources are named MENU on the {where}, one of them {Path.Join(_folder, "menu.v2.bas")}.");

            File.Delete(Path.Join(_folder, "menu.v2.bas"));

            Write("1.bas", "10 END\n");
            Fails(environment, """
                { "sdk": "1", "name": "stars", "cpu": "6809", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }, { "path": "1.bas", "kind": "basic" }],
                  "targets": { "t": { "machine": "coco2", "environment": "ENV", "memoryMap": { "load": "$3000" } } } }
                """).Should().EndWith($"the basic source {Path.Join(_folder, "1.bas")} has no letter in its name before its first dot, which its program on the {where} is named by.");

            // The map's own load address, $1F00 or $2700, leaves any BASIC program's variables less than 256 bytes.
            Fails(environment, """
                { "sdk": "1", "name": "stars", "cpu": "6809", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
                  "targets": { "t": { "machine": "coco2", "environment": "ENV" } } }
                """).Should().Match("*the program loads at $*, but BASIC keeps MENU from $*01 to $*, and its variables from there up; give the target's memoryMap a load of $* or above, which leaves them 256 bytes.");

            // Exactly 256 bytes above the program's end builds; one fewer does not.
            int basicStart = environment == "colorbasic" ? 0x1E01 : 0x2601;
            Basic.BasicDialect dialect = Basic.BasicDialect.ColorBasicWith(extended: true, disk: environment == "colorbasic" ? 0 : 11);
            int least = basicStart + (Basic.BasicProgram.Parse("CLOADM\"STARS\":EXEC\n", dialect).Program?.ToImage().Length ?? 0) + 256;
            string Target(int load) => $$"""
                { "sdk": "1", "name": "stars", "cpu": "6809", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
                  "targets": { "t": { "machine": "coco2", "environment": "{{environment}}", "memoryMap": { "load": "${{load:X4}}" } } } }
                """;

            Fails(environment, Target(least - 1)).Should().Contain($"give the target's memoryMap a load of ${least:X4} or above");
            Write("retrocore.json", Target(least));
            ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t")).Entry.Should().Be(least);
        }

        Write("stars.bas", "10 END\n");
        Fails("colorbasic", """
            { "sdk": "1", "name": "stars", "cpu": "6809", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }, { "path": "stars.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "coco2", "environment": "ENV", "memoryMap": { "load": "$3000" } } } }
            """).Should().EndWith($"the basic source {Path.Join(_folder, "stars.bas")} is named STARS on the tape, as the program is; rename its file.");
    }

    /// <summary>
    ///  A <c>dfs</c> target with BASIC sources puts each on its disk and tape as <c>$.&lt;NAME&gt;</c>, tokenized as
    ///  SAVE writes it, loading at PAGE and running at BASIC's start as SAVE records them, and its <c>!BOOT</c> CHAINs
    ///  the entry. A BASIC source needs a BASIC entry, a name no other file there has, and the image, and the program
    ///  must load 256 bytes above the BASIC programs' end, for their variables.
    /// </summary>
    [TestMethod]
    public void DfsTakesBasicSources()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "menu.bas",
              "sources": ["main.s", { "path": "*.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "bbcb", "environment": "dfs", "memoryMap": { "load": "$3000" } } } }
            """);

        Write("main.s", "START:\n    rts\n");
        Write("menu.bas", "*LOAD STARS\nCALL &3000\n");
        Write("tool-kit.bas", "10 PRINT \"TOOLS\"\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
        build.Media.Note.Should().Be("SHIFT-BREAK boots the disk, and !BOOT CHAINs MENU, which loads STARS with *LOAD");
        AcornDfsDisk disk = AcornDfsDisk.Read(File.ReadAllBytes(Path.Join(_folder, "artifacts", "t", "stars.ssd")));
        AcornDfsFile menu = disk.Find('$', "MENU")?.File ?? throw new AssertFailedException("MENU is not on the disk.");
        (menu.LoadAddress, menu.ExecutionAddress).Should().Be((0xFFFF1900u, 0xFFFF8023u));
        menu.Data[0].Should().Be(0x0D);
        menu.Data[^1].Should().Be(0xFF);
        Basic.BasicProgram.FromImage(Basic.BasicDialect.BbcBasic, menu.Data).ToText().Should().Contain("CALL &3000");
        disk.Find('$', "TOOL-KI").Should().NotBeNull();
        DfsEnvironment.BasicName("a|b.bas").Should().Be("AB", "the DFS reads | in a command as GSREAD's escape");
        System.Text.Encoding.ASCII.GetString(disk.Find('$', AcornDfsDisk.BootFileName)?.File.Data ?? []).Should().Be("CHAIN \"MENU\"\r");

        string Fails(string json)
        {
            Write("retrocore.json", json);
            Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
            return build.Should().Throw<ProjectException>().Which.Message;
        }

        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "START", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "bbcb", "environment": "dfs", "memoryMap": { "load": "$3000" } } } }
            """).Should().EndWith("with basic sources, the project's 'entry' must be one of them, which the disk's !BOOT CHAINs.");

        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "bbcb", "environment": "dfs", "image": false } } }
            """).Should().EndWith("its basic sources go on its disk and tape, which \"image\": false leaves out.");

        Write("long.bas", $"10 PRINT \"{new string('*', 260)}\"\n");
        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "long.bas", "sources": ["main.s", { "path": "long.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "bbcb", "environment": "dfs", "memoryMap": { "load": "$3000" } } } }
            """).Should().Match($"*{Path.Join(_folder, "long.bas")} cannot go on the disk as BBC BASIC saves it: Line 10 is * bytes; a line holds at most 255.");

        File.Delete(Path.Join(_folder, "long.bas"));

        Write("stars.bas", "10 END\n");
        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }, { "path": "stars.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "bbcb", "environment": "dfs", "memoryMap": { "load": "$3000" } } } }
            """).Should().EndWith($"the basic source {Path.Join(_folder, "stars.bas")} is named $.STARS on the disk, as another file there is; rename its file.");

        // The map's own load address, PAGE, leaves no room; 256 bytes above the program's end builds, one fewer not.
        Fails("""
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "bbcb", "environment": "dfs" } } }
            """).Should().Match("*the program loads at &1900, but BASIC keeps MENU from PAGE, &1900, to &*, and its variables from there up; give the target's memoryMap a load of &* or above, which leaves them 256 bytes.");

        int least = 0x1900 + menu.Data.Length + 256;
        string Target(int load) => $$"""
            { "sdk": "1", "name": "stars", "cpu": "6502", "entry": "menu.bas", "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "bbcb", "environment": "dfs", "memoryMap": { "load": "${{load:X4}}" } } } }
            """;

        Fails(Target(least - 1)).Should().Contain($"give the target's memoryMap a load of &{least:X4} or above");
        Write("retrocore.json", Target(least));
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t")).Entry.Should().Be(least);
    }

    /// <summary>
    ///  A <c>level2</c> map has no zero page, as the Z80 has none, so a program's sections are checked from
    ///  <c>$0000</c>: one placed over the ROM's RAM fails naming it, and a program too big for 16K says how far over it
    ///  is. A program with no bytes has no tape, and a target cannot give files, as the tape holds the program and
    ///  its basic sources alone.
    /// </summary>
    [TestMethod]
    public void Level2MapsAndRefusals()
    {
        string Fails(string target, string source)
        {
            Write("retrocore.json", $$"""
                { "sdk": "1", "name": "game", "cpu": "z80", "sources": ["main.s"],
                  "targets": { "tape": { "machine": "trs80-model1-level2", "environment": "level2"{{target}} } } }
                """);

            Write("main.s", source);
            Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("tape"));
            return build.Should().Throw<ProjectException>().Which.Message;
        }

        Fails(""", "memoryMap": { "load": "$4000", "free": [{ "start": "$4000", "end": "$40FF" }] }""", "    RET\n    .res $200\n").Should().Contain(
            "section CODE ($4000-$4200) overlaps Level II's RAM:");

        Fails(""", "options": { "ramKilobytes": 16, "expansionInterface": false }""", ".res $4000\n").Should().Contain(
            "overlaps addresses with no RAM, as the machine has 16K from $4000 ($8000-$FFFF)").And.Contain("so it is 768 bytes over.");

        Fails(""", "memoryMap": { "zeroPage": ["$80"] }""", "RET\n").Should().EndWith(
            "target tape: its CPU has no zero page, so its 'memoryMap' cannot give 'zeroPage'.");

        Fails("", "").Should().EndWith("target tape: the sources emit no bytes.");
        Write("data.bin", "1");
        Fails(""", "files": ["data.bin"]""", "RET\n").Should().EndWith(
            "the 'level2' environment puts only its program and basic sources on its tape, so it takes no 'files'.");
    }

    /// <summary>
    ///  A <c>colorbasic</c> target links at <c>$1F00</c>, above Extended BASIC's graphics pages and BASIC's empty
    ///  program, and writes its cassette: one machine-language file under the project's name cut to eight, which EXEC
    ///  starts at the entry. Its map has no zero page, as the 6809's direct page is not one, so a section is checked from
    ///  <c>$0000</c>, and a program too big for 16K says how far over it is.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    [TestMethod]
    [DataRow("coco1")]
    [DataRow("coco3")]
    public void ColorbasicWritesItsTape(string machine)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "space-adventure", "cpu": "6809", "sources": ["main.s"], "entry": "START",
              "targets": { "tape": { "machine": "{{machine}}", "environment": "colorbasic" },
                           "big": { "machine": "coco1", "environment": "colorbasic", "options": { "ramKilobytes": 16 } } } }
            """);

        Write("main.s", "DATA:\n    .byte 1\nSTART:\n    rts\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("tape"));
        string tape = Path.Join(_folder, "artifacts", "tape", "space-adventure.cas");
        build.Media.Should().Be(new TargetMedia(
            File: null, FileKind: null, tape, "Color Computer tape (CAS)", "CLOADM\"SPACEADV\", then EXEC once it has loaded"));

        (string name, int address, byte[] bytes, int entry) = Retrocore.Media.Trs80.CocoTape.Read(File.ReadAllBytes(tape));
        (name, address, entry).Should().Be(("SPACEADV", 0x1F00, 0x1F01));
        bytes.Should().Equal(1, 0x39);
        File.ReadAllText(Path.Join(_folder, "obj", "tape", "memory.cfg")).Should().NotContain("ZP:", "the 6809 has no zero page");

        Write("main.s", "START:\n    rts\n    .res $2000\n");
        Action big = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("big"));
        big.Should().Throw<ProjectException>().Which.Message.Should().Contain(
            "overlaps BASIC's 200 bytes of string space at the top of RAM").And.Contain("so it is 257 bytes over.");
    }

    /// <summary>
    ///  A <c>diskbasic</c> target links at <c>$2700</c>, above Disk BASIC's workspace, the graphics pages it moves up and
    ///  BASIC's empty program, and writes its RS-DOS disk: the program as <c>&lt;NAME&gt;.BIN</c> in LOADM's format, and
    ///  its files as binary data files; a file needs a name the SDK puts on a disk, once, some bytes and no address.
    /// </summary>
    [TestMethod]
    public void DiskbasicWritesItsDisk()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "space-adventure", "cpu": "6809", "sources": ["main.s"], "entry": "START",
              "targets": { "disk": { "machine": "coco2", "environment": "diskbasic",
                                     "files": [{ "path": "data.bin", "name": "GAME.DAT" }, "notes"] },
                           "bad": { "machine": "coco2", "environment": "diskbasic", "files": [{ "path": "data.bin", "name": "GAME.DATA" }] },
                           "clash": { "machine": "coco2", "environment": "diskbasic", "files": [{ "path": "data.bin", "name": "SPACEADV.BIN" }] },
                           "address": { "machine": "coco2", "environment": "diskbasic", "files": [{ "path": "data.bin", "address": "$4000" }] },
                           "empty": { "machine": "coco2", "environment": "diskbasic", "files": ["empty.dat"] } } }
            """);

        Write("data.bin", "XYZ");
        Write("notes", "N");
        Write("main.s", "DATA:\n    .byte 1\nSTART:\n    rts\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("disk"));
        string disk = Path.Join(_folder, "artifacts", "disk", "space-adventure.dsk");
        build.Media.Should().Be(new TargetMedia(
            File: null, FileKind: null, disk, "RS-DOS disk (JVC)", "LOADM\"SPACEADV\" from drive 0, then EXEC"));

        IReadOnlyList<(string Name, string Extension, byte Type, bool Ascii, byte[] Bytes)> files = Retrocore.Media.Trs80.RsDosDisk.Read(File.ReadAllBytes(disk));
        files.Select(file => (file.Name, file.Extension, file.Type)).Should().Equal(("SPACEADV", "BIN", (byte)2), ("GAME", "DAT", (byte)1), ("NOTES", "", (byte)1));
        files[0].Bytes.Should().Equal(0, 0, 2, 0x27, 0x00, 1, 0x39, 0xFF, 0, 0, 0x27, 0x01);
        files[1].Bytes.Should().Equal("XYZ"u8.ToArray());

        string Fails(string name)
        {
            Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target(name));
            return build.Should().Throw<ProjectException>().Which.Message;
        }

        Write("empty.dat", "");
        Fails("clash").Should().EndWith("target clash: two files on the disk are named SPACEADV.BIN.");
        Fails("address").Should().EndWith("target address: DATA.BIN goes on the disk as a data file, which keeps no load address, so it cannot give 'address'.");
        Fails("empty").Should().EndWith("target empty: EMPTY.DAT is empty, and a file on the disk holds at least a byte.");
        Action bad = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("bad"));
        bad.Should().Throw<ProjectException>().Which.Message.Should().EndWith(
            "'GAME.DATA' is not a name the SDK puts on an RS-DOS disk, 1 to 8 capital letters and digits from a letter, then an extension of up to 3, also from a letter; give its file a 'name'.");
    }

    /// <summary>
    ///  A <c>cpm</c> target links at <c>$0100</c>, where the CCP loads a command, and writes its <c>.COM</c> file; with
    ///  the Kaypro II's CP/M disk found by its hash, it writes that disk with the program and its files added, and
    ///  without it, the command alone with a note naming the disk. A program starts at its entry or with a JP to it,
    ///  its name is not a CCP command's; the Model 4's, the Altair's and the IMSAI's go on their own CP/M disks, and
    ///  the Model 4P does not build yet.
    /// </summary>
    [TestMethod]
    public void CpmWritesItsCommandAndDisk()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "space-adventure", "cpu": "z80", "sources": ["main.s"], "entry": "START",
              "targets": { "cpm": { "machine": "kaypro2", "environment": "cpm", "files": [{ "path": "data.bin", "name": "GAME.DAT" }] },
                           "model4": { "machine": "trs80-model4", "environment": "cpm", "files": [{ "path": "data.bin", "name": "GAME.DAT" }] },
                           "model4p": { "machine": "trs80-model4p", "environment": "cpm" } } }
            """);

        Write("data.bin", "XYZ");
        Write("main.s", "    JP START\nDATA:\n    .byte 1\nSTART:\n    RET\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("cpm"));
        string output = Path.Join(_folder, "artifacts", "cpm");
        File.ReadAllBytes(Path.Join(output, "space-adventure.com")).Should().Equal(0xC3, 0x04, 0x01, 1, 0xC9);
        if (build.Media.Image is { } image)
        {
            // The Kaypro II's CP/M disk was found.
            byte[] disk = File.ReadAllBytes(image);
            CpmDisk.Read(disk, CpmGeometry.KayproII, "SPACEADV", "COM")[..5].Should().Equal(0xC3, 0x04, 0x01, 1, 0xC9);
            CpmDisk.Read(disk, CpmGeometry.KayproII, "GAME", "DAT")[..3].Should().Equal("XYZ"u8.ToArray());
            CpmDisk.Read(disk, CpmGeometry.KayproII, "PIP", "COM").Should().NotBeEmpty("the system disk's own files stay");
        }
        else
        {
            (build.Media.Missing ?? "").Should().StartWith("the Kaypro II's CP/M 2.2 system disk, for a Kaypro II cpm target's disk,");
        }

        Write("main.s", "DATA:\n    .byte 1\nSTART:\n    RET\n");
        Action late = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("cpm"));
        late.Should().Throw<ProjectException>().WithMessage(
            "*the CCP starts a command at its first byte, $0100, but the entry is $0101; start the program at its entry, or with JP to it.");

        Action model4p = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("model4p"));
        model4p.Should().Throw<ProjectException>().WithMessage("*the 'cpm' environment builds only for the Kaypro II, the Model 4, the Altair, the IMSAI and the Apple II Plus and IIe with the SoftCard yet*");

        // The Model 4's program goes on Montezuma Micro's CP/M disk, written as DMK, and the Altair's on CP/M 2.2b's.
        Write("main.s", "    .byte $C3\n    .word START\nDATA:\n    .byte 1\nSTART:\n    .byte $C9\n");
        TargetBuild onModel4 = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("model4"));
        if (onModel4.Media.Image is { } model4Image)
        {
            byte[] records = CpmSectorOrder.Model4(DmkFormat.Read(File.ReadAllBytes(model4Image)));
            CpmDisk.Read(records, CpmGeometry.Model4, "SPACEADV", "COM")[..5].Should().Equal(0xC3, 0x04, 0x01, 1, 0xC9);
            CpmDisk.Read(records, CpmGeometry.Model4, "GAME", "DAT")[..3].Should().Equal("XYZ"u8.ToArray());
            CpmDisk.Read(records, CpmGeometry.Model4, "PIP", "COM").Should().NotBeEmpty("the system disk's own files stay");
        }
        else
        {
            (onModel4.Media.Missing ?? "").Should().StartWith("the TRS-80 Model 4's CP/M 2.2 system disk (Montezuma Micro, BIOS 2.32),");
        }

        Write("retrocore.json", """
            { "sdk": "1", "name": "space-adventure", "cpu": "8080", "sources": ["main.s"], "entry": "START",
              "targets": { "altair": { "machine": "altair", "environment": "cpm" }, "imsai": { "machine": "imsai", "environment": "cpm" } } }
            """);

        TargetBuild onAltair = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("altair"));
        if (onAltair.Media.Image is { } altairImage)
        {
            byte[] records = CpmSectorOrder.Altair(File.ReadAllBytes(altairImage));
            CpmDisk.Read(records, CpmGeometry.Altair, "SPACEADV", "COM")[..5].Should().Equal(0xC3, 0x04, 0x01, 1, 0xC9);
            CpmDisk.Read(records, CpmGeometry.Altair, "PIP", "COM").Should().NotBeEmpty("the system disk's own files stay");
        }
        else
        {
            (onAltair.Media.Missing ?? "").Should().StartWith("the Altair 8800's CP/M 2.2b disk (56K, version 2.3),");
        }

        TargetBuild onImsai = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("imsai"));
        if (onImsai.Media.Image is { } imsaiImage)
        {
            byte[] records = CpmSectorOrder.Ibm3740(File.ReadAllBytes(imsaiImage));
            CpmDisk.Read(records, CpmGeometry.Ibm3740, "SPACEADV", "COM")[..5].Should().Equal(0xC3, 0x04, 0x01, 1, 0xC9);
            CpmDisk.Read(records, CpmGeometry.Ibm3740, "PIP", "COM").Should().NotBeEmpty("the system disk's own files stay");
        }
        else
        {
            (onImsai.Media.Missing ?? "").Should().StartWith("the IMSAI 8080's CP/M 2.2 disk (54K),");
        }

        Write("main.s", "START:\n    RET\n");
        Write("retrocore.json", """
            { "sdk": "1", "name": "dir", "cpu": "z80", "sources": ["main.s"], "targets": { "cpm": { "machine": "kaypro2", "environment": "cpm" } } }
            """);

        Action builtIn = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("cpm"));
        builtIn.Should().Throw<ProjectException>().WithMessage(
            "*its program would be DIR.COM, which the CCP's own DIR command stands in for when its name is typed; give the project another 'name'.");
    }

    /// <summary>
    ///  A <c>trsdos</c> target links at its map's load address, <c>$5200</c> under LDOS on the Model III, and writes
    ///  its <c>/CMD</c> load module, which starts at its entry wherever that is; with the DOS's disk found by its hash,
    ///  it writes that disk, as DMK, with the program and its files added, and without it, the module alone with a note
    ///  naming the disk; the Model 4's links at <c>$3000</c> onto its own DOS's disk. A file on the disk keeps no load
    ///  address, the program's name is not a DOS library command's, and only the Model III, 4 and 4P build yet.
    /// </summary>
    [TestMethod]
    public void TrsdosWritesItsCommandAndDisk()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "space-adventure", "cpu": "z80", "sources": ["main.s"], "entry": "START",
              "targets": { "dos": { "machine": "trs80-model3", "environment": "trsdos", "files": [{ "path": "data.bin", "name": "GAME/DAT" }] },
                           "model4": { "machine": "trs80-model4", "environment": "trsdos" },
                           "model1": { "machine": "trs80-model1-level2", "environment": "trsdos" },
                           "address": { "machine": "trs80-model3", "environment": "trsdos", "files": [{ "path": "data.bin", "address": "$6000" }] },
                           "badname": { "machine": "trs80-model3", "environment": "trsdos", "files": [{ "path": "data.bin", "name": "GAME-DATA/BIN" }] } } }
            """);

        Write("data.bin", "XYZ");
        Write("main.s", "DATA:\n    .byte 1\nSTART:\n    RET\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        string output = Path.Join(_folder, "artifacts", "dos");
        byte[] module = File.ReadAllBytes(Path.Join(output, "space-adventure.cmd"));
        (List<(int Address, byte[] Bytes)> blocks, int entry) = LoadModule.Read(module);
        blocks.Should().ContainSingle().Which.Should().BeEquivalentTo((0x5200, new byte[] { 1, 0xC9 }));
        entry.Should().Be(0x5201, "the DOS starts a load module at its entry, past its first byte");
        module[..10].Should().Equal([LoadModule.NameRecord, 8, .. "SPACEADV"u8]);
        if (build.Media.Image is { } image)
        {
            // LDOS 5.1.3's disk was found.
            FloppyDisk disk = DmkFormat.Read(File.ReadAllBytes(image));
            LdosDisk.Read(disk, "SPACEADV", "CMD").Should().Equal(module);
            LdosDisk.Read(disk, "GAME", "DAT").Should().Equal("XYZ"u8.ToArray());
            LdosDisk.Files(disk).Should().Contain("SYS0/SYS", "the DOS's own files stay");
        }
        else
        {
            (build.Media.Missing ?? "").Should().StartWith("LDOS 5.1.3's disk for the Model III (SMAL-LDOS), for a Model III trsdos target's disk,");
        }

        // A file's address and a name the SDK does not write are refused, with the DOS's disk found or not.
        Action address = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("address"));
        address.Should().Throw<ProjectException>().WithMessage("*DATA.BIN goes on the DOS's disk as a file, which keeps no load address, so it cannot give 'address'.");
        Action badName = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("badname"));
        badName.Should().Throw<ProjectException>().WithMessage(
            "*'GAME-DATA/BIN' is not a name the SDK puts on a DOS disk, 1 to 8 capital letters and digits from a letter, then an extension of up to 3, also from a letter; give its file a 'name'.");

        // The Model 4's program links at $3000, TRSDOS 6's user memory, onto its DOS's disk where one is found.
        TargetBuild model4 = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("model4"));
        LoadModule.Read(File.ReadAllBytes(Path.Join(_folder, "artifacts", "model4", "space-adventure.cmd"))).Entry.Should().Be(0x3001);
        if (model4.Media.Image is { } model4Image)
        {
            FloppyDisk disk = DmkFormat.Read(File.ReadAllBytes(model4Image));
            LdosDisk.Read(disk, "SPACEADV", "CMD").Should().Equal(File.ReadAllBytes(Path.Join(_folder, "artifacts", "model4", "space-adventure.cmd")));
            LdosDisk.Files(disk).Should().Contain("SYS0/SYS", "the DOS's own files stay");
        }
        else
        {
            (model4.Media.Missing ?? "").Should().StartWith("TRSDOS 6.0's disk for the Model 4, as a DMK image,").And.Contain("or instead, TRSDOS 6.0's disk for the Model 4, as an IMD image");
        }

        Action model1 = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("model1"));
        model1.Should().Throw<ProjectException>().WithMessage("*the 'trsdos' environment builds only for the Model III, the Model 4 and the 4P yet*");

        Write("retrocore.json", """
            { "sdk": "1", "name": "dir", "cpu": "z80", "sources": ["main.s"], "targets": { "dos": { "machine": "trs80-model4", "environment": "trsdos" } } }
            """);

        Action library = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        library.Should().Throw<ProjectException>().WithMessage(
            "*its program would be DIR/CMD, which the DOS's own DIR command stands in for when its name is typed; give the project another 'name'.");
    }

    /// <summary>
    ///  An <c>msdos</c> target writes its <c>.COM</c> program, its bytes from <c>$0100</c>, which starts at its entry or
    ///  with a <c>JMP</c> to it; with the DOS's disk found by its hash, it writes a disk with the DOS, the program, its
    ///  files and an <c>AUTOEXEC.BAT</c> that runs it, and without it, the program alone with a note naming the disk.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="title">What the note calls the DOS's disk.</param>
    [TestMethod]
    [DataRow("ibmpc", "PC DOS 2.10's first disk, for an IBM PC, PC XT or PCjr msdos target's disk,")]
    [DataRow("ibmpcxt", "PC DOS 2.10's first disk, for an IBM PC, PC XT or PCjr msdos target's disk,")]
    [DataRow("ibmpcat", "PC DOS 3.30's first disk, for a PC AT or 286 clone msdos target's disk,")]
    [DataRow("clone286", "PC DOS 3.30's first disk, for a PC AT or 286 clone msdos target's disk,")]
    [DataRow("pcjr", "PC DOS 2.10's first disk, for an IBM PC, PC XT or PCjr msdos target's disk,")]
    [DataRow("tandy1000", "MS-DOS 3.20's first disk for the Tandy 1000, version 03.20.00, for a Tandy 1000")]
    public void MsdosWritesItsProgramAndDisk(string machine, string title)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "space-adventure", "cpu": "8088", "sources": ["main.s"], "entry": "Start",
              "targets": { "dos": { "machine": "{{machine}}", "environment": "msdos", "files": [{ "path": "data.bin", "name": "TIME.DAT" }] },
                           "again": { "machine": "{{machine}}", "environment": "msdos", "files": [{ "path": "data.bin", "name": "TIME.DAT" }] } } }
            """);

        Write("data.bin", "XYZ");
        Write("main.s", ".section STARTUP\n    jmps Start\n.section CODE\n    .byte 1\nStart:\n    ret\n");
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        byte[] program = File.ReadAllBytes(Path.Join(_folder, "artifacts", "dos", "space-adventure.com"));
        program.Should().Equal(0xEB, 0x01, 0x01, 0xC3);
        (build.Map?.Segment).Should().BeNull("the DOS picks the segment");
        if (build.Media.Image is { } image)
        {
            byte[] bytes = File.ReadAllBytes(image);
            FatVolume disk = FatVolume.Read(bytes, FatMedium.Floppy) ?? throw new AssertFailedException();
            disk.List().Select(file => file.Name).Should()
                .BeEquivalentTo("IBMBIO.COM", "IBMDOS.COM", "COMMAND.COM", "SPACEADV.COM", "TIME.DAT", "AUTOEXEC.BAT");

            disk.Read("SPACEADV.COM").Should().Equal(program);
            disk.Read("TIME.DAT").Should().Equal("XYZ"u8.ToArray());
            disk.Read("AUTOEXEC.BAT").Should().Equal("SPACEADV\r\n"u8.ToArray());
            string again = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("again")).Media.Image ?? "";
            File.ReadAllBytes(again).Should().Equal(bytes, "the same sources make the same disk");
        }
        else
        {
            (build.Media.Missing ?? "").Should().StartWith(title);
        }
    }

    /// <summary>
    ///  An <c>msdos</c> target that the DOS could not start, or whose disk it could not make, fails the build.
    /// </summary>
    /// <param name="target">What the target gives beside its machine and environment.</param>
    /// <param name="source">The program.</param>
    /// <param name="name">The project's name.</param>
    /// <param name="problem">The end of the error.</param>
    [TestMethod]
    [DataRow("", "    .byte 1\nStart:\n    ret\n", "game", "the DOS starts a .COM program at its first byte, $0100, but its entry is $0101; put the entry first, or a JMP to it in STARTUP.")]
    [DataRow(", \"memoryMap\": { \"load\": \"$0200\" }", "Start:\n    ret\n", "game", "the DOS loads a .COM program at $0100, but the program starts at $0200; place it at $0100.")]
    [DataRow(", \"memoryMap\": { \"segment\": \"$1000\" }", "Start:\n    ret\n", "game", "the DOS picks its program's segment, so its 'memoryMap' cannot give 'segment'.")]
    [DataRow("", "Start:\n    ret\n", "type", "its program would be TYPE.COM, but TYPE is a name of the DOS's own; give the project another 'name'.")]
    [DataRow(", \"files\": [{ \"path\": \"main.s\", \"address\": \"$0200\" }]", "Start:\n    ret\n", "game", "MAIN.S goes on the DOS's disk as a file, which keeps no load address, so it cannot give 'address'.")]
    [DataRow(", \"files\": [{ \"path\": \"main.s\", \"name\": \"PRN.TXT\" }]", "Start:\n    ret\n", "game", "'PRN.TXT' is the name of a device of the DOS's, whatever its extension; give its file a 'name'.")]
    [DataRow(", \"files\": [{ \"path\": \"main.s\", \"name\": \"GAME.DATA\" }]", "Start:\n    ret\n", "game", "'GAME.DATA' is not a name the SDK puts on a DOS disk, 1 to 8 capital letters, digits, '_' and '-', then an extension of up to 3; give its file a 'name'.")]
    [DataRow(", \"files\": [{ \"path\": \"main.s\", \"name\": \"GAME.COM\" }]", "Start:\n    ret\n", "game", "GAME.COM is on its DOS disk already; give its file another 'name'.")]
    public void MsdosRefusesWhatTheDosWould(string target, string source, string name, string problem)
    {
        Write("main.s", source);
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "{{name}}", "cpu": "8088", "sources": ["main.s"], "entry": "Start",
              "targets": { "dos": { "machine": "ibmpc", "environment": "msdos"{{target}} } } }
            """);

        Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("dos"));
        build.Should().Throw<ProjectException>().Which.Message.Should().EndWith(problem);
    }

    // A small ProDOS disk in ProDOS's order, as the build reads ProDOS 2.4.3's: its boot blocks, each filled with a
    // byte of its own, and PRODOS, whose contents stand in for ProDOS itself.
    private static byte[] ProDosDisk()
    {
        SosVolumeBuilder builder = new("PRODOS.2.4.3");
        byte[] boot = [.. Enumerable.Repeat((byte)0xB0, 512), .. Enumerable.Repeat((byte)0xB1, 512)];
        builder.BootFrom(boot);
        builder.Add("README", 0x04, 0, "R"u8);
        builder.Add("PRODOS", 0xFF, 0, "SYSTEM"u8);
        builder.Add("BITSY.BOOT", 0xFF, 0x2000, "B"u8);
        builder.Add("BASIC.SYSTEM", 0xFF, 0x2000, "BASIC"u8);
        return builder.Build(proDosOrder: true);
    }

    /// <summary>
    ///  <c>&lt;environment.inc&gt;</c> for <c>wozmon</c> refuses a target of another environment.
    /// </summary>
    [TestMethod]
    public void WozmonHeaderIsForWozmonTargets()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "hello", "cpu": "6502", "sources": ["hello.s"],
              "targets": { "bare": { "machine": "apple1", "environment": "bare" } } }
            """);

        Write("hello.s", ".include <environments/wozmon/environment.inc>\nrts");
        Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("bare"));
        build.Should().Throw<ProjectException>().WithMessage("*environment.inc for wozmon is for targets whose environment is wozmon.*");
    }

    /// <summary>
    ///  The TRS-80's <c>machine.inc</c> refuses a <c>cpm</c> target, whose Model 4 system pages the ROM it calls out;
    ///  the environment's own header, which names the same <c>RETURN</c>, is the one such a target includes.
    /// </summary>
    [TestMethod]
    public void Trs80HeaderIsNotForCpm()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "hello", "cpu": "z80", "sources": ["hello.s"],
              "targets": { "cpm": { "machine": "trs80-model4", "environment": "cpm" } } }
            """);

        Write("hello.s", ".include <machine.inc>\n.include <environment.inc>\n    RET\n");
        Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("cpm"));
        build.Should().Throw<ProjectException>().WithMessage("*machine.inc for the TRS-80 is not for cpm, which pages the ROM out.*");
    }

    private static byte[] Bytes(Apple1Machine machine, int address, int count) =>
        [.. Enumerable.Range(address, count).Select(at => machine.Bus.Peek((ushort)at))];

    private void Write(string path, string text)
    {
        string file = Path.Join(_folder, path);
        Directory.CreateDirectory(Path.GetDirectoryName(file) ?? _folder);
        File.WriteAllText(file, text);
    }
}
