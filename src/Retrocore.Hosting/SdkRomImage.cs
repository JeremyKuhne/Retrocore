// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  A ROM image and the fingerprints of the native input text it was assembled from, but for what came from the root's
///  own archive, which does not change.
/// </summary>
/// <param name="result">The ROM sections and optional BASIC symbols.</param>
/// <param name="root">The assembly root's fingerprint.</param>
/// <param name="includes">The paths and fingerprints of the included sources that can change.</param>
internal sealed class SdkRomImage(AssemblyResult result, byte[] root, (string Path, byte[] Hash)[] includes)
{
    /// <summary>
    ///  Gets the ROM output without debugger metadata.
    /// </summary>
    internal AssemblyResult Result => result;

    /// <summary>
    ///  Gets the assembly root's fingerprint.
    /// </summary>
    internal byte[] Root => root;

    /// <summary>
    ///  Gets the paths and fingerprints of the included sources that can change.
    /// </summary>
    internal IReadOnlyList<(string Path, byte[] Hash)> Includes => includes;

    /// <summary>
    ///  Gets the estimated retention of the entry's sections, include fingerprints, and optional symbols.
    /// </summary>
    internal long Bytes { get; } = 256
        + result.Sections.Sum(section => section.Bytes.Length + 128L)
        + includes.Sum(file => file.Path.Length * 2L + 96)
        + result.Symbols.Sum(pair => pair.Key.Length * 2L + 96)
        + (ReferenceEquals(result.Symbols, result.SymbolsWithHistoricalNames)
            ? 0 : result.SymbolsWithHistoricalNames.Sum(pair => pair.Key.Length * 2L + 96));

    /// <summary>
    ///  Checks the fingerprints of the root and of the includes that can change, rather than depending on
    ///  timestamps or file sizes.
    /// </summary>
    /// <param name="source">The current root text as supplied to the assembler.</param>
    /// <returns>Whether those inputs are unchanged and readable.</returns>
    internal bool Matches(AssemblySource source)
    {
        if (!root.AsSpan().SequenceEqual(SdkRomImages.Hash(source.Text))) { return false; }

        try
        {
            // An archive's files are the image's for as long as the archive is, so only a folder's are here.
            foreach ((string path, byte[] hash) in includes)
            {
                if (!hash.AsSpan().SequenceEqual(SdkRomImages.Hash(SdkFiles.ReadAllText(path)))) { return false; }
            }

            return true;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            return false;
        }
    }
}
