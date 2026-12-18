// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Hosting.Project;

namespace Retrocore.Debug.Project;

/// <summary>
///  A project's scripted transcript, <c>tests/&lt;name&gt;.transcript</c>: what a target's screen shows and what is
///  typed at it, in order, which <c>retrocore test</c> plays (<see cref="TestCommand"/>).
/// </summary>
/// <remarks>
///  <para>
///   Each line is one step, its trailing spaces dropped. A line that starts <c>&gt; </c>, or is <c>&gt;</c> alone, is
///   typed, followed by Return; any other line is text the screen must show, as part of one of its rows, before the
///   next step. Blank lines and lines that start <c>#</c> are left out, and a leading <c>\</c> is dropped, so
///   <c>\&gt;</c> and <c>\#</c> expect those characters, and a first step that starts as a header does not read as one.
///   Before the first step, headers, whose names take any case: <c>targets:</c> names the targets the transcript plays
///   on, separated by spaces or commas, and <c>timeout:</c> the seconds of the machine's time each step has, 60 by
///   default. <c>input: keys</c> types each line as keys even where the debugger recognizes the machine's input, for a
///   program that reads the keyboard itself, and <c>case: any</c> matches expected lines' letters in either case, for
///   machines that show only capitals.
///  </para>
/// </remarks>
/// <param name="Path">The file.</param>
/// <param name="Targets">The targets it names, or null for every target.</param>
/// <param name="Seconds">The seconds of the machine's time each step has.</param>
/// <param name="Steps">The steps, in order.</param>
/// <param name="Keys">Whether each line is typed as keys, whatever input the debugger recognizes.</param>
/// <param name="AnyCase">Whether expected lines match letters in either case.</param>
internal sealed record ProjectTranscript(
    string Path,
    IReadOnlyList<string>? Targets,
    int Seconds,
    IReadOnlyList<TranscriptStep> Steps,
    bool Keys = false,
    bool AnyCase = false)
{
    /// <summary>
    ///  The folder of a project that holds its transcripts.
    /// </summary>
    internal const string Folder = "tests";

    /// <summary>
    ///  The extension of a transcript.
    /// </summary>
    internal const string Extension = ".transcript";

    /// <summary>
    ///  The seconds of the machine's time a step has when the transcript does not say.
    /// </summary>
    internal const int DefaultSeconds = 60;

    /// <summary>
    ///  Gets the transcript's name: its file's name without the extension.
    /// </summary>
    internal string Name => System.IO.Path.GetFileNameWithoutExtension(Path);

    /// <summary>
    ///  Finds a project's transcripts, in name order.
    /// </summary>
    /// <param name="project">The project.</param>
    /// <returns>Each transcript's path; none when the project has no <c>tests</c> folder.</returns>
    internal static List<string> Find(RetrocoreProject project)
    {
        string folder = System.IO.Path.Join(project.Directory, Folder);
        if (!Directory.Exists(folder)) { return []; }
        List<string> files = [.. Directory.EnumerateFiles(folder, "*" + Extension)];
        files.Sort(StringComparer.Ordinal);
        return files;
    }

    /// <summary>
    ///  Reads a transcript.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The transcript.</returns>
    /// <exception cref="ProjectException">A header is malformed, or the file has no step.</exception>
    /// <exception cref="IOException">The file could not be read.</exception>
    internal static ProjectTranscript Read(string path) => Parse(path, File.ReadAllLines(path));

    /// <summary>
    ///  Reads a transcript's lines.
    /// </summary>
    /// <param name="path">The file, for messages.</param>
    /// <param name="lines">Its lines.</param>
    /// <returns>The transcript.</returns>
    /// <exception cref="ProjectException">A header is malformed, or the file has no step.</exception>
    internal static ProjectTranscript Parse(string path, IReadOnlyList<string> lines)
    {
        List<string>? targets = null;
        int seconds = DefaultSeconds;
        bool keys = false;
        bool anyCase = false;
        List<TranscriptStep> steps = [];
        for (int index = 0; index < lines.Count; index++)
        {
            string line = lines[index].TrimEnd();
            int number = index + 1;
            if (line.Length == 0 || line.StartsWith('#')) { continue; }
            if (steps.Count == 0 && Header(line, "targets:") is { } names)
            {
                targets = [.. names.Split([' ', ',', '\t'], StringSplitOptions.RemoveEmptyEntries)];
                if (targets.Count == 0) { throw new ProjectException($"{path}({number}): targets: names no target."); }
                continue;
            }

            if (steps.Count == 0 && Header(line, "timeout:") is { } timeout)
            {
                if (!int.TryParse(timeout, NumberStyles.None, CultureInfo.InvariantCulture, out seconds) || seconds is < 1 or > 3600)
                {
                    throw new ProjectException($"{path}({number}): timeout: takes whole seconds, 1 to 3600.");
                }

                continue;
            }

            if (steps.Count == 0 && Header(line, "input:") is { } input)
            {
                if (input != "keys")
                {
                    throw new ProjectException($"{path}({number}): input: takes keys, to type each line as keys.");
                }

                keys = true;
                continue;
            }

            if (steps.Count == 0 && Header(line, "case:") is { } letters)
            {
                if (letters != "any")
                {
                    throw new ProjectException($"{path}({number}): case: takes any, to match letters in either case.");
                }

                anyCase = true;
                continue;
            }

            if (line.StartsWith("> ", StringComparison.Ordinal) || line == ">")
            {
                steps.Add(new(number, Input: line.Length > 2 ? line[2..] : "", Expect: null));
            }
            else
            {
                string expect = line.StartsWith('\\') ? line[1..] : line;
                if (expect.Length == 0)
                {
                    throw new ProjectException($"{path}({number}): a line of only \\ expects nothing.");
                }

                steps.Add(new(number, Input: null, Expect: expect));
            }
        }

        if (steps.Count == 0) { throw new ProjectException($"{path}: the transcript has no step."); }
        return new(path, targets, seconds, steps, keys, anyCase);
    }

    private static string? Header(string line, string name) =>
        line.StartsWith(name, StringComparison.OrdinalIgnoreCase) ? line[name.Length..].Trim() : null;
}
