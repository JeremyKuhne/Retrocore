// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting.Project;
using Retrocore.Isa;

namespace Retrocore.Hosting;

/// <summary>
///  Assembles a native, ca65 or Merlin source with the retrocore assembler for debugging.
/// </summary>
internal static class SourceBuild
{
    /// <summary>
    ///  Assembles a source file.
    /// </summary>
    /// <param name="source">The source file.</param>
    /// <param name="dialect">The dialect, or null for native unless the file's first-line pragma names one.</param>
    /// <param name="cpu">The CPU, as <c>.cpu</c> names it.</param>
    /// <param name="origin">The load address when no linker configuration places the code.</param>
    /// <param name="linkerConfiguration">An optional ld65-style linker configuration file.</param>
    /// <param name="symbols">Symbols defined before the source, as a build's switches; null for none.</param>
    /// <param name="supportedCpus">The machine's CPUs, or null when only assembling rather than launching.</param>
    /// <returns>The assembly result.</returns>
    /// <exception cref="InvalidDataException">The source has errors, listed in the message.</exception>
    internal static AssemblyResult Assemble(
        string source,
        AssemblyDialect? dialect,
        string cpu,
        int origin,
        string? linkerConfiguration,
        IReadOnlyDictionary<string, long>? symbols = null,
        IReadOnlyList<string>? supportedCpus = null)
    {
        string path = Path.GetFullPath(source);
        CpuCatalog.InstructionSets.TryGetValue(cpu, out InstructionSet? set);
        int top = (int)(set?.AddressMask + 1L ?? 0x10000);
        if (origin < 0 || origin >= top)
        {
            throw new InvalidDataException($"The load origin ${origin:X} is outside the starting CPU {cpu}'s addresses ($0-${top - 1:X}).");
        }

        int bankSize = AssemblyAddressRange.BankSize(set);
        // Explicit .org gaps can span banks. At the top of the bus, leave room to diagnose an actual wrap.
        AssemblyOptions options = Options(top);
        AssemblySource input = new(File.ReadAllText(path), path);
        AssemblyResult result;
        if (supportedCpus is null)
        {
            result = new Assembler.Assembler().Assemble(input, options);
        }
        else
        {
            AssemblyParseResult parsed = Assembler.Assembler.Parse(input, options);
            if (!parsed.Success) { throw Errors(parsed.Diagnostics); }
            CheckCpus(parsed.Project, supportedCpus);

            // Source for a narrower CPU that the machine runs too, the 8086 on an 80286, has that one's address space.
            int named = bankSize == 0 ? AddressSpace(parsed.Project) : 0;
            if (named > origin && named < top) { options = Options(named); }
            result = new Assembler.Assembler().Assemble(parsed.Project, options);
        }

        if (!result.Success) { throw Errors(result.Diagnostics); }
        return result;

        AssemblyOptions Options(int end) => new(cpu, origin, Math.Max(end - origin, bankSize), allowPcWrap: bankSize != 0)
        {
            TrimDefaultSection = bankSize != 0,
            Dialect = dialect ?? AssemblyDialect.Native,
            SourceResolver = new OverlayBaseResolver(OverlayBaseResolver.SdkFallback),
            SdkPaths = [SdkModules.SdkDirectory],
            PredefinedSymbols = symbols is null ? [] : new Dictionary<string, long>(symbols),
            LinkerConfiguration = linkerConfiguration is null
                ? null
                : new(File.ReadAllText(linkerConfiguration), Path.GetFullPath(linkerConfiguration))
        };
    }

    // The addresses of the widest CPU that a source names, or 0 when it names none.
    private static int AddressSpace(AssemblyProject project) => project.Statements
        .Where(statement => statement.Kind == AssemblyStatementKind.Cpu && statement.Label is null)
        .Select(statement => CpuCatalog.InstructionSets.TryGetValue(statement.Operand.Text.Trim(), out InstructionSet? set)
            ? (int)(set.AddressMask + 1L)
            : 0)
        .DefaultIfEmpty()
        .Max();

    /// <summary>
    ///  Assembles machine-bound source without admitting a banked CPU from the tooling catalog.
    /// </summary>
    /// <param name="source">The firmware or patch source.</param>
    /// <param name="options">The machine's assembly options.</param>
    /// <param name="cacheImage">Whether this consumer needs only ROM sections and optional symbols while off.</param>
    /// <param name="symbols">Whether to include BASIC symbols in a cached image.</param>
    /// <returns>The assembly result or an unsupported CPU diagnostic.</returns>
    internal static AssemblyResult AssembleForMachine(
        AssemblySource source,
        AssemblyOptions options,
        bool cacheImage = false,
        bool symbols = false)
    {
        return cacheImage
            ? SdkRomImageScope.Assemble(source, options, AssembleUnbanked, symbols: symbols)
            : AssembleUnbanked(source, options);
    }

    private static AssemblyResult AssembleUnbanked(AssemblySource source, AssemblyOptions options)
    {
        AssemblyParseResult parsed = Assembler.Assembler.Parse(source, options);
        if (!parsed.Success) { return Assembler.Assembler.Failed(parsed); }
        if (BankedCpu(options.Cpu) is { } starting) { return Unsupported(starting, location: null); }

        foreach (AssemblyStatement statement in parsed.Project.Statements)
        {
            if (statement.Kind == AssemblyStatementKind.Cpu
                && statement.Label is null
                && BankedCpu(statement.Operand.Text.Trim()) is { } banked)
            {
                return Unsupported(banked, statement.Location);
            }
        }

        return new Assembler.Assembler().Assemble(parsed.Project, options);

        static InstructionSet? BankedCpu(string name) =>
            CpuCatalog.InstructionSets.TryGetValue(name, out InstructionSet? set) && AssemblyAddressRange.BankSize(set) != 0
                ? set : null;

        AssemblyResult Unsupported(InstructionSet set, AssemblyLocation? location) =>
            Assembler.Assembler.Failed(new(parsed.Project, [new($"Banked {set.Name} source is not supported on this machine.", location)]));
    }

    private static InvalidDataException Errors(IEnumerable<AssemblyDiagnostic> diagnostics) => new(string.Join(
        Environment.NewLine,
        diagnostics.Select(diagnostic => diagnostic.Location is { } location
            ? $"{location.Path}({location.Line + 1}): {diagnostic.Message}"
            : diagnostic.Message)));

    private static void CheckCpus(AssemblyProject project, IReadOnlyList<string> supportedCpus)
    {
        foreach (AssemblyStatement statement in project.Statements)
        {
            if (statement.Kind != AssemblyStatementKind.Cpu || statement.Label is not null) { continue; }
            string name = statement.Operand.Text.Trim();
            if (ProjectCpu.Allows(name, supportedCpus)) { continue; }

            string where = statement.Location is { } location ? $"{location.Path}({location.Line + 1}): " : "";
            throw new InvalidDataException(
                $"{where}.cpu {name} names a CPU this machine lacks; it runs {string.Join(" or ", supportedCpus)} code.");
        }
    }

    /// <summary>
    ///  Tests whether a source assembles for a CPU, such as the Z80 of a program for the SoftCard: whether its first
    ///  <c>.cpu</c> directive after preprocessing, the one the assembler starts with, names it or a compatible
    ///  subset. Included files count, and directives in conditionals that are off do not.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The source is preprocessed as a build for the machine's own CPU would preprocess it, since conditionals such
    ///   as ca65's <c>.ifp02</c> test the CPU the build starts with: what that build would turn into another CPU's
    ///   code is that CPU's.
    ///  </para>
    /// </remarks>
    /// <param name="source">The source file.</param>
    /// <param name="dialect">The dialect, or null for native unless the file's first-line pragma names one.</param>
    /// <param name="startCpu">The machine's own CPU, which a build of the source otherwise starts with.</param>
    /// <param name="cpu">The CPU's name.</param>
    /// <returns>Whether it does; false when the source does not parse, which assembling it then reports.</returns>
    internal static bool DeclaresCpu(string source, AssemblyDialect? dialect, string startCpu, string cpu)
    {
        string path = Path.GetFullPath(source);
        AssemblyOptions options = new(startCpu, 0, 0x10000)
        {
            Dialect = dialect ?? AssemblyDialect.Native,
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblyParseResult parsed = Assembler.Assembler.Parse(new AssemblySource(File.ReadAllText(path), path), options);
        AssemblyStatement? first = parsed.Project.Statements.FirstOrDefault(
            node => node.Kind == AssemblyStatementKind.Cpu && node.Label is null);

        if (first is null) { return false; }
        string name = first.Operand.Text.Trim();
        return CpuCatalog.InstructionSets.TryGetValue(name, out InstructionSet? set)
            && !set.IsMacroOnly
            && ProjectCpu.Allows(name, [cpu]);
    }

    /// <summary>
    ///  Gets the sections that hold bytes, each with the address it loads at.
    /// </summary>
    /// <param name="result">The assembly output.</param>
    /// <returns>The loadable sections, in output order.</returns>
    internal static IEnumerable<AssemblySection> Loadable(AssemblyResult result) =>
        result.Sections.Where(section => section.Bytes.Length != 0);

    /// <summary>
    ///  Finds the banked instruction set in emitted code or data, including one selected in the source.
    /// </summary>
    /// <param name="result">The assembly output.</param>
    /// <returns>The banked set, or null for flat output.</returns>
    internal static InstructionSet? BankedSet(AssemblyResult result) => result.SourceMap
        .FirstOrDefault(entry => entry.Size != 0 && AssemblyAddressRange.BankSize(entry.InstructionSet) != 0)?.InstructionSet;

    /// <summary>
    ///  Gets each emitted load range, without the unused rest of a native image.
    /// </summary>
    /// <param name="result">The assembly output.</param>
    /// <returns>The address and bytes of each contiguous part of the output, in file order.</returns>
    internal static IEnumerable<(int Address, ReadOnlyMemory<byte> Bytes)> Emitted(AssemblyResult result)
    {
        int[] used = new int[result.Sections.Count];
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.Size != 0) { used[entry.Section] = Math.Max(used[entry.Section], entry.Offset + entry.Size); }
        }

        for (int index = 0; index < used.Length; index++)
        {
            int length = used[index];
            if (length == 0) { continue; }

            AssemblySection section = result.Sections[index];
            foreach (AssemblyAddressRange range in section.LoadRanges)
            {
                if (range.Offset >= length) { break; }
                yield return (range.Address, section.Bytes.Slice(range.Offset, Math.Min(range.Length, length - range.Offset)));
            }
        }
    }

    /// <summary>
    ///  Gets the single output file's bytes.
    /// </summary>
    /// <param name="result">The assembly output.</param>
    /// <param name="loadOrigin">The requested physical load origin for banked raw output, if supplied.</param>
    /// <returns>The linker or Merlin output file, or the only section that holds bytes.</returns>
    /// <exception cref="InvalidDataException">The output is nonlinear or has several files or sections.</exception>
    internal static ReadOnlyMemory<byte> OutputBytes(AssemblyResult result, int? loadOrigin = null)
    {
        if (result.Sections.Any(section => section.HasNonlinearLoad))
        {
            throw new InvalidDataException("Raw output cannot describe nonlinear load addresses.");
        }

        InstructionSet? banked = BankedSet(result);
        if (banked is null && result.Files.Count == 1) { return result.Files.Values.Single(); }

        AssemblySection[] sections = [.. Loadable(result)];
        if (banked is not null)
        {
            if (result.Files.Count != 0 || sections.Length != 1)
            {
                throw new InvalidDataException($"Raw output for banked {banked.Name} requires one linear native section, not a linker or Merlin file.");
            }

            if (loadOrigin is int origin && sections[0].Origin != origin)
            {
                throw new InvalidDataException(
                    $"Raw output loads at ${sections[0].Origin:X}, not the requested origin ${origin:X}. Use the physical load address as --origin.");
            }
        }

        return sections.Length == 1
            ? sections[0].Bytes
            : throw new InvalidDataException("The output has several sections; a linker configuration must place them in one file.");
    }

    /// <summary>
    ///  Gets a source file's debug information in cc65 .dbg format.
    /// </summary>
    /// <param name="result">The assembly output.</param>
    /// <returns>The .dbg records.</returns>
    internal static string DebugInfo(AssemblyResult result)
    {
        using StringWriter writer = new();
        AssemblyDebugFile.Write(result, writer);
        return writer.ToString();
    }

    /// <summary>
    ///  Parses a dialect name.
    /// </summary>
    /// <param name="name">native, ca65, merlin or macro10, or null.</param>
    /// <returns>The dialect, or null when none is given.</returns>
    internal static AssemblyDialect? Dialect(string? name) => name?.ToLowerInvariant() switch
    {
        null => null,
        "native" => AssemblyDialect.Native,
        "ca65" => AssemblyDialect.Ca65,
        "merlin" => AssemblyDialect.Merlin,
        "macro10" => AssemblyDialect.Macro10,
        _ => throw new ArgumentException($"Unknown dialect '{name}'; expected native, ca65, merlin or macro10.")
    };
}
