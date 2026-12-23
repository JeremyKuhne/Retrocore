// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Debug;

/// <summary>
///  Reads which source line each word of code is for in the listing that the Alto's BCPL compiler writes with
///  <c>/A</c>.
/// </summary>
/// <remarks>
///  <para>
///   The listing has the source lines as the compiler comes to them, without their numbers, and after a line the code
///   made for it: each word's label if it has one, and its place in the file's code, in octal from 1. The lines of a
///   file that a source gets are among the source's. A line without code can be left out, and so are those that
///   conditional compilation skips. So each line is looked for in the source as the compiler reads it, after the one
///   before.
///  </para>
///  <para>
///   What the compiler makes at the end of a loop, a switch or a <c>valof</c> comes after the last line in it, with no
///   line of its own: a loop's step and test, a switch's choice of a case, and the use of the value. The labels it
///   begins at, and what jumps there and back, tell whose it is. A step, or the test of a repeat, that nothing jumps to
///   stays the last line's. The return at the end of a procedure is the closing bracket's, where that has a line.
///  </para>
/// </remarks>
internal static class BcplListing
{
    /// <summary>
    ///  Gives a source's lines as the compiler reads them, a file's that it gets after the line that gets it. The
    ///  compiler passes over a file it got before.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <param name="gets">
    ///  Gives the files a line gets, with the path of the file that the line is in, or null: each one's name, its path,
    ///  or null for one that isn't on the host, and its lines.
    /// </param>
    /// <returns>The lines, each with where it is, or null in a file that isn't on the host.</returns>
    /// <exception cref="IOException">A file doesn't read.</exception>
    internal static IEnumerable<(string Text, SourceLine? Line)> Lines(
        string path,
        Func<string?, string, IEnumerable<(string Name, string? Path, string[] Text)>> gets)
    {
        HashSet<string> seen = [with(StringComparer.OrdinalIgnoreCase)];
        return Lines(Path.GetFileName(path), path, File.ReadAllLines(path));

        IEnumerable<(string Text, SourceLine? Line)> Lines(string name, string? path, string[] text)
        {
            if (!seen.Add(name)) { yield break; }
            string? full = path is null ? null : Path.GetFullPath(path);
            foreach ((int index, string line) in text.Index())
            {
                yield return (line, full is null ? null : new SourceLine(full, index + 1));
                foreach ((string Name, string? Path, string[] Text) file in gets(path, line))
                {
                    foreach ((string Text, SourceLine? Line) inner in Lines(file.Name, file.Path, file.Text))
                    {
                        yield return inner;
                    }
                }
            }
        }
    }

    /// <summary>
    ///  Reads a listing.
    /// </summary>
    /// <param name="listing">The listing's text.</param>
    /// <param name="source">The source's lines as the compiler reads them.</param>
    /// <returns>The places, in order: a file's code from 1, up to the next place, is for one line.</returns>
    internal static IReadOnlyList<BcplPlace> Read(string listing, IEnumerable<(string Text, SourceLine? Line)> source) =>
        new BcplListingReader(listing, source).Places();
}
