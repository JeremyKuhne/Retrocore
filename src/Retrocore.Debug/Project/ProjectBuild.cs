// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using System.Globalization;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using Touki.Io;

namespace Retrocore.Debug.Project;

/// <summary>
///  Builds a project's target: assembles its sources as one stream for its CPU, with its defines, and writes its
///  binary, its debug information and its map.
/// </summary>
/// <remarks>
///  <para>
///   <c>retrocore build</c> and a <c>project</c> launch (<see cref="ProjectLaunch"/>) both build through here, so the
///   bytes the debugger loads are the bytes CI builds. Every environment's program is one binary, loaded at its
///   memory map's load address, so the sections that emit bytes must make one block, with no gap between them but the
///   bytes that align one. Its environment then writes its own file and its image beside it
///   (<see cref="TargetEnvironment"/>), such as the Woz Monitor's hex and an ACI tape for <c>wozmon</c>.
///  </para>
///  <para>
///   The build starts at the target's CPU (its <c>cpu</c>, or the project's), as a <c>source</c> launch starts at the
///   machine's. A <c>.cpu</c> in the sources may switch to another CPU the machine has, such as the enhanced IIe's
///   Rockwell 65C02 in a <c>6502</c> project, but naming one the machine lacks is an error that names the target.
///  </para>
///  <para>
///   Output goes to <c>&lt;output&gt;/&lt;target&gt;/</c>: <c>&lt;name&gt;.bin</c>, <c>&lt;name&gt;.dbg</c> and
///   <c>&lt;name&gt;.map</c>, and the environment's file and image. <c>obj/&lt;target&gt;/build.json</c> records
///   what was assembled, in order, with the CPU, the defines, and the environment's file and image.
///  </para>
/// </remarks>
internal static partial class ProjectBuild
{
    /// <summary>
    ///  Runs the project's steps that are not up to date (<see cref="ProjectSteps"/>), then assembles a target and
    ///  writes its output.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The build.</returns>
    /// <exception cref="ProjectException">
    ///  A step fails, the target uses what is not supported yet, its sources are missing or have errors, it names a
    ///  CPU its machine lacks, its sections overlap its memory map's reserved areas or do not fit its free RAM, or its
    ///  bytes are not one block.
    /// </exception>
    /// <exception cref="IOException">The output cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The output cannot be written.</exception>
    internal static TargetBuild Build(ProjectTarget target)
    {
        target.RequireSupported();

        // The configuration made from the memory map is written before each link, so it is there to read when the
        // assembly fails, and again with the map the program linked by last, before the memory check.
        void WriteConfiguration(MemoryMap map) => File.WriteAllText(MadeConfigurationPath(target), map.LinkerConfiguration(target));
        if (target.LinkerConfiguration is null && target.MemoryMap(SdkModules.SdkDirectory) is { } map)
        {
            string made = MadeConfigurationPath(target);
            Directory.CreateDirectory(Path.GetDirectoryName(made) ?? target.Project.Intermediate);
            WriteConfiguration(map);
        }

        List<StepResult> steps = ProjectSteps.Run(target.Project);

        TargetBuild build = Assemble(target, WriteConfiguration) with { Steps = steps };
        Write(build);

        // The record is written with the binary, then again with what the environment wrote: a failed environment
        // leaves the record of this build, not the last one's.
        TargetEnvironment.DeleteWritten(build);
        WriteRecord(build);
        TargetEnvironment environment = target.Built
            ?? throw new ProjectException($"{target.Project.File}: target {target.Name}: the '{target.Environment}' environment does not build.");

        build = build with { Media = environment.Write(build) };
        WriteRecord(build);
        return build;
    }

    /// <summary>
    ///  Assembles a target without writing anything itself.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="placed">
    ///  Called with the map before a map that places the program high links it again, and with the map it linked by
    ///  last, before the check, so the build can write the configuration each link uses.
    /// </param>
    /// <returns>The build, whose output paths are where <see cref="Build"/> would write.</returns>
    /// <exception cref="ProjectException">As <see cref="Build"/>.</exception>
    internal static TargetBuild Assemble(ProjectTarget target, Action<MemoryMap>? placed = null)
    {
        target.RequireSupported();
        List<TargetSourceFile> files = target.SourceFiles();
        MemoryMap? map = target.MemoryMap(SdkModules.SdkDirectory);
        AssemblyOptions options = Options(
            target,
            new OverlayBaseResolver(OverlayBaseResolver.SdkFallback),
            target.LinkerConfiguration is { } linker ? new(Read(target, linker, "linker configuration"), linker) : null,
            map);

        List<AssemblySource> sources =
            [.. files.Select(file => new AssemblySource(Read(target, file.Path, "source"), file.Path, file.Dialect))];

        AssemblyResult result = Link(target, sources, options);
        AssemblyResult Relink(MemoryMap at, AssemblyOptions relink)
        {
            // The configuration it links with again is there to read if that link fails.
            placed?.Invoke(at);
            return Link(target, sources, relink);
        }

        if (Placed(target, new OverlayBaseResolver(OverlayBaseResolver.SdkFallback), result, Relink) is { } high)
        {
            (map, result) = high;
        }

        if (map is not null && target.LinkerConfiguration is null) { placed?.Invoke(map); }

        CheckReservedNames(target, result, sources);
        map?.Check(target, result);

        List<(int Address, ReadOnlyMemory<byte> Bytes)> segments = [.. SourceBuild.Emitted(result)];
        if (segments.Count == 0)
        {
            throw new ProjectException($"{target.Project.File}: target {target.Name}: the sources emit no bytes.");
        }

        RequireOneBlock(target, segments);

        // A program a BASIC entry calls has no entry of its own: its file's, which a call without an address takes,
        // such as the Color Computer's EXEC after CLOADM, is its first byte, as for a USR or SYS to its load address.
        int entry = target.BasicEntry is null ? FirstOwnAddress(target, result, files) ?? segments[0].Address : segments[0].Address;
        if (target.Project.Entry is { } label && target.BasicEntry is null)
        {
            // An entry that names a file is a BASIC source this target does not have, rather than a label.
            entry = result.Symbols.TryGetValue(label, out long value) && value >= 0 && value < Top(target)
                ? (int)value
                : File.Exists(Path.GetFullPath(label, target.Project.Directory))
                    ? throw new ProjectException(
                        $"{target.Project.File}: target {target.Name}: the entry '{label}' is a file, but not one of the target's basic sources.")
                    : throw new ProjectException(
                        $"{target.Project.File}: target {target.Name}: the entry '{label}' is not an address the sources define.");

            if (target.Cpu == ProjectCpu.I8088 && entry > 0xFFFF)
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: the entry '{label}', ${entry:X}, is past the program's 64K segment.");
            }
        }

        string output = Path.Join(target.Project.Output, target.Name);
        string name = target.Project.Name;
        return new(target, result, files, segments, entry)
        {
            Map = map,
            Binary = Path.Join(output, name + ".bin"),
            DebugFile = Path.Join(output, name + ".dbg"),
            MapFile = Path.Join(output, name + ".map"),
            Record = Path.Join(target.Project.Intermediate, target.Name, "build.json")
        };
    }

    // Parses and assembles a target's sources, checking the CPUs they name.
    private static AssemblyResult Link(ProjectTarget target, List<AssemblySource> sources, AssemblyOptions options)
    {
        AssemblyParseResult parsed = Assembler.Assembler.Parse(sources, options);
        if (!parsed.Success) { throw Errors(target, parsed.Diagnostics); }
        CheckCpus(target, parsed.Project);

        AssemblyResult result = new Assembler.Assembler().Assemble(parsed.Project, options);
        return result.Success ? result : throw Errors(target, result.Diagnostics);
    }

    /// <summary>
    ///  Gets the options a target assembles with: its CPU and load address, the native dialect, its headers' folders
    ///  on the SDK paths, its defines, the SDK's with the project's and its own, and its linker configuration, or one
    ///  made from its memory map. The build and the language server both assemble with them, so a source chooses the
    ///  same code in each.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="resolver">Reads the sources' includes.</param>
    /// <param name="linkerConfiguration">The target's linker configuration's text, or null for none.</param>
    /// <returns>The options.</returns>
    /// <exception cref="ProjectException">The target's memory map is missing for its RAM, or malformed.</exception>
    internal static AssemblyOptions Options(ProjectTarget target, IAssemblySourceResolver resolver, AssemblySource? linkerConfiguration) =>
        Options(target, resolver, linkerConfiguration, target.MemoryMap(SdkModules.SdkDirectory));

    /// <summary>
    ///  Links a target again where its memory map places its program high (<see cref="MemoryMap.HighLoad"/>). The
    ///  build and the language server both do, so a source's addresses are the same in each.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="resolver">Reads the sources' includes.</param>
    /// <param name="result">The assembly linked at the map's load address.</param>
    /// <param name="link">Parses and assembles the target's sources with the options given, for the map given.</param>
    /// <returns>
    ///  The map with the program's load address and the assembly linked there, failed when the link returns errors
    ///  rather than throwing them; or null when the target
    ///  has its own linker configuration, which places its program itself, its map does not place it high, it would go
    ///  no higher, or linked there it grew past the map's <see cref="MemoryMap.High"/>, as a size taken from an
    ///  address can (<c>.res &gt;Label</c>), so it stays at the load address.
    /// </returns>
    /// <exception cref="ProjectException">The target's memory map is malformed.</exception>
    internal static (MemoryMap Map, AssemblyResult Result)? Placed(
        ProjectTarget target,
        IAssemblySourceResolver resolver,
        AssemblyResult result,
        Func<MemoryMap, AssemblyOptions, AssemblyResult> link)
    {
        if (target.LinkerConfiguration is not null
            || target.MemoryMap(SdkModules.SdkDirectory) is not { } map
            || map.High is not { } last
            || map.HighLoad(target, result) is not { } high)
        {
            return null;
        }

        MemoryMap placed = map.At(high);
        AssemblyResult relinked = link(placed, Options(target, resolver, linkerConfiguration: null, placed));
        return !relinked.Success || placed.End(target, relinked) <= last ? (placed, relinked) : null;
    }

    // One past the target's CPU's highest address: $10000 for the 8-bit CPUs and the TMS 9900, $1000000 for the 68000's
    // 24 bits.
    private static long Top(ProjectTarget target) => CpuCatalog.InstructionSets[target.Cpu.AssemblerName].AddressMask + 1L;

    // The options, with the target's memory map, or null when its machine has none: the program loads at the map's
    // load address, and with no linker configuration of its own, links by the map's
    // (MemoryMap.LinkerConfiguration), which the build writes to obj/<target>/memory.cfg.
    private static AssemblyOptions Options(ProjectTarget target, IAssemblySourceResolver resolver, AssemblySource? linkerConfiguration, MemoryMap? map)
    {
        int origin = map?.Load ?? target.Machine.LoadAddress;
        if (linkerConfiguration is null && map is not null)
        {
            linkerConfiguration = new(map.LinkerConfiguration(target), MadeConfigurationPath(target));
        }

        return new(target.Cpu.AssemblerName, origin, (int)(Top(target) - origin))
        {
            Dialect = AssemblyDialect.Native,
            SourceResolver = resolver,
            SdkPaths = target.SdkPaths(SdkModules.SdkDirectory),
            PredefinedSymbols = target.Symbols(),
            PredefinedTexts = target.Texts(),
            LinkerConfiguration = linkerConfiguration
        };
    }

    /// <summary>
    ///  Gets a target's load image: its emitted segments, which make one block, from the lowest address up. These
    ///  are the bytes a launch loads, segment by segment.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <returns>The load address and the bytes.</returns>
    internal static (int Address, byte[] Bytes) Image(TargetBuild build)
    {
        int start = build.Segments.Min(segment => segment.Address);
        int end = build.Segments.Max(segment => segment.Address + segment.Bytes.Length);
        byte[] image = new byte[end - start];
        foreach ((int address, ReadOnlyMemory<byte> bytes) in build.Segments)
        {
            bytes.Span.CopyTo(image.AsSpan(address - start));
        }

        return (start, image);
    }

    /// <summary>
    ///  Gets a target's map: where each section and symbol landed.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <returns>The map's text.</returns>
    internal static string Map(TargetBuild build)
    {
        ProjectTarget target = build.Target;
        (int start, byte[] bytes) = Image(build);
        using StringWriter map = new(CultureInfo.InvariantCulture);
        map.WriteFormatted($"; {target.Project.Name}, target {target.Name}: ");
        map.WriteFormatted($"{target.Machine.Id}, {target.Environment}, {target.Cpu}\n");
        map.WriteFormatted($"load ${start:X4}-${start + bytes.Length - 1:X4} ({bytes.Length} {(bytes.Length == 1 ? "byte" : "bytes")})\n");
        if (build.Map?.Segment is { } segment) { map.WriteFormatted($"segment ${segment:X4}\n"); }
        map.WriteFormatted($"entry ${build.Entry:X4}\n\nsections\n");
        foreach ((string name, int origin, int length) in Sections(build.Result))
        {
            map.WriteFormatted($"  {name,-16} ${origin:X4}-${origin + length - 1:X4} {length,6}\n");
        }

        map.Write("\nsymbols\n");
        foreach (AssemblySymbol symbol in build.Result.SymbolDefinitions
            .OrderBy(symbol => symbol.Value)
            .ThenBy(symbol => symbol.Name, StringComparer.Ordinal))
        {
            string kind = symbol.IsConstant ? "constant" : "label";
            string value = symbol.Value >= 0 && symbol.Value < Top(target) ? $"${symbol.Value:X4}" : symbol.Value.ToString(CultureInfo.InvariantCulture);
            map.WriteFormatted($"  {symbol.Name,-24} {value} {kind}\n");
        }

        return map.ToString();
    }

    // Each section that emitted code or data, with what it emitted: up to its last byte, as SourceBuild.Emitted loads.
    private static IEnumerable<(string Name, int Origin, int Length)> Sections(AssemblyResult result)
    {
        int[] used = new int[result.Sections.Count];
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.Size != 0) { used[entry.Section] = Math.Max(used[entry.Section], entry.Offset + entry.Size); }
        }

        for (int index = 0; index < used.Length; index++)
        {
            if (used[index] != 0)
            {
                yield return (result.Sections[index].Name, result.Sections[index].Origin, used[index]);
            }
        }
    }

    // Where the build writes the linker configuration it made from the memory map.
    private static string MadeConfigurationPath(ProjectTarget target) =>
        Path.Join(target.Project.Intermediate, target.Name, "memory.cfg");

    private static void Write(TargetBuild build)
    {
        string output = Path.GetDirectoryName(build.Binary) ?? build.Target.Project.Output;
        Directory.CreateDirectory(output);
        Directory.CreateDirectory(Path.GetDirectoryName(build.Record) ?? build.Target.Project.Intermediate);
        File.WriteAllBytes(build.Binary, Image(build).Bytes);
        File.WriteAllText(build.DebugFile, SourceBuild.DebugInfo(build.Result));
        File.WriteAllText(build.MapFile, Map(build));
    }

    // The build record, with what the environment wrote.
    private static void WriteRecord(TargetBuild build)
    {
        JsonObject defines = [];
        foreach ((string name, long value) in build.Target.Symbols().OrderBy(pair => pair.Key, StringComparer.Ordinal))
        {
            defines[name] = value;
        }

        JsonObject record = new()
        {
            ["target"] = build.Target.Name,
            ["machine"] = build.Target.Machine.Id,
            ["environment"] = build.Target.Environment,
            ["cpu"] = build.Target.Cpu.Name,
            ["sources"] = new JsonArray([.. build.Sources.Select(file => (JsonNode?)file.Path)]),
            ["defines"] = defines,
            ["file"] = build.Media.File,
            ["image"] = build.Media.Image
        };

        File.WriteAllText(build.Record, record.ToJsonString(new() { WriteIndented = true }));
    }

    // A program's binary is one block: each segment must start where the one below it ends, but for the bytes that
    // align it, which are 0 in the binary.
    private static void RequireOneBlock(ProjectTarget target, List<(int Address, ReadOnlyMemory<byte> Bytes)> segments)
    {
        List<(int Address, ReadOnlyMemory<byte> Bytes)> ordered = [.. segments.OrderBy(segment => segment.Address)];
        for (int index = 1; index < ordered.Count; index++)
        {
            int end = ordered[index - 1].Address + ordered[index - 1].Bytes.Length;
            int gap = ordered[index].Address - end;
            if (gap < 0 || gap >= MemoryMap.Alignment(target))
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: a program's binary is one block, but its code and data end at ${end - 1:X4} and the next part starts at ${ordered[index].Address:X4}.");
            }
        }
    }

    // Every real CPU named by a .cpu left after preprocessing must be one the machine has. The assembler judges
    // unknown names and macro-only sets such as Pcode, whose macros write p-code under the 6502.
    private static void CheckCpus(ProjectTarget target, AssemblyProject project)
    {
        List<string> errors = [];
        foreach (AssemblyStatement statement in project.Statements)
        {
            if (statement.Kind != AssemblyStatementKind.Cpu) { continue; }
            string name = statement.Operand.Text.Trim();
            ProjectCpu machine = ProjectTarget.MachineCpu(target.Machine, target.Environment, target.Cpu);
            if (ProjectCpu.Allows(name, [machine.AssemblerName])) { continue; }

            string where = statement.Location is { } location ? $"{location.Path}({location.Line + 1}): " : "";
            errors.Add(
                $"{where}.cpu {name} names a CPU target {target.Name} lacks: its machine, {target.Machine.Id}, runs {machine} code.");
        }

        if (errors.Count != 0)
        {
            throw new ProjectException($"{target.Project.File}: target {target.Name}:{Environment.NewLine}{string.Join(Environment.NewLine, errors)}");
        }
    }

    // Names starting with RC_, in any case, are the SDK's: the project's sources may use them but not define them, as a
    // symbol at any scope, a textual definition or a macro. The predefined ones are defined at "<predefined>", not in a
    // file, and the SDK's own headers may define more.
    private static void CheckReservedNames(ProjectTarget target, AssemblyResult result, List<AssemblySource> sources)
    {
        string sdk = Path.GetFullPath(SdkModules.SdkDirectory) + Path.DirectorySeparatorChar;
        bool Own(string path) => File.Exists(path) && !Path.GetFullPath(path).StartsWith(sdk, StringComparison.OrdinalIgnoreCase);

        List<string> errors = [];
        foreach (AssemblySymbol symbol in result.SymbolDefinitions)
        {
            if (Reserved(symbol.Name) && symbol.Location is { } location && Own(location.Path))
            {
                errors.Add($"{location.Path}({location.Line + 1}): {symbol.Name}: names starting with {TargetDefines.Prefix} are the SDK's; give it another name.");
            }
        }

        // Textual definitions and macros are not symbols: their directives are found in the text of the sources and
        // of the files they include, as the assembly opened them, on the lines it assembled, as the symbols are.
        AssemblySkippedLines? skipped = result.SkippedLines;
        IEnumerable<string> opened = skipped?.Skipped.Keys ?? [];
        foreach (string path in sources.Select(source => source.Path).Concat(opened).Distinct(StringComparer.OrdinalIgnoreCase).Where(Own))
        {
            string[] lines = File.ReadAllLines(path);
            for (int line = 0; line < lines.Length; line++)
            {
                if (skipped?.IsAssembled(path, line) == false) { continue; }
                Match match = DefinitionLine().Match(lines[line]);
                if (match.Success && Reserved(match.Groups["name"].Value))
                {
                    errors.Add($"{path}({line + 1}): {match.Groups["name"].Value}: names starting with {TargetDefines.Prefix} are the SDK's; give it another name.");
                }
            }
        }

        if (errors.Count != 0)
        {
            throw new ProjectException($"{target.Project.File}: target {target.Name}:{Environment.NewLine}{string.Join(Environment.NewLine, errors)}");
        }
    }

    // Whether a name, or the last part of a scoped one, starts with RC_ in any case.
    private static bool Reserved(string name)
    {
        int scope = name.LastIndexOf("::", StringComparison.Ordinal);
        return name[(scope < 0 ? 0 : scope + 2)..].StartsWith(TargetDefines.Prefix, StringComparison.OrdinalIgnoreCase);
    }

    // A line that defines a textual definition or a macro, with an optional label before the directive.
    [GeneratedRegex(@"^\s*(?:[A-Za-z_][A-Za-z0-9_]*:\s*)?\.(?:define|macro|mac)\s+(?<name>[A-Za-z_][A-Za-z0-9_]*)", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex DefinitionLine();

    // Where a target starts when its project names no entry: the first byte its own sources emit, the project's and
    // the target's rather than the platform folders', which assemble before them; null when they emit none.
    private static int? FirstOwnAddress(ProjectTarget target, AssemblyResult result, List<TargetSourceFile> files)
    {
        HashSet<string> platform = [with(StringComparer.OrdinalIgnoreCase), .. target.PlatformFiles()];
        HashSet<string> own = [with(StringComparer.OrdinalIgnoreCase), .. files.Select(file => file.Path).Where(path => !platform.Contains(path))];
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.Size == 0 || entry.Location is not { } location) { continue; }
            while (location.ExpandedFrom is { } outer) { location = outer; }
            if (own.Contains(location.Path)) { return entry.Address; }
        }

        return null;
    }

    private static ProjectException Errors(ProjectTarget target, IEnumerable<AssemblyDiagnostic> diagnostics)
    {
        IEnumerable<string> errors = diagnostics.Select(diagnostic => diagnostic.Location is { } location
            ? $"{location.Path}({location.Line + 1}): {diagnostic.Message}"
            : diagnostic.Message);

        return new($"{target.Project.File}: target {target.Name}:{Environment.NewLine}{string.Join(Environment.NewLine, errors)}");
    }

    private static string Read(ProjectTarget target, string path, string what)
    {
        try
        {
            return File.ReadAllText(path);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            throw new ProjectException($"{target.Project.File}: target {target.Name}: the {what} {path} cannot be read: {exception.Message}");
        }
    }
}