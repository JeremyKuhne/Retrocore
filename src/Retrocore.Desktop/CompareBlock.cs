// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  The bytes of a file or a sector on two images.
/// </summary>
/// <param name="Heading">What to say over them, or null for nothing.</param>
/// <param name="First">Those of the image compared against, or null when they can't be read.</param>
/// <param name="Second">Those of the other, or null likewise.</param>
internal sealed record CompareBlock(string? Heading, byte[]? First, byte[]? Second)
{
    /// <summary>
    ///  Counts the bytes that differ, and finds the first. Those that only one has differ.
    /// </summary>
    /// <returns>How many, and where the first is, or -1.</returns>
    internal (int Count, int First) Differing()
    {
        ReadOnlySpan<byte> first = First;
        ReadOnlySpan<byte> second = Second;
        int alike = first.CommonPrefixLength(second);
        int shared = Math.Min(first.Length, second.Length);
        int count = Math.Max(first.Length, second.Length) - shared;
        for (int index = alike; index < shared; index++)
        {
            if (first[index] != second[index]) { count++; }
        }

        return (count, count == 0 ? -1 : alike);
    }
}
