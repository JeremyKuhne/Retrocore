// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;

namespace Retrocore.Debug.Project;

/// <summary>
///  What <c>retrocore build</c> keeps across the targets it builds for their warnings: each file's documentation,
///  read once, and which exclusions each target that read their file left unused, so that one is reported only when
///  every such target did, as a file several targets share may need it for one of them alone.
/// </summary>
internal sealed class BuildLint
{
    private bool _incomplete;
    private readonly Dictionary<string, int> _readBy = [with(StringComparer.OrdinalIgnoreCase)];
    private readonly Dictionary<(string Path, int Line, string Message), (DocumentationDiagnostic Diagnostic, int Targets)> _unused = [];

    /// <summary>
    ///  Gets the files read, by full path.
    /// </summary>
    internal Dictionary<string, DocumentationFile> Parsed { get; } = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Records a target's check: the files it read and the exclusions it left unused.
    /// </summary>
    /// <param name="documentation">The target's documentation.</param>
    /// <param name="found">What <see cref="AssemblyLint.Check"/> gave.</param>
    internal void Checked(DocumentationSet documentation, List<DocumentationDiagnostic> found)
    {
        foreach (DocumentationFile file in documentation.Files)
        {
            string path = Path.GetFullPath(file.Path);
            _readBy[path] = _readBy.GetValueOrDefault(path) + 1;
        }

        foreach (DocumentationDiagnostic unused in found.Where(diagnostic => diagnostic.Rule == DocumentationRules.Exclusion))
        {
            (string, int, string) key = (Path.GetFullPath(unused.Path), unused.Line, unused.Message);
            _unused[key] = (unused, _unused.TryGetValue(key, out var seen) ? seen.Targets + 1 : 1);
        }
    }

    /// <summary>
    ///  Records that a target was left out, did not build, or its check failed, so which files it reads, and which
    ///  exclusions it needs, is not known.
    /// </summary>
    internal void Failed() => _incomplete = true;

    /// <summary>
    ///  Prints the exclusions that every target reading their file left unused, as information; none once a target was
    ///  left out, did not build, or its check failed, as that target may need any of them.
    /// </summary>
    /// <param name="output">Where they go.</param>
    internal void ReportUnused(TextWriter output)
    {
        if (_incomplete) { return; }
        foreach (((string path, int line, string _), (DocumentationDiagnostic diagnostic, int targets)) in _unused
            .OrderBy(pair => pair.Key.Path, StringComparer.OrdinalIgnoreCase)
            .ThenBy(pair => pair.Key.Line))
        {
            if (targets == _readBy.GetValueOrDefault(path)) { output.WriteLine(Line(diagnostic)); }
        }
    }

    /// <summary>
    ///  Gets a diagnostic as the build prints it: <c>path(line): warning rule: message</c>, or <c>info</c>.
    /// </summary>
    /// <param name="diagnostic">The diagnostic.</param>
    /// <returns>The line.</returns>
    internal static string Line(DocumentationDiagnostic diagnostic)
    {
        string severity = diagnostic.Severity == DocumentationSeverity.Warning ? "warning" : "info";
        return $"{diagnostic.Path}({diagnostic.Line + 1}): {severity} {diagnostic.Rule}: {diagnostic.Message}";
    }
}
