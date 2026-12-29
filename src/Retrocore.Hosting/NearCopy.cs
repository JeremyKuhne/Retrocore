// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  An image that is the same as another but for a few sectors.
/// </summary>
/// <param name="Of">What the other is called.</param>
/// <param name="Path">Where the other is.</param>
/// <param name="Sectors">How many sectors differ. None do when only their order, or what is around them, does.</param>
internal sealed record NearCopy(string Of, string Path, int Sectors)
{
    /// <summary>
    ///  Says how the images differ, for a person to read.
    /// </summary>
    /// <param name="label">Which of several images it is, or null.</param>
    /// <returns>Such as <c>Differs from Apple DOS 3.3 in 4 sectors</c>.</returns>
    internal string Describe(string? label = null)
    {
        string what = Sectors == 0 ? $"Has the same sectors as {Of}" : $"Differs from {Of} in {Sectors:N0} {(Sectors == 1 ? "sector" : "sectors")}";
        return label is null ? what : $"{label}: {char.ToLowerInvariant(what[0])}{what[1..]}";
    }
}
