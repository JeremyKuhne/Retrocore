// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Isa;

namespace Retrocore.Debug;

/// <summary>
///  An assembly's warnings as lint diagnostics, which <c>ignore=</c> exclusions filter as they do the documentation
///  lint's: the assembler's own (<see cref="AssemblyResult.Warnings"/>), the static analyses'
///  (<see cref="AnalysisLint"/>), and for the build, uses of deprecated definitions (<see cref="DeprecatedUses"/>).
///  <c>retrocore build</c> prints them; the editor shows the assembler's with its other diagnostics, the analyses'
///  after them, and the uses of deprecated definitions through <see cref="DeprecatedUses"/> itself.
/// </summary>
internal static class AssemblyLint
{
    /// <summary>
    ///  Gets the assembler's warnings as lint diagnostics, each at its line, or for a macro's body, at the line that
    ///  invokes the macro, where an exclusion can go.
    /// </summary>
    /// <param name="result">The assembly.</param>
    /// <returns>The diagnostics, before exclusions.</returns>
    internal static IEnumerable<DocumentationDiagnostic> Warnings(AssemblyResult result)
    {
        // A file included twice gives the same line twice.
        HashSet<(string Rule, string Path, int Line, string Message)> seen = [];
        foreach (AssemblyDiagnostic warning in result.Warnings)
        {
            AssemblyLocation? location = warning.Location;
            while (location is { IsMacroExpansion: true, ExpandedFrom: { } from }) { location = from; }
            if (warning.Rule is not { } rule || location is null || !Path.IsPathFullyQualified(location.Path))
            {
                continue;
            }

            string path = Path.GetFullPath(location.Path);
            if (!seen.Add((rule, path, location.Line, warning.Message))) { continue; }
            yield return new(warning.Message, path, location.Line, DocumentationSeverity.Warning, rule);
        }
    }

    /// <summary>
    ///  Gets an assembly's warnings, the static analyses' findings and each use of a definition its documentation
    ///  deprecates, less what the files' exclusions turn off,
    ///  with information for each exclusion of the assembler's rules that turns nothing off, other than on a line
    ///  conditional assembly left out. The analyses' exclusions are not reported unused here, as the build cannot
    ///  see a contract a routine inherits from another module; the editor and CI report them.
    /// </summary>
    /// <param name="result">The assembly; one with errors has none.</param>
    /// <param name="documentation">Its documentation.</param>
    /// <param name="others">Other modules' documentation, for <c>Inherit:</c>.</param>
    /// <param name="cpu">
    ///  The CPU the build starts with, for a line no code tells the CPU of, to tell a mnemonic from a deprecated name;
    ///  null for the one a <c>.cpu</c> above the line names, or the 6502. A file included under two CPUs is read as
    ///  one of them, where the editor accepts either's mnemonics.
    /// </param>
    /// <param name="macro10">
    ///  Whether a file was assembled as MACRO-10, whose instructions are not looked at for deprecated names; a file
    ///  whose first line's pragma says so, or a <c>.mac</c> file with no pragma, counts too, as in the editor. An
    ///  overlay's base file, which none of these names, is read as native code.
    /// </param>
    /// <param name="cancellation">Stops the analyses.</param>
    /// <returns>The diagnostics.</returns>
    internal static List<DocumentationDiagnostic> Check(
        AssemblyResult result,
        DocumentationSet documentation,
        IEnumerable<DocumentationSet>? others = null,
        InstructionSet? cpu = null,
        Func<string, bool>? macro10 = null,
        CancellationToken cancellation = default)
    {
        if (!result.Success) { return []; }

        // The analyses follow routines from their contracts, so a program that documents none has nothing for them.
        bool contracts = documentation.Topics.Any(topic =>
            topic.Kind == DocumentationKind.Routine && topic.HasContract(_ => true));

        List<DocumentationDiagnostic> found = contracts
            ? [.. Warnings(result), .. new AnalysisLint().Check(result, documentation, others, cancellation)]
            : [.. Warnings(result)];

        Dictionary<string, string[]> lines = [with(StringComparer.OrdinalIgnoreCase)];
        found.AddRange(DeprecatedUses.Find(
            documentation.Topics,
            documentation.Files.Select(file => file.Path),
            LinesOf,
            result.SkippedLines,
            (string path, int line, out bool ambiguous) =>
            {
                ambiguous = false;
                return documentation.InstructionSetAt(path, line) ?? cpu;
            },
            path => macro10?.Invoke(path) == true || SourceText.Macro10Dialect(path, LinesOf(path)) == true));

        return DocumentationExclusions.Apply(
            found,
            documentation.Files,
            exclusion => DocumentationRules.AssemblerRules.Contains(exclusion.Rule)
                && result.SkippedLines?.IsAssembled(exclusion.Path, exclusion.Line) != false);

        string[] LinesOf(string path)
        {
            if (!lines.TryGetValue(path, out string[]? known))
            {
                lines[path] = known = File.Exists(path) ? SourceText.Lines(File.ReadAllText(path)) : [];
            }

            return known;
        }
    }

    /// <summary>
    ///  Reads the documentation of every file an assembly took a statement or a definition from, as on disk.
    /// </summary>
    /// <param name="result">The assembly.</param>
    /// <param name="module">The module's name, for links to it.</param>
    /// <param name="parsed">
    ///  Files already read, by full path, which this adds to, so builds of several targets read each shared file once;
    ///  null to read every file.
    /// </param>
    /// <returns>The documentation.</returns>
    internal static DocumentationSet Documentation(
        AssemblyResult result,
        string? module = null,
        Dictionary<string, DocumentationFile>? parsed = null)
    {
        // A file may give a warning, as a .warning, and emit and define nothing; its exclusions apply too.
        IEnumerable<string?> paths = result.SourceMap
            .Select(entry => entry.Location?.Path)
            .Concat(result.SymbolDefinitions.Select(symbol => symbol.Location?.Path))
            .Concat(Warnings(result).Select(warning => warning.Path));

        List<DocumentationFile> files = [.. paths
            .OfType<string>()
            .Where(path => Path.IsPathFullyQualified(path) && File.Exists(path))
            .Select(Path.GetFullPath)
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .Select(Read)];

        return DocumentationSet.Create(files, result, module);

        DocumentationFile Read(string path)
        {
            if (parsed?.TryGetValue(path, out DocumentationFile? known) == true) { return known; }
            DocumentationFile file = DocumentationParser.Parse(File.ReadAllText(path), path);
            parsed?.Add(path, file);
            return file;
        }
    }
}
