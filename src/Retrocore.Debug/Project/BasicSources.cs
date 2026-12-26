// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Documentation;
using Retrocore.Hosting.Project;

namespace Retrocore.Debug.Project;

/// <summary>
///  A project's BASIC sources: their programs' names, and each source read as the machine's BASIC.
/// </summary>
internal static class BasicSources
{
    /// <summary>
    ///  Gets the BASIC an Apple II target's machine starts in, as <c>Apple2DebugTarget.Basic</c> gives it: Integer
    ///  BASIC on the Apple II, the enhanced IIe's, the IIc's and the IIc Plus's AppleSoft, which takes lowercase
    ///  keywords, or the original's on the others.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The dialect.</returns>
    internal static BasicDialect AppleDialect(ProjectTarget target) => target.Machine.Id switch
    {
        "apple2-ii" => BasicDialect.Integer,
        "apple2-iie-enhanced" or "apple2-iic" or "apple2-iic-plus" => BasicDialect.AppleSoft,
        _ => BasicDialect.AppleSoftOriginal
    };

    /// <summary>
    ///  Gets a source's file name up to its first dot, which its program's name on a disk is made from.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <returns>The name's start, such as <c>menu</c> for <c>menu.applesoft.bas</c>.</returns>
    internal static string Stem(string path)
    {
        string file = Path.GetFileName(path);
        int dot = file.IndexOf('.', StringComparison.Ordinal);
        return dot < 0 ? file : file[..dot];
    }

    /// <summary>
    ///  Gets the warnings a target's BASIC sources have as its environment reads them, such as a line longer than the
    ///  machine's input takes or a <c>GOTO</c> to a line there is not, as the build prints them, under the rule
    ///  <c>basic</c>. Errors fail the build instead, where the environment reads the sources.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The warnings, none where the environment takes no BASIC or the target has no BASIC sources.</returns>
    /// <exception cref="IOException">A source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A source cannot be read.</exception>
    internal static IEnumerable<DocumentationDiagnostic> Warnings(ProjectTarget target)
    {
        if (target.Built?.BasicDialectOf(target) is not { } dialect) { yield break; }
        foreach (string path in target.BasicFiles())
        {
            // The editor's analysis, whose warnings add to the parse's: such as a line too long to type, or a GOTO to no line.
            BasicSource source = BasicSource.Analyze(File.ReadAllText(path), dialect, path);
            foreach (BasicDiagnostic diagnostic in source.Diagnostics.Where(diagnostic => diagnostic.Severity == BasicSeverity.Warning))
            {
                yield return new(diagnostic.Message, path, diagnostic.Line, DocumentationSeverity.Warning, Rule);
            }
        }
    }

    /// <summary>
    ///  The rule the build names BASIC sources' warnings by.
    /// </summary>
    internal const string Rule = "basic";

    /// <summary>
    ///  Reads a BASIC source as the machine's dialect: its extension or pragma may name that dialect but no other. Its
    ///  errors fail the build, each as <c>path(line): error: message</c>; its warnings, such as a line out of order, do
    ///  not: the build prints them (<see cref="Warnings"/>).
    /// </summary>
    /// <param name="target">The target, for its errors.</param>
    /// <param name="path">The source's full path.</param>
    /// <param name="dialect">The machine's BASIC.</param>
    /// <returns>The program.</returns>
    /// <exception cref="ProjectException">The source names another dialect, or has errors.</exception>
    /// <exception cref="IOException">The source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The source cannot be read.</exception>
    internal static BasicProgram Read(ProjectTarget target, string path, BasicDialect dialect)
    {
        BasicParseResult parsed = BasicProgram.Parse(File.ReadAllText(path), dialect, path);
        if (parsed.Dialect is { } named && !named.Name.Equals(dialect.Name, StringComparison.OrdinalIgnoreCase))
        {
            throw new ProjectException(
                $"{target.Project.File}: target {target.Name}: {path} is {named.Name}, but the {target.Machine.Id}'s BASIC is {dialect.Name}.");
        }

        if (parsed.Program is { } program) { return program; }
        List<string> lines = [$"{target.Project.File}: target {target.Name}: {path} does not read as {dialect.Name}:"];
        foreach (BasicDiagnostic diagnostic in parsed.Diagnostics.Where(diagnostic => diagnostic.Severity == BasicSeverity.Error))
        {
            lines.Add($"{path}({diagnostic.Line + 1}): error: {diagnostic.Message}");
        }

        throw new ProjectException(string.Join(Environment.NewLine, lines));
    }
}
