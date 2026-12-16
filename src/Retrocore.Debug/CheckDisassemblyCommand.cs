// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Isa;
using Retrocore.Media;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  Checks a disassembly against the original program and the disassembly standard, so an agent or a reviewer gets
///  one verdict: whether the bytes match, what the editor's lint and static analyses report, whether its historical
///  names are the SDK's, and which of its claims are inferences and which ranges are of unknown purpose.
/// </summary>
/// <remarks>
///  <para>
///   <c>--check-disassembly source.asm original.bin --origin $0800</c>, or <c>--check-disassembly source.asm --disk
///   image.dsk --file "NAME"</c> for a binary file on a DOS disk, which gives its own address. The
///   <c>retrocore-disassembly</c> skill's guide gives the standard each check stands for.
///  </para>
/// </remarks>
internal static partial class CheckDisassemblyCommand
{
    private const string Usage = """
        Usage: --check-disassembly source.asm original.bin --origin $0800
               --check-disassembly source.asm --disk image.dsk --file "NAME"
        """;

    /// <summary>
    ///  The phrase that starts an inferred claim, which the check lists for review.
    /// </summary>
    internal const string InferredPhrase = "Inferred from";

    /// <summary>
    ///  The phrase that marks a range no code was found to reach, which the check lists for review.
    /// </summary>
    internal const string UnknownPhrase = "purpose unknown";

    /// <summary>
    ///  Runs the command.
    /// </summary>
    /// <param name="args">The arguments after <c>--check-disassembly</c>.</param>
    /// <returns>The process exit code: 0 when every check passes, 1 when one fails, 2 for bad arguments.</returns>
    internal static int Run(string[] args) => Run(args, Console.Out);

    /// <summary>
    ///  Runs the command, writing its report.
    /// </summary>
    /// <param name="args">The arguments after <c>--check-disassembly</c>.</param>
    /// <param name="output">Where the report goes.</param>
    /// <returns>The process exit code: 0 when every check passes, 1 when one fails, 2 for bad arguments.</returns>
    internal static int Run(string[] args, TextWriter output)
    {
        List<string> positional = [];
        Dictionary<string, string> options = [with(StringComparer.OrdinalIgnoreCase)];
        for (int index = 0; index < args.Length; index++)
        {
            if (!args[index].StartsWith("--", StringComparison.Ordinal))
            {
                positional.Add(args[index]);
            }
            else if (index + 1 < args.Length)
            {
                options[args[index]] = args[++index];
            }
            else
            {
                output.WriteLine($"{args[index]} needs a value.\n{Usage}");
                return 2;
            }
        }

        bool fromDisk = options.ContainsKey("--disk");
        if (positional.Count != (fromDisk ? 1 : 2)
            || (fromDisk && !options.ContainsKey("--file"))
            || (!fromDisk && !options.ContainsKey("--origin")))
        {
            output.WriteLine(Usage);
            return 2;
        }

        string source = Path.GetFullPath(positional[0]);
        byte[] original;
        int origin;
        try
        {
            (original, origin) = fromDisk
                ? FromDisk(options["--disk"], options["--file"])
                : (File.ReadAllBytes(positional[1]), CommandAddress.Parse(options["--origin"]));

            if (!File.Exists(source)) { throw new FileNotFoundException($"{source} does not exist.", source); }
        }
        catch (Exception exception) when (Expected(exception))
        {
            output.WriteLine(exception.Message);
            return 2;
        }

        int failures = 0;
        output.WriteLine($"Checking {source} against {original.Length} bytes at ${origin:X4}.");

        // 1. The bytes.
        string? difference = Difference(source, original, origin);
        Report(output, "BYTES", difference is null ? [] : [difference], ref failures);

        // 2. The editor's lint and static analyses, the Keeps: check among them.
        LanguageWorkspace workspace = new(new SilentLanguageClient());
        workspace.SetUnlinkedWords(UnlinkedNameWords(source), []);
        (SourceAnalysis analysis, Dictionary<string, List<Diagnostic>> problems) = workspace
            .CheckAsync(source, CancellationToken.None).GetAwaiter().GetResult();

        string[] lines = File.ReadAllLines(source);
        List<string> lint = [.. problems
            .Where(pair => string.Equals(Path.GetFullPath(pair.Key), source, StringComparison.OrdinalIgnoreCase))
            .SelectMany(pair => pair.Value)
            .Where(diagnostic => diagnostic.Severity is DiagnosticSeverity.Error or DiagnosticSeverity.Warning)
            .OrderBy(diagnostic => diagnostic.Range.Start.Line)
            .Select(diagnostic => $"line {diagnostic.Range.Start.Line + 1}: {diagnostic.Code ?? "error"}: {diagnostic.Message}")];

        lint.AddRange(Strictness(lines));
        lint.AddRange(UppercaseMnemonics(lines));
        lint.AddRange(Undocumented(lines));
        Report(output, "LINT", lint, ref failures);

        // 3. Keeps: promises the analysis neither confirmed nor refuted, which a disassembly leaves out.
        Report(output, "KEEPS", UnverifiedKeeps(analysis, workspace.SdkAnalyses()), ref failures);

        // 4. Historical names, which must be copied from the SDK's definitions.
        Report(output, "ALSO", HistoricalNames(analysis, source, workspace.SdkAnalyses()), ref failures);

        // 5. What a reviewer reads: the inferences and the ranges of unknown purpose.
        List<string> inferred = Lines(lines, InferredPhrase);
        List<string> unknown = Lines(lines, UnknownPhrase);
        output.WriteLine($"INFERRED: {inferred.Count} (for review)");
        foreach (string line in inferred) { output.WriteLine($"  {line}"); }
        output.WriteLine($"UNKNOWN: {unknown.Count} (for review)");
        foreach (string line in unknown) { output.WriteLine($"  {line}"); }

        output.WriteLine(failures == 0 ? "RESULT: PASS" : $"RESULT: FAIL ({failures} problems)");
        return failures == 0 ? 0 : 1;
    }

    private static bool Expected(Exception exception) => exception is IOException
        or InvalidDataException
        or ArgumentException
        or FormatException
        or OverflowException
        or UnauthorizedAccessException;

    private static void Report(TextWriter output, string check, List<string> problems, ref int failures)
    {
        output.WriteLine(problems.Count == 0 ? $"{check}: PASS" : $"{check}: FAIL ({problems.Count})");
        foreach (string problem in problems) { output.WriteLine($"  {problem}"); }
        failures += problems.Count;
    }

    // Where the source assembles differently from the original, or null when it assembles the same.
    private static string? Difference(string source, byte[] original, int origin)
    {
        AssemblyOptions options = new("Mos6502", origin, original.Length)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            SdkPaths = [SdkModules.SdkDirectory]
        };

        AssemblyResult assembled = new Assembler.Assembler().Assemble(new AssemblySource(File.ReadAllText(source), source), options);
        if (!assembled.Success)
        {
            return "it does not assemble: "
                + string.Join("; ", assembled.Diagnostics.Select(diagnostic => $"line {diagnostic.Location?.Line + 1}: {diagnostic.Message}"));
        }

        ReadOnlySpan<byte> bytes = assembled.Sections.Count == 0 ? [] : assembled.Sections[0].Bytes.Span;
        int same = bytes.CommonPrefixLength(original);
        if (same == original.Length && bytes.Length == original.Length) { return null; }
        string address = $"${origin + same:X4}";
        return same < bytes.Length && same < original.Length
            ? $"the first difference is at {address}: the original has ${original[same]:X2}, the source gives ${bytes[same]:X2}"
            : $"the source gives {bytes.Length} bytes, the original has {original.Length}; they differ from {address}";
    }

    // The prose words the editor's settings exempt from the unlinked-name lint, as VS Code passes them from the nearest
    // folder above the source with a .vscode/settings.json (the repository's), so the check agrees with the editor.
    private static HashSet<string> UnlinkedNameWords(string source)
    {
        for (string? folder = Path.GetDirectoryName(source); folder is not null; folder = Path.GetDirectoryName(folder))
        {
            string settings = Path.Join(folder, ".vscode", "settings.json");
            if (!File.Exists(settings))
            {
                continue;
            }

            JsonDocumentOptions options = new()
            {
                CommentHandling = JsonCommentHandling.Skip,
                AllowTrailingCommas = true
            };

            using JsonDocument document = JsonDocument.Parse(File.ReadAllText(settings), options);
            if (!document.RootElement.TryGetProperty("retrocore.lint.unlinkedNameWords", out JsonElement words)
                || words.ValueKind != JsonValueKind.Array)
            {
                return [];
            }

            return [.. words.EnumerateArray().Select(word => word.GetString()).OfType<string>()];
        }

        return [];
    }

    // The first line must opt in to the style checks.
    private static IEnumerable<string> Strictness(string[] lines)
    {
        if (lines.Length == 0
            || !lines[0].StartsWith("; retrocore:", StringComparison.Ordinal)
            || !lines[0].Contains("style=strict", StringComparison.Ordinal))
        {
            yield return "line 1: style: the first line must be \"; retrocore: style=strict\".";
        }
    }

    // Mnemonics are lowercase, which the lint does not check.
    private static IEnumerable<string> UppercaseMnemonics(string[] lines)
    {
        for (int index = 0; index < lines.Length; index++)
        {
            Match match = Instruction().Match(lines[index]);
            if (match.Success && InstructionDocs.IsMnemonic(match.Groups[1].Value))
            {
                yield return $"line {index + 1}: mnemonic-case: write {match.Groups[1].Value} in lowercase, as {match.Groups[1].Value.ToLowerInvariant()}.";
            }
        }
    }

    // Every definition at the top level, outside a routine, has a ;; block directly above it, which the lint does not
    // check: a routine, scope, macro or type, and an equate or label.
    private static IEnumerable<string> Undocumented(string[] lines)
    {
        for (int index = 0; index < lines.Length; index++)
        {
            Match match = Definition().Match(lines[index]);
            if (!match.Success || lines[index].Contains(" continued", StringComparison.Ordinal)) { continue; }
            if (index > 0 && lines[index - 1].StartsWith(";;", StringComparison.Ordinal)) { continue; }
            string name = match.Groups["name"].Value;
            yield return $"line {index + 1}: undocumented: {name} needs a ;; block directly above it saying what it is.";
        }
    }

    // The routines whose Keeps: the static analysis could not verify, as after a call it could not follow: a refuted
    // one is a keeps warning in the lint, and a disassembly gives only those it verified.
    private static List<string> UnverifiedKeeps(SourceAnalysis analysis, IEnumerable<SourceAnalysis> sdk)
    {
        if (!analysis.Result.Success) { return []; }
        List<DocumentationSet> others = [.. analysis.OtherModules(sdk).Select(module => module.Documentation)];
        List<string> problems = [];
        foreach (InstructionSet set in AnalysisLint.Sets(analysis.Documentation))
        {
            AnalysisContractReport report = new AnalysisContracts(
                analysis.Result,
                analysis.Documentation,
                set,
                analysis.Documentation.Model ?? "",
                others).Check();

            problems.AddRange(report.UnverifiedKeeps.Select(routine => $"not verified: {routine}; remove the items or the Keeps: line."));
        }

        return problems;
    }

    // Each Also: item the source gives must be one the SDK gives for a definition of the same value, with the same
    // documents, as a program copies it rather than citing anew.
    private static List<string> HistoricalNames(SourceAnalysis analysis, string source, IEnumerable<SourceAnalysis> sdk)
    {
        Dictionary<string, List<(DocumentationAlso Also, DocumentationTopic Topic)>> known = [with(StringComparer.Ordinal)];
        foreach (DocumentationTopic topic in sdk.SelectMany(module => module.Documentation.Topics))
        {
            foreach (DocumentationAlso also in DocumentationAlso.Of(topic.Sections))
            {
                if (!known.TryGetValue(also.Name, out var list)) { known[also.Name] = list = []; }
                list.Add((also, topic));
            }
        }

        List<string> problems = [];
        foreach (DocumentationTopic topic in analysis.Documentation.Topics
            .Where(topic => string.Equals(Path.GetFullPath(topic.Path), source, StringComparison.OrdinalIgnoreCase)))
        {
            foreach (DocumentationAlso also in DocumentationAlso.Of(topic.Sections))
            {
                string written = also.Sources.Count == 0 ? also.Name : $"{also.Name} ({string.Join(", ", also.Sources)})";
                if (!known.TryGetValue(also.Name, out var candidates))
                {
                    problems.Add($"line {topic.Line + 1}: also: no SDK definition has the historical name {also.Name}; "
                        + "a disassembly gives only historical names it copies from the SDK.");

                    continue;
                }

                if (candidates.Any(candidate => SameSources(candidate.Also, also) && SameValue(candidate.Topic, topic)))
                {
                    continue;
                }

                (DocumentationAlso sdkAlso, DocumentationTopic sdkTopic) = candidates[0];
                problems.Add($"line {topic.Line + 1}: also: {written} differs from the SDK's {sdkTopic.Name} in "
                    + $"{Path.GetFileName(sdkTopic.Path)}, which gives {sdkAlso.Name} ({string.Join(", ", sdkAlso.Sources)}); copy it exactly.");
            }
        }

        return problems;

        static bool SameSources(DocumentationAlso left, DocumentationAlso right) =>
            left.Sources.Order(StringComparer.Ordinal).SequenceEqual(right.Sources.Order(StringComparer.Ordinal), StringComparer.Ordinal);

        static bool SameValue(DocumentationTopic left, DocumentationTopic right) =>
            left.Value is null || right.Value is null || left.Value == right.Value;
    }

    private static List<string> Lines(string[] lines, string phrase) =>
        [.. lines
            .Select((line, index) => (Line: line, Number: index + 1))
            .Where(entry => entry.Line.Contains(phrase, StringComparison.OrdinalIgnoreCase))
            .Select(entry => $"line {entry.Number}: {entry.Line.Trim()}")];

    private static (byte[] Image, int Origin) FromDisk(string disk, string name)
    {
        DosFile file = DosCommand.Find(disk, name);
        return file.TryGetBinary(out int address, out ReadOnlyMemory<byte> data)
            ? (data.ToArray(), address)
            : throw new InvalidDataException($"\"{file.Name}\" is not a binary file.");
    }

    // A definition at column 0: a block directive with its name, or a name followed by = or :.
    [GeneratedRegex(@"^(?:\.(?:proc|scope|macro|struct|union|enum)\s+(?<name>[A-Za-z_]\w*)|(?<name>[A-Za-z_]\w*)\s*(?:=|:(?!:)))")]
    private static partial Regex Definition();

    // An indented line whose first word is in capitals, followed by an operand, a comment or nothing.
    [GeneratedRegex(@"^\s+([A-Z]{3}[0-7]?)(?=\s|;|$)(?!\s*=)")]
    private static partial Regex Instruction();
}
