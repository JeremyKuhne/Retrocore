// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;

namespace Retrocore.Desktop;

/// <summary>
///  The button at the end of a box to find with, which opens the choice of where it looks.
/// </summary>
internal sealed class FindOption
{
    private static readonly (FindWhere Where, string Name, string Tip)[] s_choices =
    [
        (FindWhere.Names, "File names", "Find files by their names"),
        (FindWhere.Files, "Inside files", "Find what files hold too, as text and BASIC listings"),
        (FindWhere.SectorText, "All sectors, text", "Find text anywhere on the disk, also in the system and in what is left of deleted files"),
        (FindWhere.SectorBytes, "All sectors, hex bytes", "Find bytes anywhere on the disk, such as A9 00 8D")
    ];

    /// <summary>
    ///  Puts the button in a box.
    /// </summary>
    /// <param name="box">The box.</param>
    internal FindOption(TextBox box)
    {
        FlatButton more = FlatButton.Icon("ellipsis", "Where to Look");
        more.Height = 18;
        more.Padding = new Thickness(1, 0);
        more.Margin = new Thickness(0, 0, 2, 0);
        StackPanel choices = new();
        Flyout options = new()
        {
            Content = choices, Placement = PlacementMode.BottomEdgeAlignedRight
        };

        foreach ((FindWhere where, string name, string tip) in s_choices)
        {
            RadioButton choice = new()
            {
                Content = name, FontSize = 12, MinHeight = 0, Height = 26, IsChecked = where == Where
            };

            ToolTip.SetTip(choice, tip);
            choice.Click += (_, _) =>
            {
                options.Hide();
                if (where == Where) { return; }
                Where = where;

                // The button stays down, so that another choice than the usual one shows while its box is closed.
                more.Down = where != FindWhere.Names;
                Changed?.Invoke(this, EventArgs.Empty);
            };

            choices.Children.Add(choice);
        }

        more.Click += (_, _) => options.ShowAt(more);
        box.InnerRightContent = more;
    }

    /// <summary>
    ///  Occurs when another place is chosen.
    /// </summary>
    internal event EventHandler? Changed;

    /// <summary>
    ///  Gets where to look.
    /// </summary>
    internal FindWhere Where { get; private set; }
}
