// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Hosting;

/// <summary>
///  A partition's size as it is typed and shown: in K, or in MB with an <c>M</c> after it, or in blocks of 512 bytes with
///  a <c>B</c>, or <c>rest</c> for all that there is.
/// </summary>
internal static class PartitionSize
{
    /// <summary>
    ///  What stands for all of the space that there is.
    /// </summary>
    internal const string Rest = "rest";

    private const int BlocksInMegabyte = 2048;

    /// <summary>
    ///  Reads a size.
    /// </summary>
    /// <param name="size">The size, as it was typed.</param>
    /// <returns>It in blocks, or null for the rest.</returns>
    /// <exception cref="ArgumentException">It is no size.</exception>
    internal static int? Read(string size)
    {
        size = size.Trim();
        if (size.Equals(Rest, StringComparison.OrdinalIgnoreCase)) { return null; }
        (string digits, long unit) = char.ToUpperInvariant(size.LastOrDefault()) switch
        {
            'M' => (size[..^1], BlocksInMegabyte),
            'K' => (size[..^1], 2),
            'B' => (size[..^1], 1),
            _ => (size, 2)
        };

        return int.TryParse(digits, NumberStyles.None, CultureInfo.InvariantCulture, out int value) && value > 0 && value * unit <= int.MaxValue
            ? (int)(value * unit)
            : throw new ArgumentException($"'{size}' is no size: it is a number of K, or of MB with an M after it, or of blocks with a B, or {Rest}.", nameof(size));
    }

    /// <summary>
    ///  Reads the sizes of a new disk's partitions, with commas between them.
    /// </summary>
    /// <param name="sizes">The sizes, as they were typed.</param>
    /// <returns>Each in blocks, or null for the rest.</returns>
    /// <exception cref="ArgumentException">One is no size.</exception>
    internal static IReadOnlyList<int?> ReadAll(string sizes) => [.. sizes.Split(',').Select(Read)];

    /// <summary>
    ///  Shows a size.
    /// </summary>
    /// <param name="blocks">It in blocks.</param>
    /// <returns>The size, such as <c>10 MB</c> or <c>31.5K</c>.</returns>
    internal static string Text(int blocks) => (blocks % BlocksInMegabyte, blocks % 2) switch
    {
        (0, _) => $"{blocks / BlocksInMegabyte:N0} MB",
        (_, 0) => $"{blocks / 2:N0}K",
        _ => $"{blocks / 2:N0}.5K"
    };

    /// <summary>
    ///  Gets a size as <see cref="Read"/> takes it.
    /// </summary>
    /// <param name="blocks">It in blocks.</param>
    /// <returns>The size, such as <c>10M</c> or <c>63B</c>.</returns>
    internal static string Typed(int blocks) => (blocks % BlocksInMegabyte, blocks % 2) switch
    {
        (0, _) => string.Create(CultureInfo.InvariantCulture, $"{blocks / BlocksInMegabyte}M"),
        (_, 0) => string.Create(CultureInfo.InvariantCulture, $"{blocks / 2}K"),
        _ => string.Create(CultureInfo.InvariantCulture, $"{blocks}B")
    };
}
