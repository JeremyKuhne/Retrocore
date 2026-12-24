// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;

namespace Retrocore.Desktop;

/// <summary>
///  An action on a row or a section: an icon and a title, as a VS Code command contributes them.
/// </summary>
/// <param name="Icon">The Codicon, or null in a menu.</param>
/// <param name="Title">What the action is called, which its tooltip and menu item show.</param>
/// <param name="Run">What it does.</param>
/// <param name="Keys">The keys that do the same, which a menu shows beside it, or null.</param>
internal sealed record TreeAction(string? Icon, string Title, Action Run, KeyGesture? Keys = null)
{
    /// <summary>
    ///  Gets why the action can't be done now, such as <c>Stop the Commodore 64 to change its cartridge</c>, or null
    ///  when it can. Its button is dimmed, with this as its tooltip.
    /// </summary>
    internal string? Blocked { get; init; }

    /// <summary>
    ///  Gets whether the action's button waits for the pointer on a row whose others always show.
    /// </summary>
    internal bool Quiet { get; init; }

    /// <summary>
    ///  Gets whether the action's button opens the row's menu, which then needs no ellipsis, in place of running it.
    /// </summary>
    internal bool OpensMenu { get; init; }

    /// <summary>
    ///  Gets whether the action is the one of its menu's choices in force, which a check marks.
    /// </summary>
    internal bool Checked { get; init; }
}