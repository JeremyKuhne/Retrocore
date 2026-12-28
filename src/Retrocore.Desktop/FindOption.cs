// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;

namespace Retrocore.Desktop;

/// <summary>
///  The options of a box that finds files, behind a button at its end.
/// </summary>
internal static class FindOption
{
    /// <summary>
    ///  Puts the button in a box.
    /// </summary>
    /// <param name="box">The box.</param>
    /// <returns>Whether to look inside files, which the button opens.</returns>
    internal static CheckBox LookInside(TextBox box)
    {
        CheckBox inside = new()
        {
            Content = "Look inside files", FontSize = 12, MinHeight = 0, Height = 26
        };

        ToolTip.SetTip(inside, "Find what files hold too, as text and BASIC listings");
        FlatButton more = FlatButton.Icon("ellipsis", "Options");
        more.Height = 18;
        more.Padding = new Thickness(1, 0);
        more.Margin = new Thickness(0, 0, 2, 0);
        Flyout options = new()
        {
            Content = inside, Placement = PlacementMode.BottomEdgeAlignedRight
        };

        more.Click += (_, _) => options.ShowAt(more);

        // The button stays down, so that the option shows while its box is closed.
        inside.IsCheckedChanged += (_, _) => more.Down = inside.IsChecked == true;
        box.InnerRightContent = more;
        return inside;
    }
}
