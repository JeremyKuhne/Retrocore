// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Avalonia.Controls.Primitives;

namespace Retrocore.Desktop;

/// <summary>
///  The side pane of one drive, which scrolls its card.
/// </summary>
internal sealed class DrivePane : ScrollViewer
{
    /// <summary>
    ///  How wide it is until someone resizes the side pane.
    /// </summary>
    internal const double UsualWidth = DriveCard.UsualWidth;

    /// <summary>
    ///  Creates the pane, with no drive.
    /// </summary>
    /// <param name="window">The window, whose other windows it opens.</param>
    /// <param name="pane">The machine's pane, which acts on the drive.</param>
    internal DrivePane(MainWindow window, MachinePane pane)
    {
        HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled;
        Card = new DriveCard(window, pane);
        Card.Renewed += this.ScrollToHome;
        Content = Card;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The theme's scroll viewer template, which a type of its own would not otherwise get.
    ///  </para>
    /// </remarks>
    protected override Type StyleKeyOverride => typeof(ScrollViewer);

    /// <summary>
    ///  Gets the drive's card.
    /// </summary>
    internal DriveCard Card { get; }
}
