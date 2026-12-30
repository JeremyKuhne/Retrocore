// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Project;
using System.Text.Json.Nodes;

namespace Retrocore.Debug.Project;

/// <summary>
///  One of a project's targets: a machine from the extension's catalog and the environment a program runs in there.
/// </summary>
internal sealed class ProjectTarget
{
    /// <summary>
    ///  The environments a target can name; <see cref="TargetEnvironment.Built"/> are those that build.
    /// </summary>
    internal static readonly string[] Environments =
        ["bare", "wozmon", "dos33", "prodos", "sos", "basic", "dfs", "cpm", "level2", "trsdos", "colorbasic", "diskbasic", "msdos", "solos"];

    /// <summary>
    ///  The environment a program loaded straight into RAM runs in, with the ROM's routines only.
    /// </summary>
    internal const string Bare = "bare";

    /// <summary>
    ///  The source file extensions a platform folder's files are assembled from; it skips other files, such as
    ///  headers, which sources include.
    /// </summary>
    internal static readonly string[] PlatformExtensions = [".s", ".asm"];

    /// <summary>
    ///  Creates a target.
    /// </summary>
    /// <param name="project">The project it belongs to.</param>
    /// <param name="name">Its name, which also names its output folders.</param>
    internal ProjectTarget(RetrocoreProject project, string name)
    {
        Project = project;
        Name = name;
    }

    /// <summary>
    ///  Gets the project the target belongs to.
    /// </summary>
    internal RetrocoreProject Project { get; }

    /// <summary>
    ///  Gets the target's name, such as <c>apple2-bare</c>.
    /// </summary>
    internal string Name { get; }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal required CatalogMachine Machine { get; init; }

    /// <summary>
    ///  Gets the environment, one of <see cref="Environments"/>.
    /// </summary>
    internal required string Environment { get; init; }

    /// <summary>
    ///  Gets the CPU the target's code keeps to and its build starts with: the target's own <c>cpu</c>, or the
    ///  project's.
    /// </summary>
    internal required ProjectCpu Cpu { get; init; }

    /// <summary>
    ///  Gets the machine's launch options, such as <c>ramKilobytes</c>, as the launch takes them.
    /// </summary>
    internal JsonObject Options { get; init; } = [];

    /// <summary>
    ///  Gets the cards to put in the machine's slots, as a saved machine lists them (<c>{ "4": "mockingboard" }</c>),
    ///  or null to leave the launch's.
    /// </summary>
    internal JsonObject? Cards { get; init; }

    /// <summary>
    ///  Gets the machine file the target's launches run on, a full path, or null to run on the launch's own machine:
    ///  the file gives its cards and media, over the target's, and its recovery id, while the target still gives the
    ///  machine, its options and what runs (<see cref="ProjectLaunch"/>).
    /// </summary>
    internal string? MachineFile { get; init; }

    /// <summary>
    ///  Gets the symbols the target defines, over the project's.
    /// </summary>
    internal IReadOnlyDictionary<string, long> Defines { get; init; } = new Dictionary<string, long>();

    /// <summary>
    ///  Gets the sources added for this target only, after the platform folders' and the project's.
    /// </summary>
    internal IReadOnlyList<ProjectSource> Sources { get; init; } = [];

    /// <summary>
    ///  Gets the full path of the target's ld65-style linker configuration, or null for none.
    /// </summary>
    internal string? LinkerConfiguration { get; init; }

    /// <summary>
    ///  Gets the target's <c>memoryMap</c>, the changes it makes to its machine's memory map, or null for none.
    /// </summary>
    internal JsonObject? MemoryMapOverride { get; init; }

    /// <summary>
    ///  Gets the target's memory map: the SDK's for its machine, environment and RAM (<see cref="MemoryMap.Find"/>),
    ///  with its <c>memoryMap</c> applied.
    /// </summary>
    /// <param name="sdk">The SDK's root.</param>
    /// <returns>The map, or null when the SDK has none for the machine.</returns>
    /// <exception cref="ProjectException">
    ///  The map is missing for the target's RAM or malformed, or the target changes a map its machine does not have.
    /// </exception>
    internal MemoryMap? MemoryMap(string sdk)
    {
        MemoryMap? map = global::Retrocore.Debug.Project.MemoryMap.Find(this, sdk);
        if (map is null && MemoryMapOverride is not null)
        {
            throw new ProjectException(
                $"{Project.File}: target {Name} gives 'memoryMap', but the SDK has no memory map for {Machine.Id} in the '{Environment}' environment to change.");
        }

        // A map for a CPU with no zero page takes none from the target either.
        if (map is { ZeroPage.Count: 0 } && MemoryMapOverride?["zeroPage"] is not null)
        {
            throw new ProjectException(
                $"{Project.File}: target {Name}: its CPU has no zero page, so its 'memoryMap' cannot give 'zeroPage'.");
        }

        if (map is { Segment: null } && MemoryMapOverride?["segment"] is not null)
        {
            throw new ProjectException(
                $"{Project.File}: target {Name}: {(Cpu == ProjectCpu.I8088 ? "the DOS picks its program's segment" : "its CPU has no segments")}, so its 'memoryMap' cannot give 'segment'.");
        }

        map = map?.With(this);
        if (map is { Segment: { } segment })
        {
            int kilobytes = TargetDefines.RamKilobytes(this) - Machine.VideoKilobytes;
            if (map.Base + 0x10000 > kilobytes * 1024)
            {
                throw new ProjectException(
                    $"{Project.File}: target {Name}: its program has the 64K from ${map.Base:X5}, segment ${segment:X4}, which ends past the {kilobytes}K of RAM that {Machine.Id} has for programs with its ramKilobytes; give it more RAM, or a lower 'segment' in 'memoryMap'.");
            }
        }

        // The 6502 family has a zero page, so its maps give the bytes of it a program may use; a map leaves it out only
        // for a CPU that has none.
        if (map is not null && map.ZeroPage.Count == 0 && Cpu.Runs(ProjectCpu.Mos6502))
        {
            throw new ProjectException(
                $"{Project.File}: target {Name}: {Path.GetFileName(map.File)}: its CPU has a zero page, so its map must give 'zeroPage', at least one byte a program may use.");
        }

        return map;
    }

    /// <summary>
    ///  Gets the data files the target puts beside its program on its disk, its <c>files</c>.
    /// </summary>
    internal IReadOnlyList<TargetFile> Files { get; init; } = [];

    /// <summary>
    ///  Gets whether the target gives <c>image</c>.
    /// </summary>
    internal bool ImageGiven { get; init; }

    /// <summary>
    ///  Gets whether the build writes the environment's image: true unless the target's <c>image</c> is false.
    /// </summary>
    internal bool BuildsImage { get; init; } = true;

    /// <summary>
    ///  Gets the full path of the disk the image starts from, the target's <c>image.template</c>, or null for a blank
    ///  one.
    /// </summary>
    internal string? ImageTemplate { get; init; }

    /// <summary>
    ///  Gets which of its environment's images a launch boots, the target's <c>image.boot</c>, such as <c>disk</c>, or
    ///  null for the environment's first.
    /// </summary>
    internal string? ImageBoot { get; init; }

    /// <summary>
    ///  Gets the full path of the folder of boot media or dumps the target names, its <c>bootImage</c>, where its launch
    ///  looks for them first by hash, or null.
    /// </summary>
    internal string? BootImage { get; init; }

    /// <summary>
    ///  Gets the target's environment, or null when it does not build yet.
    /// </summary>
    internal TargetEnvironment? Built => TargetEnvironment.Find(Environment);

    /// <summary>
    ///  Gets the symbols a build defines: the SDK's <c>RC_</c> defines (<see cref="TargetDefines"/>), the project's,
    ///  then the target's over the project's.
    /// </summary>
    /// <returns>Each symbol's value.</returns>
    internal Dictionary<string, long> Symbols()
    {
        Dictionary<string, long> symbols = TargetDefines.Symbols(this);
        foreach ((string name, long value) in Project.Defines) { symbols[name] = value; }
        foreach ((string name, long value) in Defines) { symbols[name] = value; }
        return symbols;
    }

    /// <summary>
    ///  Gets the textual definitions a build makes: <c>RC_TARGET</c>.
    /// </summary>
    /// <returns>Each definition's text.</returns>
    internal Dictionary<string, string> Texts() => TargetDefines.Texts(this);

    /// <summary>
    ///  Gets the folders a build's angle-bracket includes search (<see cref="TargetDefines.SdkPaths"/>).
    /// </summary>
    /// <param name="sdk">The SDK's root.</param>
    /// <returns>The folders.</returns>
    internal List<string> SdkPaths(string sdk) => TargetDefines.SdkPaths(this, sdk);

    /// <summary>
    ///  Gets what the SDK does not give the target yet, as notes for its build: no memory map for its machine in its
    ///  environment, so it links at its machine's load address with no check of the memory the machine keeps, and no
    ///  machine header, so <c>.include &lt;machine.inc&gt;</c> finds nothing or only its family's, which asserts it is
    ///  not for the machine.
    /// </summary>
    /// <param name="sdk">The SDK's root.</param>
    /// <returns>
    ///  The notes, none for a machine the SDK describes; a map that cannot be read gives none, as the build reports it.
    /// </returns>
    internal IEnumerable<string> SdkGaps(string sdk)
    {
        bool mapless;
        try
        {
            mapless = LinkerConfiguration is null && MemoryMap(sdk) is null;
        }
        catch (ProjectException)
        {
            mapless = false;
        }

        if (mapless)
        {
            yield return $"the SDK has no memory map for {Machine.Id} in the '{Environment}' environment yet, so it links at ${Machine.LoadAddress:X4} with no check against the memory the machine keeps";
        }

        if (!Machine.Header)
        {
            yield return $"the SDK has no machine header, <{MachineHeader}>, for {Machine.Id} yet";
        }
    }

    private const string MachineHeader = "machine.inc";

    /// <summary>
    ///  Throws when the target uses a source kind that is not supported yet, an environment that does not build yet,
    ///  or <c>files</c>, <c>image</c> or <c>bootImage</c> where its environment takes none.
    /// </summary>
    /// <exception cref="ProjectException">Something it uses is not supported.</exception>
    internal void RequireSupported()
    {
        List<string> problems =
        [
            .. Project.Sources.Concat(Sources)
                .Where(source => source.Kind != "asm" && (source.Kind != "basic" || Built?.TakesBasic != true))
                .Select(Unsupported)
        ];

        if (Built is { } environment)
        {
            problems.AddRange(environment.Problems(this));
        }
        else
        {
            problems.Add(
                $"the '{Environment}' environment is not yet supported; only {TargetEnvironment.BuiltPhrase} build");
        }

        if (problems.Count != 0)
        {
            throw new ProjectException($"{Project.File}: target {Name}: {string.Join("; ", problems)}.");
        }

        string Unsupported(ProjectSource source) => source.Kind == "basic" && Built is not null
            ? $"the source '{source.Path}' is basic, which the '{Environment}' environment does not take yet"
            : $"the source '{source.Path}' is {source.Kind}, which is not yet supported";
    }

    /// <summary>
    ///  Gets the CPU a target's code runs on: the machine's, or under CP/M on an Apple II, the SoftCard's Z80. A target
    ///  whose code is for the CPU its machine can have instead (<see cref="CatalogMachine.Upgrade"/>) has that one.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="environment">The environment.</param>
    /// <param name="code">The CPU the target's code is for.</param>
    /// <returns>The CPU.</returns>
    /// <exception cref="ArgumentException">
    ///  The machine is not one a project targets (it has no project CPU).
    /// </exception>
    internal static ProjectCpu MachineCpu(CatalogMachine machine, string environment, ProjectCpu code)
    {
        if (environment == "cpm" && machine.Family == "apple2") { return ProjectCpu.Z80; }
        if (machine.Upgrade == code) { return code; }
        return machine.Cpu ?? throw new ArgumentException($"No project targets {machine.Id}.", nameof(machine));
    }

    /// <summary>
    ///  Tests whether a machine runs an environment: one its catalog entry lists (<see cref="CatalogMachine.Environments"/>).
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="environment">The environment, one of <see cref="Environments"/>.</param>
    /// <returns>
    ///  Whether it does; every machine a project targets runs <c>bare</c>, and one without a project CPU runs none.
    /// </returns>
    internal static bool Runs(CatalogMachine machine, string environment) =>
        machine.Cpu is not null
            && (environment == Bare || machine.Environments.Contains(environment));

    /// <summary>
    ///  Gets the source files the target assembles, in order: the platform folders (<see cref="PlatformFiles"/>),
    ///  then the project's <c>asm</c> <c>sources</c>, then the target's own. A file named twice is assembled once,
    ///  where it first comes.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The platform comes first because the shared code builds on it: a constant such as a screen's width must be
    ///   known where a <c>.res</c> or <c>.if</c> uses it, and a zero-page location before the instructions that
    ///   address it, so the project's sources can be the same on every target.
    ///  </para>
    /// </remarks>
    /// <returns>The files.</returns>
    /// <exception cref="ProjectException">A file is missing, or a pattern matches nothing.</exception>
    internal List<TargetSourceFile> SourceFiles()
    {
        List<TargetSourceFile> files = [];
        HashSet<string> seen = [with(ProjectGlob.FileNames)];
        void Add(TargetSourceFile file)
        {
            if (seen.Add(file.Path)) { files.Add(file); }
        }

        foreach (string file in PlatformFiles()) { Add(new(file, Dialect: null)); }
        foreach (ProjectSource source in Project.Sources.Concat(Sources).Where(source => source.Kind == "asm"))
        {
            Expand(source).ForEach(Add);
        }

        if (files.Count == 0)
        {
            throw new ProjectException($"{Project.File}: target {Name} has no sources.");
        }

        return files;
    }

    /// <summary>
    ///  Gets the platform folders' sources for the target: <c>src/platform/&lt;family&gt;/</c>'s, then
    ///  <c>src/platform/&lt;model&gt;/</c>'s, then <c>src/platform/&lt;environment&gt;/</c>'s, each folder's in ordinal
    ///  order of their relative paths, the same on every system. A later folder's file takes the place of an earlier
    ///  folder's file of the same relative path, compared as file names are, where the earlier one came; the rest of
    ///  a folder's files follow the earlier folders'.
    /// </summary>
    /// <returns>The files' full paths.</returns>
    internal List<string> PlatformFiles()
    {
        List<string> folders = [Machine.Family];
        if (Machine.Id != Machine.Family) { folders.Add(Machine.Id); }
        folders.Add(Environment);

        List<string> names = [];
        Dictionary<string, string> files = [with(ProjectGlob.FileNames)];
        foreach (string folder in folders)
        {
            foreach ((string name, string file) in Folder(folder))
            {
                if (!files.ContainsKey(name)) { names.Add(name); }
                files[name] = file;
            }
        }

        return [.. names.Select(name => files[name])];
    }

    // A platform folder's sources by their paths relative to it, with '/' between folders, in ordinal order.
    private List<KeyValuePair<string, string>> Folder(string folder)
    {
        string path = Path.Join(Project.Directory, "src", "platform", folder);
        if (!Directory.Exists(path)) { return []; }
        return
        [
            .. Directory.EnumerateFiles(path, "*", SearchOption.AllDirectories)
                .Where(file => PlatformExtensions.Contains(Path.GetExtension(file), StringComparer.OrdinalIgnoreCase))
                .Select(file => KeyValuePair.Create(Path.GetRelativePath(path, file).Replace('\\', '/'), file))
                .OrderBy(entry => entry.Key, StringComparer.Ordinal)
        ];
    }

    /// <summary>
    ///  Gets the target's BASIC sources, the project's then its own, each once, in order.
    /// </summary>
    /// <returns>The files' full paths.</returns>
    /// <exception cref="ProjectException">A source does not exist, or a pattern matches no files.</exception>
    internal List<string> BasicFiles()
    {
        List<string> files = [];
        HashSet<string> seen = [with(ProjectGlob.FileNames)];
        foreach (ProjectSource source in Project.Sources.Concat(Sources).Where(source => source.Kind == "basic"))
        {
            files.AddRange(Expand(source).Select(file => file.Path).Where(seen.Add));
        }

        return files;
    }

    /// <summary>
    ///  Gets the BASIC source the project's <c>entry</c> names, which the environment starts instead of the program.
    /// </summary>
    /// <value>Its full path, or null when the entry is a label or there is none.</value>
    /// <exception cref="ProjectException">A source does not exist, or a pattern matches no files.</exception>
    internal string? BasicEntry => Project.Entry is { } entry && Project.Sources.Concat(Sources).Any(source => source.Kind == "basic")
        ? BasicFiles().FirstOrDefault(file => ProjectGlob.FileNames.Equals(file, Path.GetFullPath(entry, Project.Directory)))
        : null;

    private List<TargetSourceFile> Expand(ProjectSource source)
    {
        if (!ProjectGlob.IsPattern(source.Path))
        {
            string file = Path.GetFullPath(source.Path, Project.Directory);
            return File.Exists(file)
                ? [new(file, source.Dialect)]
                : throw new ProjectException($"{Project.File}: target {Name}: the source '{source.Path}' does not exist.");
        }

        List<string> matched = ProjectGlob.Expand(Project.Directory, source.Path);
        return matched.Count != 0
            ? [.. matched.Select(file => new TargetSourceFile(file, source.Dialect))]
            : throw new ProjectException($"{Project.File}: target {Name}: the sources '{source.Path}' match no files.");
    }
}