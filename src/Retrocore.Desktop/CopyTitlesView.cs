// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  Asks, over the media library, what to do with titles to copy or move to a library that it has already, and shows how far
///  that is.
/// </summary>
internal sealed class CopyTitlesView : Grid
{
    private const double BoxWidth = 640;
    private const double ChoiceWidth = 190;

    private static readonly (TitleChoice Choice, string Name)[] s_choices =
    [
        (TitleChoice.Add, "Add What's Missing"), (TitleChoice.Leave, "Leave as It Is"), (TitleChoice.Separate, "Add as a New Title")
    ];

    private static readonly string[] s_details = ["Keep Mine", "Take Theirs"];

    private readonly string _library;
    private readonly bool _move;
    private readonly TextBlock _heading = Label(16, Palette.Text);
    private readonly TextBlock _said = Label(12, Palette.Dim);
    private readonly StackPanel _rows = new();
    private readonly StackPanel _buttons = new() { Orientation = Orientation.Horizontal, Spacing = 8 };
    private readonly ProgressBar _progress = new() { Height = 4, MinHeight = 4, IsVisible = false };
    private bool _forEach;

    /// <summary>
    ///  Makes the view.
    /// </summary>
    /// <param name="layer">The window's overlay layer, which it goes on.</param>
    /// <param name="library">The name of the library that they go to.</param>
    /// <param name="titles">The titles.</param>
    /// <param name="move">Whether they are moved, not copied.</param>
    internal CopyTitlesView(Panel layer, string library, IReadOnlyList<TitleCopy> titles, bool move)
    {
        _library = library;
        _move = move;
        Titles = titles;
        _heading.FontWeight = FontWeight.SemiBold;
        _heading.Margin = new Thickness(0, 0, 0, 8);
        _said.TextWrapping = TextWrapping.Wrap;
        _said.Margin = new Thickness(0, 12);
        DockPanel body = new();
        foreach (Control top in (Control[])[_heading, _progress]) { DockPanel.SetDock(top, Dock.Top); }
        foreach (Control bottom in (Control[])[_buttons, _said]) { DockPanel.SetDock(bottom, Dock.Bottom); }
        body.Children.AddRange([_heading, _progress, _buttons, _said, new ScrollViewer { Content = _rows }]);
        Border box = new Border
        {
            Width = BoxWidth,
            MaxWidth = Math.Max(240, layer.Bounds.Width - 32),
            MaxHeight = Math.Max(200, layer.Bounds.Height - 64),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 32, 0, 0),
            Padding = new Thickness(16),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = body,
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        Children.AddRange([new Border { Background = new SolidColorBrush(Color.Parse("#4D000000")) }, box]);
        KeyboardNavigation.SetTabNavigation(this, KeyboardNavigationMode.Cycle);
        Focusable = true;
        KeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) { Cancel(); }
            else if (e.Key == Key.Enter && e.Source is not (FlatButton or ComboBox or ComboBoxItem)) { Copy(); }
            else { return; }
            e.Handled = true;
        };

        Fill();
    }

    /// <summary>
    ///  Raised to copy or move the titles.
    /// </summary>
    internal event EventHandler? CopyAsked;

    /// <summary>
    ///  Raised to close the view, or to stop what is being done.
    /// </summary>
    internal event EventHandler? CancelAsked;

    /// <summary>
    ///  Gets the titles, with what is chosen for each.
    /// </summary>
    internal IReadOnlyList<TitleCopy> Titles { get; private set; }

    /// <summary>
    ///  Gets whether titles are being copied.
    /// </summary>
    internal bool IsBusy { get; private set; }

    /// <summary>
    ///  Takes the keyboard from what is under it.
    /// </summary>
    internal void TakeFocus() => Dispatcher.UIThread.Post(() => Focus(), DispatcherPriority.Input);

    /// <summary>
    ///  Asks for the titles to be copied, as the button does.
    /// </summary>
    internal void Copy()
    {
        if (!IsBusy && Titles.Any(title => title.IsCopied)) { CopyAsked?.Invoke(this, EventArgs.Empty); }
    }

    /// <summary>
    ///  Shows each title that the library has already, to choose for it alone, or all of them together again.
    /// </summary>
    internal void ChooseForEach()
    {
        if (IsBusy) { return; }
        _forEach = !_forEach;
        Fill();
        TakeFocus();
    }

    /// <summary>
    ///  Chooses what to do with titles that the library has already.
    /// </summary>
    /// <param name="of">Which titles.</param>
    /// <param name="choice">What to do with them, or null to leave that as it is.</param>
    /// <param name="takeDetails">Whether details that differ are taken from the title copied, or null likewise.</param>
    internal void Choose(Func<TitleCopy, bool> of, TitleChoice? choice = null, bool? takeDetails = null)
    {
        Titles =
        [
            .. Titles.Select(title => title.Same is null || !of(title) ? title : title with
            {
                Choice = choice ?? title.Choice,
                TakeDetails = takeDetails ?? title.TakeDetails
            })
        ];

        ShowButtons();
    }

    /// <summary>
    ///  Says how far copying is, while nothing can be chosen.
    /// </summary>
    /// <param name="done">How many images are done.</param>
    /// <param name="of">Of how many, or 0 while they are read.</param>
    internal void ShowProgress(int done, int of)
    {
        bool isFirst = !IsBusy;
        IsBusy = true;
        _rows.IsEnabled = false;
        _progress.IsVisible = true;
        _progress.IsIndeterminate = of == 0;
        _progress.Maximum = Math.Max(1, of);
        _progress.Value = done;
        _said.Text = of == 0 ? "Reading images…" : $"{(_move ? "Moving" : "Copying")} images: {done:N0} of {of:N0}";
        if (!isFirst) { return; }
        ShowButtons();
        TakeFocus();
    }

    /// <summary>
    ///  Lets the titles be chosen for again, once copying them did not work.
    /// </summary>
    internal void ShowChoices()
    {
        IsBusy = false;
        _rows.IsEnabled = true;
        _progress.IsVisible = false;
        Fill();
        TakeFocus();
    }

    private void Fill()
    {
        _rows.Children.Clear();
        _said.Text = "Images that are the same are kept once.";
        List<TitleCopy> added = [.. Titles.Where(title => title.Same is null)];
        List<TitleCopy> both = [.. Titles.Where(title => title.Same is not null)];
        if (added.Count != 0)
        {
            Row("add", $"{added.Count:N0} {(added.Count == 1 ? "is" : "are")} new", Names(added), added);
        }

        if (_forEach)
        {
            foreach (TitleCopy title in both)
            {
                string releases = title.NewReleases == 0 ? "No new release" : Count(title.NewReleases, "new release");
                string details = title.Differences.Count == 0 ? "" : $". {Said([title], named: false)}";
                Row(
                    "files",
                    title.Name,
                    $"{releases}{details}",
                    [title],
                    title.Differences.Count == 0 ? [Choice([title])] : [Choice([title]), Details([title])]);
            }
        }
        else
        {
            if (both.Count != 0)
            {
                Row("files", $"{both.Count:N0} {(both.Count == 1 ? "is" : "are")} in both libraries", Names(both), both, Choice(both));
            }

            List<TitleCopy> other = [.. both.Where(title => title.Differences.Count != 0)];
            if (other.Count != 0)
            {
                Row("edit", $"{other.Count:N0} {(other.Count == 1 ? "has" : "have")} different details", Said(other, named: true), other, Details(other));
            }
        }

        ShowButtons();
    }

    private void ShowButtons()
    {
        int titles = Titles.Count(title => title.IsCopied);
        string what = $"{(_move ? "Move" : "Copy")} {Count(titles, "Title")}";
        _heading.Text = $"{(_move ? "Move" : "Copy")} {(Titles.Count == 1 ? Titles[0].Name : Count(Titles.Count, "title"))} to {_library}";
        _buttons.Children.Clear();
        if (!IsBusy)
        {
            FlatButton copy = FlatButton.Text(what, primary: true, $"{Tip.OfTitle(what)} (Enter)");
            copy.Blocked = titles == 0 ? "Every title is left as it is" : null;
            copy.Click += (_, _) => Copy();
            _buttons.Children.Add(copy);
            if (Titles.Count(title => title.Same is not null) > 1)
            {
                FlatButton each = FlatButton.Text(_forEach ? "Choose for All" : "Choose for Each…", primary: false);
                each.Click += (_, _) => ChooseForEach();
                _buttons.Children.Add(each);
            }
        }

        FlatButton cancel = FlatButton.Text(IsBusy ? "Stop" : "Cancel", primary: false, IsBusy ? "Stop (Escape)" : "Cancel (Escape)");
        cancel.Click += (_, _) => Cancel();
        _buttons.Children.Add(cancel);
    }

    private void Cancel() => CancelAsked?.Invoke(this, EventArgs.Empty);

    private ComboBox Choice(List<TitleCopy> of)
    {
        ComboBox box = Pick([.. s_choices.Select(each => each.Name)], Same(of, title => Array.FindIndex(s_choices, each => each.Choice == title.Choice)));
        AutomationProperties.SetName(box, of.Count == 1 ? $"What to do with {of[0].Name}" : "What to do with those in both libraries");
        HashSet<string> ids = [.. of.Select(title => title.Id)];
        box.SelectionChanged += (_, _) =>
        {
            if (box.SelectedIndex >= 0)
            {
                Choose(title => ids.Contains(title.Id), choice: s_choices[box.SelectedIndex].Choice);
            }
        };

        return box;
    }

    private ComboBox Details(List<TitleCopy> of)
    {
        ComboBox box = Pick(s_details, Same(of, title => title.TakeDetails ? 1 : 0));
        AutomationProperties.SetName(box, of.Count == 1 ? $"Which details {of[0].Name} has" : "Which details they have");
        HashSet<string> ids = [.. of.Select(title => title.Id)];
        box.SelectionChanged += (_, _) =>
        {
            if (box.SelectedIndex >= 0)
            {
                Choose(title => ids.Contains(title.Id), takeDetails: box.SelectedIndex == 1);
            }
        };

        return box;
    }

    private static ComboBox Pick(string[] names, int selected)
    {
        ComboBox box = Options.Choice(names, selected);
        box.Width = ChoiceWidth;
        box.PlaceholderText = "Several";
        return box;
    }

    // What is chosen for all of them, or -1 when that differs.
    private static int Same(List<TitleCopy> of, Func<TitleCopy, int> chosen) =>
        of.Select(chosen).Distinct().ToList() is [int only] ? only : -1;

    private void Row(string icon, string what, string details, List<TitleCopy> of, params IReadOnlyList<Control> choices)
    {
        TextBlock name = Label(13, Palette.Text);
        name.Text = what;
        TextBlock said = Label(12, Palette.Dim);
        said.Text = details;
        StackPanel texts = new()
        {
            Spacing = 2, VerticalAlignment = VerticalAlignment.Center, Children =
            {
                name, said
            }
        };

        StackPanel right = new()
        {
            Spacing = 4, Margin = new Thickness(12, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center
        };

        right.Children.AddRange(choices);
        Control sign = Codicon.Create(icon);
        sign.Margin = new Thickness(0, 0, 12, 0);
        sign.VerticalAlignment = VerticalAlignment.Center;
        DockPanel.SetDock(sign, Dock.Left);
        DockPanel.SetDock(right, Dock.Right);
        Border row = new Border
        {
            Background = Brushes.Transparent,
            Padding = new Thickness(0, 10),
            BorderThickness = new Thickness(0, 0, 0, 1),
            Child = new DockPanel { Children = { sign, right, texts } }
        }.Themed(Border.BorderBrushProperty, Palette.Border);

        // All of what does not fit.
        List<string> lines = of.Count == 1 ? [] : [.. of.Take(MostNamed).Select(title => title.Name)];
        if (of.Count > MostNamed) { lines.Add($"and {of.Count - MostNamed:N0} more"); }
        if (icon == "edit" || of.Count == 1)
        {
            lines = [.. of.SelectMany(title => title.Differences.Select(difference => Said(title, difference, named: of.Count != 1))).Take(MostNamed)];
        }

        if (lines.Count != 0) { Tip.Set(texts, Tip.Escape(string.Join("\n", lines))); }
        _rows.Children.Add(row);
    }

    private const int MostNamed = 20;

    private static string Names(List<TitleCopy> titles) => string.Join(", ", titles.Take(MostNamed).Select(title => title.Name));

    private static string Said(List<TitleCopy> titles, bool named) => string.Join(
        ". ",
        titles.SelectMany(title => title.Differences.Select(difference => Said(title, difference, named))).Take(3));

    private static string Said(TitleCopy title, DetailDifference difference, bool named) =>
        $"{(named ? $"{title.Name}: " : "")}{DetailNames.Of(difference.Key)} is {difference.There} there, {difference.Here} here";

    private static string Count(int count, string what) => $"{count.ToString("N0", CultureInfo.CurrentCulture)} {what}{(count == 1 ? "" : "s")}";

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size,
        VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis,
    }.Themed(TextBlock.ForegroundProperty, colour);
}
