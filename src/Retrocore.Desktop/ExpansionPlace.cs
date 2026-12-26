// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  A place an expansion can go, such as a slot or a device number, or one kind of it, such as one maker's disk
///  controller.
/// </summary>
/// <param name="Label">The place's or the kind's name.</param>
/// <param name="Detail">What is there, or what the kind is, or null.</param>
internal sealed record ExpansionPlace(string Label, string? Detail)
{
    /// <summary>
    ///  Gets whether it is where the expansion usually goes.
    /// </summary>
    internal bool Suggested { get; init; }

    /// <summary>
    ///  Gets whether it can't be picked, as something is there already.
    /// </summary>
    internal bool Taken { get; init; }

    /// <summary>
    ///  Gets the hardware row the card goes in, or null for a setting.
    /// </summary>
    internal string? Row { get; init; }

    /// <summary>
    ///  Gets the setting's value, or null for a card.
    /// </summary>
    internal ChoiceValue? Value { get; init; }
}