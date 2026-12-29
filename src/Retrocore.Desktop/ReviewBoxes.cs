// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  The details of a release that wait to be reviewed, in a box with a part for the release, each image and how it
///  starts. Each has its value, where that is from, and a check for whether it is accepted with the others.
/// </summary>
internal sealed class ReviewBoxes : StackPanel
{
    private const double NameWidth = 78;

    // What the theme needs to draw a check whole.
    private const double CheckHeight = 32;

    // The details that are not to be accepted yet, which stay so as other releases are shown.
    private readonly HashSet<string> _later = [];

    private readonly List<FlatButton> _values = [];

    /// <summary>
    ///  Raised when a check is changed.
    /// </summary>
    internal event EventHandler? Changed;

    /// <summary>
    ///  Raised to correct or clear a detail.
    /// </summary>
    internal event EventHandler<(ReviewItem Item, ReviewAction Action)>? Asked;

    /// <summary>
    ///  Gets those of some details that are to be accepted.
    /// </summary>
    /// <param name="items">The details.</param>
    /// <returns>Those with a check.</returns>
    internal IReadOnlyList<ReviewItem> Checked(IEnumerable<ReviewItem> items) => [.. items.Where(item => !_later.Contains(item.Key))];

    /// <summary>
    ///  Sets whether a detail is accepted with the others.
    /// </summary>
    /// <param name="item">The detail.</param>
    /// <param name="accept">Whether it is.</param>
    internal void Check(ReviewItem item, bool accept)
    {
        if (accept ? _later.Remove(item.Key) : _later.Add(item.Key)) { Changed?.Invoke(this, EventArgs.Empty); }
    }

    /// <summary>
    ///  Gives the first value the keyboard.
    /// </summary>
    internal void FocusFirst() => _values.FirstOrDefault()?.Focus(NavigationMethod.Tab);

    /// <summary>
    ///  Shows details in place of those before.
    /// </summary>
    /// <param name="items">The details, those of a part together.</param>
    internal void Show(IReadOnlyList<ReviewItem> items)
    {
        Children.Clear();
        _values.Clear();
        if (items.Count == 0) { return; }
        StackPanel parts = new();
        foreach (IGrouping<string?, ReviewItem> part in items.GroupBy(item => item.Part))
        {
            if (parts.Children.Count != 0)
            {
                Border line = new() { Height = 1, Margin = new Thickness(0, 6) };
                parts.Children.Add(line.Themed(Border.BackgroundProperty, Palette.Border));
            }

            if (part.Key is { } heading)
            {
                TextBlock text = Label(12, Palette.Text);
                text.Text = heading;
                text.FontWeight = FontWeight.SemiBold;
                text.Margin = new Thickness(10, 4, 10, 2);
                parts.Children.Add(text);
            }

            parts.Children.AddRange(part.Select(Row));
        }

        Children.Add(RowBox.Around(parts));
    }

    private Grid Row(ReviewItem item)
    {
        TextBlock name = Label(12, Palette.Dim);
        name.Text = item.Heading;
        name.VerticalAlignment = VerticalAlignment.Top;
        name.Margin = new Thickness(0, 2, 6, 0);
        TextBlock value = Label(13, Palette.Text);
        value.Text = item.Says;
        StackPanel said = new() { Children = { value } };
        TextBlock from = Label(11, Palette.Dim);
        from.Text = item.Detail.From ?? "a program";
        said.Children.Add(from);
        FlatButton edit = new(said, $"{item.Heading}: {item.Says}", rest: null, Palette.ToolbarHover)
        {
            Padding = new Thickness(4, 1),
            CornerRadius = new CornerRadius(3),
            Focusable = true,
            HorizontalAlignment = HorizontalAlignment.Left,
            Tip = item.CanEdit ? "Correct or clear it" : "What a start does is changed with More Settings, in the list of machines in the title's details"
        };

        TreeAction clear = new(Icon: null, "Clear", () => Asked?.Invoke(this, (item, ReviewAction.Clear)))
        {
            Blocked = item.MustStay ? "A title must have a name" : null
        };

        edit.ContextMenu = ViewTree.Menu([[new(Icon: null, "Edit…", () => Asked?.Invoke(this, (item, ReviewAction.Edit))), clear]]);

        edit.Click += (_, _) => Asked?.Invoke(this, (item, ReviewAction.Edit));
        _values.Add(edit);
        CheckBox check = new()
        {
            IsChecked = !_later.Contains(item.Key),
            MinWidth = 0,
            MinHeight = 0,
            Height = CheckHeight,
            Padding = new Thickness(0),
            Margin = new Thickness(8, 0, 0, 0),
            VerticalAlignment = VerticalAlignment.Center
        };

        AutomationProperties.SetName(check, $"Accept {item.Heading}");
        Grid row = new()
        {
            ColumnDefinitions = [new(new GridLength(NameWidth)), new(GridLength.Star), new(GridLength.Auto)],
            Margin = new Thickness(10, 3),
            Children = { name, edit, check }
        };

        Grid.SetColumn(edit, 1);
        Grid.SetColumn(check, 2);
        Paint();
        check.IsCheckedChanged += (_, _) =>
        {
            Check(item, check.IsChecked == true);
            Paint();
        };

        return row;

        void Paint() => name.Opacity = edit.Opacity = check.IsChecked == true ? 1 : 0.6;
    }

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size, TextWrapping = TextWrapping.Wrap
    }.Themed(TextBlock.ForegroundProperty, colour);
}
