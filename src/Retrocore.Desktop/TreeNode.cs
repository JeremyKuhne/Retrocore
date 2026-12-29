// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;

namespace Retrocore.Desktop;

/// <summary>
///  A row of a <see cref="ViewTree"/>, as a VS Code tree item describes one: its label, description, icon and
///  tooltip, its children, what a click does, and the actions beside it and in its context menu.
/// </summary>
internal sealed class TreeNode
{
    /// <summary>
    ///  Gets the row's identity, which keeps it expanded or selected when the tree is drawn again.
    /// </summary>
    internal required string Id { get; init; }

    /// <summary>
    ///  Gets the row's label.
    /// </summary>
    internal required string Label { get; init; }

    /// <summary>
    ///  Gets the dimmer text after the label, or null.
    /// </summary>
    internal string? Description { get; init; }

    /// <summary>
    ///  Gets the dimmer line under the label, which makes the row two lines tall, or null.
    /// </summary>
    internal string? Detail { get; init; }

    /// <summary>
    ///  Gets whether the label is dimmed, as an empty drive's is.
    /// </summary>
    internal bool Dim { get; init; }

    /// <summary>
    ///  Gets a control at the end of the row, such as a setting's drop-down list, or null.
    /// </summary>
    internal Func<Control>? Editor { get; init; }

    /// <summary>
    ///  Gets whether the row's actions always show, with a button for its menu after them.
    /// </summary>
    internal bool ShowsActions { get; init; }

    /// <summary>
    ///  Gets whether the row's actions, which show while it is under the pointer or selected, end with a button for its
    ///  menu.
    /// </summary>
    internal bool HasMenuButton { get; init; }

    /// <summary>
    ///  Gets whether the row marks what it shows as not saved, with a dot after its text, as VS Code marks an unsaved
    ///  editor's tab.
    /// </summary>
    internal bool Unsaved { get; init; }

    /// <summary>
    ///  Gets a non-visible identity that requires the row's actions to be rebound when it changes.
    /// </summary>
    internal string? RefreshKey { get; init; }

    /// <summary>
    ///  Gets the Codicon the row shows, or null for none.
    /// </summary>
    internal string? Icon { get; init; }

    /// <summary>
    ///  Gets the theme colour of the row's icon.
    /// </summary>
    internal string IconColour { get; init; } = Palette.Icon;

    /// <summary>
    ///  Gets a control the row shows in place of a Codicon, such as the machine's screen, or null.
    /// </summary>
    internal Func<Control>? IconControl { get; init; }

    /// <summary>
    ///  Gets the row's tooltip, in Markdown, or null.
    /// </summary>
    internal string? Tooltip { get; init; }

    /// <summary>
    ///  Gets a nonvisual revision that changes when the row's actions must be rebuilt.
    /// </summary>
    internal string? Revision { get; init; }

    /// <summary>
    ///  Gets the text at the row's end, or null. In a flat tree the chevron of a row that opens is after it.
    /// </summary>
    internal string? Trailing { get; init; }

    /// <summary>
    ///  Gets the rows under it.
    /// </summary>
    internal IReadOnlyList<TreeNode> Children { get; init; } = [];

    /// <summary>
    ///  Gets whether the row opens to its children, and whether it starts open.
    /// </summary>
    internal TreeState State { get; init; } = TreeState.None;

    /// <summary>
    ///  Gets whether the rows above this one open the first time it is shown, so it is not missed under a closed one.
    ///  A row closed since stays closed.
    /// </summary>
    internal bool Reveal { get; init; }

    /// <summary>
    ///  Gets what a click on the row does, or null.
    /// </summary>
    internal Action? Command { get; init; }

    /// <summary>
    ///  Gets the row's check box: null for none, or whether it is ticked.
    /// </summary>
    internal bool? Checked { get; init; }

    /// <summary>
    ///  Gets what ticking or clearing the check box does.
    /// </summary>
    internal Action<bool>? Check { get; init; }

    /// <summary>
    ///  Gets the icon buttons shown beside the row while it is under the pointer or selected, or always
    ///  (<see cref="ShowsActions"/>). A row with a <see cref="Body"/> shows none, as that has its own.
    /// </summary>
    internal IReadOnlyList<TreeAction> Inline { get; init; } = [];

    /// <summary>
    ///  Gets the groups of the row's whole menu: the actions of its icon buttons first, unless <see cref="Menu"/> has
    ///  them in a group of its own.
    /// </summary>
    internal IReadOnlyList<IReadOnlyList<TreeAction>> AllActions =>
        [[.. Inline.Where(action => !Menu.Any(group => group.Any(item => item.Title == action.Title)))], .. Menu];

    /// <summary>
    ///  Gets the row's context menu, in groups separated by lines.
    /// </summary>
    internal IReadOnlyList<IReadOnlyList<TreeAction>> Menu { get; init; } = [];

    /// <summary>
    ///  Gets what gives the control shown under the row while it is open, in place of rows, or null. It gives the same
    ///  control each time, which stays where it is as the rows around it are built again.
    /// </summary>
    internal Func<Control>? Body { get; init; }

    /// <summary>
    ///  Gets what gives the control at the end of the line of <see cref="Detail"/>, or null.
    /// </summary>
    internal Func<Control>? Status { get; init; }
}