// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text;

namespace Retrocore.Debug;

/// <summary>
///  What a build of a BCPL program gave (<see cref="EmulatedBcplTools"/>).
/// </summary>
/// <param name="Files">
///  The files the loader wrote, by name: the program (<c>.RUN</c>), its load map (<c>.BS</c>) and its symbols for the
///  Swat debugger (<c>.SYMS</c>); none when there are errors.
/// </param>
/// <param name="Errors">The errors.</param>
internal sealed record BcplProgram(IReadOnlyDictionary<string, byte[]> Files, IReadOnlyList<BcplError> Errors)
{
    /// <summary>
    ///  Gets where the code of each BCPL source line begins, by compiled file (<c>.BR</c>), as words of its code from
    ///  1; empty unless the build was asked for it.
    /// </summary>
    internal IReadOnlyDictionary<string, IReadOnlyList<(int Word, SourceLine Line)>> Lines { get; init; } =
        new Dictionary<string, IReadOnlyList<(int Word, SourceLine Line)>>();

    /// <summary>
    ///  Gets the load map's text, with the Alto's line ends, empty when there are errors.
    /// </summary>
    internal string Map =>
        Encoding.Latin1.GetString(Files.FirstOrDefault(file => file.Key.EndsWith(".BS", StringComparison.OrdinalIgnoreCase)).Value ?? []);

    /// <summary>
    ///  Puts the program's files on a pack.
    /// </summary>
    /// <param name="image">The pack's image.</param>
    /// <param name="name">The program's name.</param>
    /// <param name="start">Whether the pack starts the program the first time it boots.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="IOException">The pack has no room.</exception>
    internal byte[] PutOn(byte[] image, string name, bool start)
    {
        foreach ((string file, byte[] contents) in Files)
        {
            image = EmulatedAltoExecutive.Volume(image).Write(file, contents, overwrite: true);
        }

        return start ? EmulatedAltoExecutive.WithCommands(image, [name]) : image;
    }
}
