// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Project;
using Retrocore.Hosting.Project;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  <c>retrocore build</c> assembles a project's <c>bare</c> targets for their CPUs and machines, with their defines
///  and platform folders, and writes the binary, debug information, map and build record.
/// </summary>
[TestClass]
public sealed class ProjectBuildTests
{
    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), "retrocore-build-" + Guid.NewGuid().ToString("N"));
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
    ///  A bare Apple II target assembles at the machine's load address, its defines over the project's choose code,
    ///  and its output lands in artifacts/&lt;target&gt;/ and obj/&lt;target&gt;/.
    /// </summary>
    [TestMethod]
    public void BareTargetWritesItsOutput()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "hello", "cpu": "6502", "sources": ["src/*.s"], "defines": { "COLUMNS": 40, "FAST": 1 },
              "entry": "START",
              "targets": { "apple2-bare": { "machine": "apple2-iiplus", "environment": "bare", "defines": { "COLUMNS": 80 } } } }
            """);

        Write("src/main.s", """
            DATA:
                .byte COLUMNS
            START:
            .if FAST
                lda #1
            .else
                lda #2
            .endif
                rts
            """);

        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("apple2-bare"));
        string output = Path.Join(_folder, "artifacts", "apple2-bare");
        build.Binary.Should().Be(Path.Join(output, "hello.bin"));
        File.ReadAllBytes(build.Binary).Should().Equal(80, 0xA9, 1, 0x60);
        build.Entry.Should().Be(0x6001);
        ProjectBuild.Image(build).Address.Should().Be(0x6000);

        File.ReadAllText(Path.Join(output, "hello.dbg")).Should().Contain("main.s");
        string map = File.ReadAllText(Path.Join(output, "hello.map"));
        map.Should().StartWith("; hello, target apple2-bare: apple2-iiplus, bare, 6502\nload $6000-$6003 (4 bytes)\nentry $6001\n");
        map.Should().Contain("\nsections\n  CODE             $6000-$6003      4\n");
        map.Should().Contain("START").And.Contain("$6001 label");

        JsonNode record = JsonNode.Parse(File.ReadAllText(Path.Join(_folder, "obj", "apple2-bare", "build.json")))
            ?? throw new AssertFailedException("No build record.");

        ((string?)record["cpu"]).Should().Be("6502");
        ((string?)record["sources"]?[0]).Should().Be(Path.Join(_folder, "src", "main.s"));
        ((long?)record["defines"]?["COLUMNS"]).Should().Be(80);
    }

    /// <summary>
    ///  Each machine's bare program loads where its launch loads a source by default.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="cpu">The project's CPU.</param>
    /// <param name="source">A source that emits one instruction.</param>
    /// <param name="address">Where it loads.</param>
    /// <param name="length">The instruction's bytes.</param>
    [TestMethod]
    [DataRow("pet4032", "6502", "rts", 0x0800)]
    [DataRow("apple1", "6502", "rts", 0x0300)]
    [DataRow("bbcb", "6502", "rts", 0x2000)]
    [DataRow("kaypro2", "z80", "ret", 0x0100)]
    [DataRow("altair", "8080", "ret", 0x0100)]
    [DataRow("imsai", "8080", "ret", 0x0100)]
    [DataRow("osi400-6502", "6502", "rts", 0x0200)]
    [DataRow("osi400-6800", "6800", "rts", 0x0200)]
    [DataRow("trs80-model3", "z80", "ret", 0x7000)]
    [DataRow("cx5m", "z80", "ret", 0xC000)]
    [DataRow("fsa1st", "r800", "mulub a,b", 0xC000, 2)]
    [DataRow("fsa1st", "z80", "ret", 0xC000)]
    [DataRow("coco2", "6809", "rts", 0x3000)]
    [DataRow("lisa", "68000", "nop", 0x2_0000, 2)]
    [DataRow("mac128k", "68000", "nop", 0x1_0000, 2)]
    [DataRow("mac512k", "68000", "nop", 0x1_0000, 2)]
    [DataRow("mac512ke", "68000", "nop", 0x1_0000, 2)]
    [DataRow("macplus", "68000", "nop", 0x1_0000, 2)]
    [DataRow("macse", "68000", "nop", 0x1_0000, 2)]
    [DataRow("macsefdhd", "68000", "nop", 0x1_0000, 2)]
    [DataRow("macclassic", "68000", "nop", 0x1_0000, 2)]
    [DataRow("atarist", "68000", "nop", 0x1_0000, 2)]
    [DataRow("megast", "68000", "nop", 0x1_0000, 2)]
    [DataRow("stacy", "68000", "nop", 0x1_0000, 2)]
    [DataRow("atariste", "68000", "nop", 0x1_0000, 2)]
    [DataRow("megaste", "68000", "nop", 0x1_0000, 2)]
    [DataRow("ti99-4a", "tms9900", "idle", 0x8300, 2)]
    [DataRow("ti99-4qi", "tms9900", "idle", 0x8300, 2)]
    [DataRow("ibmpc", "8088", "ret", 0x0100)]
    [DataRow("ibmpcxt", "8088", "ret", 0x0100)]
    [DataRow("ibmpcat", "8088", "ret", 0x0100)]
    [DataRow("clone286", "8088", "ret", 0x0100)]
    [DataRow("pcjr", "8088", "ret", 0x0100)]
    [DataRow("tandy1000", "8088", "ret", 0x0100)]
    [DataRow("tandy1000sx", "8088", "ret", 0x0100)]
    [DataRow("apple2gs", "w65c816", "rts", 0x2000)]
    [DataRow("apple2gs", "6502", "rts", 0x2000)]
    [DataRow("apple2gs-rom03", "w65c816", "xce", 0x2000)]
    public void BareProgramsLoadAtTheMachinesAddress(string machine, string cpu, string source, int address, int length = 1)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "one", "cpu": "{{cpu}}", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare" } } }
            """);

        Write("main.s", source);
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
        ProjectBuild.Image(build).Address.Should().Be(address);
        build.Entry.Should().Be(address);
        File.ReadAllBytes(build.Binary).Should().HaveCount(length);
    }

    /// <summary>
    ///  The build starts at the target's CPU: a 65C02 instruction fails a 6502 target and builds where the target
    ///  raises the CPU.
    /// </summary>
    [TestMethod]
    public void BuildStartsAtTheTargetsCpu()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6502", "sources": ["main.s"], "targets": {
                "iiplus": { "machine": "apple2-iiplus", "environment": "bare" },
                "iie": { "machine": "apple2-iie-enhanced", "environment": "bare" },
                "iie-cmos": { "machine": "apple2-iie-enhanced", "environment": "bare", "cpu": "65c02" } } }
            """);

        Write("main.s", "stz $00\nrts");
        RetrocoreProject project = RetrocoreProject.Load(_folder);
        Error(() => ProjectBuild.Build(project.Target("iiplus"))).Should().Contain("target iiplus:").And.Contain("main.s(1)");
        Error(() => ProjectBuild.Build(project.Target("iie"))).Should().Contain("target iie:");
        File.ReadAllBytes(ProjectBuild.Build(project.Target("iie-cmos")).Binary).Should().Equal(0x64, 0x00, 0x60);
    }

    /// <summary>
    ///  A Color Computer target whose CPU is raised to the 6309 builds its instructions, finds the 6809's header and
    ///  defines both CPUs; the 6809 target beside it refuses them.
    /// </summary>
    [TestMethod]
    public void ColorComputerTargetCanBeA6309s()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6809", "sources": ["main.s"], "targets": {
                "6809": { "machine": "coco2", "environment": "bare" },
                "6309": { "machine": "coco2", "environment": "bare", "cpu": "6309" } } }
            """);

        Write("main.s", ".include <cpu.inc>\n.if .defined(RC_CPU_6309) && .defined(RC_CPU_6809)\ntfm x+,y+\nldx TrapVector\n.endif\nrts");
        RetrocoreProject project = RetrocoreProject.Load(_folder);
        File.ReadAllBytes(ProjectBuild.Build(project.Target("6309")).Binary).Should().Equal(0x11, 0x38, 0x12, 0xBE, 0xFF, 0xF0, 0x39);
        File.ReadAllBytes(ProjectBuild.Build(project.Target("6809")).Binary).Should().Equal(0x39);
        Write("main.s", ".cpu HD6309\ntfm x+,y+\nrts");
        Error(() => ProjectBuild.Build(project.Target("6809"))).Should().Contain("its machine, coco2, runs 6809 code");
    }

    /// <summary>
    ///  An MSX turbo R target whose CPU is the R800 builds its multiplications, finds the Z80's header and defines both CPUs.
    /// </summary>
    [TestMethod]
    public void MsxTurboRTargetFindsTheZ80sHeader()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "r800", "sources": ["main.s"], "targets": {
                "turbo": { "machine": "fsa1st", "environment": "bare" } } }
            """);

        Write("main.s", ".include <cpu.inc>\n.if .defined(RC_CPU_R800) && .defined(RC_CPU_Z80)\nmulub a,b\ncall NmiAddress\n.endif\nret");
        byte[] built = File.ReadAllBytes(ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("turbo")).Binary);
        built.Should().Equal(0xED, 0xC1, 0xCD, 0x66, 0x00, 0xC9);
    }

    /// <summary>
    ///  A source's <c>.cpu</c> may switch to another CPU its machine has, but one the machine lacks is an error
    ///  naming the target and the machine.
    /// </summary>
    [TestMethod]
    public void SourceCpuTheMachineLacksIsAnError()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6502", "sources": ["main.s"], "targets": {
                "iiplus": { "machine": "apple2-iiplus", "environment": "bare" },
                "iie": { "machine": "apple2-iie-enhanced", "environment": "bare" } } }
            """);

        Write("main.s", ".cpu Rockwell65C02\nstz $00\nrts");
        RetrocoreProject project = RetrocoreProject.Load(_folder);
        File.ReadAllBytes(ProjectBuild.Build(project.Target("iie")).Binary).Should().Equal(0x64, 0x00, 0x60);
        Error(() => ProjectBuild.Build(project.Target("iiplus"))).Should().Contain(
            "main.s(1): .cpu Rockwell65C02 names a CPU target iiplus lacks: its machine, apple2-iiplus, runs 6502 code.");

        Write("main.s", ".cpu Z80\nret");
        Error(() => ProjectBuild.Build(project.Target("iie"))).Should().Contain(
            ".cpu Z80 names a CPU target iie lacks: its machine, apple2-iie-enhanced, runs r65c02 code.");
    }

    /// <summary>
    ///  A real assembler CPU is checked even when no project machine uses it; macro-only CPUs remain allowed.
    /// </summary>
    [TestMethod]
    public void SourceCpuWithoutAMachineIsStillChecked()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6502", "sources": ["main.s"],
              "targets": { "t": { "machine": "apple2-iiplus", "environment": "bare" } } }
            """);

        RetrocoreProject project = RetrocoreProject.Load(_folder);
        Write("main.s", ".cpu M6800\nldaa #$42");
        Error(() => ProjectBuild.Build(project.Target("t"))).Should().Contain(
            ".cpu M6800 names a CPU target t lacks: its machine, apple2-iiplus, runs 6502 code.");

        Write("main.s", ".cpu W65C816\njml $128000");
        Error(() => ProjectBuild.Build(project.Target("t"))).Should().Contain(
            ".cpu W65C816 names a CPU target t lacks: its machine, apple2-iiplus, runs 6502 code.");

        Write("main.s", ".cpu Pcode\n.cpu Mos6502\nrts");
        File.ReadAllBytes(ProjectBuild.Build(project.Target("t")).Binary).Should().Equal(0x60);
    }

    /// <summary>
    ///  A <c>.cpu</c> in code a conditional turns off is not checked.
    /// </summary>
    [TestMethod]
    public void SourceCpuInCodeThatIsOffIsNotChecked()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6502", "sources": ["main.s"], "targets": { "t": { "machine": "apple2-iiplus", "environment": "bare" } } }
            """);

        Write("main.s", ".ifdef Z80_BUILD\n.cpu Z80\n.endif\nrts");
        File.ReadAllBytes(ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t")).Binary).Should().Equal(0x60);
    }

    /// <summary>
    ///  Sources assemble as one stream: the platform folders', the project's and the target's, each in its dialect.
    ///  The platform's constants are known where the project's sources use them.
    /// </summary>
    [TestMethod]
    public void SourcesAssembleInOrder()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6502", "sources": ["src/main.s"], "targets": {
                "t": { "machine": "apple2-iie", "environment": "bare", "sources": [{ "path": "src/end.s", "dialect": "native" }] } } }
            """);

        Write("src/main.s", "Line:\n    .res WIDTH\n    jsr PUT");
        Write("src/platform/apple2/console.s", "WIDTH = 1\nPUT: lda #1");
        Write("src/platform/apple2-iie/console.s", "WIDTH = 2\nPUT: lda #2");
        Write("src/end.s", "rts");
        File.ReadAllBytes(ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t")).Binary)
            .Should().Equal(0xA9, 0x02, 0x00, 0x00, 0x20, 0x00, 0x60, 0x60);
    }

    /// <summary>
    ///  With no entry named, a target starts at the first byte the project's own sources emit, not at the platform
    ///  folders' code, which assembles before them.
    /// </summary>
    [TestMethod]
    public void DefaultEntryIsTheProjectsOwnCode()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6502", "sources": ["src/main.s"], "targets": { "t": { "machine": "apple2-iiplus", "environment": "bare" } } }
            """);

        Write("src/platform/apple2/console.s", "PUT: rts");
        Write("src/main.s", "    jsr PUT\n    rts");
        ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t")).Entry.Should().Be(0x6001);
    }

    /// <summary>
    ///  A program's binary is one block: code with a gap in it is an error, rather than a binary that fills the gap.
    /// </summary>
    [TestMethod]
    public void BareBinaryIsOneBlock()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6502", "sources": ["main.s"], "targets": { "t": { "machine": "apple2-iiplus", "environment": "bare" } } }
            """);

        Write("main.s", "rts\n.section Low, $5000, $10\nrts");
        Error(() => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"))).Should().EndWith(
            "target t: a program's binary is one block, but its code and data end at $5000 and the next part starts at $6000.");

        Write("main.s", "rts\n.section Below, $5FFF, 1\nrts");
        File.ReadAllBytes(ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t")).Binary).Should().Equal(0x60, 0x60);
    }

    /// <summary>
    ///  What does not build yet fails before assembling, and a missing entry label is an error.
    /// </summary>
    [TestMethod]
    public void UnsupportedTargetsAndMissingEntriesFail()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "z80", "sources": ["main.s"], "entry": "GO", "targets": {
                "dos": { "machine": "trs80-model1-level2", "environment": "trsdos" },
                "bare": { "machine": "trs80-model3", "environment": "bare" } } }
            """);

        Write("main.s", "ret");
        RetrocoreProject project = RetrocoreProject.Load(_folder);
        Error(() => ProjectBuild.Build(project.Target("dos"))).Should().EndWith("the 'trsdos' environment builds only for the Model III, the Model 4 and the 4P yet, whose DOS disks the SDK lists; trs80-model1-level2 needs one of its own.");
        Error(() => ProjectBuild.Build(project.Target("bare"))).Should().EndWith("target bare: the entry 'GO' is not an address the sources define.");
        Directory.Exists(Path.Join(_folder, "artifacts")).Should().BeFalse();
    }

    /// <summary>
    ///  The command builds the one target, a named one or every one, from the project it names or the nearest above
    ///  the current folder, and reports errors with exit codes.
    /// </summary>
    [TestMethod]
    public void CommandChoosesTargets()
    {
        Write("retrocore.json", """{ "projects": ["game", "tool"] }""");
        Write("game/retrocore.json", """
            { "sdk": "1", "cpu": "6502", "sources": ["main.s"], "targets": {
                "apple2": { "machine": "apple2-iiplus", "environment": "bare" },
                "pet": { "machine": "pet4032", "environment": "bare" } } }
            """);

        Write("game/main.s", "rts");
        Write("tool/retrocore.json", """
            { "sdk": "1", "cpu": "z80", "sources": ["main.s"], "targets": { "pet": { "machine": "kaypro2", "environment": "bare" } } }
            """);

        Write("tool/main.s", "ret");

        (int code, string output, string error) = Run("--project", Path.Join(_folder, "game"), "--target", "pet");
        code.Should().Be(0, error);
        output.Should().Be($"game/pet: {Path.Join(_folder, "game", "artifacts", "pet", "game.bin")} ($0800-$0800, 1 byte, entry $0800)\n");

        Run("--project", _folder, "--target", "pet").Error.Should().Contain("The projects game and tool each have a target 'pet'; name it as project/target, or give that project's own retrocore.json.");
        Run("--project", _folder).Error.Should().Contain("Give --target name or --all; the targets are game/apple2, game/pet, tool/pet.");
        Run("--project", _folder, "--target", "atari").Code.Should().Be(1);
        Run("--target", "x", "--all").Code.Should().Be(2);
        Run("--bogus").Code.Should().Be(2);

        (code, output, _) = Run("--project", _folder, "--all");
        code.Should().Be(0);
        output.Split('\n', StringSplitOptions.RemoveEmptyEntries).Where(line => !line.Contains(": note: ")).Select(line => line[..line.IndexOf(':')])
            .Should().Equal("game/apple2", "game/pet", "tool/pet");

        // The SDK has no memory map or machine header for the Kaypro's bare target yet, which the build notes.
        output.Should().Contain("tool/pet: note: the SDK has no memory map for kaypro2 in the 'bare' environment yet, so it links at $0100")
            .And.Contain("tool/pet: note: the SDK has no machine header, <machine.inc>, for kaypro2 yet.")
            .And.NotContain("game/pet: note:");

        Run("--project", Path.Join(_folder, "tool")).Code.Should().Be(0);
        string toolBuilt = $"tool/pet: {Path.Join(_folder, "tool", "artifacts", "pet", "tool.bin")} ($0100-$0100, 1 byte, entry $0100)\n";
        Run("--project", _folder, "--target", "tool/pet").Output.Should().EndWith(toolBuilt);
        Run("--project", Path.Join(_folder, "missing")).Error.Should().Contain("does not exist");
        BuildCommand.Find(Path.Join(_folder, "game", "artifacts")).Should().Be(Path.Join(_folder, "game", "retrocore.json"));

        // With --all, the other targets still build after one fails.
        Write("game/main.s", "stz $00");
        (code, output, error) = Run("--project", _folder, "--all");
        code.Should().Be(1);
        error.Should().Contain("target apple2:").And.Contain("target pet:");
        output.Should().EndWith(toolBuilt);

        // A target the file gets wrong fails alone, with --all and when named; the others still build.
        Write("game/main.s", "rts");
        Write("game/retrocore.json", """
            { "sdk": "1", "cpu": "6502", "sources": ["main.s"], "targets": {
                "apple2": { "machine": "apple2-iiplus", "environment": "bare" },
                "wrong": { "machine": "pet4032", "environment": "wozmon" },
                "pet": { "machine": "pet4032", "environment": "bare" } } }
            """);

        (code, output, error) = Run("--project", _folder, "--all");
        code.Should().Be(1);
        error.Should().EndWith("target wrong: pet4032 does not run the 'wozmon' environment.\n");
        output.Should().Contain("game/apple2: ").And.Contain("game/pet: ").And.Contain(toolBuilt);
        Run("--project", _folder, "--target", "game/pet").Code.Should().Be(0);
        (code, _, error) = Run("--project", _folder, "--target", "wrong");
        code.Should().Be(1);
        error.Should().EndWith("target wrong: pet4032 does not run the 'wozmon' environment.\n");
        Run("--project", _folder).Error.Should().Contain("the targets are game/apple2, game/wrong, game/pet, tool/pet.");
    }

    /// <summary>
    ///  A target whose environment's image needs boot media that is not found fails the build, naming what is
    ///  missing, unless <c>--allow-missing-media</c> asks for the program alone; with the media found, the image is
    ///  built either way.
    /// </summary>
    [TestMethod]
    public void MissingMediaFailsUnlessAllowed()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "z80", "sources": ["main.s"], "entry": "START", "targets": {
                "kaypro": { "machine": "kaypro2", "environment": "cpm" } } }
            """);

        Write("main.s", "START:\n    RET\n");
        (int code, string output, string error) = Run("--project", _folder);
        string disk = Path.Join(_folder, "artifacts", "kaypro", "game.img");
        if (File.Exists(disk))
        {
            // The Kaypro II's CP/M disk was found.
            code.Should().Be(0, error);
            return;
        }

        code.Should().Be(1);
        error.Should().StartWith("game/kaypro: failed, as the Kaypro II's CP/M 2.2 system disk, for a Kaypro II cpm target's disk,");
        error.Should().EndWith(". Give --allow-missing-media to build the program alone.\n");
        output.Should().Contain("game/kaypro: " + Path.Join(_folder, "artifacts", "kaypro", "game.com"));

        (code, output, error) = Run("--project", _folder, "--allow-missing-media");
        code.Should().Be(0, error);
        error.Should().BeEmpty();
        output.Should().Contain("game/kaypro: no image, as the Kaypro II's CP/M 2.2 system disk");
    }

    /// <summary>
    ///  A target that builds prints its warnings, the assembler's and the static analyses', each with its rule and
    ///  line; an <c>ignore=</c> exclusion turns one off, and one that turns nothing off is information. Warnings fail
    ///  the build only with <c>--warnings-as-errors</c>.
    /// </summary>
    [TestMethod]
    public void CommandPrintsWarnings()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "warn", "cpu": "6502", "sources": ["main.s"],
              "targets": { "t": { "machine": "apple2-iiplus", "environment": "bare" } } }
            """);

        Write("main.s", """
            Start:
                jsr ClearA
                jmp ($12FF)
            .warning "Check the timing" ; retrocore: ignore=user-warning -- a test

            ;; Clears A.
            ;; Keeps: X
            ClearA:
                lda #0
                ldx #1
                rts
            """);

        string main = Path.Join(_folder, "main.s");
        (int code, string output, string error) = Run("--project", _folder);
        code.Should().Be(0, error);
        output.Split('\n', StringSplitOptions.RemoveEmptyEntries).Skip(1).Should().Equal(
            $"{main}(3): warning indirect-page-wrap: JMP ($12FF) reads its target's high byte from $1200 on the NMOS 6502, not from $1300.",
            $"{main}(10): warning keeps: This changes X on a path to a return, but ClearA's Keeps: lists it.");

        (code, _, error) = Run("--project", _folder, "--warnings-as-errors");
        code.Should().Be(1);
        error.Should().Contain("warn/t: failed, as it has warnings and --warnings-as-errors was given.");

        // The analyses' exclusions turn their warnings off in the build as the assembler's do.
        Write("main.s", """
            Start:
                jsr ClearA
                jmp ($12FF) ; retrocore: ignore=indirect-page-wrap -- a test
            .warning "Check the timing" ; retrocore: ignore=user-warning -- a test

            ;; Clears A.
            ;; Keeps: X
            ClearA:
                lda #0
                ldx #1 ; retrocore: ignore=keeps:X -- a test
                rts
            """);

        (code, output, error) = Run("--project", _folder, "--warnings-as-errors");
        code.Should().Be(0, error);
        output.Should().NotContain("warning").And.NotContain("info");

        Write("main.s", "    rts ; retrocore: ignore=indirect-page-wrap -- nothing here\n");
        (code, output, _) = Run("--project", _folder, "--warnings-as-errors");
        code.Should().Be(0);
        output.Should().Contain($"{main}(1): info exclusion: Nothing here breaks indirect-page-wrap; remove the exclusion.");
    }

    /// <summary>
    ///  A target that builds prints a warning at each use of a definition that an included file's documentation
    ///  deprecates, as the editor does: not at its definition, in a comment, in a definition test, on a line
    ///  conditional assembly leaves out, or where an <c>ignore=deprecated</c> exclusion turns it off.
    /// </summary>
    [TestMethod]
    public void CommandPrintsDeprecatedUses()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "old", "cpu": "6502", "sources": ["main.s"],
              "targets": { "t": { "machine": "apple2-iiplus", "environment": "bare" } } }
            """);

        Write("old.inc", """
            ;; Clears A.
            ;; Deprecated: Use ClearA.
            Clear:
            ;; Clears A.
            ClearA:
                lda #0
                rts
            """);

        Write("main.s", """
            .include "old.inc"
            Start:
                jsr Clear
                jsr ClearA ; not Clear
            .ifdef Clear
                jsr Clear ; retrocore: ignore=deprecated -- a test
            .endif
            .if 0
                jsr Clear
            .endif
                rts
            """);

        string main = Path.Join(_folder, "main.s");
        (int code, string output, string error) = Run("--project", _folder);
        code.Should().Be(0, error);
        output.Split('\n', StringSplitOptions.RemoveEmptyEntries).Skip(1).Should().Equal(
            $"{main}(3): warning deprecated: Clear is deprecated. Use ClearA.");

        // Without its exclusion, the use the .ifdef assembles warns too.
        Write("main.s", """
            .include "old.inc"
            .ifdef Clear
                jsr Clear
            .endif
                rts
            """);

        (code, output, error) = Run("--project", _folder);
        code.Should().Be(0, error);
        output.Split('\n', StringSplitOptions.RemoveEmptyEntries).Skip(1).Should().Equal(
            $"{main}(3): warning deprecated: Clear is deprecated. Use ClearA.");

        (code, _, error) = Run("--project", _folder, "--warnings-as-errors");
        code.Should().Be(1);
        error.Should().Contain("old/t: failed, as it has warnings and --warnings-as-errors was given.");
    }

    /// <summary>
    ///  A target's BASIC sources' warnings, by the editor's analysis in the dialect its environment reads them in (a
    ///  line out of order, a GOTO to no line, a line too long to type), print with the assembler's as
    ///  <c>path(line): warning basic: message</c>, and fail the build with <c>--warnings-as-errors</c>.
    /// </summary>
    [TestMethod]
    public void BuildWarnsOnBasicSources()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "entry": "menu.bas",
              "sources": ["main.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "t": { "machine": "apple2-iiplus", "environment": "dos33", "memoryMap": { "load": "$6000" } } } }
            """);

        Write("main.s", "Start:\n    rts\n");
        Write("menu.bas", $"20 PRINT \"MENU\"\n10 GOTO 99\n30 PRINT \"{new string('*', 250)}\"\n");
        string menu = Path.Join(_folder, "menu.bas");
        (int code, string output, string error) = Run("--project", _folder, "--allow-missing-media");
        code.Should().Be(0, error);
        output.Split('\n', StringSplitOptions.RemoveEmptyEntries).Where(line => line.Contains("warning", StringComparison.Ordinal)).Should().Equal(
            $"{menu}(2): warning basic: Line 10 comes after line 20; BASIC keeps lines in order.",
            $"{menu}(2): warning basic: There is no line 99.",
            $"{menu}(3): warning basic: The line is longer than the 239 characters Applesoft (original IIe) lets you type; it can be stored, but not typed or edited on the machine.");

        (code, _, error) = Run("--project", _folder, "--allow-missing-media", "--warnings-as-errors");
        code.Should().Be(1);
        error.Should().Contain("game/t: failed, as it has warnings and --warnings-as-errors was given.");
    }

    /// <summary>
    ///  An exclusion in a file that emits and defines nothing turns its warning off in the build too, and one in a file
    ///  two targets share is reported unused only when neither needs it.
    /// </summary>
    [TestMethod]
    public void BuildExclusionsFollowTheirFiles()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "shared", "cpu": "6502", "sources": ["main.s"],
              "targets": { "nmos": { "machine": "apple2-iiplus", "environment": "bare" },
                           "cmos": { "machine": "apple2-iie-enhanced", "environment": "bare", "cpu": "65c02" } } }
            """);

        Write("config.inc", ".warning \"Using defaults\" ; retrocore: ignore=user-warning -- a test\n");
        Write("main.s", """
            .include "config.inc"
                jmp ($12FF) ; retrocore: ignore=indirect-page-wrap -- only the NMOS target needs it
            """);

        (int code, string output, string error) = Run("--project", _folder, "--all", "--warnings-as-errors");
        code.Should().Be(0, error);
        output.Should().NotContain("warning").And.NotContain("info");

        // Neither target needs it once the pointer no longer ends a page.
        Write("main.s", """
            .include "config.inc"
                jmp ($1234) ; retrocore: ignore=indirect-page-wrap -- not needed now
            """);

        (_, output, _) = Run("--project", _folder, "--all");
        output.Split('\n').Count(line => line.Contains("info exclusion: Nothing here breaks indirect-page-wrap", StringComparison.Ordinal))
            .Should().Be(1);
    }

    /// <summary>
    ///  An exclusion in a shared file is not reported unused while a target that may need it does not build, or is
    ///  left out.
    /// </summary>
    [TestMethod]
    public void AnUnbuiltTargetKeepsItsExclusions()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "partial", "cpu": "6502", "sources": ["main.s"],
              "targets": { "good": { "machine": "apple2-iiplus", "environment": "bare" },
                           "bad": { "machine": "apple2-iiplus", "environment": "bare", "defines": { "BAD": 1 } } } }
            """);

        Write("main.s", """
            .ifdef BAD
                not_an_instruction
            .endif
                jmp ($1234) ; retrocore: ignore=indirect-page-wrap -- needed by a target that does not build
            """);

        (int code, string output, _) = Run("--project", _folder, "--all");
        code.Should().Be(1);
        output.Should().NotContain("info exclusion");

        (code, output, _) = Run("--project", _folder, "--target", "good");
        code.Should().Be(0);
        output.Should().NotContain("info exclusion");
    }

    /// <summary>
    ///  The build names a target's module as the editor names its root's, <c>&lt;project&gt;.&lt;target&gt;.s</c>, up
    ///  to the first dot, so a link that names it resolves.
    /// </summary>
    [TestMethod]
    public void BuildLinksNameTheProjectsModule()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "linked.app", "cpu": "6502", "sources": ["main.s"],
              "targets": { "t": { "machine": "apple2-iiplus", "environment": "bare" } } }
            """);

        Write("main.s", """
            Start:
                jsr ClearA
                rts

            ;; Clears A.
            ;; Keeps: X
            Base:
                rts

            ;; Clears A.
            ;; Inherit: <linked:Base>
            ClearA:
                lda #0
                ldx #1
                rts
            """);

        (int code, string output, string error) = Run("--project", _folder);
        code.Should().Be(0, error);
        output.Should().Contain($"{Path.Join(_folder, "main.s")}(14): warning keeps:");
    }

    private static (int Code, string Output, string Error) Run(params string[] args)
    {
        using StringWriter output = new() { NewLine = "\n" };
        using StringWriter error = new() { NewLine = "\n" };
        int code = BuildCommand.Run(args, output, error);
        return (code, output.ToString(), error.ToString());
    }

    private void Write(string path, string text)
    {
        string file = Path.Join(_folder, path);
        Directory.CreateDirectory(Path.GetDirectoryName(file) ?? _folder);
        File.WriteAllText(file, text);
    }

    private static string Error(Func<object> action)
    {
        try
        {
            _ = action();
        }
        catch (ProjectException exception)
        {
            return exception.Message;
        }

        throw new AssertFailedException("Expected a ProjectException.");
    }
}