// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A known ROM.
/// </summary>
/// <param name="Id">Its id, by which sets name it: a part number such as <c>342-0303-A</c>.</param>
/// <param name="Key">Its size and hash.</param>
/// <param name="Title">What it is, such as <c>Enhanced IIe EF ROM</c>.</param>
/// <param name="Description">More about it, or null.</param>
/// <param name="Fits">The sockets it is made for, each as <c>board/socket</c>.</param>
/// <param name="Names">The names its files usually have.</param>
/// <param name="Sdk">What builds it in Retrocore's SDK, or null when the SDK has no source for it.</param>
/// <param name="Readings">Dumps of it whose bytes are in another order.</param>
internal sealed record RomEntry(
    string Id,
    RomKey Key,
    string Title,
    string? Description,
    IReadOnlyList<string> Fits,
    IReadOnlyList<string> Names,
    string? Sdk,
    IReadOnlyList<RomReading> Readings)
{
    /// <summary>
    ///  Gets what makes it from another ROM, or null when it isn't published that way.
    /// </summary>
    internal RomPatch? Patch { get; init; }

    /// <summary>
    ///  Gets the place whose catalog it is from, or null for Retrocore's own and the person's.
    /// </summary>
    internal string? From { get; init; }
}
