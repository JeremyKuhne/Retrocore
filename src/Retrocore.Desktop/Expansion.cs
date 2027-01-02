// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  Something that can be added to a machine, as the list its Expansions' + opens shows it.
/// </summary>
/// <param name="Group">The heading it is under: what it plugs into.</param>
/// <param name="Label">Its name.</param>
/// <param name="Detail">What it is.</param>
/// <param name="Places">Where it can go, or the kinds of it there are.</param>
internal sealed record Expansion(string Group, string Label, string Detail, IReadOnlyList<ExpansionPlace> Places)
{
    /// <summary>
    ///  Gets whether it can be added only while the machine is off, as a card can.
    /// </summary>
    internal bool OffOnly { get; init; }

    /// <summary>
    ///  Gets why it can't be added at all now, such as <c>added</c>, or null when it can.
    /// </summary>
    internal string? Unavailable { get; init; }

    /// <summary>
    ///  Gets the card it adds, or null for a setting, or for printers, whose places have their own.
    /// </summary>
    internal Card? Card { get; init; }

    /// <summary>
    ///  Gets the setting it changes, or null for a card, or for printers, whose places have their own.
    /// </summary>
    internal MachineChoice? Choice { get; init; }

    /// <summary>
    ///  Gets the only place it can go, which needs no second step, or null.
    /// </summary>
    internal ExpansionPlace? OnlyPlace => Places is [{ Taken: false } only] ? only : null;
}