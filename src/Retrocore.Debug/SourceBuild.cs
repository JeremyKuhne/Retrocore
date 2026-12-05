// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Project;
using Retrocore.Isa;

namespace Retrocore.Debug;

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
        AssemblyOptions options = new(cpu, origin, 0x10000 - origin)
        {
            Dialect = dialect ?? AssemblyDialect.Native,
            SourceResolver = new OverlayBaseResolver(OverlayBaseResolver.SdkFallback),
            SdkPaths = [SdkModules.SdkDirectory],
            PredefinedSymbols = symbols is null ? [] : new Dictionary<string, long>(symbols),
            LinkerConfiguration = linkerConfiguration is null
                ? null
                : new(File.ReadAllText(linkerConfiguration), Path.GetFullPath(linkerConfiguration))
        };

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
            result = new Assembler.Assembler().Assemble(parsed.Project, options);
        }

        if (!result.Success) { throw Errors(result.Diagnostics); }
        return result;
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
    ///  Gets each section's emitted bytes and load address, without the unused rest of a native image.
    /// </summary>
    /// <param name="result">The assembly output.</param>
    /// <param name="includeDeclaredTails">Whether explicitly untrimmed section padding is loaded as well.</param>
    /// <returns>The address and bytes of each section that emitted code or data, in output order.</returns>
    internal static IEnumerable<(int Address, ReadOnlyMemory<byte> Bytes)> Emitted(
        AssemblyResult result,
        bool includeDeclaredTails = false)
    {
        foreach ((AssemblySection section, int length) in EmittedSections(result, includeDeclaredTails))
        {
            yield return (section.Origin, section.Bytes[..length]);
        }
    }

    /// <summary>
    ///  Gets each loadable section and the length of its emitted bytes.
    /// </summary>
    /// <param name="result">The assembly output.</param>
    /// <param name="includeDeclaredTails">Whether explicitly untrimmed section padding is included.</param>
    /// <returns>The sections and lengths, in output order.</returns>
    internal static IEnumerable<(AssemblySection Section, int Length)> EmittedSections(
        AssemblyResult result,
        bool includeDeclaredTails = false)
    {
        int[] used = new int[result.Sections.Count];
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.Size != 0) { used[entry.Section] = Math.Max(used[entry.Section], entry.Offset + entry.Size); }
        }

        for (int index = 0; index < used.Length; index++)
        {
            AssemblySection section = result.Sections[index];
            int length = includeDeclaredTails && section.HasDeclaredTail ? section.Bytes.Length : used[index];
            if (length != 0)
            {
                yield return (section, length);
            }
        }
    }

    /// <summary>
    ///  Gets the single output file's bytes.
    /// </summary>
    /// <param name="result">The assembly output.</param>
    /// <returns>The linker or Merlin output file, or the only section that holds bytes.</returns>
    /// <exception cref="InvalidDataException">The output has several files or sections.</exception>
    internal static ReadOnlyMemory<byte> OutputBytes(AssemblyResult result)
    {
        if (result.Files.Count == 1) { return result.Files.Values.Single(); }
        AssemblySection[] sections = [.. Loadable(result)];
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
