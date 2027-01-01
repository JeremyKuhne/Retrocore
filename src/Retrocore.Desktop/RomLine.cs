// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A line of the ROM library's list: a ROM set, a ROM, or a heading over some.
/// </summary>
/// <param name="Id">Its identity.</param>
/// <param name="Name">The first column.</param>
/// <param name="Use">The second: what a set is for, or a ROM's socket.</param>
/// <param name="State">The third: whether a set's ROMs are there, or where a ROM comes from.</param>
/// <param name="Icon">Its icon, or null for a heading.</param>
/// <param name="IsMissing">Whether a ROM isn't there.</param>
internal sealed record RomLine(string Id, string Name, string Use, string State, string? Icon = null, bool IsMissing = false)
{
    /// <summary>
    ///  Gets whether it is a heading.
    /// </summary>
    internal bool IsHeading => Icon is null;
}
