// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  What <see cref="AltoEmulatorAssembler"/> made of a source: the memory words, the labels and where each word came
///  from.
/// </summary>
public sealed class AltoEmulatorAssembly
{
    /// <summary>
    ///  Initializes a new instance of the <see cref="AltoEmulatorAssembly"/> class.
    /// </summary>
    /// <param name="words">The words by address.</param>
    /// <param name="lines">The line each word was assembled from, by address; 0 for none.</param>
    /// <param name="labels">The labels' addresses.</param>
    /// <param name="diagnostics">The errors.</param>
    internal AltoEmulatorAssembly(
        ushort[] words,
        int[] lines,
        IReadOnlyDictionary<string, ushort> labels,
        IReadOnlyList<AltoEmulatorAssemblyDiagnostic> diagnostics)
    {
        Words = words;
        Lines = lines;
        Labels = labels;
        Diagnostics = diagnostics;
    }

    /// <summary>
    ///  Gets the 65,536 words of memory by address; a word no line was assembled into is 0.
    /// </summary>
    public IReadOnlyList<ushort> Words { get; }

    /// <summary>
    ///  Gets the line, from 1, each word was assembled from, by address; 0 where no line was.
    /// </summary>
    public IReadOnlyList<int> Lines { get; }

    /// <summary>
    ///  Gets the address of each label, by name.
    /// </summary>
    public IReadOnlyDictionary<string, ushort> Labels { get; }

    /// <summary>
    ///  Gets the errors; the words are complete only when there are none.
    /// </summary>
    public IReadOnlyList<AltoEmulatorAssemblyDiagnostic> Diagnostics { get; }

    /// <summary>
    ///  Gets whether the source assembled without errors.
    /// </summary>
    public bool Succeeded => Diagnostics.Count == 0;
}
