// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;

namespace Retrocore.Desktop;

/// <summary>
///  A row of what is known of a disk or tape.
/// </summary>
/// <param name="Name">What it says.</param>
/// <param name="Text">The words.</param>
/// <param name="File">The file that a click shows in its folder, or null.</param>
internal sealed record InfoRow(string Name, string Text, string? File)
{
    /// <summary>
    ///  Gets the web page that the text opens, or null.
    /// </summary>
    internal Uri? Page { get; init; }

    /// <summary>
    ///  Gets what a click on the text does in the window, and what its tip says, or null.
    /// </summary>
    internal (Action Do, string Tip)? Act { get; init; }

    /// <summary>
    ///  Gets what opens the choices for it, given the control that they show under, and what its tip says, or null for
    ///  one that is not chosen here.
    /// </summary>
    internal (Action<Control> Do, string Tip)? Pick { get; init; }
}
