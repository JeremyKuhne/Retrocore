// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Media.Volumes;

/// <summary>
///  One sector of a <see cref="RawDisk"/>: where it is, and what it holds room for.
/// </summary>
/// <param name="Track">
///  Its track, as the disk's own system numbers them, or null when the disk is a row of blocks.
/// </param>
/// <param name="Side">Its side, 0 or 1, or null when the disk has one side, or numbers its tracks over both.</param>
/// <param name="Number">Its number: in its ID field, or as its system counts.</param>
/// <param name="Size">Its bytes.</param>
public readonly record struct RawSector(int? Track, int? Side, int Number, int Size)
{
    /// <summary>
    ///  Gets which of the sectors with this number on its track it is, from 1. A copy-protected disk can have several.
    /// </summary>
    public int Copy { get; init; } = 1;

    /// <summary>
    ///  Gets what is wrong with it, such as a bad checksum, or null.
    /// </summary>
    public string? Problem { get; init; }

    /// <summary>
    ///  Gets whether the image has its bytes, which one that did not read from its track lacks.
    /// </summary>
    public bool HasData { get; init; } = true;

    /// <summary>
    ///  Gets whether some of its bytes read differently each time, as on a copy-protected disk.
    /// </summary>
    public bool IsWeak { get; init; }

    /// <summary>
    ///  Gets what finds it: <c>17/0</c> for a track and sector, <c>1/0/5</c> with the side between them, or a block's
    ///  number alone. A second sector with the same number ends in <c>#2</c>.
    /// </summary>
    public string Address
    {
        get
        {
            string track = Track is { } on ? string.Create(CultureInfo.InvariantCulture, $"{on}/") : "";
            string side = Side is { } face ? string.Create(CultureInfo.InvariantCulture, $"{face}/") : "";
            string copy = Copy == 1 ? "" : string.Create(CultureInfo.InvariantCulture, $"#{Copy}");
            return string.Create(CultureInfo.InvariantCulture, $"{track}{side}{Number}{copy}");
        }
    }

    /// <summary>
    ///  Gets its name, such as <c>track 1, side 0, sector 5</c>.
    /// </summary>
    /// <param name="unit">What one is called.</param>
    /// <returns>The name.</returns>
    internal string Name(string unit)
    {
        string track = Track is { } on ? string.Create(CultureInfo.InvariantCulture, $"track {on}, ") : "";
        string side = Side is { } face ? string.Create(CultureInfo.InvariantCulture, $"side {face}, ") : "";
        string copy = Copy == 1 ? "" : string.Create(CultureInfo.InvariantCulture, $" (copy {Copy})");
        return string.Create(CultureInfo.InvariantCulture, $"{track}{side}{unit} {Number}{copy}");
    }
}
