// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Z80;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Commodore;
using System.Collections.Concurrent;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's ROM sources keep their <c>;;</c> documentation free of placement errors, broken links and
///  malformed sections.
/// </summary>
[TestClass]
public class SdkDocumentationTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    // What takes long to find and stays the same for a whole run: the SDK's modules' documentation, and the root the
    // editor reads each file through, for which it reads every source in the folders near the file.
    private static readonly Lazy<List<DocumentationSet>> s_sets = new(ReadSets);
    private static readonly ConcurrentDictionary<string, string> s_roots = new(StringComparer.Ordinal);

    /// <summary>
    ///  Every SDK source passes the documentation lint, with links reaching the other SDK modules.
    /// </summary>
    [TestMethod]
    public void SdkDocumentationIsClean()
    {
        List<DocumentationSet> sets = Sets();
        List<string> problems = [];
        foreach (DocumentationSet set in sets)
        {
            DocumentationResolver resolver = new(
                set,
                sets,
                isDirective: name => DirectiveDocs.Describe(name) is not null,
                isInstruction: InstructionDocs.IsMnemonic);

            problems.AddRange(resolver.Lint().Select(problem =>
                $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Text}"));
        }

        problems.Should().BeEmpty($"the lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  AppleSoft's documentation references resolve for each ROM variant.
    /// </summary>
    /// <param name="model">The Apple II model.</param>
    [TestMethod]
    [DataRow(Apple2Model.IIPlus)]
    [DataRow(Apple2Model.IIe)]
    [DataRow(Apple2Model.IIeEnhanced)]
    public void AppleSoftDocumentationIsCleanForEachModel(Apple2Model model)
    {
        AssemblyResult result = SdkModules.AssembleAppleSoft(SdkModules.AppleSoftPath(s_inputs), model);
        DocumentationSet basic = Set(result, "AppleSoft");
        foreach (string name in (string[])
            ["FADD", "NORMAL", "SHIFTR", "FONE", "LOGCN2", "LOG", "Functions::Log::MultiplyByLogOfTwo", "FMULT", "FDIV", "MOVFM", "MOVMF", "ROUND", "SIGN", "FCOMP",
             "QINT", "INT", "FIN", "FINEDG", "NZ9999", "FOUT", "FHALF", "FOUTBL", "SQR", "EXPCON", "EXP",
             "POLY", "RND", "RMULZC", "SIN", "Functions::Tan::ToDividePacked", "SINCON", "ATN", "ATNCON"])
        {
            basic.FindTopic(name).Should().NotBeNull($"the shared macro must retain {name}'s documentation");
        }

        DocumentationResolver resolver = new(
            basic,
            Sets().Where(set => set.Module != "AppleSoft"),
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        var problems = resolver.Check();
        problems.Should().BeEmpty($"AppleSoft documentation must resolve for {model}");
    }

    /// <summary>
    ///  Each native PET BASIC listing resolves its documentation against its own build.
    /// </summary>
    /// <param name="model">The PET model.</param>
    /// <param name="original">Whether BASIC 1 or 4 uses its original first chip.</param>
    [TestMethod]
    [DataRow(PetModel.Pet2001, false)]
    [DataRow(PetModel.Pet2001, true)]
    [DataRow(PetModel.Pet2001Basic2, false)]
    [DataRow(PetModel.Pet4032, false)]
    [DataRow(PetModel.Pet4032, true)]
    public void PetBasicDocumentationIsClean(PetModel model, bool original)
    {
        AssemblyResult result = PetSdkModules.AssembleBasic(
            Path.Join(s_inputs, "Commodore"), model, original, BasicSourceKind.Native);

        DocumentationSet basic = Set(result, "PetBasic");
        DocumentationResolver resolver = new(
            basic,
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        var problems = resolver.Check();
        problems.Should().BeEmpty(string.Join(Environment.NewLine, problems.Select(problem =>
            $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Message}")));
    }

    /// <summary>
    ///  Every SDK source passes the lint as the editor runs it: each module's root assembled with the files it
    ///  includes, with links reaching the other modules under the names the editor gives them. The sources are
    ///  checked both as the SDK's own copy and as a repository copy opened beside it, which stands in for the
    ///  SDK's module of the same name.
    /// </summary>
    [TestMethod]
    public void SdkDocumentationIsCleanInTheEditor()
    {
        List<SourceAnalysis> sdk = [.. SdkRoots(s_inputs).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        HashSet<string> problems = [];
        foreach (SourceAnalysis analysis in sdk) { problems.UnionWith(Problems(analysis, sdk, "SDK")); }

        string repository = Directory.CreateTempSubdirectory().FullName;
        try
        {
            foreach (string folder in s_sdkFolders)
            {
                // A module's parts may be in a folder of their own, as the Monitor's are.
                string source = Path.Join(s_inputs, folder);
                foreach (string file in Directory.EnumerateFiles(source, "*", SearchOption.AllDirectories))
                {
                    string copy = Path.Join(repository, folder, Path.GetRelativePath(source, file));
                    Directory.CreateDirectory(Path.GetDirectoryName(copy) ?? repository);
                    File.Copy(file, copy);
                }
            }

            File.Copy(Path.Join(s_inputs, "Apple2", "BlockController.rom.asm"), Path.Join(repository, "Apple2", "BlockController.rom.asm"));
            File.Copy(Path.Join(s_inputs, "Apple2", "ProDosBlockDevice.asm"), Path.Join(repository, "Apple2", "ProDosBlockDevice.asm"));
            foreach (string root in SdkRoots(repository))
            {
                problems.UnionWith(Problems(SourceAnalysis.Assemble(root, _ => null), sdk, "repository"));
            }
        }
        finally
        {
            Directory.Delete(repository, recursive: true);
        }

        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems.Order())}");
    }

    /// <summary>
    ///  The IIe equates use ROM as a word, not the Apple III boot ROM's definition of that name.
    /// </summary>
    [TestMethod]
    public void IIeEquatesCanExcludeRomAsAnUnlinkedName()
    {
        SourceAnalysis monitor = SourceAnalysis.Assemble(Path.Join(s_inputs, "Apple2", "System", "Monitor.asm"), _ => null);
        SourceAnalysis apple3 = SourceAnalysis.Assemble(Path.Join(s_inputs, "Apple3", "BootRom.asm"), _ => null);
        DocumentationResolver resolver = new(monitor.Documentation, [apple3.Documentation])
        {
            EnabledRules = [DocumentationRules.UnlinkedName]
        };

        DocumentationTopic equate = monitor.Documentation.Find("LanguageCardRomOnly")
            ?? throw new AssertFailedException("The IIe's language card ROM switch is not documented.");

        DocumentationTopic rom = apple3.Documentation.Find("ROM")
            ?? throw new AssertFailedException("The Apple III's ROM flag is not documented.");

        resolver.Resolve(equate, "ROM").Topic.Should().BeSameAs(rom);

        static bool RomInIIeEquates(DocumentationDiagnostic diagnostic) =>
            Path.GetFileName(diagnostic.Path) == "IIeEquates.asm"
                && diagnostic.Rule == DocumentationRules.UnlinkedName
                && diagnostic.Name == "ROM";

        resolver.Check().Where(RomInIIeEquates).Should().NotBeEmpty();
        DocumentationResolver configured = new(monitor.Documentation, [apple3.Documentation])
        {
            IgnoreUnlinkedName = (_, name) => name == "ROM",
            EnabledRules = [DocumentationRules.UnlinkedName]
        };

        configured.Lint().Where(RomInIIeEquates).Should().BeEmpty();
    }

    /// <summary>
    ///  The TRS-80's ROM sources pass the lint as the editor runs it, Z80 registers and conditions included.
    ///  <c>Model3.asm</c> includes <c>Level2.asm</c>, so the editor reads Level II with the Model III's blocks; it is
    ///  checked on its own too, as the Model I's ROM.
    /// </summary>
    [TestMethod]
    public void Trs80DocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Trs80");
        List<string> roots = SourceIncludes.Roots(folder);
        string[] names = [.. roots.Select(root => Path.GetFileName(root))];
        names.Should().Contain(["Level1.asm", "Model3.asm", "Model4PBoot.asm", "Model2Boot.asm"]);
        names.Should().NotContain("Level2.asm");
        roots.Add(Path.GetFullPath(Path.Join(folder, "Level2.asm")));
        List<SourceAnalysis> sdk = [.. roots.Select(file => SourceAnalysis.Assemble(file, _ => null))];
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];
        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    // Sources another source includes that are also whole programs of their own, checked as roots too.
    private static readonly string[] s_includedRoots = ["Level2.asm"];

    // Each sample folder's machine project, whose sources its links reach.
    private static readonly Dictionary<string, string> s_sampleMachines = new()
    {
        ["6809"] = "Retrocore.Machines.Coco",
        ["adlib"] = "Retrocore.Machines.Pc",
        ["mt32"] = "Retrocore.Machines.Pc",
        ["vga"] = "Retrocore.Machines.Pc",
        ["adventure"] = "Retrocore.Machines.Apple2",
        ["atari"] = "Retrocore.Machines.Atari",
        ["basic-menu"] = "Retrocore.Machines.Apple2",
        ["basic-menu-bbc"] = "Retrocore.Machines.Acorn",
        ["basic-menu-coco"] = "Retrocore.Machines.Coco",
        ["basic-menu-commodore"] = "Retrocore.Machines.Commodore",
        ["basic-menu-trs80"] = "Retrocore.Machines.Trs80",
        ["bbc"] = "Retrocore.Machines.Acorn",
        ["coco"] = "Retrocore.Machines.Coco",
        ["iie"] = "Retrocore.Machines.Apple2",
        ["portable"] = "Retrocore.Machines.Apple2",
        ["portable-6809"] = "Retrocore.Machines.Coco",
        ["portable-8088"] = "Retrocore.Machines.Pc",
        ["portable-tms9900"] = "Retrocore.Machines.Ti99",
        ["portable-z80"] = "Retrocore.Machines.Trs80",
        ["project"] = "Retrocore.Machines.Apple2",
        ["softcard"] = "Retrocore.Machines.Apple2",
        ["trs80"] = "Retrocore.Machines.Trs80",
        ["z80"] = "Retrocore.Machines.Trs80"
    };

    // The project whose sources each template's links reach: one of its machines', as a sample's.
    private static readonly Dictionary<string, string> s_templateMachines = new()
    {
        ["6502"] = "Retrocore.Machines.Apple2",
        ["6809"] = "Retrocore.Machines.Coco",
        ["8088"] = "Retrocore.Machines.Pc",
        ["tms9900"] = "Retrocore.Machines.Ti99",
        ["z80"] = "Retrocore.Machines.Trs80"
    };

    /// <summary>
    ///  Every assembly source in the repository passes the lint as the editor runs it: each project's sources,
    ///  its ROMs and software together, and each sample with its machine's. It names no source folder, so a new
    ///  source is checked as soon as it is added. A file another source includes is checked as the editor sees it,
    ///  through the source the editor reads it in.
    /// </summary>
    [TestMethod]
    public void EveryRepositorySourceIsCleanInTheEditor()
    {
        string repository = RepositoryRoot();
        string src = Path.Join(repository, "src");
        string[] projectFolders = [.. Directory.EnumerateDirectories(src)];
        Dictionary<string, HashSet<string>> projectRoots = [];
        foreach (string project in projectFolders)
        {
            projectRoots[Path.GetFileName(project)] = [with(StringComparer.OrdinalIgnoreCase)];
        }

        foreach (string project in projectFolders)
        {
            foreach (string root in Sources(project))
            {
                string owner = Path.GetRelativePath(src, root).Split(Path.DirectorySeparatorChar)[0];
                if (!projectRoots.TryGetValue(owner, out HashSet<string>? roots))
                {
                    roots = projectRoots[Path.GetFileName(project)];
                }

                roots.Add(root);
            }
        }

        Dictionary<string, List<SourceAnalysis>> projects = projectRoots.ToDictionary(
            pair => pair.Key,
            pair => pair.Value.Select(file => SourceAnalysis.Assemble(file, _ => null)).ToList());

        List<string> problems = [];
        foreach ((string name, List<SourceAnalysis> sources) in projects)
        {
            List<SourceAnalysis> machineSources = name == "Retrocore.Machines.Apple2"
                ? [.. sources.Where(source =>
                    !Path.GetFileName(source.Root).Equals("applesoft.mac", StringComparison.OrdinalIgnoreCase))]
                : sources;

            foreach (SourceAnalysis analysis in sources)
            {
                List<SourceAnalysis> linked = Path.GetFileName(analysis.Root).Equals("applesoft.mac", StringComparison.OrdinalIgnoreCase)
                    ? sources
                    : machineSources;

                problems.AddRange(OwnProblems(analysis, linked, name));
            }
        }

        foreach (string sample in Directory.EnumerateDirectories(Path.Join(repository, "sample")))
        {
            List<string> roots = Sources(sample);
            if (roots.Count == 0) { continue; }
            string folder = Path.GetFileName(sample);
            s_sampleMachines.Should().ContainKey(folder, $"sample/{folder}'s links need its machine's project in s_sampleMachines");
            List<SourceAnalysis> sources = [.. roots.Select(file => SourceAnalysis.Assemble(file, _ => null))];
            List<SourceAnalysis> reach = [.. sources, .. projects[s_sampleMachines[folder]]];
            problems.AddRange(sources.SelectMany(analysis => OwnProblems(analysis, reach, $"sample/{folder}")));
        }

        // The templates retrocore new copies into a project, whose sources they become.
        foreach (string template in Directory.EnumerateDirectories(Path.Join(repository, "sdk", "1", "templates")))
        {
            List<string> roots = Sources(template);
            if (roots.Count == 0) { continue; }
            string folder = Path.GetFileName(template);
            s_templateMachines.Should().ContainKey(folder, $"sdk/1/templates/{folder}'s links need its machine's project in s_templateMachines");
            List<SourceAnalysis> sources = [.. roots.Select(file => SourceAnalysis.Assemble(file, _ => null))];
            List<SourceAnalysis> reach = [.. sources, .. projects[s_templateMachines[folder]]];
            string name = $"sdk/1/templates/{folder}";
            problems.AddRange(sources.SelectMany(analysis => OwnProblems(analysis, reach, name)));
        }

        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems.Order())}");
    }

    // A folder's roots, with the included sources that are whole programs too, leaving out build output.
    private static List<string> Sources(string folder)
    {
        string bin = $"{Path.DirectorySeparatorChar}bin{Path.DirectorySeparatorChar}";
        string obj = $"{Path.DirectorySeparatorChar}obj{Path.DirectorySeparatorChar}";
        List<string> roots = [.. SourceIncludes.Roots(folder)
            .Where(file => !file.Contains(bin, StringComparison.Ordinal) && !file.Contains(obj, StringComparison.Ordinal))];

        // The shared BASIC files are included by roots in other projects; lint them in those assemblies.
        if (Path.GetFileName(folder).Equals("Retrocore.Basic", StringComparison.OrdinalIgnoreCase))
        {
            string shared = Path.GetFullPath(Path.Join(folder, "Roms", "Microsoft6502Basic"));
            roots = [.. roots.Select(file => string.Equals(Path.GetDirectoryName(file), shared, StringComparison.OrdinalIgnoreCase)
                ? SourceIncludes.RootOf(file)
                : file).Distinct(StringComparer.OrdinalIgnoreCase)];
        }

        foreach (string name in s_includedRoots)
        {
            roots.AddRange(Directory.EnumerateFiles(folder, name, SearchOption.AllDirectories).Select(Path.GetFullPath));
        }

        return roots;
    }

    // The problems in a root and in the files the editor reads through it.
    private static IEnumerable<string> OwnProblems(SourceAnalysis analysis, List<SourceAnalysis> others, string label)
    {
        DocumentationResolver resolver = new(
            analysis.Documentation,
            analysis.OtherModules(others).Select(other => other.Documentation),
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        // The static analyses, as the editor runs them after the documentation.
        List<DocumentationDiagnostic> analyses = new AnalysisLint().Check(
            analysis.Result,
            analysis.Documentation,
            analysis.OtherModules(others).Select(other => other.Documentation));

        string root = Path.GetFullPath(analysis.Root);
        string folder = Path.GetDirectoryName(root) ?? "";
        return resolver.Lint(
                [.. analyses, .. AssemblyLint.Warnings(analysis.Result)],
                [.. DocumentationRules.AnalysisRules, .. DocumentationRules.AssemblerRules])
            .Where(problem => !SkippedAnalysisExclusion(problem, analysis.Result))
            .Where(problem => Path.GetFullPath(problem.Path) == root || RootOf(Path.GetFullPath(problem.Path)) == root)
            .Select(problem => $"{label} {Path.GetRelativePath(folder, problem.Path)}:{problem.Line + 1}: {problem.Text}");
    }

    private static string RootOf(string path) => s_roots.GetOrAdd(path, SourceIncludes.RootOf);

    /// <summary>
    ///  Every source the language server indexes fits the image it uses.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task EverySdkRootIndexesWithoutAssemblyErrors()
    {
        SdkIndex index = SdkIndex.For(SdkModules.RomDirectory);
        await index.Completion;
        SourceAnalysis[] analyses = index.Analyses();
        analyses.Should().NotBeEmpty();
        analyses.Select(analysis => analysis.Root).Should().Contain(SourceIncludes.Roots(SdkModules.RomDirectory));
        string[] failures = [.. analyses.Where(analysis => !analysis.Result.Success)
            .Select(analysis => $"{Path.GetRelativePath(SdkModules.RomDirectory, analysis.Root)}: "
                + $"{analysis.Result.Diagnostics.Count} diagnostics; {analysis.Result.Diagnostics[0].Message}")];

        int errors = analyses.Sum(analysis => analysis.Result.Diagnostics.Count);
        Console.WriteLine($"SDK index: {analyses.Length} roots, {errors} errors.");
        failures.Should().BeEmpty(
            $"roots that need other bounds must declare them with '; retrocore: sdk-image=$origin, $size'.{Environment.NewLine}"
                + string.Join(Environment.NewLine, failures));
    }

    /// <summary>
    ///  Opening the SDK's TOS source uses its declared ROM layout.
    /// </summary>
    [TestMethod]
    public void SdkTosHasRomAddresses()
    {
        string path = Path.Join(SdkModules.RomDirectory, "AtariST", "Tos.asm");
        SourceAnalysis analysis = SourceAnalysis.Assemble(path, _ => null);
        analysis.Result.Success.Should().BeTrue();
        analysis.Documentation.Symbols["ROM_START"].Should().Be(0xFC_0000);
    }

    /// <summary>
    ///  A user source named like an SDK ROM keeps its own CPU and layout, even in a similarly named directory.
    /// </summary>
    /// <param name="folder">The user's folder name.</param>
    /// <param name="file">The user's file name.</param>
    /// <param name="text">The source in the editor.</param>
    /// <param name="address">The address of its label.</param>
    [TestMethod]
    [DataRow("AtariST", "BootRom.asm", ".cpu M68000\n.org $1000\nStart:\n    nop\n", 0x1000)]
    [DataRow("AtariST", "Tos.asm", "Start:\n    nop\n", 0)]
    [DataRow("Macintosh", "PlusRom.asm", ".cpu M68000\nStart:\n    nop\n", 0)]
    [DataRow("Macintosh", "PlusRom.asm", ".cpu M68000\nStart:\n    nop\n; retrocore: sdk-image=$400000, $20000\n", 0)]
    public void UserSourcesNamedLikeSdkRomsKeepTheirLayout(string folder, string file, string text, int address)
    {
        string path = Path.Join(SdkModules.RomDirectory + "-user", folder, file);
        SourceAnalysis analysis = SourceAnalysis.Assemble(path, candidate => candidate == path ? text : null);
        analysis.Result.Success.Should().BeTrue();
        analysis.Result.Symbols["Start"].Should().Be(address);
    }

    // An exclusion of the analyses' or the assembler's rules on a line conditional assembly left out, which the editor
    // does not report unused, as nothing there was checked.
    private static bool SkippedAnalysisExclusion(DocumentationDiagnostic problem, AssemblyResult result)
    {
        if (problem.Rule != DocumentationRules.Exclusion || problem.Name is not { } written) { return false; }
        string rule = written.Split(':')[0];
        return (DocumentationRules.AnalysisRules.Contains(rule) || DocumentationRules.AssemblerRules.Contains(rule))
            && result.SkippedLines?.IsAssembled(problem.Path, problem.Line) == false;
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

    /// <summary>
    ///  The Apple III's ROM source passes the lint as the editor runs it, with its equates file.
    /// </summary>
    [TestMethod]
    public void Apple3DocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Apple3");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        sdk.Select(analysis => Path.GetFileName(analysis.Root)).Should().Contain("BootRom.asm");
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];
        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The Apple-1's sources pass the lint as the editor runs it: the Woz Monitor, the cassette interface, the
    ///  character generator and Apple-1 BASIC.
    /// </summary>
    [TestMethod]
    public void Apple1DocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Apple1");
        List<SourceAnalysis> sdk =
        [
            .. SourceIncludes.Roots(folder)
                .Concat(SourceIncludes.Roots(Path.Join(folder, "Basic")))
                .Select(file => SourceAnalysis.Assemble(file, _ => null))
        ];

        string[] names = [.. sdk.Select(analysis => Path.GetFileName(analysis.Root))];
        names.Should().Contain(["WozMonitor.asm", "Aci.asm", "Basic.asm"]);
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];
        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The Color Computer's ROM sources pass the lint as the editor runs it, 6809 registers and flags included, and so do
    ///  the builds of Disk BASIC and DragonDOS for the CP 450, the CD-6809 and Tandy's controller on a Dragon.
    /// </summary>
    [TestMethod]
    public void CocoDocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Coco");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        string[] names = [.. sdk.Select(analysis => Path.GetFileName(analysis.Root))];
        names.Should().Contain("ColorBasic.asm");
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];

        // The editor takes the values that the sources have as their usual ones, so the other builds get theirs in place.
        string disk = Path.Join(folder, "DiskBasic.asm");
        string clones = Path.Join(folder, "CloneEquates.asm");
        string dragon = Path.Join(folder, "Dragon", "DragonDos.asm");
        Build("CP 450", disk, (clones, "CLONE = CLONE_NONE", "CLONE = CLONE_CP400"));
        Build("CD-6809", disk, (clones, "CLONE = CLONE_NONE", "CLONE = CLONE_CD6809"), (disk, "VERSION = 11", "VERSION = 10"));
        Build("SuperDOS", dragon, (dragon, "SUPERDOS = 0", "SUPERDOS = 1"));

        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");

        void Build(string name, string root, params (string Path, string Usual, string Other)[] changes)
        {
            Dictionary<string, string> texts = [];
            foreach ((string path, string usual, string other) in changes)
            {
                string text = File.ReadAllText(path);
                text.Should().Contain(usual);
                texts[path] = text.Replace(usual, other, StringComparison.Ordinal);
            }

            SourceAnalysis analysis = SourceAnalysis.Assemble(root, path => texts.GetValueOrDefault(path));
            problems.AddRange(OwnProblems(analysis, [analysis, .. sdk.Where(source => source.Root != analysis.Root)], name).Order());
        }
    }

    /// <summary>
    ///  The Kaypro II's sources, its ROMs' and MBASIC's modules, pass the lint as the editor runs it.
    /// </summary>
    [TestMethod]
    public void KayproDocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Kaypro");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        string[] names = [.. sdk.Select(analysis => Path.GetFileName(analysis.Root))];
        names.Should().Contain(["Kaypro2.asm", "Kaypro2CharacterGenerator.asm", "Mbasic.asm", "KayproBootRecord.asm", "Ccp.asm", "Bdos.asm", "KayproBios.asm"]);
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];
        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The MSX's sources, its BIOS and BASIC, their extension, its disk interface's ROM, MSX-DOS2, the CX5M's FM unit's and
    ///  the Panasonics' Kanji driver, FM music and characters, pass the lint as the editor runs it, as each computer's build.
    /// </summary>
    [TestMethod]
    public void MsxDocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Msx");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        string[] roots =
        [
            "DiskRom.asm", "ExtensionRom.asm", "FmMusic.asm", "FmUnit.asm", "KanjiCharacters.asm", "KanjiDriver.asm",
            "Msx.asm", "MsxDos2.asm"
        ];

        sdk.Select(analysis => Path.GetFileName(analysis.Root)).Should().BeEquivalentTo(roots);
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];

        // The editor takes the computer that the source has as its usual one, so the others get theirs in its place.
        AddBuilds("Msx.asm", "MODEL", 0, 1, 2, 3, 4, 5);
        AddBuilds("ExtensionRom.asm", "MODEL", 3, 4, 5);
        AddBuilds("DiskRom.asm", "DRIVER", 0, 1, 2, 3);
        AddBuilds("KanjiDriver.asm", "MODEL", 4, 5);
        AddBuilds("FmMusic.asm", "MODEL", 4, 5);

        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");

        void AddBuilds(string name, string symbol, int usualValue, params int[] values)
        {
            string root = Path.Join(folder, name);
            string usual = $"{symbol} = {usualValue}\n";
            string text = File.ReadAllText(root).ReplaceLineEndings("\n");
            text.Should().Contain(usual);
            SourceAnalysis[] others = [.. sdk.Where(analysis => Path.GetFileName(analysis.Root) != name)];
            foreach (int value in values)
            {
                string other = text.Replace(usual, $"{symbol} = {value}\n", StringComparison.Ordinal);
                SourceAnalysis analysis = SourceAnalysis.Assemble(root, path => path == root ? other : null);
                problems.AddRange(Problems(analysis, [analysis, .. others], $"{name} {symbol} {value}").Order());
            }
        }
    }

    /// <summary>
    ///  The Amstrad CPC's sources, its firmware, BASIC and disk interface's ROM, pass the lint as the editor runs it, the
    ///  first two as each computer's build.
    /// </summary>
    [TestMethod]
    public void CpcDocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Cpc");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        sdk.Select(analysis => Path.GetFileName(analysis.Root)).Should().BeEquivalentTo(["Amsdos.asm", "Basic.asm", "Firmware.asm"]);
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];

        // The editor takes the computer that the source has as its usual one, so the others get theirs in its place. The
        // disk interface's ROM is the same for all.
        const string Usual = "MODEL = 6128\n";
        foreach (string root in sdk.Select(analysis => analysis.Root).Where(root => Path.GetFileName(root) != "Amsdos.asm"))
        {
            string text = File.ReadAllText(root).ReplaceLineEndings("\n");
            text.Should().Contain(Usual);
            foreach (int model in new[] { 464, 664 })
            {
                string other = text.Replace(Usual, $"MODEL = {model}\n", StringComparison.Ordinal);
                SourceAnalysis analysis = SourceAnalysis.Assemble(root, path => path == root ? other : null);
                problems.AddRange(Problems(analysis, [analysis], $"MODEL {model}").Order());
            }
        }

        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The Spectrums' sources pass the lint as the editor runs it: 48 BASIC, the 128's ROM 0, the +3's ROMs 0 to 2 and
    ///  the ZX Interface 1's. The first two do as each model's too, and the last one as its first version.
    /// </summary>
    [TestMethod]
    public void SpectrumDocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Spectrum");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        sdk.Select(analysis => Path.GetFileName(analysis.Root)).Should().BeEquivalentTo(
            ["Spectrum.asm", "Spectrum128.asm", "Plus3Editor.asm", "Plus3Syntax.asm", "Plus3Dos.asm", "Interface1.asm"]);

        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, [analysis], "SDK")).Order()];

        // The editor takes the machine that the source has as its usual one, so the others get theirs in its place.
        foreach ((string file, string symbol, int usual, int number) in new[]
        {
            ("Spectrum.asm", "MODEL", 0, 1),
            ("Spectrum.asm", "MODEL", 0, 2),
            ("Spectrum.asm", "MODEL", 0, 3),
            ("Spectrum128.asm", "MODEL", 1, 2),
            (Path.Join("Interface1", "Interface1.asm"), "VERSION", 2, 1)
        })
        {
            string root = Path.Join(folder, file);
            string text = File.ReadAllText(root).ReplaceLineEndings("\n");
            text.Should().Contain($"{symbol} = {usual}\n");
            string other = text.Replace($"{symbol} = {usual}\n", $"{symbol} = {number}\n", StringComparison.Ordinal);
            SourceAnalysis analysis = SourceAnalysis.Assemble(root, path => path == root ? other : null);
            problems.AddRange(Problems(analysis, [analysis], $"{file} {symbol} {number}").Order());
        }

        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The ZX80's and ZX81's sources pass the lint as the editor runs it, the ZX81's as each version of the ROM.
    /// </summary>
    [TestMethod]
    public void Zx81DocumentationIsCleanInTheEditor()
    {
        const string Usual = "VERSION = 3\n";
        string folder = Path.Join(s_inputs, "Zx81");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        sdk.Select(analysis => Path.GetFileName(analysis.Root)).Should().BeEquivalentTo(["Zx80.asm", "Zx81.asm"]);
        string root = sdk.Single(analysis => Path.GetFileName(analysis.Root) == "Zx81.asm").Root;
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, [analysis], "SDK")).Order()];

        // The editor takes the version that the source has as its usual one, so the others get theirs in its place.
        string text = File.ReadAllText(root).ReplaceLineEndings("\n");
        text.Should().Contain(Usual);
        foreach (int version in new[] { 1, 2, 4 })
        {
            string other = text.Replace(Usual, $"VERSION = {version}\n", StringComparison.Ordinal);
            SourceAnalysis analysis = SourceAnalysis.Assemble(root, path => path == root ? other : null);
            problems.AddRange(Problems(analysis, [analysis], $"VERSION {version}").Order());
        }

        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The Jupiter Ace's source passes the lint as the editor runs it.
    /// </summary>
    [TestMethod]
    public void JupiterAceDocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "JupiterAce");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        sdk.Select(analysis => Path.GetFileName(analysis.Root)).Should().Equal("JupiterAce.asm");
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];
        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The Atari ST's sources, its boot ROM, its keyboard's program and TOS, pass the lint as the editor runs it, and TOS
    ///  does as each of its versions.
    /// </summary>
    [TestMethod]
    public void AtariStDocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "AtariST");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        string[] names = [.. sdk.Select(analysis => Path.GetFileName(analysis.Root))];
        names.Should().BeEquivalentTo(["BootRom.asm", "IntelligentKeyboard.asm", "Tos.asm"]);
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];

        // The editor takes the version that the source has as its usual one, so the others get theirs in its place.
        const string Usual = "TOS_VERSION = $104";
        string tos = Path.Join(folder, "Tos.asm");
        string text = File.ReadAllText(tos);
        text.Should().Contain(Usual);
        foreach (string version in StSdkModules.TosVersions.Where(version => version != "1.04"))
        {
            string other = text.Replace(
                Usual,
                $"TOS_VERSION = ${version.Replace(".", "", StringComparison.Ordinal)}",
                StringComparison.Ordinal);

            SourceAnalysis analysis = SourceAnalysis.Assemble(tos, path => path == tos ? other : null);
            problems.AddRange(Problems(analysis, [analysis], $"TOS {version}").Order());
        }

        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The sources for the IBM PC, the PC XT, the PC AT and the PCjr, their BIOSes, Cassette BASIC, the adapters' characters, the
    ///  EGA's BIOS, the VGA's and the three hard disk cards', pass the lint as the editor runs it, and the PC's BIOS, the PC AT's and
    ///  Cassette BASIC do as each of their versions.
    /// </summary>
    [TestMethod]
    public void PcDocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Pc");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        sdk.Select(analysis => Path.GetFileName(analysis.Root)).Should().BeEquivalentTo([
            "PcBios.asm",
            "AtBios.asm",
            "RetroBios.asm",
            "CassetteBasic.asm",
            "CharacterRom.asm",
            "PcjrBios.asm",
            "HardDiskBios.asm",
            "FixedDiskBios.asm",
            "FixedDiskBios1985.asm",
            "XtBios.asm",
            "EgaBios.asm",
            "VgaBios.asm"
        ]);

        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];

        // The editor takes the version that a source has as its usual one, so the others get theirs in its place.
        Check(Path.Join(folder, "Bios", "PcBios.asm"), usual: 3, newest: 5);
        Check(Path.Join(folder, "XtBios", "XtBios.asm"), usual: 2, newest: 2);
        Check(Path.Join(folder, "AtBios", "AtBios.asm"), usual: 3);
        Check(Path.Join(folder, "Basic", "CassetteBasic.asm"), usual: 2);
        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");

        void Check(string path, int usual, int newest = 3)
        {
            string text = File.ReadAllText(path).ReplaceLineEndings("\n");
            string line = $"VERSION = {usual}\n";
            text.Should().Contain(line);
            for (int version = 1; version <= newest; version++)
            {
                if (version == usual) { continue; }
                string other = text.Replace(line, $"VERSION = {version}\n", StringComparison.Ordinal);
                SourceAnalysis analysis = SourceAnalysis.Assemble(path, file => file == path ? other : null);
                problems.AddRange(Problems(analysis, [analysis], $"{Path.GetFileName(path)} {version}").Order());
            }
        }
    }

    /// <summary>
    ///  The Tandy 1000's sources pass the lint as the editor runs it, and the BIOS does as the first 1000's too.
    /// </summary>
    [TestMethod]
    public void Tandy1000DocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Tandy1000");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        sdk.Select(analysis => Path.GetFileName(analysis.Root)).Should().BeEquivalentTo(["Tandy1000Bios.asm", "Tandy1000Characters.asm"]);
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];

        // The editor takes the version that the source has as its usual one, so the other gets its own in its place.
        const string Usual = "VERSION = 2\n";
        string bios = Path.Join(folder, "Bios", "Tandy1000Bios.asm");
        string text = File.ReadAllText(bios).ReplaceLineEndings("\n");
        text.Should().Contain(Usual);
        string other = text.Replace(Usual, "VERSION = 1\n", StringComparison.Ordinal);
        SourceAnalysis first = SourceAnalysis.Assemble(bios, path => path == bios ? other : null);
        problems.AddRange(Problems(first, [first], "BIOS 1").Order());

        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The TI-99/4A's sources pass the lint as the editor runs it, the console's do as the TI-99/4's and the 99/4QI's,
    ///  and CorComp's disk controller's does as its version of 1986.
    /// </summary>
    [TestMethod]
    public void Ti99DocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Ti99");
        List<string> problems = [];
        string[] expected =
        [
            "Ti99Basic.asm",
            "Ti99Console.asm",
            "Ti99CorComp.asm",
            "Ti99Disk.asm",
            "Ti99ExtendedBasic.asm",
            "Ti99ExtendedBasicRom.asm",
            "Ti99Hfdc.asm",
            "Ti99Monitor.asm",
            "Ti99Myarc.asm",
            "Ti99PcodeInterpreter.asm",
            "Ti99PcodeSystem.asm",
            "Ti99Rs232.asm",
            "Ti99Speech.asm"
        ];

        ReadOnlySpan<(string, string)> builds =
        [
            ("", ""),
            ("TI99_4 = 0", "TI99_4 = 1"),
            ("QI = 0", "QI = 1"),
            ("CORCOMP = 1989", "CORCOMP = 1986")
        ];

        foreach ((string usual, string other) in builds)
        {
            // The editor takes the console and the version that the source has as its usual one, so the others get theirs
            // in its place.
            string? Open(string path) => usual.Length != 0 && File.Exists(path)
                ? File.ReadAllText(path).ReplaceLineEndings("\n")
                    .Replace($"\n{usual}\n", $"\n{other}\n", StringComparison.Ordinal)
                : null;

            List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, Open))];
            string[] names = [.. sdk.Select(analysis => Path.GetFileName(analysis.Root))];
            names.Should().BeEquivalentTo(expected);
            problems.AddRange(sdk.SelectMany(analysis => Problems(analysis, sdk, $"SDK {other}")).Order());
        }

        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The Coleco sources, OS7 (the ColecoVision's and the Adam's ROM), the Adam's EOS, SmartWriter and SmartBASIC, and
    ///  its ADAMnet master, keyboard, printer, Digital Data Pack and disk drive 6801s' firmware, pass the lint as the
    ///  editor runs it.
    /// </summary>
    [TestMethod]
    public void ColecoDocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Coleco");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        string[] names = [.. sdk.Select(analysis => Path.GetFileName(analysis.Root))];
        names.Should().Contain(["Os7.asm", "Eos.asm", "SmartWriter.asm", "SmartBasic.asm", "Keyboard.asm", "Printer.asm", "DataPack.asm", "Disk.asm", "Master.asm"]);
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];
        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The Model 100's ROM source, its modules included, passes the lint as the editor runs it.
    /// </summary>
    [TestMethod]
    public void Trs80Model100DocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Trs80Model100");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        string[] names = [.. sdk.Select(analysis => Path.GetFileName(analysis.Root))];
        names.Should().Contain("Model100.asm");
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];
        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The Sol-20's ROM source, SOLOS and its modules, passes the lint as the editor runs it.
    /// </summary>
    [TestMethod]
    public void SolDocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Sol");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        sdk.Select(analysis => Path.GetFileName(analysis.Root)).Should().Equal("Solos.asm");
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];
        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The Altair's boot PROMs, and that of the North Star card it can hold, pass the lint as the editor runs it.
    /// </summary>
    [TestMethod]
    public void AltairDocumentationIsCleanInTheEditor()
    {
        string[] folders = [Path.Join(s_inputs, "Altair"), Path.Join(s_inputs, "S100")];
        string[] roots =
        [
            "Dbl.asm",
            "Dbl33.asm",
            "Hdbl.asm",
            "Mbl.asm",
            "Mdbl.asm",
            "NorthStarBoot.asm",
            "NorthStarDoubleDensityBoot.asm"
        ];

        List<SourceAnalysis> sdk = [.. folders.SelectMany(SourceIncludes.Roots).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        sdk.Select(analysis => Path.GetFileName(analysis.Root)).Should().BeEquivalentTo(roots);
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];
        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The IMSAI's floppy firmware and its VIO-C's ROMs, with their modules, pass the lint as the editor runs it.
    /// </summary>
    [TestMethod]
    public void ImsaiDocumentationIsCleanInTheEditor()
    {
        string folder = Path.Join(s_inputs, "Imsai");
        List<SourceAnalysis> sdk = [.. SourceIncludes.Roots(folder).Select(file => SourceAnalysis.Assemble(file, _ => null))];
        string[] roots = ["Basic4K.asm", "Basic8K.asm", "CpmBios.asm", "CpmBoot.asm", "Fifware.asm", "Scs1.asm", "VioCharacters.asm", "Viorom.asm"];
        sdk.Select(analysis => Path.GetFileName(analysis.Root)).Should().BeEquivalentTo(roots);
        List<string> problems = [.. sdk.SelectMany(analysis => Problems(analysis, sdk, "SDK")).Order()];
        problems.Should().BeEmpty($"the editor's lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    private static readonly string[] s_sdkFolders =
    [
        "Microsoft6502Basic",
        .. ((string[])["AppleSoft", "DiskII", "Dos", "IntegerBasic", "ProgrammersAid", "System"])
            .Select(folder => Path.Join("Apple2", folder))
    ];

    /// <summary>
    ///  The SDK's modules as the editor indexes them: the roots among the IIe's ROM sources. AppleSoft.asm is the
    ///  default module; the overlay is a mutually exclusive MACRO-10 source.
    /// </summary>
    /// <param name="roms">The folder holding the IIe's ROM sources.</param>
    /// <returns>Each module's root.</returns>
    internal static IEnumerable<string> SdkRoots(string roms) =>
        s_sdkFolders
            .SelectMany(folder => SourceIncludes.Roots(Path.Join(roms, folder)))
            .Where(root => !Path.GetFileName(root).Equals("applesoft.mac", StringComparison.OrdinalIgnoreCase))
            .Where(root => !Path.GetFileName(root).StartsWith("MsBasic.", StringComparison.Ordinal))
            .Where(root => !Path.GetFileName(root).Equals("m6502.asm", StringComparison.OrdinalIgnoreCase))
            .Where(root => Path.GetFileName(Path.GetDirectoryName(root)) != "Symbols")
            .Append(Path.GetFullPath(Path.Join(roms, "Apple2", "BlockController.rom.asm")));

    // The lint's findings for one module, its links reaching the SDK's other modules as the editor's do.
    private static IEnumerable<string> Problems(SourceAnalysis analysis, List<SourceAnalysis> sdk, string copy)
    {
        DocumentationResolver resolver = new(
            analysis.Documentation,
            analysis.OtherModules(sdk).Select(other => other.Documentation),
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        return resolver.Lint().Select(problem => $"{copy} {Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Text}");
    }

    /// <summary>
    ///  The Monitor's other builds pass the lint too: the II's, the II Plus's and the original IIe's own routines'
    ///  documentation, and the links in it, with the other modules as the Enhanced IIe's Monitor sees them. The
    ///  Monitor's own problems are Monitor.asm's and its Monitor folder's.
    /// </summary>
    /// <param name="model">The II (the original Monitor), II Plus (the Autostart Monitor) or original IIe.</param>
    [TestMethod]
    [DataRow(Apple2Model.II)]
    [DataRow(Apple2Model.IIPlus)]
    [DataRow(Apple2Model.IIe)]
    public void MonitorBuildsForTheIIAreClean(Apple2Model model)
    {
        AssertMonitorIsClean(
            SdkModules.AssembleSystem(MonitorPath(), SdkModules.MonitorOrigin, SdkModules.MonitorSize, model),
            model);
    }

    /// <summary>
    ///  The Monitor's builds for the Apple IIc's ROMs and the IIc Plus's pass the lint as the other builds do.
    /// </summary>
    /// <param name="romVersion">The ROM's version byte.</param>
    [TestMethod]
    [DataRow((byte)0xFF)]
    [DataRow((byte)0x00)]
    [DataRow((byte)0x03)]
    [DataRow((byte)0x04)]
    [DataRow((byte)0x05)]
    public void MonitorBuildsForTheIIcAreClean(byte romVersion) =>
        AssertMonitorIsClean(
            SdkModules.AssembleApple2cMonitor(MonitorPath(), romVersion),
            romVersion == 5 ? Apple2Model.IIcPlus : Apple2Model.IIc);

    /// <summary>
    ///  The firmware's builds for the Apple IIc's later ROMs and the IIc Plus's pass the lint and the static analyses as
    ///  the first ROM's does.
    /// </summary>
    /// <param name="romVersion">The ROM's version byte.</param>
    [TestMethod]
    [DataRow((byte)0x00)]
    [DataRow((byte)0x03)]
    [DataRow((byte)0x04)]
    [DataRow((byte)0x05)]
    public void FirmwareBuildsForTheIIcAreClean(byte romVersion)
    {
        string path = Path.GetFullPath(SdkModules.Apple2cFirmwarePath(s_inputs));
        // Its copy jumps into the second bank, but the analysis follows the jump to this bank's code at that address.
        AssertApple2cIsClean(SdkModules.AssembleApple2cFirmware(path, romVersion), path, problem =>
            Path.GetFileName(problem.Path) == "VideoEntry.asm"
                && problem.Text.Contains("changes A on a path to a return, but Port3::AuxMove's Keeps:", StringComparison.Ordinal));
    }

    /// <summary>
    ///  The second bank of the Apple IIc's ROMs passes the lint and the static analyses.
    /// </summary>
    /// <param name="romVersion">The ROM's version byte.</param>
    [TestMethod]
    [DataRow((byte)0x00)]
    [DataRow((byte)0x03)]
    [DataRow((byte)0x04)]
    [DataRow((byte)0x05)]
    public void SecondBankBuildsForTheIIcAreClean(byte romVersion)
    {
        string path = Path.GetFullPath(SdkModules.Apple2cSecondBankPath(s_inputs));
        AssertApple2cIsClean(SdkModules.AssembleApple2cSecondBank(path, romVersion), path, _ => false);
    }

    private static void AssertApple2cIsClean(
        AssemblyResult result,
        string path,
        Predicate<DocumentationDiagnostic> isExcused)
    {
        string module = Path.GetFileNameWithoutExtension(path);
        DocumentationSet source = Set(result, module);
        List<DocumentationSet> others = [.. Sets().Where(set => set.Module != module)];
        DocumentationResolver resolver = new(
            source,
            others,
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        List<DocumentationDiagnostic> analyses = new AnalysisLint().Check(result, source, others);
        string folder = Path.Join(Path.GetDirectoryName(path), "Apple2c");
        List<string> problems = [.. resolver.Lint(
                [.. analyses, .. AssemblyLint.Warnings(result)],
                [.. DocumentationRules.AnalysisRules, .. DocumentationRules.AssemblerRules])
            .Where(problem => problem.Path.StartsWith(folder, StringComparison.Ordinal) && !isExcused(problem))
            .Select(problem => $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Text}")];

        problems.Should().BeEmpty($"the lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    private static string MonitorPath() => Path.GetFullPath(Path.Join(s_inputs, "Apple2", "System", "Monitor.asm"));

    private static void AssertMonitorIsClean(AssemblyResult result, Apple2Model model)
    {
        string path = MonitorPath();
        DocumentationSet monitor = Set(result, "Monitor", model.DocumentationName());
        DocumentationResolver resolver = new(
            monitor,
            Sets(),
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        string folder = Path.Join(Path.GetDirectoryName(path), "Monitor") + Path.DirectorySeparatorChar;
        List<string> problems = [.. resolver.Lint()
            .Where(problem => problem.Path == path || problem.Path.StartsWith(folder, StringComparison.Ordinal))
            .Select(problem => $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Text}")];

        problems.Should().BeEmpty($"the lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The IIe sample documents its exports, so the editor shows it without documentation warnings.
    /// </summary>
    [TestMethod]
    public void SampleDocumentationIsClean()
    {
        string source = Path.GetFullPath(Path.Join(s_inputs, "IIe", "main.s"));
        string config = Path.Join(s_inputs, "IIe", "link.cfg");
        AssemblyResult result = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource(File.ReadAllText(source), source),
            new AssemblyOptions(ProcessorVariant.Mos6502, 0x6000, 0x6000)
            {
                Dialect = AssemblyDialect.Ca65,
                LinkerConfiguration = new(File.ReadAllText(config), config)
            });

        result.Diagnostics.Should().BeEmpty();
        DocumentationSet set = DocumentationSet.Create([DocumentationParser.Parse(File.ReadAllText(source), source)], result);
        set.Exports.Select(export => export.Name).Should().BeEquivalentTo(["entry", "after_call", "counter"]);
        new DocumentationResolver(set).Check().Should().BeEmpty();
    }

    /// <summary>
    ///  The Monitor documents its entry points, and their contracts are what the debugger checks.
    /// </summary>
    [TestMethod]
    public void MonitorContractsAreBuilt()
    {
        List<DocumentationSet> sets = Sets();
        DocumentationSet monitor = sets.Single(set => set.Module == "Monitor");
        monitor.Topics.Count(topic => topic.Kind == DocumentationKind.Routine).Should().BeGreaterThan(100);
        DocumentationTopic plot = monitor.Find("LowRes::Plot") ?? throw new AssertFailedException("LowRes::Plot is not documented.");
        plot.Summary.Should().StartWith("Plots one lo-res block");
        plot.Value.Should().Be(0xF800);

        Dictionary<uint, DebugContract> contracts = DebugContracts.Build(
            new DocumentationResolver(monitor, sets),
            "Enhanced",
            new DebugRegisters(M6502Isa.Description));

        contracts[0xF800].Registers.Should().Contain(["X", "Y"]);
    }

    /// <summary>
    ///  A routine that falls into another has its own contract: Screen::FlipCursor overwrites A with its cursor-off
    ///  test and keeps only Y, while Screen::InvertCursor, which it falls into, keeps A and Y.
    /// </summary>
    [TestMethod]
    public void FallThroughRoutineHasItsOwnContract()
    {
        List<DocumentationSet> sets = Sets();
        DocumentationSet firmware = sets.Single(set => set.Module == "Firmware" && set.Find("Screen::FlipCursor") is not null);
        Dictionary<uint, DebugContract> contracts = DebugContracts.Build(
            new DocumentationResolver(firmware, sets),
            "Enhanced",
            new DebugRegisters(M6502Isa.Description));

        contracts[0xCE1F].Registers.Should().Equal("Y");
        contracts[0xCE26].Registers.Should().BeEquivalentTo(["A", "Y"]);
    }

    /// <summary>
    ///  An <c>Entry:</c> whose meaning ends in a keeps clause has that contract at its address: DFS_OSBPUT keeps A, X
    ///  and Y, but DFS_OSBPUT_CHANNEL, entered after its caller's SAVE_REGISTERS, keeps nothing itself, so a call there
    ///  is not checked; SET_ENTRY_EXEC_ADDRESS_MERGE keeps X and Y, not A; and Fill80::Aux keeps A, not X.
    /// </summary>
    [TestMethod]
    public void EntriesKeepWhatTheirClauseSays()
    {
        AssemblyResult dnfs = BbcSdkModules.AssembleDnfs(Path.Join(s_inputs, "Acorn"));
        SourceMapModule module = new(dnfs, area: null);
        long? Symbol(string name) => module.TryResolve(name, out long value) ? value : null;
        Dictionary<uint, DebugContract> contracts = DebugContracts.Build(
            new DocumentationResolver(module.Documentation), model: "", new DebugRegisters(M6502Isa.Description), Symbol);

        contracts[(ushort)dnfs.Symbols["DFS_OSBPUT"]].Registers.Should().BeEquivalentTo(["A", "X", "Y"]);
        contracts.Should().NotContainKey((ushort)dnfs.Symbols["DFS_OSBPUT_CHANNEL"]);
        contracts[(ushort)dnfs.Symbols["SET_ENTRY_EXEC_ADDRESS"]].Registers.Should().BeEquivalentTo(["A", "X", "Y"]);
        contracts[(ushort)dnfs.Symbols["SET_ENTRY_EXEC_ADDRESS_MERGE"]].Registers.Should().BeEquivalentTo(["X", "Y"]);

        // An entry with a comment of its own but no Keeps: of its own, as the IIe's Fill80::Aux, has its clause too.
        List<DocumentationSet> sets = Sets();
        DocumentationSet firmware = sets.Single(set => set.Module == "Firmware" && set.Symbols.ContainsKey("Fill80::Aux"));
        Dictionary<uint, DebugContract> iie = DebugContracts.Build(
            new DocumentationResolver(firmware, sets),
            "Enhanced",
            new DebugRegisters(M6502Isa.Description));

        iie[(ushort)firmware.Symbols["Fill80"]].Registers.Should().BeEquivalentTo(["A", "X"]);
        iie[(ushort)firmware.Symbols["Fill80::Aux"]].Registers.Should().Equal("A");
    }

    /// <summary>
    ///  A note in parentheses after a Uses: item, as in the MOS's <c>Y (for a sound channel)</c>, still names the
    ///  item for the debugger's check.
    /// </summary>
    [TestMethod]
    public void UsesNotesNameTheirItem()
    {
        AssemblyResult mos = BbcSdkModules.AssembleMos(Path.Join(s_inputs, "Acorn"));
        SourceMapModule module = new(mos, area: null);
        long? Symbol(string name) => module.TryResolve(name, out long value) ? value : null;
        Dictionary<uint, DebugContract> contracts = DebugContracts.Build(
            new DocumentationResolver(module.Documentation), model: "", new DebugRegisters(M6502Isa.Description), Symbol);

        // FLUSH_BUFFER: "Uses: Y (for a sound channel)".
        contracts[(ushort)mos.Symbols["FLUSH_BUFFER"]].Changes.Should().Contain("Y");
    }

    /// <summary>
    ///  Level II's Model III routines keep their contracts in the Model III's build only: CASSETTE_READ and CIO
    ///  have a Model I and a Model III version under one name, and the Model III's Keeps: sections, under
    ///  <c>not MODEL = 1</c>, apply where the build's MODEL makes that hold.
    /// </summary>
    [TestMethod]
    public void Trs80ModelContractsFollowTheBuild()
    {
        string roms = Path.Join(s_inputs, "Trs80");
        DebugRegisters registers = new(Z80Isa.Description);
        Dictionary<uint, DebugContract> Contracts(AssemblyResult result, string model)
        {
            SourceMapModule module = new(result, area: null);
            long? Symbol(string name) => module.TryResolve(name, out long value) ? value : null;
            return DebugContracts.Build(new DocumentationResolver(module.Documentation), model, registers, Symbol);
        }

        AssemblyResult model1 = Trs80SdkModules.AssembleLevel2(Path.Join(roms, "Level2.asm"), 13);
        AssemblyResult model3 = Trs80SdkModules.AssembleModel3(Path.Join(roms, "Model3.asm"), 3);
        foreach (string routine in (string[])["CASSETTE_READ", "CIO"])
        {
            ushort one = (ushort)model1.Symbols[routine];
            ushort three = (ushort)model3.Symbols[routine];
            Contracts(model1, "Level2").Should().NotContainKey(one, $"the Model I's {routine} promises nothing");
            Contracts(model3, "Model3")[three].Registers.Should().Contain(["DE", "HL"], $"the Model III's {routine} keeps them");
        }
    }

    /// <summary>
    ///  The SDK's modules' documentation, as the editor sees it, for checking a source whose links reach into them.
    /// </summary>
    /// <returns>A set per module.</returns>
    internal static List<DocumentationSet> Sets() => [.. s_sets.Value];

    private static List<DocumentationSet> ReadSets()
    {
        List<DocumentationSet> sets = [];
        foreach ((string file, int origin, int size, Apple2Model model, string module) in (
            (string, int, int, Apple2Model, string)[])
            [
                ("Monitor.asm", SdkModules.MonitorOrigin, SdkModules.MonitorSize, Apple2Model.IIeEnhanced, "Monitor"),
                ("Firmware.Enhanced.asm", SdkModules.FirmwareOrigin, SdkModules.FirmwareSize, Apple2Model.IIeEnhanced, "Firmware"),
                ("Firmware.Original.asm", SdkModules.FirmwareOrigin, SdkModules.FirmwareSize, Apple2Model.IIe, "Firmware")
            ])
        {
            string path = Path.GetFullPath(Path.Join(s_inputs, "Apple2", "System", file));
            AssemblyResult result = SdkModules.AssembleSystem(path, origin, size, model);
            string? modelName = file.Contains("Enhanced", StringComparison.Ordinal) ? "Enhanced"
                : file.Contains("Original", StringComparison.Ordinal) ? "Original" : null;

            sets.Add(Set(result, module, modelName));
        }

        // The first Apple IIc ROM's firmware.
        AssemblyResult iicFirmware = SdkModules.AssembleApple2cFirmware(SdkModules.Apple2cFirmwarePath(s_inputs), 0xFF);
        sets.Add(Set(iicFirmware, "Apple2cFirmware"));

        // The Apple IIgs's Monitor, 80-column firmware, functions, serial firmware, 3.5-inch disk firmware, SmartPort firmware,
        // self-test and slot pages, for the sources' default ROM, and ROM 03's tool sets.
        AssemblyResult iigsMonitor = SdkModules.AssembleApple2gsMonitor(SdkModules.Apple2gsMonitorPath(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsMonitor, "Apple2gsMonitor"));
        AssemblyResult iigsFirmware = SdkModules.AssembleApple2gsFirmware(SdkModules.Apple2gsFirmwarePath(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsFirmware, "Apple2gsFirmware"));
        AssemblyResult iigsFunctions = SdkModules.AssembleApple2gsFunctions(SdkModules.Apple2gsFunctionsPath(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsFunctions, "Apple2gsFunctions"));
        AssemblyResult iigsSerial = SdkModules.AssembleApple2gsSerial(SdkModules.Apple2gsSerialPath(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsSerial, "Apple2gsSerial"));
        AssemblyResult iigsDisk35 = SdkModules.AssembleApple2gsDisk35(SdkModules.Apple2gsDisk35Path(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsDisk35, "Apple2gsDisk35"));
        AssemblyResult iigsSmartPort = SdkModules.AssembleApple2gsSmartPort(SdkModules.Apple2gsSmartPortPath(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsSmartPort, "Apple2gsSmartPort"));
        AssemblyResult iigsSelfTest = SdkModules.AssembleApple2gsSelfTest(SdkModules.Apple2gsSelfTestPath(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsSelfTest, "Apple2gsSelfTest"));
        AssemblyResult iigsMemory = SdkModules.AssembleApple2gsMemory(SdkModules.Apple2gsMemoryPath(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsMemory, "Apple2gsMemory"));
        AssemblyResult iigsAppleTalk = SdkModules.AssembleApple2gsAppleTalk(SdkModules.Apple2gsAppleTalkPath(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsAppleTalk, "Apple2gsAppleTalk"));
        AssemblyResult iigsSound = SdkModules.AssembleApple2gsSound(SdkModules.Apple2gsSoundPath(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsSound, "Apple2gsSound"));
        AssemblyResult iigsToolbox = SdkModules.AssembleApple2gsToolbox(SdkModules.Apple2gsToolboxPath(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsToolbox, "Apple2gsToolbox"));
        AssemblyResult iigsAdb = SdkModules.AssembleApple2gsAdb(SdkModules.Apple2gsAdbPath(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsAdb, "Apple2gsAdb"));
        AssemblyResult iigsSlots = SdkModules.AssembleApple2gsSlots(SdkModules.Apple2gsSlotsPath(s_inputs), Apple2gsRomVersion.Rom01);
        sets.Add(Set(iigsSlots, "Apple2gsSlots"));
        foreach (Apple2gsToolSetSource toolSet in Apple2gsToolSetSource.All)
        {
            sets.Add(Set(toolSet.Assemble(toolSet.SourcePath(s_inputs), Apple2gsRomVersion.Rom03), toolSet.Name));
        }

        // The Retrocore Block Controller's ROM, without the source generator's .rom declaration; its exports are the C#
        // card's API. It includes the ProDOS block-device names, beside it.
        string blockController = Path.GetFullPath(Path.Join(s_inputs, "Apple2", "BlockController.rom.asm"));
        string proDos = Path.GetFullPath(Path.Join(s_inputs, "Apple2", "ProDosBlockDevice.asm"));
        string[] lines = File.ReadAllLines(blockController);
        string blockControllerText = string.Join("\n", lines.Where(line => !line.StartsWith(".rom", StringComparison.Ordinal)));
        AssemblyResult card = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource(blockControllerText, blockController),
            new AssemblyOptions(ProcessorVariant.Mos6502, 0xC700, 0x100)
            {
                SourceResolver = new FileAssemblySourceResolver()
            });

        card.Success.Should().BeTrue();
        sets.Add(DocumentationSet.Create(
            [
                DocumentationParser.Parse(blockControllerText, blockController),
                DocumentationParser.Parse(File.ReadAllText(proDos), proDos)
            ],
            card,
            "BlockController"));

        string appleSoft = SdkModules.AppleSoftPath(s_inputs);
        AssemblyResult basic = SdkModules.AssembleAppleSoft(appleSoft, Apple2Model.IIeEnhanced);

        // Every AppleSoft and shared BASIC file, those the assembly only expands macros from among them, and every other
        // file it reads, IIeEquates.asm among them.
        IEnumerable<string> appleSoftSources = Directory
            .GetFiles(Path.Join(s_inputs, "Apple2", "AppleSoft"), "AppleSoft*.asm")
            .Concat(Directory.GetFiles(Path.Join(s_inputs, "Microsoft6502Basic"), "MsBasic*.asm"))
            .Concat(basic.SourceMap.Select(entry => entry.Location?.Path).OfType<string>())
            .Concat(basic.SymbolDefinitions.Select(symbol => symbol.Location?.Path).OfType<string>())
            .Where(File.Exists)
            .Select(Path.GetFullPath)
            .Distinct(StringComparer.OrdinalIgnoreCase);

        sets.Add(DocumentationSet.Create(
            [.. appleSoftSources.Select(path => DocumentationParser.Parse(File.ReadAllText(path), path))],
            basic,
            "AppleSoft"));

        // The video ROM, the Disk II's ROMs and DOS, each with every file its assembly reads, named as the editor
        // names them.
        sets.Add(Set(SdkModules.AssembleCharacterGenerator(SdkModules.CharacterGeneratorPath(s_inputs), Apple2Model.IIeEnhanced), "Video"));
        foreach (string file in (ReadOnlySpan<string>)["Boot16.asm", "Boot13.asm"])
        {
            AssemblyResult boot = SdkModules.AssembleDiskII(SdkModules.DiskIIPath(file, s_inputs), SdkModules.DiskIIOrigin);
            sets.Add(Set(boot, SourceAnalysis.ModuleOf(file)));
        }

        foreach (string file in (ReadOnlySpan<string>)["Sequencer16.asm", "Sequencer13.asm"])
        {
            AssemblyResult sequencer = SdkModules.AssembleDiskII(SdkModules.DiskIIPath(file, s_inputs), origin: 0);
            sets.Add(Set(sequencer, SourceAnalysis.ModuleOf(file)));
        }

        sets.Add(Set(SdkModules.AssembleDos(SdkModules.DosPath("Dos33.asm", s_inputs), master: true), "Dos33"));
        sets.Add(Set(SdkModules.AssembleDos(SdkModules.DosPath("Dos32.asm", s_inputs), master: true), "Dos32"));
        sets.Add(Set(SdkModules.AssembleSoftCardCpm(SoftCardCpmPart.BootSector, version220B: false, s_inputs), "CpmBootSector"));
        sets.Add(Set(SdkModules.AssembleSoftCardCpm(SoftCardCpmPart.Loader, version220B: false, s_inputs), "CpmLoader"));
        sets.Add(Set(SdkModules.AssembleSoftCardCpm(SoftCardCpmPart.Bios, version220B: false, s_inputs), "CpmBios"));
        sets.Add(Set(SdkModules.AssembleIntegerBasic(SdkModules.IntegerBasicPath(s_inputs)), "IntegerBasic"));
        sets.Add(Set(SdkModules.AssembleProgrammersAid(SdkModules.ProgrammersAidPath(s_inputs)), "ProgrammersAid"));

        // Apple's 3.5 controller's EPROM: the host's code, the diagnostics and the card's 65C02 firmware.
        string disk35 = Path.GetFullPath(Path.Join(s_inputs, "Apple2", "Disk35", "Disk35Controller.asm"));
        AssemblyOptions options = new(ProcessorVariant.Wdc65C02, 0x8000, 0x8000)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblyResult controller = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource(File.ReadAllText(disk35), disk35),
            options);

        controller.Success.Should().BeTrue();
        sets.Add(Set(controller, "Disk35"));
        sets.Add(Set(SdkModules.AssembleSuperSerial(s_inputs), "SuperSerial"));
        (AssemblyResult bank1, AssemblyResult bank2) = SdkModules.AssembleGrappler(s_inputs);
        sets.Add(Set(bank1, "Grappler"));
        sets.Add(Set(bank2, "Grappler"));

        // Bank 8 is bank 0's second copy.
        foreach (AssemblyResult bank in SdkModules.AssembleScsi(s_inputs).Where((_, index) => index != 8))
        {
            sets.Add(Set(bank, "Scsi"));
        }

        return sets;
    }

    /// <summary>
    ///  Reads the documentation of every file an assembly read, as the editor sees it.
    /// </summary>
    /// <param name="result">The assembly.</param>
    /// <param name="module">The module's name.</param>
    /// <param name="model">The model it is for, or null when it has none.</param>
    /// <returns>The set.</returns>
    internal static DocumentationSet Set(AssemblyResult result, string module, string? model = null)
    {
        IEnumerable<string?> paths = result.SourceMap
            .Select(entry => entry.Location?.Path)
            .Concat(result.SymbolDefinitions.Select(symbol => symbol.Location?.Path));

        List<DocumentationFile> files = [.. paths
            .OfType<string>()
            .Distinct(StringComparer.Ordinal)
            .Where(File.Exists)
            .Select(Path.GetFullPath)
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .Select(path => DocumentationParser.Parse(File.ReadAllText(path), path))];

        return DocumentationSet.Create(files, result, module, model);
    }
}