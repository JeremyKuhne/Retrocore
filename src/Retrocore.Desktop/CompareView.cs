// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Controls.Shapes;
using Avalonia.Controls.Templates;
using Avalonia.Layout;
using Avalonia.LogicalTree;
using Avalonia.Media;
using Avalonia.Styling;
using Retrocore.Hosting;
using Retrocore.Media;
using Path = Avalonia.Controls.Shapes.Path;

namespace Retrocore.Desktop;

/// <summary>
///  Compares an image with others, a tab for each: the files of both beside each other, those that differ marked, and
///  under them what differs in the one selected.
/// </summary>
internal sealed class CompareView : DockPanel
{
    private const double RowHeight = 24;
    private const double Edge = 12;
    private const double NamePadding = 8;
    private const string Columns = "*,44,60,8";
    private const string OtherColumns = "*,44,60,124";

    private readonly MachineSession _session;
    private readonly DesktopSettings _settings;
    private readonly Panel _reference = new();
    private readonly WrapPanel _tabs = new();
    private readonly Grid _parts = new() { RowDefinitions = RowDefinitions.Parse("*,Auto,1.4*") };
    private readonly GridSplitter _split = new()
    {
        Height = 5, ResizeDirection = GridResizeDirection.Rows, Background = Brushes.Transparent
    };

    // The files.
    private readonly Panel _filesChevron = MediaWindow.Chevron();
    private readonly TextBlock _summary = MediaWindow.HeaderText();
    private readonly FlatButton _previousFile = FlatButton.Icon("arrow-up", "Previous File That Differs");
    private readonly FlatButton _nextFile = FlatButton.Icon("arrow-down", "Next File That Differs");
    private readonly TextBlock _fileCount = Label(12, Palette.Dim);
    private readonly CheckBox _only = new()
    {
        Content = "Only Differences", FontSize = 12, MinHeight = 0, Height = 32, Margin = new Thickness(0, -2)
    };

    private readonly DockPanel _files = new();
    private readonly ListBox _list = new()
    {
        Background = Brushes.Transparent, BorderThickness = new Thickness(0), Padding = new Thickness(0)
    };

    private readonly TextBlock _empty = Label(13, Palette.Dim);

    // What differs in the one selected.
    private readonly Panel _previewChevron = MediaWindow.Chevron();
    private readonly TextBlock _title = MediaWindow.HeaderText();
    private readonly FlatButton _previous = FlatButton.Icon("arrow-up", "Previous Difference (Shift+F8)");
    private readonly FlatButton _next = FlatButton.Icon("arrow-down", "Next Difference (F8)");
    private readonly TextBlock _count = Label(12, Palette.Dim);
    private readonly FlatButton _inline = BandButton("inline", "Inline", "M4,8 H12");
    private readonly FlatButton _sideBySide = FlatButton.Icon("side-by-side", "Side by Side");
    private readonly FlatButton _hidesSame = FlatButton.Icon("map", "Hide Lines That Are the Same");
    private readonly FlatButton _spaces = FlatButton.Icon("whitespace", "Count Spaces as Differences");
    private readonly FlatButton _moves = BandButton("moves", "Show Lines That Moved", "M8.5,3.5 H14.5");
    private readonly FormChoice _forms = new();
    private readonly DockPanel _preview = new();
    private readonly DiffView _diff = new(MediaWindow.Fixed);
    private readonly DiffHeader _headings;
    private readonly ScrollBar _down = new() { Orientation = Orientation.Vertical, SmallChange = 1 };
    private readonly ScrollBar _along = new() { Orientation = Orientation.Horizontal, SmallChange = 16 };
    private readonly TextBlock _nothing = Label(13, Palette.Dim);

    private IReadOnlyList<ComparedImage> _images = [];
    private ComparedPair[] _compared = [];
    private CompareContents? _contents;
    private (MachineCharacters? First, MachineCharacters? Second) _characters;
    private FilePreviewKind? _form;
    private int _shown;
    private int _asked;

    // The file to select once an image is read, or null for the first that differs.
    private string? _wanted;
    private int _read;
    private int _reads;

    // Whether the file coming is gone to at its last difference, as going back from the one after it does.
    private bool _isFromAfter;

    /// <summary>
    ///  Creates it, with nothing to compare.
    /// </summary>
    /// <param name="session">The machine shown, whose characters bytes can show with.</param>
    /// <param name="settings">How the last comparison was left.</param>
    internal CompareView(MachineSession session, DesktopSettings settings)
    {
        (_session, _settings) = (session, settings);
        _headings = new(_diff);
        _reference.HorizontalAlignment = HorizontalAlignment.Left;
        _reference.VerticalAlignment = VerticalAlignment.Top;
        _reference.Margin = _tabs.Margin = new Thickness(Edge - NamePadding, 4);
        Border names = Halves(_reference, _tabs);
        names.BorderThickness = new Thickness(0, 0, 0, 1);
        names.Themed(Border.BorderBrushProperty, Palette.Border);
        SetDock(names, Dock.Top);

        Border preview = new Border
        {
            BorderThickness = new Thickness(0, 1, 0, 0), Child = PreviewPart()
        }.Themed(Border.BorderBrushProperty, Palette.Border);

        Grid.SetRow(_split, 1);
        Grid.SetRow(preview, 2);
        _parts.Children.AddRange([FilesPart(), _split, preview]);
        Children.AddRange([names, _parts]);
        PaintToggles();
        Lay();
    }

    private DockPanel FilesPart()
    {
        Border header = MediaWindow.Heading("Files", "Show or Hide the Files", _filesChevron, _summary, tools: null, () => Fold(_files));
        _previousFile.Click += (_, _) => StepFile(-1);
        _nextFile.Click += (_, _) => StepFile(1);
        _only.IsCheckedChanged += (_, _) => Fill();
        _fileCount.Margin = _count.Margin = new Thickness(6, 0, 14, 0);
        StackPanel tools = Tools(_previousFile, _nextFile, _fileCount, _only);
        Border columns = Halves(Headings(Columns, "Name", "Type", "Size"), Headings(OtherColumns, "Name", "Type", "Size", "Against the left"));
        _list.ItemTemplate = new FuncDataTemplate<CompareRow>((row, _) => row is null ? new Panel() : Row(row));
        _list.Styles.Add(new Style(x => x.OfType<ListBoxItem>())
        {
            Setters =
            {
                new Setter(ContentControl.PaddingProperty, new Thickness(0)),
                new Setter(MinHeightProperty, 0.0),
                new Setter(HeightProperty, RowHeight),
            }
        });

        AutomationProperties.SetName(_list, "Files of both images");
        _list.SelectionChanged += (_, _) => _ = ShowContents();
        _empty.HorizontalAlignment = HorizontalAlignment.Center;
        SetDock(tools, Dock.Top);
        SetDock(columns, Dock.Top);
        _files.Children.AddRange([tools, columns, new Panel { Children = { _list, _empty } }]);
        SetDock(header, Dock.Top);
        return new() { Children = { header, _files } };
    }

    private DockPanel PreviewPart()
    {
        Border header = MediaWindow.Heading("Preview", "Show or Hide the Preview", _previewChevron, _title, tools: null, () => Fold(_preview));
        _previous.Click += (_, _) => Step(-1);
        _next.Click += (_, _) => Step(1);
        _inline.Click += (_, _) => Set(() => _settings.CompareInline = true);
        _sideBySide.Click += (_, _) => Set(() => _settings.CompareInline = false);
        _hidesSame.Click += (_, _) => Set(() => _settings.CompareHidesSame = !_settings.CompareHidesSame);
        _spaces.Click += (_, _) =>
        {
            Set(() => _settings.CompareSpaces = !_settings.CompareSpaces);
            _ = ShowContents();
        };

        _moves.Click += (_, _) =>
        {
            Set(() => _settings.CompareMoves = !_settings.CompareMoves);
            _ = ShowContents();
        };

        _forms.Chosen += (_, kind) =>
        {
            _form = kind;
            _ = ShowContents();
        };

        _forms.Margin = new Thickness(8, 0, 0, 0);
        _hidesSame.Margin = new Thickness(8, 0, 0, 0);
        StackPanel looks = Tools(_inline, _sideBySide, _hidesSame, _spaces, _moves, _forms);
        DockPanel tools = new()
        {
            Margin = new Thickness(0, 0, 0, 4), Children = { looks, Tools(_previous, _next, _count) }
        };

        SetDock(looks, Dock.Right);
        _headings.Switched += (_, _) =>
        {
            Set(() => _settings.ExplorerMachineCharacters = !_settings.ExplorerMachineCharacters);
            PaintCharacters();
        };

        AutomationProperties.SetName(_diff, "What differs");
        _diff.Moved += (_, _) =>
        {
            _down.Maximum = Math.Max(0, _diff.Lines.Count - _diff.LinesShown);
            _down.ViewportSize = _down.LargeChange = _diff.LinesShown;
            _down.Value = _diff.Top;
            (double shown, double all) = _diff.Widths;
            _along.Maximum = Math.Max(0, all - shown);
            _along.ViewportSize = _along.LargeChange = shown;
            _along.Value = _diff.Along;
            _along.IsVisible = all > shown;
            PaintSteps();
        };

        _down.SizeChanged += (_, e) => _diff.After = e.NewSize.Width;
        _down.Scroll += (_, e) => _diff.ScrollTo((int)Math.Round(e.NewValue));
        _along.Scroll += (_, e) => _diff.ScrollAlong(e.NewValue);
        _nothing.HorizontalAlignment = HorizontalAlignment.Center;
        SetDock(tools, Dock.Top);
        SetDock(_headings, Dock.Top);
        SetDock(_along, Dock.Bottom);
        SetDock(_down, Dock.Right);
        _preview.Children.AddRange([tools, _headings, _along, _down, new Panel { Children = { _diff, _nothing } }]);
        SetDock(header, Dock.Top);
        return new() { Children = { header, _preview } };
    }

    /// <summary>
    ///  Raised to choose another image in place of one: whether it is the one compared against, and its name's
    ///  button.
    /// </summary>
    internal event EventHandler<(bool First, Control At)>? PickAsked;

    /// <summary>
    ///  Raised with why a file can't be read.
    /// </summary>
    internal event EventHandler<string>? Failed;

    /// <summary>
    ///  Gets the images compared: the one compared against, and then the others.
    /// </summary>
    internal IReadOnlyList<ComparedImage> Images => _images;

    /// <summary>
    ///  Gets the image shown beside the one compared against, or null while there are none.
    /// </summary>
    internal ComparedImage? Beside => _images.ElementAtOrDefault(_shown + 1);

    /// <summary>
    ///  Gets the rows listed, for the tour.
    /// </summary>
    internal IReadOnlyList<CompareRow> Rows => _list.ItemsSource as IReadOnlyList<CompareRow> ?? [];

    /// <summary>
    ///  Gets the row whose contents show, for the tour, or null.
    /// </summary>
    internal CompareRow? Selected => _list.SelectedItem as CompareRow;

    /// <summary>
    ///  Gets whether the list of forms is open, which has its own keys.
    /// </summary>
    internal bool IsChoosing => _forms.IsDropDownOpen;

    /// <summary>
    ///  Gets the comparison of the file selected, for the tour.
    /// </summary>
    internal DiffView Differences => _diff;

    /// <summary>
    ///  Compares images with the first of them.
    /// </summary>
    /// <param name="images">The images, two or more.</param>
    /// <param name="shown">Which of the others shows, from 0.</param>
    /// <param name="path">The file to select, or null for the first that differs.</param>
    /// <returns>When all are compared.</returns>
    internal async Task Show(IReadOnlyList<ComparedImage> images, int shown = 0, string? path = null)
    {
        int asked = ++_asked;
        _wanted = path;
        _characters = default;
        PaintCharacters();
        _images = images;
        _shown = shown;
        ComparedPair[] compared = _compared = [.. images.Skip(1).Select(_ => new ComparedPair())];
        FlatButton against = new(NameOf(images[0], picks: true), "Choose Another Image", rest: null, Palette.ToolbarHover)
        {
            Height = 28, Padding = new Thickness(NamePadding, 0), Tip = TipOf(images[0], problem: null, "")
        };

        against.Click += (_, _) => PickAsked?.Invoke(this, (true, against));
        _reference.Children.Clear();
        _reference.Children.Add(against);
        ShowTabs();
        Fill();
        ImageLocation first;
        string firstSummary;
        int? volume = images.Select(image => image.Volume).FirstOrDefault(number => number is not null);
        try
        {
            (first, firstSummary) = await Task.Run(() => Read(images[0], volume));
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            if (asked != _asked) { return; }
            Array.Fill(compared, new ComparedPair(Problem: $"{images[0].Name}: {exception.Message}"));
            ShowTabs();
            Fill();
            return;
        }

        for (int index = 0; index < compared.Length; index++)
        {
            ComparedImage image = images[index + 1];
            ComparedPair result = await Task.Run(() =>
            {
                try
                {
                    (ImageLocation second, string summary) = Read(image, volume);
                    return new ComparedPair(first, second, ImageComparison.Of(first, second), firstSummary, summary);
                }
                catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
                {
                    return new ComparedPair(first, FirstSummary: firstSummary, Problem: exception.Message);
                }
            });

            if (asked != _asked) { return; }
            compared[index] = result;
            against.Tip = TipOf(images[0], problem: null, firstSummary);
            ShowTabs();
            if (index == _shown)
            {
                Fill(_wanted);
                _ = ReadCharacters(result);
            }
        }

        static (ImageLocation Place, string Summary) Read(ComparedImage image, int? volume)
        {
            ImageLocation place = image.Read(volume);
            string summary = place.List(CancellationToken.None).Summary;
            return (place, place.Number is { } number ? $"{summary} · {place.Image.ReadingOf(number).Format}" : summary);
        }
    }

    /// <summary>
    ///  Stops comparing, as the window closes.
    /// </summary>
    internal void Stop()
    {
        _asked++;
        _reads++;
    }

    /// <summary>
    ///  Shows another image in place of one, and compares again.
    /// </summary>
    /// <param name="first">Whether it takes the place of the one compared against.</param>
    /// <param name="image">
    ///  The image. One that is among those compared is not there twice: it shows, or changes places with the one compared
    ///  against.
    /// </param>
    /// <returns>When it is compared.</returns>
    internal Task Replace(bool first, ComparedImage image)
    {
        ComparedImage[] images = [.. _images];
        int had = image.Path is null ? -1 : Array.FindIndex(images, each => each.Path == image.Path);
        if (had > 0 && !first)
        {
            Turn(had - 1);
            return Task.CompletedTask;
        }

        int at = first ? 0 : _shown + 1;
        if (had >= 0) { images[had] = images[at]; }
        images[at] = image;
        return Show(images, _shown, (Selected?.First ?? Selected?.Second)?.Path ?? _wanted);
    }

    /// <summary>
    ///  Goes to the next difference of the file selected, or the one before, and past its last one to the next file that
    ///  differs.
    /// </summary>
    /// <param name="by">1 or -1.</param>
    internal void Step(int by)
    {
        // What shows is still the file before, whose last difference would lead past the one being read.
        if (_reads != _read) { return; }
        int to = _diff.Current + by;
        if (_preview.IsVisible && to >= 0 && to < Count) { _diff.GoTo(to); }
        else { StepFile(by, isFromAfter: by < 0); }
    }

    private int Count => _contents?.Document.Differences.Count ?? 0;

    // Selects the next row that differs, or the one before.
    private void StepFile(int by, bool isFromAfter = false)
    {
        IReadOnlyList<CompareRow> rows = Rows;
        for (int index = _list.SelectedIndex + by; index >= 0 && index < rows.Count; index += by)
        {
            if (!rows[index].Differs) { continue; }
            _isFromAfter = isFromAfter;
            Select(index);
            return;
        }
    }

    private void Select(int index)
    {
        _list.SelectedIndex = index;
        _list.ScrollIntoView(index);
        PaintSteps();
    }

    private void PaintSteps()
    {
        IReadOnlyList<CompareRow> rows = Rows;
        int selected = _list.SelectedIndex;
        int differing = rows.Count(row => row.Differs);
        int before = rows.Take(Math.Max(0, selected)).Count(row => row.Differs);
        bool isDiffering = Selected?.Differs == true;
        int after = differing - before - (isDiffering ? 1 : 0);
        _previousFile.Blocked = before != 0 ? null : "Nothing differs before this";
        _nextFile.Blocked = after != 0 ? null : "Nothing differs after this";
        _fileCount.Text = differing == 0 ? "" : isDiffering ? $"{before + 1:N0} of {differing:N0}" : $"{differing:N0} differ";
        _previous.Blocked = before != 0 || _diff.Current > 0 ? null : "Nothing differs before this";
        _next.Blocked = after != 0 || _diff.Current + 1 < Count ? null : "Nothing differs after this";
        _count.Text = Count == 0 ? "" : $"{_diff.Current + 1:N0} of {Count:N0}";
    }

    // Changes how it shows, and keeps that for the next comparison.
    private void Set(Action change)
    {
        change();
        _settings.Save();
        PaintToggles();
    }

    private void PaintToggles()
    {
        _inline.Down = _diff.IsInline = _settings.CompareInline;
        _sideBySide.Down = !_settings.CompareInline;
        _hidesSame.Down = _diff.HidesSame = _settings.CompareHidesSame;
        bool isBytes = _contents?.Document.IsBytes == true;
        _spaces.Down = _settings.CompareSpaces && !isBytes;
        _spaces.Blocked = isBytes ? "Every byte counts in hex" : null;
        _moves.Down = _settings.CompareMoves && !isBytes;
        _moves.Blocked = isBytes ? "Bytes are compared place by place in hex" : null;
    }

    // Collapses a pane to its header, or opens it.
    private void Fold(Control pane)
    {
        pane.IsVisible = !pane.IsVisible;
        Lay();
    }

    private void Lay()
    {
        _split.IsVisible = _files.IsVisible && _preview.IsVisible;
        _parts.RowDefinitions[0].Height = _files.IsVisible ? GridLength.Star : GridLength.Auto;
        _parts.RowDefinitions[2].Height = _preview.IsVisible ? new GridLength(1.4, GridUnitType.Star) : GridLength.Auto;
        _parts.RowDefinitions[0].MinHeight = _files.IsVisible ? 120 : 0;
        _parts.RowDefinitions[2].MinHeight = _preview.IsVisible ? 120 : 0;
        MediaWindow.Turn(_filesChevron, !_files.IsVisible);
        MediaWindow.Turn(_previewChevron, !_preview.IsVisible);
        PaintSteps();
    }

    private void ShowTabs()
    {
        _tabs.Children.Clear();
        foreach ((int index, ComparedPair compared) in _compared.Index())
        {
            ComparedImage image = _images[index + 1];
            StackPanel content = NameOf(image, picks: index == _shown);
            string says = compared.Problem is not null ? "can't be compared" : compared.Result?.Badge ?? "…";
            TextBlock badge = Label(12, compared.Result is null || says == "same" ? Palette.Dim : Palette.DifferenceText);
            badge.Text = says;
            content.Children.Add(badge);
            FlatButton tab = new(content, $"{image.Name}: {says}", rest: null, Palette.ToolbarHover)
            {
                Height = 28,
                Padding = new Thickness(NamePadding, 0),
                Down = index == _shown && _compared.Length > 1,
                Tip = TipOf(image, compared.Problem, compared.SecondSummary)
            };

            tab.Click += (_, _) =>
            {
                if (index == _shown) { PickAsked?.Invoke(this, (false, tab)); }
                else { Turn(index); }
            };

            _tabs.Children.Add(tab);
        }
    }

    // Shows another of the images beside the one compared against, at the same file.
    private void Turn(int index)
    {
        _wanted = (Selected?.First ?? Selected?.Second)?.Path ?? _wanted;
        _shown = index;
        _characters = default;
        PaintCharacters();
        ShowTabs();
        Fill(_wanted);
        _ = ReadCharacters(_compared[index]);
    }

    // An image's icon and name, with the arrow of a drop-down where a click chooses another.
    private static StackPanel NameOf(ComparedImage image, bool picks)
    {
        TextBlock name = Label(13, picks ? Palette.Text : Palette.Dim);
        name.Text = image.Name;
        name.MaxWidth = 300;
        Control icon = image.Path is { } path ? MediumIcon.Create(path) : Codicon.Create("device-desktop");
        StackPanel content = new()
        {
            Orientation = Orientation.Horizontal, Spacing = 8, Children = { icon, name }
        };

        if (picks) { content.Children.Add(Codicon.Create("chevron-down")); }
        return content;
    }

    private static string TipOf(ComparedImage image, string? problem, string summary) =>
        Tip.Escape(problem ?? $"{image.Path ?? image.Name}\n{summary}".TrimEnd());

    // Lists the rows of the tab shown, at the file given or else the first that differs.
    private void Fill(string? path = null)
    {
        if (_compared.ElementAtOrDefault(_shown) is not { } compared) { return; }
        path ??= (Selected?.First ?? Selected?.Second)?.Path;
        _summary.Text = compared.Problem ?? compared.Result?.Summary ?? "Reading…";
        ToolTip.SetTip(_summary, compared.Result?.Note is { } note ? Tip.Escape($"{_summary.Text}. {note}") : Tip.Escape(_summary.Text));
        bool only = _only.IsChecked == true;
        CompareRow[] rows = [.. (compared.Result?.Rows ?? []).Where(row => row.Differs || !only)];
        _list.ItemsSource = rows;
        _empty.Text = compared.Result is null ? "" : compared.Result.IsPartial ? "Nothing that was compared differs." : "Nothing differs.";
        _empty.IsVisible = rows.Length == 0;
        int at = path is null ? -1 : Array.FindIndex(rows, row => (row.First ?? row.Second)?.Path == path);
        if (at < 0) { at = Array.FindIndex(rows, row => row.Differs); }
        if (at < 0 && rows.Length != 0) { at = 0; }
        if (at >= 0) { Select(at); }
        else { _ = ShowContents(); }
    }

    // Reads both files of the row selected, unless another is by then.
    private async Task ShowContents()
    {
        int asked = ++_reads;
        PaintSteps();
        CompareRow? row = Selected;
        bool isFromAfter = _isFromAfter;
        _isFromAfter = false;
        CompareContents? contents = null;
        try
        {
            FilePreviewKind? form = _form;
            (bool countsSpaces, bool findsMoves) = (_settings.CompareSpaces, _settings.CompareMoves);
            if (row is not null)
            {
                contents = await Task.Run(() => CompareContents.Read(row, form, countsSpaces, findsMoves));
            }
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            if (asked == _reads) { Failed?.Invoke(this, exception.Message); }
        }

        if (asked != _reads) { return; }
        _read = asked;
        _contents = contents;
        _title.Text = row is null ? "" : TitleOf(row, contents);
        ToolTip.SetTip(_title, _title.Text is { Length: > 0 } title ? Tip.Escape(title) : null);
        _headings.IsVisible = contents?.Document.IsBytes == true;

        // Sectors are only bytes.
        _forms.IsEnabled = contents?.Auto is not null;
        _forms.Paint(contents?.Auto ?? FilePreviewKind.Bytes, contents?.HasCode == true, _forms.IsEnabled ? _form : null);
        PaintToggles();
        _diff.Show(contents?.Document);
        _diff.GoTo(isFromAfter ? Count - 1 : 0);
        _nothing.Text = contents is null || contents.Document.Rows.Count != 0 ? "" : row?.Tip ?? WhyNothing(contents, row);
        PaintSteps();
    }

    // Why there is nothing to show of a row that says no more.
    private static string WhyNothing(CompareContents contents, CompareRow? row)
    {
        bool isDirectory = row is { First.IsDirectory: true } or { Second.IsDirectory: true };
        if (isDirectory) { return "The files in it are in the list."; }
        bool isUnread = contents.Blocks.Any(block => block.First is null && block.Second is null);
        return isUnread ? "It can't be read." : "There is nothing in it.";
    }

    // What is compared, with how long each is.
    private static string TitleOf(CompareRow row, CompareContents? contents)
    {
        if (row.Name is { } name) { return name; }
        List<string> parts = [];
        parts.Add(row is { First: { } one, Second: { } other } && one.Name != other.Name
            ? $"{one.Name} and {other.Name}"
            : (row.First ?? row.Second)?.Name ?? "");

        if (contents?.Blocks is [var block])
        {
            parts.Add((row.First, row.Second) switch
            {
                (null, _) => $"only on the right  ·  {Length(block.Second)}",
                (_, null) => $"only on the left  ·  {Length(block.First)}",
                _ when block.First?.Length == block.Second?.Length => Length(block.First),
                _ when block.First is { } first && block.Second is { } second => $"{first.Length:N0} and {second.Length:N0} bytes",
                _ => $"{Length(block.First)} and {Length(block.Second)}"
            });

            // What is in the files is not all that can differ, such as their types.
            bool isAlike = row.First is not null && row.Second is not null && block.Differing().Count == 0;
            if (isAlike && row.Differs && row.Tip is { } tip) { parts.Add(tip); }
        }

        if (contents?.IsCut == true) { parts.Add("the start only"); }
        return string.Join("  ·  ", parts);

        static string Length(byte[]? bytes) =>
            bytes is null ? "can't be read" : $"{bytes.Length:N0} {(bytes.Length == 1 ? "byte" : "bytes")}";
    }

    // Finds the characters of the machines that the images are for.
    private async Task ReadCharacters(ComparedPair pair)
    {
        int asked = _asked;
        if (pair is not { First: { } first, Second: { } second }) { return; }
        MachineCharacters? ours = await ImageCharacters.Of(first.Image, _session);
        MachineCharacters? theirs = await ImageCharacters.Of(second.Image, _session);
        if (asked != _asked || _compared.ElementAtOrDefault(_shown) != pair) { return; }
        _characters = (ours, theirs);
        PaintCharacters();
    }

    private void PaintCharacters()
    {
        bool isAscii = !_settings.ExplorerMachineCharacters;
        _diff.ShowCharacters(isAscii ? null : _characters.First, isAscii ? null : _characters.Second);
        _headings.Show(_characters is not (null, null), isAscii);
    }

    private static StackPanel Tools(params ReadOnlySpan<Control> tools)
    {
        StackPanel row = new()
        {
            Orientation = Orientation.Horizontal, Spacing = 2, Height = 28, Margin = new Thickness(Edge, 0)
        };

        foreach (Control tool in tools) { row.Children.Add(tool); }
        return row;
    }

    // A line in the icon has a band of its own colour behind it.
    private static FlatButton BandButton(string icon, string tip, string line)
    {
        FlatButton button = FlatButton.Icon(icon, tip);
        button.Child = null;
        Path band = new Path
        {
            Data = StreamGeometry.Parse(line), StrokeThickness = 2, Width = 16, Height = 16, Stretch = Stretch.None
        }.Themed(Shape.StrokeProperty, Palette.Band);

        button.Child = new Panel { Children = { band, Codicon.Create(icon) } };
        return button;
    }

    private static Border Halves(Control first, Control second)
    {
        Border line = new Border { Width = 1 }.Themed(Border.BackgroundProperty, Palette.Border);
        Grid halves = new()
        {
            ColumnDefinitions = ColumnDefinitions.Parse("*,Auto,*"), Children = { first, line, second }
        };

        Grid.SetColumn(line, 1);
        Grid.SetColumn(second, 2);
        return new Border { Background = Brushes.Transparent, Child = halves };
    }

    private static Grid Headings(string columns, params ReadOnlySpan<string> texts)
    {
        Grid headings = new()
        {
            ColumnDefinitions = ColumnDefinitions.Parse(columns), Height = RowHeight, Margin = new Thickness(Edge, 0)
        };

        for (int column = 0; column < texts.Length; column++) { Add(headings, column, texts[column], Palette.Dim); }
        return headings;
    }

    private static void Add(Grid cells, int column, string text, string colour)
    {
        TextBlock cell = Label(column == 0 ? 13 : 12, colour);
        cell.Text = text;
        cell.HorizontalAlignment = column >= 2 ? HorizontalAlignment.Right : HorizontalAlignment.Left;
        Grid.SetColumn(cell, column);
        cells.Children.Add(cell);
    }

    private static Border Row(CompareRow row)
    {
        Border line = Halves(Side(Columns, row.First, row.Name), Side(OtherColumns, row.Second, row.Name, row.Says));
        AutomationProperties.SetName(line, $"{row.Name ?? (row.First ?? row.Second)?.Path}: {row.Says}");
        if (row.Tip is { } tip) { ToolTip.SetTip(line, Tip.Escape(tip)); }
        if (!row.Differs) { return line; }

        // The selection's own colour shows while it is selected.
        ListBoxItem? item = null;
        line.AttachedToVisualTree += (_, _) =>
        {
            item = line.FindLogicalAncestorOfType<ListBoxItem>();
            item?.PropertyChanged += Paint;
            Tint();
        };

        line.DetachedFromVisualTree += (_, _) => item?.PropertyChanged -= Paint;
        return line;

        void Paint(object? sender, AvaloniaPropertyChangedEventArgs e)
        {
            if (e.Property == ListBoxItem.IsSelectedProperty) { Tint(); }
        }

        void Tint()
        {
            if (item?.IsSelected == true) { line.Background = Brushes.Transparent; }
            else { line.Themed(Border.BackgroundProperty, Palette.Difference); }
        }

        Grid Side(string columns, MediaFile? file, string? name, string? says = null)
        {
            Grid cells = new()
            {
                ColumnDefinitions = ColumnDefinitions.Parse(columns), Margin = new Thickness(Edge, 0)
            };

            string size = file is null || file.IsDirectory ? "" : file.Length?.ToString("N0", CultureInfo.CurrentCulture) ?? "";
            Add(cells, 0, file?.Path ?? name ?? "", Palette.Text);
            Add(cells, 1, file?.Type ?? "", Palette.Dim);
            Add(cells, 2, size, Palette.Dim);
            if (says is not null) { Add(cells, 3, says, row.Differs ? Palette.DifferenceText : Palette.Dim); }
            return cells;
        }
    }

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size, TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center
    }.Themed(TextBlock.ForegroundProperty, colour);
}
