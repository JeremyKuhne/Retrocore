// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  An item of a <see cref="QuickPick"/>: a label, a description after it, a detail under it, or a separator with a
///  label of its own, as VS Code's quick pick items are.
/// </summary>
/// <typeparam name="T">What picking it gives.</typeparam>
internal sealed class QuickPickItem<T>
{
    /// <summary>
    ///  Gets the label.
    /// </summary>
    internal required string Label { get; init; }

    /// <summary>
    ///  Gets the dimmer text after the label, or null.
    /// </summary>
    internal string? Description { get; init; }

    /// <summary>
    ///  Gets the dimmer line under the label, or null.
    /// </summary>
    internal string? Detail { get; init; }

    /// <summary>
    ///  Gets whether a long <see cref="Detail"/> takes more lines, rather than being cut off.
    /// </summary>
    internal bool Wraps { get; init; }

    /// <summary>
    ///  Gets a Codicon shown before the label, or null.
    /// </summary>
    internal string? Icon { get; init; }

    /// <summary>
    ///  Gets the image whose <see cref="MediumIcon"/> is shown before the label in place of <see cref="Icon"/>, or null.
    /// </summary>
    internal string? Image { get; init; }

    /// <summary>
    ///  Gets a picture of it, as a PNG, shown before its label; or nothing.
    /// </summary>
    internal ReadOnlyMemory<byte> Picture { get; init; }

    /// <summary>
    ///  Gets a Codicon shown where the description starts, as <c>$(check)</c> in one, or null.
    /// </summary>
    internal string? DescriptionIcon { get; init; }

    /// <summary>
    ///  Gets the dimmer text at the row's right end, or null.
    /// </summary>
    internal string? Trailing { get; init; }

    /// <summary>
    ///  Gets the text at the row's right end in place of <see cref="Trailing"/>, which shows once it is known, or null.
    ///  It never fails.
    /// </summary>
    internal Task<string>? Later { get; init; }

    /// <summary>
    ///  Gets the text that must have every word typed for the item to show, or null for the label, description or
    ///  detail to have all that is typed.
    /// </summary>
    internal string? Words { get; init; }

    /// <summary>
    ///  Gets what gives the label for the text typed, in place of <see cref="Label"/>, or null. Such an item shows
    ///  whatever is typed.
    /// </summary>
    internal Func<string, string>? Typed { get; init; }

    /// <summary>
    ///  Gets whether a separator shows while filtering too.
    /// </summary>
    internal bool Kept { get; init; }

    /// <summary>
    ///  Gets whether the item is a separator, which is never picked.
    /// </summary>
    internal bool Separator { get; init; }

    /// <summary>
    ///  Gets whether the item shows after a list too long to show whole.
    /// </summary>
    internal bool Last { get; init; }

    /// <summary>
    ///  Gets the group the item is in, or null. A group is one row, with how many it has, until it is picked or
    ///  something is typed, which looks through every group.
    /// </summary>
    internal string? Group { get; init; }

    /// <summary>
    ///  Gets the buttons at the row's right end, each a Codicon and what it does, which
    ///  <see cref="QuickPickAnswer.Action"/> says was pressed.
    /// </summary>
    internal IReadOnlyList<(string Icon, string Name)> Actions { get; init; } = [];

    /// <summary>
    ///  Gets whether the item starts out selected, as VS Code's picked items do.
    /// </summary>
    internal bool Picked { get; init; }

    /// <summary>
    ///  Gets what picking the item gives.
    /// </summary>
    internal T? Value { get; init; }
}