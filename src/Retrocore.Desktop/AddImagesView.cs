// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Templates;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Styling;
using Avalonia.Threading;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  The images to add to a library, over the media library: the titles they would be, to look at, change, group, split or
///  leave out, and the files that are not added. It asks for them to be added (<see cref="AddAsked"/>) and shows what is
///  left after that.
/// </summary>
internal sealed class AddImagesView : Grid
{
    private const double MostWidth = 1180;
    private const double DetailsWidth = 270;
    private const double RowHeight = 26;

    // What a check box draws its mark in the middle of, however low it is.
    private const double CheckHeight = 32;
    private const string TitleColumns = "26,3*,2*,80,4*";
    private const string FileColumns = "*,*";
    private const string NotSaid = "Not said";
    private const string Several = "Several";

    private readonly string _library;
    private readonly TextBlock _heading = Label(20, Palette.Text);
    private readonly TextBlock _said = Label(12, Palette.Dim);
    private readonly StackPanel _tabs = new() { Orientation = Orientation.Horizontal, Spacing = 20 };
    private readonly Border _headings = new() { Height = RowHeight };
    private readonly ListBox _list = new()
    {
        SelectionMode = SelectionMode.Multiple,
        Background = Brushes.Transparent,
        BorderThickness = new Thickness(0),
        Padding = new Thickness(0),
        Focusable = true,
    };

    private readonly TextBlock _empty = Label(13, Palette.Dim);
    private readonly StackPanel _details = new() { Spacing = 4, Margin = new Thickness(16, 12) };
    private readonly Border _side;
    private readonly StackPanel _actions = Row();
    private readonly StackPanel _buttons = Row();
    private readonly DockPanel _page = new();
    private readonly ProgressBar _progress = new() { Height = 4, MinHeight = 4, IsVisible = false };
    private readonly FlatButton _group = FlatButton.Text("Group as One Title", primary: false, "Make the titles selected one, with the images of them all (Ctrl+G)");
    private readonly FlatButton _split = FlatButton.Text("Split", primary: false, "Make each image of the title selected a title of its own");
    private readonly FlatButton _skip = FlatButton.Text("Include or Skip", primary: false, "Take the titles selected in, or leave them out (Space)");
    private ImageImport? _import;
    private readonly bool _isSorting;
    private AddImagesTab _tab;
    private bool _filling;

    /// <summary>
    ///  Makes the view, with no images yet.
    /// </summary>
    /// <param name="layer">The window's overlay layer, which it goes on.</param>
    /// <param name="library">The library's name.</param>
    /// <param name="isSorting">Whether the images are the library's own, which are only sorted into titles.</param>
    internal AddImagesView(Panel layer, string library, bool isSorting)
    {
        _library = library;
        _isSorting = isSorting;
        _heading.Text = isSorting ? $"Sort files of {library} into titles" : $"Add files to {library}";
        _said.TextWrapping = TextWrapping.Wrap;
        _empty.HorizontalAlignment = HorizontalAlignment.Center;
        _empty.VerticalAlignment = VerticalAlignment.Top;
        _empty.Margin = new Thickness(20, 40);
        _headings.Padding = new Thickness(10, 0);
        _group.Click += (_, _) => Group();
        _split.Click += (_, _) => Split();
        _skip.Click += (_, _) => Toggle();
        _actions.Children.AddRange([_group, _split, _skip]);
        _actions.Margin = new Thickness(10, 8);
        AutomationProperties.SetName(_list, "Titles to add");
        _list.ItemTemplate = new FuncDataTemplate<object>((item, _) => item switch
        {
            ImportedTitle title => TitleRow(title),
            (string file, string why) => FileRow(file, why),
            _ => new Panel()
        });

        _list.Styles.Add(new Style(x => x.OfType<ListBoxItem>())
        {
            Setters =
            {
                new Setter(ContentControl.PaddingProperty, new Thickness(10, 0)),
                new Setter(Layoutable.MinHeightProperty, 0.0),
                new Setter(Layoutable.HeightProperty, RowHeight),
            }
        });

        Palette.Alias(
            _list,
            ("SystemControlHighlightListLowBrush", Palette.ListHover),
            ("SystemControlHighlightListMediumBrush", Palette.ListHover),
            ("SystemControlHighlightListAccentLowBrush", Palette.ListSelection),
            ("SystemControlHighlightListAccentMediumBrush", Palette.ListSelection),
            ("SystemControlHighlightListAccentHighBrush", Palette.ListSelection));

        _list.SelectionChanged += (_, _) =>
        {
            if (!_filling) { ShowSelected(); }
        };

        _list.AddHandler(KeyDownEvent, OnListKey, RoutingStrategies.Tunnel);

        FlatButton close = FlatButton.Icon("close", "Cancel (Escape)");
        close.Click += (_, _) => Close();
        DockPanel head = new() { Margin = new Thickness(16, 12, 12, 8) };
        DockPanel.SetDock(close, Dock.Right);
        head.Children.AddRange([close, _heading]);

        _side = new Border
        {
            Width = DetailsWidth,
            BorderThickness = new Thickness(1, 0, 0, 0),
            Child = new ScrollViewer { Content = _details }
        }.Themed(Border.BorderBrushProperty, Palette.Border);

        DockPanel foot = new() { Margin = new Thickness(16, 12) };
        DockPanel.SetDock(_buttons, Dock.Left);
        _said.Margin = new Thickness(16, 0, 0, 0);
        _said.TextAlignment = TextAlignment.Right;
        foot.Children.AddRange([_buttons, _said]);

        Border tabs = new Border
        {
            BorderThickness = new Thickness(0, 0, 0, 1), Padding = new Thickness(16, 0), Child = _tabs
        }.Themed(Border.BorderBrushProperty, Palette.Border);

        DockPanel.SetDock(tabs, Dock.Top);
        DockPanel.SetDock(_side, Dock.Right);
        DockPanel.SetDock(_headings, Dock.Top);
        DockPanel.SetDock(_actions, Dock.Bottom);
        _page.Children.AddRange([tabs, _side, _headings, _actions, new Panel { Children = { _list, _empty } }]);
        _page.IsVisible = false;

        DockPanel body = new();
        DockPanel.SetDock(head, Dock.Top);
        DockPanel.SetDock(_progress, Dock.Top);
        DockPanel.SetDock(foot, Dock.Bottom);
        body.Children.AddRange([head, _progress, foot, _page]);
        Border box = new Border
        {
            MaxWidth = MostWidth,
            Margin = new Thickness(Math.Min(32, layer.Bounds.Width / 40)),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = body,
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        Children.Add(new Border { Background = new SolidColorBrush(Color.Parse("#4D000000")) });
        Children.Add(box);
        KeyboardNavigation.SetTabNavigation(this, KeyboardNavigationMode.Cycle);
        Focusable = true;
        KeyDown += OnKey;
        ShowButtons();
    }

    /// <summary>
    ///  Raised to add the titles taken in: true to move their files, false to copy them.
    /// </summary>
    internal event EventHandler<bool>? AddAsked;

    /// <summary>
    ///  Raised to stop what is being done, or to close the view.
    /// </summary>
    internal event EventHandler? CancelAsked;

    /// <summary>
    ///  Raised with an image to add and the one it is nearly the same as, to compare them.
    /// </summary>
    internal event EventHandler<IReadOnlyList<ComparedImage>>? CompareAsked;

    /// <summary>
    ///  Gets the titles shown.
    /// </summary>
    internal IReadOnlyList<ImportedTitle> Titles => [.. _list.Items.OfType<ImportedTitle>()];

    /// <summary>
    ///  Gets whether images are being read or added.
    /// </summary>
    internal bool IsBusy { get; private set; }

    /// <summary>
    ///  Gets whether titles were changed that are not added, which closing loses.
    /// </summary>
    internal bool IsChanged => !IsBusy && _import is { IsChanged: true, Titles.Count: not 0 };

    /// <summary>
    ///  Takes the keyboard from what is under it, so that Escape cancels.
    /// </summary>
    internal void TakeFocus() => Dispatcher.UIThread.Post(() => Focus(), DispatcherPriority.Input);

    /// <summary>
    ///  Says how far reading or adding images is, while nothing can be changed.
    /// </summary>
    /// <param name="what">What is done, such as <c>Reading images</c>.</param>
    /// <param name="done">How many are done.</param>
    /// <param name="of">Of how many, or 0 when that is not known yet.</param>
    internal void ShowProgress(string what, int done, int of)
    {
        bool isFirst = !IsBusy;
        IsBusy = true;
        _page.IsEnabled = false;
        _progress.IsVisible = true;
        _progress.IsIndeterminate = of == 0;
        _progress.Maximum = Math.Max(1, of);
        _progress.Value = done;
        _said.Text = of == 0 ? $"{what}…" : $"{what}: {done:N0} of {of:N0}";
        if (!isFirst) { return; }
        ShowButtons();
        TakeFocus();
    }

    /// <summary>
    ///  Shows the images sorted, or what is left of them once some were added.
    /// </summary>
    /// <param name="import">The images.</param>
    /// <param name="note">What to say of what was done, or null.</param>
    internal void Show(ImageImport import, string? note = null)
    {
        bool isFirst = _import != import;
        _import = import;
        IsBusy = false;
        _progress.IsVisible = false;
        _page.IsVisible = true;
        _page.IsEnabled = true;
        _said.Text = note ?? Summary(import);
        if (isFirst)
        {
            // What has to be looked at comes first.
            _tab = Enum.GetValues<AddImagesTab>()
                .OrderByDescending(tab => tab == AddImagesTab.Look)
                .FirstOrDefault(tab => RowsOf(tab).Count != 0, AddImagesTab.Ready);
        }

        Fill(select: null);
        FocusList();
    }

    /// <summary>
    ///  Shows one of the lists.
    /// </summary>
    /// <param name="tab">Which.</param>
    internal void ShowTab(AddImagesTab tab)
    {
        _tab = tab;
        Fill(select: null);
        FocusList();
    }

    /// <summary>
    ///  Selects titles of the list shown.
    /// </summary>
    /// <param name="names">Their names.</param>
    internal void Select(params string[] names)
    {
        _list.SelectedItems?.Clear();
        foreach (ImportedTitle title in Titles.Where(title => names.Contains(title.Title.Name)))
        {
            _list.SelectedItems?.Add(title);
        }
    }

    /// <summary>
    ///  Makes the titles selected one.
    /// </summary>
    internal void Group()
    {
        if (_import is { } import && Selected is { Count: > 1 } selected) { Refill([import.Group(selected)]); }
    }

    /// <summary>
    ///  Makes the images of the title selected titles of their own.
    /// </summary>
    internal void Split()
    {
        if (_import is { } import && Selected is [{ Title.Images.Count: > 1 } title]) { Refill(import.Split(title)); }
    }

    /// <summary>
    ///  Takes the titles selected in, or leaves them out when they all are in.
    /// </summary>
    internal void Toggle()
    {
        if (_import is not { } import || Selected is not { Count: > 0 } selected) { return; }
        import.Include(selected, !selected.All(title => title.Included));
        ShowCounts();
    }

    /// <summary>
    ///  Asks for the titles to be added, as the button does.
    /// </summary>
    /// <param name="move">Whether to move their files.</param>
    internal void Add(bool move)
    {
        if (!IsBusy && _import?.Titles.Any(title => title.Included) == true) { AddAsked?.Invoke(this, move); }
    }

    private List<ImportedTitle> Selected => [.. Titles.Where(title => _list.SelectedItems?.Contains(title) == true)];

    private static StackPanel Row() => new() { Orientation = Orientation.Horizontal, Spacing = 8 };

    private static string Count(int count, string what) => $"{count.ToString("N0", CultureInfo.CurrentCulture)} {what}{(count == 1 ? "" : "s")}";

    private static string Summary(ImageImport import)
    {
        int already = import.Sorted.Already.Count;
        int twice = import.Sorted.Twice.Count;
        List<string> skipped = [];
        if (already != 0) { skipped.Add($"{already:N0} already in a library"); }
        if (twice != 0) { skipped.Add($"{twice:N0} {(twice == 1 ? "repeat" : "repeats")}"); }
        return skipped.Count == 0 ? "" : $"The {string.Join(" and the ", skipped)} {(already + twice == 1 ? "is" : "are")} skipped.";
    }

    private IReadOnlyList<object> RowsOf(AddImagesTab tab) => _import is not { } import ? [] : tab switch
    {
        AddImagesTab.Ready => [.. import.Titles.Where(title => !title.NeedsLook && title.Problem is null)],
        AddImagesTab.Look => [.. import.Titles.Where(title => title.NeedsLook || title.Problem is not null)],
        AddImagesTab.Already => [.. import.Sorted.Already.Select(image => (object)(image.Image, image.IsSameFile ? image.Library : $"{image.Library}, as another file of the same disk"))],
        AddImagesTab.Twice => [.. import.Sorted.Twice.Select(image => (object)(image.Image, image.Same))],
        _ => [.. import.Sorted.Others.Select(file => (object)(file.File, file.Why ?? "Not a disk, tape or hard drive image"))]
    };

    private void Fill(IReadOnlyList<ImportedTitle>? select)
    {
        bool isTitles = _tab is AddImagesTab.Ready or AddImagesTab.Look;
        IReadOnlyList<object> rows = RowsOf(_tab);
        _filling = true;
        _list.ItemsSource = rows;
        _list.SelectedItems?.Clear();
        foreach (object row in select ?? rows.Take(1)) { _list.SelectedItems?.Add(row); }
        _filling = false;
        if (_list.SelectedItem is { } first) { _list.ScrollIntoView(first); }
        _side.IsVisible = isTitles;
        _actions.IsVisible = isTitles;
        _empty.IsVisible = rows.Count == 0;
        _empty.Text = _tab switch
        {
            AddImagesTab.Ready => "No title is ready as it is.",
            AddImagesTab.Look => "Nothing needs a look.",
            AddImagesTab.Already => "None of the images is in a library already.",
            AddImagesTab.Twice => "No image is here twice.",
            _ => "Nothing was left out."
        };

        _headings.Child = _tab switch
        {
            AddImagesTab.Ready or AddImagesTab.Look => Line(TitleColumns, "", "Title", "Platform", "Images", _tab == AddImagesTab.Look ? "Why it needs a look" : "Details"),
            AddImagesTab.Already => Line(FileColumns, "Image", "Library"),
            AddImagesTab.Twice => Line(FileColumns, "Image", "Same as"),
            _ => Line(FileColumns, "File", "Why")
        };

        ShowCounts();
        ShowSelected();
    }

    private void Refill(IReadOnlyList<ImportedTitle> select)
    {
        if (!RowsOf(_tab).Contains(select[0]))
        {
            _tab = _tab == AddImagesTab.Look ? AddImagesTab.Ready : AddImagesTab.Look;
        }

        Fill(select);
        FocusList();
    }

    // The tabs with how many each has, and the buttons with how many titles they add.
    private void ShowCounts()
    {
        int images = _import?.Titles.Where(title => title.Included).Sum(title => title.Title.Images.Count) ?? 0;
        _heading.Text = _isSorting ? $"Sort {Count(images, "image")} of {_library} into titles" : $"Add {Count(images, "image")} to {_library}";
        _tabs.Children.Clear();
        foreach ((AddImagesTab tab, string name) in ((AddImagesTab, string)[])
        [
            (AddImagesTab.Ready, "Ready"),
            (AddImagesTab.Look, "Needs a look"),
            (AddImagesTab.Already, "Already in a library"),
            (AddImagesTab.Twice, "Same file twice"),
            (AddImagesTab.Others, "Left out")
        ])
        {
            bool isShown = tab == _tab;
            TextBlock text = Label(13, isShown ? Palette.Text : Palette.Dim);
            text.Text = $"{name} {RowsOf(tab).Count:N0}";
            FlatButton button = new(text, text.Text, rest: null, Palette.ToolbarHover) { Height = 28 };
            button.Click += (_, _) => ShowTab(tab);
            Border under = new() { BorderThickness = new Thickness(0, 0, 0, 2), Child = button };
            if (isShown) { under.Themed(Border.BorderBrushProperty, Palette.Focus); }
            _tabs.Children.Add(under);
        }

        ShowButtons();
    }

    private void ShowButtons()
    {
        _buttons.Children.Clear();
        if (!IsBusy && _import is { } import)
        {
            int titles = import.Titles.Count(title => title.Included);
            bool isInside = import.IsInLibrary;
            FlatButton add = FlatButton.Text(
                $"{(isInside ? "Add" : "Copy")} {Count(titles, "Title")}",
                primary: true,
                isInside ? "Give the images, which stay where they are, these titles" : "Copy the images into the library, and leave the files as they are");

            add.Blocked = titles == 0 ? "No title is taken in" : null;
            add.Click += (_, _) => Add(move: false);
            _buttons.Children.Add(add);
            if (import.CanMove)
            {
                FlatButton move = FlatButton.Text(
                    $"Move {Count(titles, "Title")}",
                    primary: false,
                    "Copy the images into the library, check the copies, and delete the files they are from. One in an archive or in use stays");

                move.Click += (_, _) => Add(move: true);
                _buttons.Children.Add(move);
            }
        }

        FlatButton cancel = FlatButton.Text(IsBusy && _import is not null ? "Stop" : "Cancel", primary: false);
        cancel.Click += (_, _) => Close();
        _buttons.Children.Add(cancel);
        if (!IsBusy && _import is { IsInLibrary: false } copying)
        {
            CheckBox names = new()
            {
                Content = "Name files after their titles",
                IsChecked = copying.NamesFiles,
                FontSize = 13,
                MinHeight = 0,
                Margin = new Thickness(8, 0),
                VerticalAlignment = VerticalAlignment.Center
            };

            ToolTip.SetTip(names, "Such as Apple DOS 3.3 (Disk 1).dsk. The name each file has now is kept as a detail");
            names.Click += (_, _) => copying.NamesFiles = names.IsChecked == true;
            _buttons.Children.Add(names);
        }
    }

    // The details of the title selected, or those that several can share.
    private void ShowSelected()
    {
        List<ImportedTitle> selected = Selected;
        _group.Blocked = selected.Count > 1 ? null : $"Select the titles to make one, with {(AppKeys.IsMac ? "Command" : "Ctrl")} or Shift";
        _split.Blocked = selected is [{ Title.Images.Count: > 1 }] ? null : "Select a title with several images";
        _skip.Blocked = selected.Count != 0 ? null : "Select a title";
        _details.Children.Clear();
        if (_import is not { } import || selected.Count == 0) { return; }
        SortedTitle first = selected[0].Title;
        bool isOne = selected.Count == 1;
        TextBlock heading = Label(13, Palette.Text);
        heading.Text = isOne ? first.Name : $"{selected.Count:N0} titles";
        heading.FontWeight = FontWeight.SemiBold;
        _details.Children.Add(heading);
        if (isOne)
        {
            Field("Title", first.Name, text => text.Length != 0, text => Change(title => title.With(text, title.Release, title.Platform, title.Publisher, title.Year)));
            Field("Release", first.Release, _ => true, text => Change(title => title.With(title.Name, OrNull(text), title.Platform, title.Publisher, title.Year)));
        }

        Platform();
        Field("Publisher", Same(title => title.Publisher), _ => true, text => Change(title => title.With(title.Name, title.Release, title.Platform, OrNull(text), title.Year)));
        Field(
            "Year",
            Same(title => title.Year?.ToString(CultureInfo.InvariantCulture)),
            text => text.Length == 0 || YearOf(text) is not null,
            text => Change(title => title.With(title.Name, title.Release, title.Platform, title.Publisher, YearOf(text))));

        if (!isOne) { return; }
        foreach ((int at, SortedImage image) in first.Images.Index())
        {
            Field(Path.GetFileName(image.From), image.Label, _ => true, text => Change(title => title with
            {
                Images = [.. title.Images.Select((each, place) => place == at && each.Label != OrNull(text)
                    ? each with { Label = OrNull(text), LabelFrom = null }
                    : each)]
            }), first.Images.Count == 1 ? "Which disk or side it is" : "Such as Disk 1", image.From);

            if (image.Near is { } near)
            {
                TextBlock differs = Label(12, Palette.Dim);
                differs.TextWrapping = TextWrapping.Wrap;
                differs.Margin = new Thickness(0, 4, 0, 0);
                differs.Text = $"{near.Describe()}.";
                _details.Children.Add(differs);
                FlatButton compare = FlatButton.Text("Compare", primary: false, "Show both beside each other, with what differs");
                compare.HorizontalAlignment = HorizontalAlignment.Left;
                compare.Margin = new Thickness(0, 4, 0, 0);
                compare.Click += (_, _) => CompareAsked?.Invoke(
                    this,
                    [ComparedImage.Of(near.Of, near.Path), ComparedImage.Of(Path.GetFileName(image.From), image.Path)]);

                _details.Children.Add(compare);
            }
        }

        string[] from = [.. first.Sources.Values.Where(source => source != "Retrocore").Distinct()];
        if (from.Length == 0) { return; }
        TextBlock note = Label(12, Palette.Dim);
        note.TextWrapping = TextWrapping.Wrap;
        note.Margin = new Thickness(0, 8, 0, 0);
        note.Text = "What you don't change waits for review in the library.";
        _details.Children.Add(note);

        // What all of them have, null when that is nothing, or Several.
        string? Same(Func<SortedTitle, string?> of) => selected.Select(title => of(title.Title)).Distinct().Count() == 1 ? of(first) : Several;

        void Change(Func<SortedTitle, SortedTitle> to)
        {
            // One that failed is among those to look at only until it is changed.
            bool hadProblem = selected.Any(title => title.Problem is not null);
            foreach (ImportedTitle title in selected) { import.Change(title, to(title.Title)); }
            if (hadProblem) { ShowCounts(); }
            if (isOne) { heading.Text = selected[0].Title.Name; }
        }

        void Field(string name, string? value, Func<string, bool> isValid, Action<string> set, string? placeholder = null, string? tip = null)
        {
            bool isSeveral = !isOne && value == Several;
            string shown = isSeveral ? "" : value ?? "";
            TextBox box = new()
            {
                Text = shown,
                PlaceholderText = isSeveral ? Several : placeholder,
                FontSize = 13,
                MinHeight = RowHeight,
                Height = RowHeight,
                Padding = new Thickness(6, 3),
                CornerRadius = new CornerRadius(2),
                VerticalContentAlignment = VerticalAlignment.Center,
            };

            AutomationProperties.SetName(box, name);
            TextBlock said = Label(12, Palette.Dim);
            said.Text = name;
            said.Margin = new Thickness(0, 8, 0, 0);
            if (tip is not null) { ToolTip.SetTip(said, Tip.Escape(tip)); }

            // The box says that its text changed once as it is first shown, too.
            SortedTitle[] before = [.. selected.Select(title => title.Title)];
            box.TextChanged += (_, _) =>
            {
                string text = (box.Text ?? "").Trim();
                bool isGood = isValid(text);
                said.Text = isGood ? name : name == "Year" ? "Year, which is a number such as 1983" : $"{name}, which it must have";
                said.Themed(TextBlock.ForegroundProperty, isGood ? Palette.Dim : Palette.Error);

                // While what is typed can't be, the title has what it had as it was selected.
                if (!isGood) { text = isSeveral ? "" : (value ?? "").Trim(); }
                if (text == shown.Trim()) { return; }
                shown = text;
                if (!isSeveral || text.Length != 0)
                {
                    set(text);
                    return;
                }

                // Several with none typed have what each had.
                bool hadProblem = selected.Any(title => title.Problem is not null);
                foreach ((int at, ImportedTitle title) in selected.Index())
                {
                    import.Change(title, As(title.Title, before[at], name));
                }

                if (hadProblem) { ShowCounts(); }
            };

            _details.Children.AddRange([said, box]);
        }

        void Platform()
        {
            string? value = Same(title => title.Platform);
            bool isSeveral = !isOne && value == Several;
            string[] choices = [NotSaid, .. LibraryPlatform.All.Union(selected.Select(title => title.Title.Platform).OfType<string>())];
            ComboBox box = Options.Choice(choices, isSeveral ? -1 : value is null ? 0 : Array.IndexOf(choices, value));
            box.Width = double.NaN;
            box.HorizontalAlignment = HorizontalAlignment.Stretch;
            box.PlaceholderText = Several;
            AutomationProperties.SetName(box, "Platform");
            TextBlock said = Label(12, Palette.Dim);
            said.Text = "Platform";
            said.Margin = new Thickness(0, 8, 0, 0);
            box.SelectionChanged += (_, _) =>
            {
                if (box.SelectedItem is not string chosen) { return; }
                Change(title => title.With(title.Name, title.Release, chosen == NotSaid ? null : chosen, title.Publisher, title.Year));
            };

            _details.Children.AddRange([said, box]);
        }

        // A title with the publisher or the year that it had, and where that is from.
        static SortedTitle As(SortedTitle title, SortedTitle before, string name)
        {
            bool isYear = name == "Year";
            string key = isYear ? "year" : "publisher";
            SortedTitle back = title.With(title.Name, title.Release, title.Platform, isYear ? title.Publisher : before.Publisher, isYear ? before.Year : title.Year);
            Dictionary<string, string> sources = [with(back.Sources)];
            if (before.Sources.TryGetValue(key, out string? from)) { sources[key] = from; }
            return back with { Sources = sources };
        }

        static string? OrNull(string text) => text.Length == 0 ? null : text;

        static int? YearOf(string text) =>
            int.TryParse(text, NumberStyles.None, CultureInfo.InvariantCulture, out int year) && year is >= 1000 and <= 9999 ? year : null;
    }

    private Grid TitleRow(ImportedTitle row)
    {
        CheckBox check = new()
        {
            MinHeight = 0,
            Height = CheckHeight,
            Margin = new Thickness(0, (RowHeight - CheckHeight) / 2),
            MinWidth = 0, Padding = new Thickness(0), Focusable = false, VerticalAlignment = VerticalAlignment.Center
        };

        check.Click += (_, _) =>
        {
            _import?.Include([row], check.IsChecked == true);
            ShowCounts();
        };

        Grid line = Line(TitleColumns, "", "", "", "", "");
        line.Background = Brushes.Transparent;
        line.Children.Add(check);
        TextBlock[] texts = [.. line.Children.OfType<TextBlock>()];
        texts[1].Themed(TextBlock.ForegroundProperty, Palette.Text);
        Paint();

        // A row out of sight is made again when it is back.
        line.AttachedToVisualTree += (_, _) =>
        {
            row.Changed += OnChanged;
            Paint();
        };

        line.DetachedFromVisualTree += (_, _) => row.Changed -= OnChanged;
        return line;

        void OnChanged(object? sender, EventArgs e) => Paint();

        void Paint()
        {
            SortedTitle title = row.Title;
            check.IsChecked = row.Included;
            texts[1].Text = title.Release is null ? title.Name : $"{title.Name}  {title.Release}";
            texts[2].Text = title.Platform ?? "";
            texts[3].Text = Count(title.Images.Count, "image");
            string details = row.Why.Length != 0
                ? row.Why
                : string.Join(", ", new[]
                {
                    title.Publisher, title.Year?.ToString(CultureInfo.InvariantCulture)
                }.OfType<string>());

            texts[4].Text = details;
            texts[4].Themed(TextBlock.ForegroundProperty, row.Problem is null ? Palette.Dim : Palette.Error);
            line.Opacity = row.Included ? 1 : 0.6;
            ToolTip.SetTip(line, Tip.Escape(string.Join("\n", [.. title.Images.Select(image => image.From), .. row.Why.Length == 0 ? (string[])[] : [row.Why]])));
            AutomationProperties.SetName(line, $"{title.Name}, {title.Platform ?? "no platform"}, {(row.Included ? "included" : "skipped")}. {details}");
        }
    }

    private static Grid FileRow(string file, string why)
    {
        Grid line = Line(FileColumns, file, why);
        line.Background = Brushes.Transparent;
        TextBlock name = line.Children.OfType<TextBlock>().First();
        name.TextTrimming = TextTrimming.PrefixCharacterEllipsis;
        name.Themed(TextBlock.ForegroundProperty, Palette.Text);
        ToolTip.SetTip(line, Tip.Escape($"{file}\n{why}"));
        AutomationProperties.SetName(line, $"{file}. {why}");
        return line;
    }

    private static Grid Line(string columns, params ReadOnlySpan<string> texts)
    {
        Grid line = new() { ColumnDefinitions = ColumnDefinitions.Parse(columns) };
        for (int column = 0; column < texts.Length; column++)
        {
            TextBlock text = Label(column == 0 || texts.Length != 5 ? 12 : 13, Palette.Dim);
            text.Text = texts[column];
            text.Margin = new Thickness(0, 0, 12, 0);
            SetColumn(text, column);
            line.Children.Add(text);
        }

        return line;
    }

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size,
        VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis,
    }.Themed(TextBlock.ForegroundProperty, colour);

    private void FocusList() => Dispatcher.UIThread.Post(
        () =>
        {
            // The row itself, so that the arrows go on from it.
            if (_list.SelectedItem is { } item && _list.ContainerFromItem(item) is { } row) { row.Focus(); }
            else { _list.Focus(); }
        },
        DispatcherPriority.Input);

    /// <summary>
    ///  Asks to stop what is being done, or to close the view, as Cancel does.
    /// </summary>
    internal void Close() => CancelAsked?.Invoke(this, EventArgs.Empty);

    private void OnListKey(object? sender, KeyEventArgs e)
    {
        if (e.Key == Key.Space && e.AppModifiers == KeyModifiers.None && Selected.Count != 0)
        {
            Toggle();
            e.Handled = true;
        }
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        switch (e.Key, e.AppModifiers)
        {
            case (Key.Escape, KeyModifiers.None) when _side.IsKeyboardFocusWithin:
                FocusList();
                break;
            case (Key.Escape, KeyModifiers.None):
                Close();
                break;
            case (Key.G, KeyModifiers.Control) when _page.IsEnabled:
                Group();
                break;
            case (Key.F2, KeyModifiers.None) when _page.IsEnabled && _details.Children.OfType<TextBox>().FirstOrDefault() is { } box:
                box.Focus();
                box.SelectAll();
                break;
            default:
                return;
        }

        e.Handled = true;
    }
}
