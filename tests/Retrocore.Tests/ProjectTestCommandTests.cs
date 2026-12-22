// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Debug.Project;
using Retrocore.Hosting.Project;

namespace Retrocore.Tests;

/// <summary>
///  <c>retrocore test</c> plays a project's transcripts on its targets under emulation, and reads them as
///  <see cref="ProjectTranscript"/> says.
/// </summary>
[TestClass]
public sealed class ProjectTestCommandTests
{
    // An Apple-1 program that writes HI on a line of its own through the Woz Monitor's ECHO, then goes back to the
    // Monitor's line input, which a transcript can type at.
    private const string Apple1Program = """
        START:
            LDA #$C8
            JSR $FFEF
            LDA #$C9
            JSR $FFEF
            LDA #$8D
            JSR $FFEF
            JMP $FF1F
        """;

    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), "retrocore-test-" + Guid.NewGuid().ToString("N"));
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
    ///  A transcript's lines are steps, typed after <c>&gt; </c> and expected otherwise; comments and blank lines are
    ///  left out, a leading backslash is dropped, and the headers before the first step name targets, a timeout, typing
    ///  as keys and matching in either case.
    /// </summary>
    [TestMethod]
    public void TranscriptLinesAreSteps()
    {
        ProjectTranscript transcript = ProjectTranscript.Parse("t.transcript",
        [
            "# A comment",
            "targets: apple2, pet",
            "timeout: 5",
            "input: keys",
            "case: any",
            "",
            "HELLO",
            "> RUN",
            ">",
            "\\> NOT TYPED",
            "\\# NOT A COMMENT",
            "targets: not a header now"
        ]);

        transcript.Targets.Should().Equal("apple2", "pet");
        transcript.Seconds.Should().Be(5);
        transcript.Keys.Should().BeTrue();
        transcript.AnyCase.Should().BeTrue();
        transcript.Steps.Should().Equal(
            new TranscriptStep(7, Input: null, Expect: "HELLO"),
            new TranscriptStep(8, Input: "RUN", Expect: null),
            new TranscriptStep(9, Input: "", Expect: null),
            new TranscriptStep(10, Input: null, Expect: "> NOT TYPED"),
            new TranscriptStep(11, Input: null, Expect: "# NOT A COMMENT"),
            new TranscriptStep(12, Input: null, Expect: "targets: not a header now"));

        ProjectTranscript plain = ProjectTranscript.Parse("t.transcript", ["HI"]);
        plain.Targets.Should().BeNull();
        plain.Seconds.Should().Be(ProjectTranscript.DefaultSeconds);
        plain.Keys.Should().BeFalse();
        plain.AnyCase.Should().BeFalse();

        Action empty = () => ProjectTranscript.Parse("t.transcript", ["# nothing", "targets: a"]);
        empty.Should().Throw<ProjectException>().WithMessage("t.transcript: the transcript has no step.");
        Action timeout = () => ProjectTranscript.Parse("t.transcript", ["timeout: 0", "HI"]);
        timeout.Should().Throw<ProjectException>().WithMessage("t.transcript(1): timeout: takes whole seconds, 1 to 3600.");
        Action bare = () => ProjectTranscript.Parse("t.transcript", ["\\"]);
        bare.Should().Throw<ProjectException>().WithMessage("t.transcript(1): a line of only \\ expects nothing.");
        Action letters = () => ProjectTranscript.Parse("t.transcript", ["case: upper", "HI"]);
        letters.Should().Throw<ProjectException>().WithMessage("t.transcript(1): case: takes any, to match letters in either case.");
        Action none = () => ProjectTranscript.Parse("t.transcript", ["targets: ,", "HI"]);
        none.Should().Throw<ProjectException>().WithMessage("t.transcript(1): targets: names no target.");
        Action input = () => ProjectTranscript.Parse("t.transcript", ["input: asked", "HI"]);
        input.Should().Throw<ProjectException>().WithMessage("t.transcript(1): input: takes keys, to type each line as keys.");
    }

    /// <summary>
    ///  A transcript plays on an Apple-1: the program's greeting shows, a line typed at the Woz Monitor is read, and
    ///  its answer shows. One whose text never shows fails at its line, after its timeout, showing the screen.
    /// </summary>
    [TestMethod]
    public void TranscriptPlaysAndFails()
    {
        Apple1Project();
        Write("tests/monitor.transcript", "HI\n> FF00.FF03\nFF00: D8 58 A0 7F\n");
        (int code, string output, string error) = Run("--project", _folder);
        code.Should().Be(0, error);
        output.Should().Contain("hi/wozmon: monitor: passed (3 steps)").And.Contain("hi/other: monitor: passed (3 steps)");
        output.Should().EndWith("2 passed, 0 failed, 0 skipped.\n");

        Write("tests/keys.transcript", "input: keys\nHI\n> FF00.FF01\nFF00: D8 58\n");
        (code, output, error) = Run("--project", _folder, "--target", "wozmon");
        code.Should().Be(0, error);
        output.Should().Contain("hi/wozmon: keys: passed (3 steps)");
        File.Delete(Path.Join(_folder, "tests", "keys.transcript"));

        // The Apple-1 shows capitals, so "hi" shows only in either case.
        Write("tests/case.transcript", "timeout: 1\nhi\n");
        (code, _, error) = Run("--project", _folder, "--target", "wozmon");
        code.Should().Be(1);
        string caseFile = Path.Join(_folder, "tests", "case.transcript");
        error.Should().StartWith($"hi/wozmon: case: failed at {caseFile}(2): expected \"hi\" on the screen");
        Write("tests/case.transcript", "case: any\nhi\n");
        (code, output, error) = Run("--project", _folder, "--target", "wozmon");
        code.Should().Be(0, error);
        output.Should().Contain("hi/wozmon: case: passed (1 step)");
        File.Delete(Path.Join(_folder, "tests", "case.transcript"));

        Write("tests/wrong.transcript", "timeout: 1\nHI\nNOT THERE\n");
        (code, output, error) = Run("--project", _folder);
        code.Should().Be(1);
        output.Should().EndWith("2 passed, 2 failed, 0 skipped.\n");
        string wrong = Path.Join(_folder, "tests", "wrong.transcript");
        string expected = $"hi/wozmon: wrong: failed at {wrong}(3): expected \"NOT THERE\" on the screen, but it did not show in 1 second of the machine's time.";
        error.Should().StartWith(expected);
        error.Should().Contain("  The screen:\n").And.Contain("  | HI\n");
    }

    /// <summary>
    ///  A transcript plays on the targets it names, <c>--target</c> plays only one, a transcript naming a target the
    ///  project lacks fails, and a project without transcripts says where they go.
    /// </summary>
    [TestMethod]
    public void TranscriptsChooseTargets()
    {
        Apple1Project();
        (int code, string output, string error) = Run("--project", _folder);
        code.Should().Be(0, error);
        output.Should().Be("There is no transcript to play: a project's are its tests/*.transcript files.\n");

        Write("tests/other.transcript", "targets: other\nHI\n");
        Write("tests/both.transcript", "HI\n");
        (code, output, error) = Run("--project", _folder, "--target", "wozmon");
        code.Should().Be(0, error);
        output.Should().Contain("hi/wozmon: both: passed").And.NotContain("hi/other");
        output.Should().EndWith("1 passed, 0 failed, 0 skipped.\n");

        (code, output, _) = Run("--project", _folder);
        code.Should().Be(0);
        output.Should().Contain("hi/wozmon: both: passed");
        output.Should().Contain("hi/other: both: passed");
        output.Should().Contain("hi/other: other: passed");

        Write("tests/missing.transcript", "targets: nowhere\nHI\n");
        (code, _, error) = Run("--project", _folder);
        code.Should().Be(1);
        error.Should().Contain($"{Path.Join(_folder, "tests", "missing.transcript")}: there is no target 'nowhere'; the targets are wozmon, other.");

        Run("--bogus").Code.Should().Be(2);
    }

    /// <summary>
    ///  A target whose boot disk is missing fails its plays, or with <c>--allow-missing-media</c> is skipped.
    /// </summary>
    [TestMethod]
    public void MissingMediaFailsUnlessAllowed()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "z80", "sources": ["main.s"], "entry": "START", "targets": {
                "kaypro": { "machine": "kaypro2", "environment": "cpm" } } }
            """);

        Write("main.s", "START:\n    RET\n");
        Write("tests/boot.transcript", "A>\n");
        (int code, string output, string error) = Run("--project", _folder);
        if (File.Exists(Path.Join(_folder, "artifacts", "kaypro", "game.img")))
        {
            // The Kaypro II's CP/M disk was found.
            code.Should().Be(0, error);
            return;
        }

        code.Should().Be(1);
        error.Should().StartWith("game/kaypro: failed, as the Kaypro II's CP/M 2.2 system disk");
        error.Should().EndWith(". Give --allow-missing-media to skip it.\n");
        output.Should().EndWith("0 passed, 1 failed, 0 skipped.\n");

        (code, output, error) = Run("--project", _folder, "--allow-missing-media");
        code.Should().Be(0, error);
        output.Should().StartWith("game/kaypro: skipped, as the Kaypro II's CP/M 2.2 system disk");
        output.Should().EndWith("0 passed, 0 failed, 1 skipped.\n");
    }

    /// <summary>
    ///  A target without its ROM's dump is skipped naming the ROM of its own model, here the 512K enhanced's.
    /// </summary>
    [TestMethod]
    public void MissingRomsAreTheTargetsModels()
    {
        string roms = MacDebugTargetTests.RomFolder();
        try
        {
            File.Delete(Path.Join(roms, "342-0341-c.u6d"));
            string folder = JsonValue.Create(roms).ToJsonString();
            Write("retrocore.json", $$"""
                { "sdk": "1", "name": "game", "cpu": "68000", "sources": ["main.s"], "entry": "START", "targets": {
                    "mac": { "machine": "mac512ke", "environment": "bare", "options": { "romDirectory": {{folder}} } } } }
                """);

            Write("main.s", "START:\n    NOP\n");
            Write("tests/run.transcript", "HI\n");
            (int code, string output, string error) = Run("--project", _folder, "--allow-missing-media");
            code.Should().Be(0, error);
            output.Should().Contain("game/mac: skipped").And.Contain("342-0341-c.u6d is missing");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  On a machine with no input profile, the CoCo 2 in Color BASIC, lines are typed as keys, in order, and the
    ///  screen's text is the display's rows. A line typed as keys needs an expected line after it that is new output.
    /// </summary>
    [TestMethod]
    public void TypesKeysWhereTheMachineHasNoInputProfile()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "calc", "cpu": "6809", "sources": ["main.s"], "entry": "START", "targets": {
                "coco": { "machine": "coco2", "environment": "colorbasic" } } }
            """);

        Write("main.s", "START:\n    rts\n");
        Write("tests/basic.transcript", "OK\n> A=6\nA=6\n> PRINT A*7\n 42\n");
        (int code, string output, string error) = Run("--project", _folder);
        code.Should().Be(0, error);
        output.Should().Contain("calc/coco: basic: passed (5 steps)");

        Write("tests/basic.transcript", "OK\n> A=6\n> PRINT A*7\n 42\n");
        (code, _, error) = Run("--project", _folder);
        code.Should().Be(1);
        string basic = Path.Join(_folder, "tests", "basic.transcript");
        error.Should().StartWith(
            $"calc/coco: basic: failed at {basic}(2): typed \"A=6\", but a line typed as keys needs an expected line after it, to say when it has been read.");

        // OK is on the screen before the line goes in, so it would match before a key did.
        Write("tests/basic.transcript", "OK\n> A=6\nOK\n");
        (code, _, error) = Run("--project", _folder);
        code.Should().Be(1);
        error.Should().StartWith(
            $"calc/coco: basic: failed at {basic}(2): typed \"A=6\", but \"OK\", expected after it, is on the screen already, so it cannot say when the line has been read.");
    }

    private void Apple1Project()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "hi", "cpu": "6502", "sources": ["main.s"], "entry": "START", "targets": {
                "wozmon": { "machine": "apple1", "environment": "wozmon" },
                "other": { "machine": "apple1", "environment": "wozmon" } } }
            """);

        Write("main.s", Apple1Program);
    }

    private static (int Code, string Output, string Error) Run(params string[] args)
    {
        using StringWriter output = new();
        using StringWriter error = new();
        int code = TestCommand.Run(args, output, error);
        return (code, output.ToString().ReplaceLineEndings("\n"), error.ToString().ReplaceLineEndings("\n"));
    }

    private void Write(string path, string text)
    {
        string file = Path.Join(_folder, path);
        Directory.CreateDirectory(Path.GetDirectoryName(file) ?? _folder);
        File.WriteAllText(file, text);
    }
}
