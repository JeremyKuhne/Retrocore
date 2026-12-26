// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Project;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  <c>retrocore new</c> and <c>retrocore init</c> write a project from the SDK's templates that builds for every
///  target at once, and the repository's files that build it: the pinned tool, the extension's recommendation, the
///  <c>.gitignore</c> and the CI workflow.
/// </summary>
[TestClass]
public sealed class ProjectScaffoldTests
{
    // How a template's placeholders start.
    private static readonly string Placeholder = new('{', 2);

    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), "retrocore-new-" + Guid.NewGuid().ToString("N"));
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
    ///  The templates ship beside the host: the 6502 template builds for the five starting machines, the 64 and the
    ///  VIC-20, the Apple II under DOS 3.3 first and ProDOS as well; the 6809 template for the Color Computer under
    ///  Color BASIC and Disk BASIC; the 8088 template for the IBM PC and the Tandy 1000, bare
    ///  and under DOS; the TMS 9900 template for the bare TI-99/4A; and the Z80 template for the TRS-80
    ///  under Level II, TRSDOS and CP/M, the Kaypro II and the SoftCard under CP/M.
    /// </summary>
    [TestMethod]
    public void TheTemplatesShipBesideTheHost()
    {
        List<ProjectTemplate> templates = ProjectTemplate.LoadAll(ProjectTemplate.DefaultRoot);
        templates.Select(template => template.Name).Should().Equal("6502", "6809", "8088", "tms9900", "z80");
        string[] Families(ProjectTemplate template) =>
        [
            .. template.Families.Select(family => $"{family.Name}:{family.Machine}:{string.Join(",", family.Environments.Select(environment => $"{environment.Name}@{environment.Machine}"))}")
        ];

        Families(templates[0]).Should().Equal(
            "apple1:apple1:wozmon@apple1",
            "apple2:apple2-iiplus:dos33@apple2-iiplus,prodos@apple2-iiplus",
            "apple3:apple3:sos@apple3",
            "pet:pet4032:basic@pet4032",
            "c64:c64:basic@c64",
            "vic20:vic20:basic@vic20",
            "bbc:bbcb:dfs@bbcb");

        Families(templates[1]).Should().Equal("coco:coco2:colorbasic@coco2,diskbasic@coco2");

        Families(templates[2]).Should().Equal(
            "ibmpc:ibmpc:bare@ibmpc,msdos@ibmpc",
            "tandy1000:tandy1000:bare@tandy1000,msdos@tandy1000");

        Families(templates[4]).Should().Equal(
            "trs80:trs80-model1-level2:level2@trs80-model1-level2,trsdos@trs80-model3,cpm@trs80-model4",
            "kaypro:kaypro2:cpm@kaypro2",
            "apple2:apple2-iiplus:cpm@apple2-iie-enhanced");

        string common = Path.Join(ProjectTemplate.DefaultRoot, ProjectTemplate.CommonFolder);
        File.Exists(Path.Join(common, "_github", "workflows", "build.yml")).Should().BeTrue();
        ProjectScaffold.ToolVersion.Should().MatchRegex(@"^\d+\.\d+\.\d+(-[0-9A-Za-z.]+)?$", "the pinned version carries no build metadata");
    }

    /// <summary>
    ///  <c>retrocore new</c> with no machines named writes a target for each family, with its usual environment, and
    ///  the repository's files; every target builds its environment's media at once, and plays the template's
    ///  transcript.
    /// </summary>
    [TestMethod]
    public void NewWritesARepositoryWhoseTargetsAllBuild()
    {
        (int code, string output, string error) = Run(init: false, "6502", "greeting", "--output", Path.Join(_folder, "greeting"));
        code.Should().Be(0, error);
        string project = Path.Join(_folder, "greeting");
        output.Should().Contain("greeting: 7 targets, apple1-wozmon, apple2-dos, apple3-sos, pet-basic, c64-basic, vic20-basic, bbc-dfs.");

        Files(project).Should().BeEquivalentTo(
            ".config/dotnet-tools.json", ".github/workflows/build.yml", ".gitignore", ".vscode/extensions.json", "README.md",
            "retrocore.json", "src/main.s", "tests/hello.transcript",
            "src/platform/apple1/console.s", "src/platform/apple2/console.s", "src/platform/pet/console.s",
            "src/platform/c64/console.s", "src/platform/vic20/console.s",
            "src/platform/bbc/console.s", "src/platform/sos/console.s",
            "src/platform/bare/exit.s", "src/platform/wozmon/exit.s", "src/platform/dos33/exit.s", "src/platform/sos/exit.s",
            "src/platform/basic/exit.s", "src/platform/dfs/exit.s");

        JsonNode tools = ReadJson(Path.Join(project, ".config", "dotnet-tools.json"));
        ((bool?)At(tools, "isRoot")).Should().BeTrue();
        Text(tools, "tools", "retrocore", "version").Should().Be(ProjectScaffold.ToolVersion);
        Texts(tools, "tools", "retrocore", "commands").Should().Equal("retrocore");

        File.ReadAllText(Path.Join(project, ".vscode", "extensions.json")).Should().Contain("\"retrocore.retrocore\"");
        File.ReadAllText(Path.Join(project, ".gitignore")).Should().Contain("artifacts/\nobj/\n");
        string workflow = File.ReadAllText(Path.Join(project, ".github", "workflows", "build.yml"));
        workflow.Should().Contain("run: dotnet tool restore\n");
        workflow.Should().Contain("run: dotnet retrocore build --all\n");
        workflow.Should().Contain("run: dotnet retrocore test\n");
        workflow.Should().Contain("path: artifacts/\n");
        workflow.Should().NotContain(Placeholder, "every placeholder is filled");
        string readme = File.ReadAllText(Path.Join(project, "README.md"));
        readme.Should().StartWith("# greeting\n");
        readme.Should().Contain("| `apple2-dos` | `apple2-iiplus` | `dos33` |");
        readme.Should().NotContain(Placeholder, "every placeholder is filled");
        readme.Should().Contain("""
            - `LOWERCASE` is a build switch: the project gives every target 0, and a target whose machine shows lowercase sets it
              to 1 in its `defines`.
            """.ReplaceLineEndings("\n"), "the template's notes are bullets, a line after one continuing it");

        readme.Should().Contain("\"apple2-bare\": { \"machine\": \"apple2-iie-enhanced\", \"environment\": \"bare\"", "the template's example target");

        RetrocoreProject loaded = RetrocoreProject.Load(project);
        string[] built = [.. loaded.Targets.Select(target => $"{target.Name}:{target.Machine.Id}:{target.Environment}")];
        built.Should().Equal(
            "apple1-wozmon:apple1:wozmon", "apple2-dos:apple2-iiplus:dos33", "apple3-sos:apple3:sos", "pet-basic:pet4032:basic",
            "c64-basic:c64:basic", "vic20-basic:vic20:basic", "bbc-dfs:bbcb:dfs");

        foreach (ProjectTarget target in loaded.Targets)
        {
            TargetBuild build = ProjectBuild.Build(target);
            File.Exists(build.Binary).Should().BeTrue(target.Name);
            (build.Media.File ?? build.Media.Image).Should().NotBeNull($"{target.Name} writes its environment's media");
        }

        // The template's transcript plays on every target: the greeting shows, in capitals or not.
        using StringWriter played = new();
        using StringWriter failures = new();
        TestCommand.Run(["--project", project], played, failures).Should().Be(0, failures.ToString());
        played.ToString().ReplaceLineEndings("\n").Should().EndWith("7 passed, 0 failed, 0 skipped.\n");
    }

    /// <summary>
    ///  Each family alone gets its own console and environment, and <c>bare</c>'s, and builds; a machine named by
    ///  its catalog id gets a target named for it, with the defines the template gives that machine; a machine named
    ///  with another of its family's environments gets that one, which builds its program alone where its boot disk is
    ///  the user's own and not found.
    /// </summary>
    [TestMethod]
    public void EachMachineBuildsAlone()
    {
        string[] machines =
        [
            "apple1", "apple2", "apple2-ii", "apple2-iie", "apple2-iie-enhanced", "apple3", "apple3-plus",
            "pet", "pet2001", "pet2001-basic2", "pet4032-business", "c64", "vic20", "bbc", "bbca",
            "apple2:prodos", "apple2-iie:prodos", "apple2-iie-enhanced:prodos"
        ];

        foreach (string machine in machines)
        {
            string project = Path.Join(_folder, machine.Replace(':', '-'));
            (int code, _, string error) = Run(init: false, "6502", "greet", "--machines", machine, "--output", project);
            code.Should().Be(0, error);
            ProjectTarget target = RetrocoreProject.Load(project).Targets.Single();
            string[] platforms = [.. Directory.EnumerateDirectories(Path.Join(project, "src", "platform")).Select(folder => Path.GetFileName(folder)).Order()];
            platforms.Should().Contain(["bare", target.Environment], machine);
            platforms.Should().HaveCount(target.Environment == "sos" ? 2 : 3, $"{machine} gets its family's console, its environment's and bare's");
            TargetBuild build = ProjectBuild.Build(target);
            File.Exists(build.Binary).Should().BeTrue(machine);
        }

        string iie = File.ReadAllText(Path.Join(_folder, "apple2-iie", RetrocoreProject.FileName));
        iie.Should().Contain("\"apple2-iie-dos\": { \"machine\": \"apple2-iie\", \"environment\": \"dos33\", \"defines\": { \"LOWERCASE\": 1 } }");
        string pet = File.ReadAllText(Path.Join(_folder, "pet2001", RetrocoreProject.FileName));
        pet.Should().Contain("\"pet2001-basic\": { \"machine\": \"pet2001\", \"environment\": \"basic\" }");
        string prodos = File.ReadAllText(Path.Join(_folder, "apple2-prodos", RetrocoreProject.FileName));
        prodos.Should().Contain("\"apple2-prodos\": { \"machine\": \"apple2-iiplus\", \"environment\": \"prodos\" }");
        string enhanced = File.ReadAllText(Path.Join(_folder, "apple2-iie-enhanced-prodos", RetrocoreProject.FileName));
        enhanced.Should().Contain(
            "\"apple2-iie-enhanced-prodos\": { \"machine\": \"apple2-iie-enhanced\", \"environment\": \"prodos\", \"defines\": { \"LOWERCASE\": 1 } }");

        // ProDOS 2.4.3's disk is the user's own, so the workflow and the README build without it, and say why.
        string workflow = File.ReadAllText(Path.Join(_folder, "apple2-prodos", ".github", "workflows", "build.yml"));
        workflow.Should().Contain("run: dotnet retrocore build --all --allow-missing-media\n");
        workflow.Should().Contain("run: dotnet retrocore test --allow-missing-media\n");
        string readme = File.ReadAllText(Path.Join(_folder, "apple2-prodos", "README.md"));
        readme.Should().Contain("dotnet retrocore build --all --allow-missing-media\n");
        readme.Should().Contain("`dotnet retrocore test --allow-missing-media`");
        readme.Should().Contain("`apple2-prodos` boots a disk that the SDK does not carry");
        File.ReadAllText(Path.Join(_folder, "apple2", "README.md")).Should().NotContain("--allow-missing-media", "DOS 3.3's disk is the SDK's");
    }

    /// <summary>
    ///  The TMS 9900 template builds for the TI-99/4A, with the memory expansion's option its program needs, and its
    ///  transcript plays, without anything of the user's own.
    /// </summary>
    [TestMethod]
    public void TheTms9900TemplateBuildsForTheExpandedConsole()
    {
        string project = Path.Join(_folder, "ti");
        (int code, _, string error) = Run(init: false, "tms9900", "greet", "--output", project);
        code.Should().Be(0, error);
        const string Target = """
            "ti99-bare": { "machine": "ti99-4a", "environment": "bare", "options": { "memoryExpansion": true } }
            """;

        File.ReadAllText(Path.Join(project, RetrocoreProject.FileName)).Should().Contain(Target);
        string readme = File.ReadAllText(Path.Join(project, "README.md"));
        readme.Should().NotContain(Placeholder, "every placeholder is filled");
        readme.Should().Contain("`dotnet retrocore test`").And.NotContain("--allow-missing-media");

        ProjectTarget target = RetrocoreProject.Load(project).Targets.Single();
        TargetBuild build = ProjectBuild.Build(target);
        File.Exists(build.Binary).Should().BeTrue();
        build.Segments[0].Address.Should().Be(0xA000);

        using StringWriter played = new();
        using StringWriter failures = new();
        code = TestCommand.Run(["--project", project], played, failures);
        code.Should().Be(0, failures.ToString());
        played.ToString().ReplaceLineEndings("\n").Should().EndWith("1 passed, 0 failed, 0 skipped.\n");
    }

    /// <summary>
    ///  The 8088 template builds for each machine, bare and under its DOS, with its environment's console and no family's,
    ///  and its transcript plays on each whose ROMs and disk are found. As the SDK has neither, the project's commands say
    ///  what to do without them.
    /// </summary>
    /// <param name="machines">The names to give <c>--machines</c>.</param>
    /// <param name="media">Whether a target boots the user's own disk.</param>
    [TestMethod]
    [DataRow("ibmpc,ibmpc:msdos", true)]
    [DataRow("tandy1000,tandy1000:msdos,tandy1000sx,tandy1000sx:msdos", true)]
    [DataRow("ibmpc", false)]
    public void The8088TemplateBuildsForEachMachine(string machines, bool media)
    {
        string project = Path.Join(_folder, "pc");
        (int code, _, string error) = Run(init: false, "8088", "greet", "--machines", machines, "--output", project);
        code.Should().Be(0, error);
        string[] platforms = [.. Directory.EnumerateDirectories(Path.Join(project, "src", "platform")).Select(folder => Path.GetFileName(folder)).Order()];
        platforms.Should().Equal(media ? ["bare", "msdos"] : ["bare"]);
        string readme = File.ReadAllText(Path.Join(project, "README.md"));
        readme.Should().NotContain(Placeholder, "every placeholder is filled");
        readme.Should().Contain("`dotnet retrocore test --allow-missing-media`");
        readme.Should().Contain(media ? "need their machines' ROMs to run" : "needs its machine's ROMs to run");
        readme.Contains("that the SDK does not carry").Should().Be(media);
        foreach (ProjectTarget target in RetrocoreProject.Load(project).Targets)
        {
            TargetBuild build = ProjectBuild.Build(target);
            File.Exists(build.Binary).Should().BeTrue(target.Name);
        }

        using StringWriter played = new();
        using StringWriter failures = new();
        code = TestCommand.Run(["--project", project, "--allow-missing-media"], played, failures);
        code.Should().Be(0, failures.ToString());
        played.ToString().Should().Contain(" 0 failed, ");
    }

    /// <summary>
    ///  A project for a machine that the SDK builds the ROMs of needs no dumps, and one for a sibling without a build
    ///  says that it does.
    /// </summary>
    /// <param name="machine">The name to give <c>--machines</c>.</param>
    /// <param name="dumps">Whether the machine runs only on dumps.</param>
    [TestMethod]
    [DataRow("spectrum", false)]
    [DataRow("spectrum16", false)]
    [DataRow("spectrum128", true)]
    [DataRow("msx", false)]
    [DataRow("nms8250", true)]
    public void OnlyMachinesWithoutAnSdkBuildNeedDumps(string machine, bool dumps)
    {
        string project = Path.Join(_folder, machine);
        (int code, _, string error) = Run(init: false, "z80", "greet", "--machines", machine, "--output", project);
        code.Should().Be(0, error);
        string readme = File.ReadAllText(Path.Join(project, "README.md"));
        readme.Contains("needs its machine's ROMs to run").Should().Be(dumps);
        readme.Contains("--allow-missing-media").Should().Be(dumps);
    }

    /// <summary>
    ///  Every environment of the 6809 and Z80 templates builds, for each family's machine and another of its machines:
    ///  a target gets its family's console where the template has one and its environment's folder, and builds its
    ///  program alone where its boot disk is the user's own and not found.
    /// </summary>
    /// <param name="template">The template.</param>
    /// <param name="machines">The names to give <c>--machines</c>, one project each.</param>
    [TestMethod]
    [DataRow("6809", "coco,coco1,coco3,coco:diskbasic,coco1:diskbasic,coco3:diskbasic")]
    [DataRow("z80", "trs80,trs80-model3,trs80:trsdos,trs80-model4:trsdos,trs80:cpm,kaypro,apple2,apple2-iiplus:cpm,apple2-iie:cpm")]
    public void EachEnvironmentBuilds(string template, string machines)
    {
        foreach (string machine in machines.Split(','))
        {
            string project = Path.Join(_folder, template, machine.Replace(':', '-'));
            (int code, _, string error) = Run(init: false, template, "greet", "--machines", machine, "--output", project);
            code.Should().Be(0, error);
            ProjectTarget target = RetrocoreProject.Load(project).Targets.Single();
            string[] platforms = [.. Directory.EnumerateDirectories(Path.Join(project, "src", "platform")).Select(folder => Path.GetFileName(folder)).Order()];
            string family = target.Machine.Family;
            string[] expected = family is "kaypro" or "apple2" ? [target.Environment] : [family, target.Environment];

            platforms.Should().BeEquivalentTo(expected, machine);
            File.Exists(Path.Join(project, "tests", "hello.transcript")).Should().BeTrue($"{machine}'s project has the transcript its workflow plays");
            TargetBuild build = ProjectBuild.Build(target);
            File.Exists(build.Binary).Should().BeTrue(machine);
        }

        // The README's notes and example are the template's, and the transcript plays where no disk of the user's own is
        // needed.
        string first = Path.Join(_folder, template, template == "z80" ? "trs80" : "coco");
        string readme = File.ReadAllText(Path.Join(first, "README.md"));
        readme.Should().NotContain(Placeholder, "every placeholder is filled");
        readme.Should().Contain(template == "z80"
            ? "\"trs80-model3-level2\": { \"machine\": \"trs80-model3\", \"environment\": \"level2\" }"
            : "\"coco3-diskbasic\": { \"machine\": \"coco3\", \"environment\": \"diskbasic\" }");

        using StringWriter played = new();
        using StringWriter failures = new();
        TestCommand.Run(["--project", first], played, failures).Should().Be(0, failures.ToString());
        played.ToString().ReplaceLineEndings("\n").Should().EndWith("1 passed, 0 failed, 0 skipped.\n");

        if (template == "z80")
        {
            readme.Should().Contain("""
                - The DOS owns the console under TRSDOS and CP/M, so a `trsdos` target's console is `src/platform/trsdos/`'s, which
                  replaces the TRS-80's,
                """.ReplaceLineEndings("\n"), "the template's notes are bullets, a line after one continuing it");

            string trsdos = File.ReadAllText(Path.Join(_folder, "z80", "trs80-trsdos", RetrocoreProject.FileName));
            trsdos.Should().Contain("\"trs80-trsdos\": { \"machine\": \"trs80-model3\", \"environment\": \"trsdos\" }");
            string model4 = File.ReadAllText(Path.Join(_folder, "z80", "trs80-model4-trsdos", RetrocoreProject.FileName));
            model4.Should().Contain("\"trs80-model4-trsdos\": { \"machine\": \"trs80-model4\", \"environment\": \"trsdos\" }");
            string apple2 = File.ReadAllText(Path.Join(_folder, "z80", "apple2", RetrocoreProject.FileName));
            apple2.Should().Contain("\"apple2-cpm\": { \"machine\": \"apple2-iie-enhanced\", \"environment\": \"cpm\" }");
            File.ReadAllText(Path.Join(_folder, "z80", "kaypro", "README.md")).Should().Contain("--allow-missing-media");
            File.ReadAllText(Path.Join(_folder, "z80", "trs80", "README.md")).Should().NotContain("--allow-missing-media", "Level II needs no disk");
        }
        else
        {
            File.ReadAllText(Path.Join(_folder, "6809", "coco-diskbasic", "README.md")).Should().NotContain("--allow-missing-media", "the SDK makes Disk BASIC's disk");
        }
    }

    /// <summary>
    ///  <c>retrocore new</c> refuses what it cannot write, before it writes anything.
    /// </summary>
    [TestMethod]
    public void NewRefusesWhatItCannotWrite()
    {
        string taken = Path.Join(_folder, "taken");
        Directory.CreateDirectory(taken);
        File.WriteAllText(Path.Join(taken, "notes.txt"), "mine");
        Refusal("6502", "taken", "--output", taken).Should().Contain("is already there and not empty");

        string elsewhere = Path.Join(_folder, "elsewhere");
        string hello = Refusal("6502", "hello", "--output", elsewhere);
        hello.Should().Contain("'hello' would name the program HELLO on the Apple II's DOS 3.3 disk");
        int bbc = Run(init: false, "6502", "hello", "--machines", "bbc", "--output", elsewhere).Code;
        bbc.Should().Be(0, "only a DOS 3.3 disk has HELLO");

        string other = Path.Join(_folder, "other");
        Refusal("6502", "game", "--machines", "atari", "--output", other).Should().Contain("The 6502 template has no machine 'atari'");
        string twice = Refusal("6502", "game", "--machines", "apple2,apple2-iiplus", "--output", other);
        twice.Should().Contain("'apple2-iiplus' gives the target apple2-dos again");
        Refusal("6502", "game", "--machines", "apple2:sos", "--output", other).Should().Contain("The 6502 template's apple2 has no environment 'sos'; it has dos33, prodos.");
        Refusal("6502", "game", "--machines", "apple2-ii:prodos", "--output", other).Should().Contain(
            "The 6502 template's apple2 environment prodos does not build for apple2-ii; it builds for apple2-iie-enhanced, apple2-iie, apple2-iiplus.");

        Refusal("6502", "my game", "--output", other).Should().Contain("'my game' cannot name a project");
        Refusal("pdp11", "game", "--output", other).Should().Contain(
            "There is no template 'pdp11'; the templates are 6502, 6809, 8088, tms9900, z80.");

        Run(init: false, "6502").Code.Should().Be(2);

        // A folder where a repository file goes, or a file where one of its folders goes, is refused before anything
        // is written.
        string blocked = Path.Join(_folder, "blocked");
        Directory.CreateDirectory(Path.Join(blocked, ".gitignore"));
        (int code, _, string error) = Run(init: true, "6502", "--name", "game", "--output", blocked);
        code.Should().Be(1);
        error.Should().Contain(".gitignore is a folder; retrocore writes a file there.");
        Directory.EnumerateFileSystemEntries(blocked).Should().HaveCount(1, "nothing but the folder in the way is there");
        Directory.CreateDirectory(Path.Join(_folder, ".git"));
        File.WriteAllText(Path.Join(_folder, ".vscode"), "a file");
        Directory.CreateDirectory(Path.Join(_folder, "below"));
        (code, _, error) = Run(init: true, "6502", "--output", Path.Join(_folder, "below"));
        code.Should().Be(1);
        error.Should().Contain(".vscode is a file; retrocore writes");
        Directory.EnumerateFileSystemEntries(Path.Join(_folder, "below")).Should().BeEmpty("nothing is written when a file is in the way");
        Directory.Exists(other).Should().BeFalse("nothing is written when the project is refused");
    }

    /// <summary>
    ///  <c>retrocore init</c> adds a project in a folder of a repository: its own files there, and the repository's
    ///  files at the root added to, not replaced: the tool pinned beside the tools there, the extension among the
    ///  recommendations, the project among the root's projects, and a workflow of its own that builds it.
    /// </summary>
    [TestMethod]
    public void InitAddsAProjectToARepository()
    {
        Directory.CreateDirectory(Path.Join(_folder, ".git"));
        Write(".config/dotnet-tools.json", """{ "version": 1, "isRoot": true, "tools": { "dotnet-ef": { "version": "9.0.0", "commands": ["dotnet-ef"] } } }""");
        Write(".vscode/extensions.json", """{ "recommendations": ["ms-dotnettools.csharp"] }""");
        Write(".github/workflows/build.yml", "name: Theirs\n");
        Write("retrocore.json", """{ "projects": ["tools"] }""");
        Write("games/greeting/.gitignore", "bin/\n/obj/\n");
        string project = Path.Join(_folder, "games", "greeting");

        (int code, string output, string error) = Run(init: true, "6502", "--machines", "apple2,bbc", "--output", project + Path.DirectorySeparatorChar);
        code.Should().Be(0, error);
        output.Should().Contain("dotnet retrocore build --all --project games/greeting");

        JsonNode tools = ReadJson(Path.Join(_folder, ".config", "dotnet-tools.json"));
        Text(tools, "tools", "dotnet-ef", "version").Should().Be("9.0.0");
        Text(tools, "tools", "retrocore", "version").Should().Be(ProjectScaffold.ToolVersion);
        IEnumerable<string?> recommendations = Texts(ReadJson(Path.Join(_folder, ".vscode", "extensions.json")), "recommendations");
        recommendations.Should().Equal("ms-dotnettools.csharp", "retrocore.retrocore");
        Texts(ReadJson(Path.Join(_folder, "retrocore.json")), "projects").Should().Equal("tools", "games/greeting");

        File.ReadAllText(Path.Join(_folder, ".github", "workflows", "build.yml")).Should().Be("name: Theirs\n");
        string workflow = File.ReadAllText(Path.Join(_folder, ".github", "workflows", "retrocore-games-greeting.yml"));
        workflow.Should().Contain("\nname: Build greeting\n");
        File.ReadAllText(Path.Join(project, "README.md")).Should().Contain("`.github/workflows/retrocore-games-greeting.yml`");
        workflow.Should().Contain("run: dotnet retrocore build --all --project games/greeting\n");
        workflow.Should().Contain("path: games/greeting/artifacts/\n");
        File.ReadAllText(Path.Join(project, ".gitignore")).Should().Be("bin/\n/obj/\nartifacts/\n", "/obj/ ignores obj/ already");

        RetrocoreProject loaded = RetrocoreProject.Load(project);
        loaded.Name.Should().Be("greeting", "the project is named for its folder");
        loaded.Targets.Select(target => target.Name).Should().Equal("apple2-dos", "bbc-dfs");
        foreach (ProjectTarget target in loaded.Targets)
        {
            File.Exists(ProjectBuild.Build(target).Binary).Should().BeTrue(target.Name);
        }

        // A second init there would replace the project's own files, so it is refused; a repository file with comments
        // is kept, with a word on what to add.
        Run(init: true, "6502", "--output", project).Error.Should().Contain("is already there; retrocore writes a project only where none of its files are.");
        Write(".vscode/extensions.json", "// ours\n{ \"recommendations\": [] }");
        Directory.CreateDirectory(Path.Join(_folder, "second"));
        (code, output, error) = Run(init: true, "6502", "--name", "second", "--machines", "pet", "--output", Path.Join(_folder, "second"));
        code.Should().Be(0, error);
        output.Should().Contain("add \"retrocore.retrocore\" to its recommendations yourself");
        output.Should().Contain("already pins retrocore");
        File.ReadAllText(Path.Join(_folder, ".vscode", "extensions.json")).Should().StartWith("// ours");
    }

    /// <summary>
    ///  <c>retrocore init</c> at a repository's root that has a <c>build.yml</c> of its own gives the project a workflow
    ///  of its own name, and its README names that one; a manifest entry for the tool with no version is kept, and the
    ///  command says so rather than that it pins one.
    /// </summary>
    [TestMethod]
    public void InitAtTheRootKeepsTheRepositorysWorkflow()
    {
        Directory.CreateDirectory(Path.Join(_folder, ".git"));
        Write(".github/workflows/build.yml", "name: Theirs\n");
        Write(".config/dotnet-tools.json", """{ "version": 1, "isRoot": true, "tools": { "retrocore": {} } }""");

        (int code, string output, string error) = Run(init: true, "6502", "--name", "greeting", "--machines", "bbc", "--output", _folder);
        code.Should().Be(0, error);
        File.ReadAllText(Path.Join(_folder, ".github", "workflows", "build.yml")).Should().Be("name: Theirs\n");
        string workflow = File.ReadAllText(Path.Join(_folder, ".github", "workflows", "retrocore-greeting.yml"));
        workflow.Should().Contain("run: dotnet retrocore build --all\n");
        File.ReadAllText(Path.Join(_folder, "README.md")).Should().Contain("`.github/workflows/retrocore-greeting.yml`, at the repository's root");
        output.Should().Contain("its retrocore entry gives no version");
    }

    /// <summary>
    ///  <c>retrocore new --list --json</c> gives each template's families, their environments and machines, for tools
    ///  to read.
    /// </summary>
    [TestMethod]
    public void ListGivesTheTemplatesAsJson()
    {
        (int code, string output, string error) = Run(init: false, "--list", "--json");
        code.Should().Be(0, error);
        JsonNode list = JsonNode.Parse(output) ?? throw new AssertFailedException("No list.");
        Text(list, "version").Should().Be(ProjectScaffold.ToolVersion);
        Text(list, "templates", 0, "name").Should().Be("6502");
        Text(list, "templates", 0, "cpu").Should().Be("6502");
        JsonNode apple2 = At(list, "templates", 0, "families", 1);
        Text(apple2, "name").Should().Be("apple2");
        Text(apple2, "target").Should().Be("apple2-dos");
        Texts(apple2, "machines").Should().Equal("apple2-iie-enhanced", "apple2-iie", "apple2-iiplus", "apple2-ii");
        Text(apple2, "environments", 0, "environment").Should().Be("dos33");
        JsonNode prodos = At(apple2, "environments", 1);
        Text(prodos, "environment").Should().Be("prodos");
        Text(prodos, "machine").Should().Be("apple2-iiplus");
        Text(prodos, "target").Should().Be("apple2-prodos");
        Texts(prodos, "machines").Should().Equal("apple2-iie-enhanced", "apple2-iie", "apple2-iiplus");

        (code, output, _) = Run(init: false, "--list");
        code.Should().Be(0);
        output.Should().Contain("6502: 6502 assembly");
        output.Should().Contain("  pet: pet-basic (pet4032, basic); machines pet2001-basic2, pet2001, pet4032, pet4032-business");
        output.Should().Contain("  apple2:prodos: apple2-prodos (apple2-iiplus, prodos); machines apple2-iie-enhanced, apple2-iie, apple2-iiplus");
    }

    /// <summary>
    ///  The 6809 and Z80 templates' sources are their samples', file for file, which <see cref="ProjectLaunchTests"/>
    ///  boots on each target, so a change to one is made to the other.
    /// </summary>
    /// <param name="name">The template, named as its folder and its sample's.</param>
    [TestMethod]
    [DataRow("6809")]
    [DataRow("z80")]
    public void ATemplatesSourcesAreItsSamples(string name)
    {
        string template = Path.Join(ProjectTemplate.DefaultRoot, name, "src");
        string sample = Path.Join(RepositoryRoot(), "sample", name, "src");
        static string[] Files(string folder) =>
            [.. Directory.EnumerateFiles(folder, "*", SearchOption.AllDirectories).Select(file => Path.GetRelativePath(folder, file).Replace('\\', '/')).Order(StringComparer.Ordinal)];

        Files(template).Should().Equal(Files(sample));
        foreach (string file in Files(sample))
        {
            File.ReadAllText(Path.Join(template, file)).Should().Be(File.ReadAllText(Path.Join(sample, file)), $"{name}'s src/{file} is the sample's");
        }
    }

    /// <summary>
    ///  A family named alone is its first environment on the machine its name means there, which that environment may
    ///  give: here the TRS-80's <c>cpm</c>, on the Model 4, though the family's own machine is the Model I. A family
    ///  that gives an environment or a suffix twice is refused as its template loads.
    /// </summary>
    [TestMethod]
    public void AFamilysFirstEnvironmentMayGiveItsOwnMachine()
    {
        string templates = Path.Join(_folder, "templates");
        Write("templates/common/README.md", "# {{name}}\n");
        Write("templates/z80/template.json", """
            {
              "description": "Z80", "cpu": "z80", "sources": ["src/*.s"],
              "families": {
                "trs80": {
                  "machine": "trs80-model1-level2",
                  "environments": [
                    { "environment": "cpm", "suffix": "cpm", "machine": "trs80-model4" },
                    { "environment": "level2", "suffix": "level2" }
                  ]
                }
              }
            }
            """);

        (int code, string output, string error) = Run(templates, "z80", "game", "--machines", "trs80,trs80:level2", "--output", Path.Join(_folder, "game"));
        code.Should().Be(0, error);
        output.Should().Contain("game: 2 targets, trs80-cpm, trs80-level2.");
        string project = File.ReadAllText(Path.Join(_folder, "game", RetrocoreProject.FileName));
        project.Should().Contain("\"trs80-cpm\": { \"machine\": \"trs80-model4\", \"environment\": \"cpm\" }");
        project.Should().Contain("\"trs80-level2\": { \"machine\": \"trs80-model1-level2\", \"environment\": \"level2\" }");

        Write("templates/z80/template.json", """
            {
              "description": "Z80", "cpu": "z80", "sources": ["src/*.s"],
              "families": {
                "trs80": {
                  "machine": "trs80-model3",
                  "environments": [{ "environment": "level2", "suffix": "x" }, { "environment": "trsdos", "suffix": "x" }]
                }
              }
            }
            """);

        (code, _, error) = Run(templates, "--list");
        code.Should().Be(1);
        error.Should().Contain("family 'trs80' gives an environment or a suffix twice.");
    }

    private static string RepositoryRoot()
    {
        string? root = AppContext.BaseDirectory;
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        return root ?? throw new InvalidOperationException("The repository root was not found.");
    }

    private static (int Code, string Output, string Error) Run(string templates, params string[] args)
    {
        using StringWriter output = new();
        using StringWriter error = new();
        int code = NewCommand.Run(init: false, args, output, error, templates);
        return (code, output.ToString(), error.ToString());
    }

    private static (int Code, string Output, string Error) Run(bool init, params string[] args)
    {
        using StringWriter output = new();
        using StringWriter error = new();
        int code = NewCommand.Run(init, args, output, error);
        return (code, output.ToString(), error.ToString());
    }

    // The node at a path of names and indexes.
    private static JsonNode At(JsonNode node, params object[] path)
    {
        JsonNode? current = node;
        foreach (object step in path)
        {
            current = step is int index ? current?[index] : current?[(string)step];
        }

        return current ?? throw new AssertFailedException($"No {string.Join("/", path)} in {node.ToJsonString()}.");
    }

    private static string? Text(JsonNode node, params object[] path) => (string?)At(node, path);

    private static IEnumerable<string?> Texts(JsonNode node, params object[] path) =>
        At(node, path).AsArray().Select(item => (string?)item);

    private static JsonNode ReadJson(string file) =>
        JsonNode.Parse(File.ReadAllText(file)) ?? throw new AssertFailedException($"{file} holds no JSON.");

    private static string Refusal(params string[] args)
    {
        (int code, _, string error) = Run(init: false, args);
        code.Should().Be(1, error);
        return error;
    }

    private static List<string> Files(string folder) =>
        [.. Directory.EnumerateFiles(folder, "*", SearchOption.AllDirectories).Select(file => Path.GetRelativePath(folder, file).Replace('\\', '/'))];

    private void Write(string path, string text)
    {
        string file = Path.Join(_folder, path);
        Directory.CreateDirectory(Path.GetDirectoryName(file) ?? _folder);
        File.WriteAllText(file, text);
    }
}
