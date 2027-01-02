// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  How a <see cref="QuickPick"/> was answered, for a caller whose items do more than one thing.
/// </summary>
internal sealed class QuickPickAnswer
{
    /// <summary>
    ///  Gets or sets the text typed.
    /// </summary>
    internal string Text { get; set; } = "";

    /// <summary>
    ///  Gets or sets whether the item was picked with Ctrl+Enter.
    /// </summary>
    internal bool WithControl { get; set; }

    /// <summary>
    ///  Gets or sets the name of the item's button that was pressed (<see cref="QuickPickItem{T}.Actions"/>), or null for
    ///  the item itself.
    /// </summary>
    internal string? Action { get; set; }
}
