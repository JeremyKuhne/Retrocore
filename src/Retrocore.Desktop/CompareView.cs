// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Documents;
using Avalonia.Controls.Templates;
using Avalonia.Layout;
using Avalonia.LogicalTree;
using Avalonia.Media;
using Avalonia.Styling;
using Avalonia.Threading;
using Retrocore.Media;

namespace Retrocore.Desktop;

/// <summary>
///  Compares an image with others, a tab for each: the files of both beside each other, those that differ marked, and
///  under them the bytes of the one selected.
/// </summary>
internal sealed class CompareView : DockPanel
{
    private const double RowHeight = 24;
    private const double LineHeight = 18;
    private const double Edge = 12;
    private const double NamePadding = 8;
    private const string Columns = "*,44,60,8";
    private const string OtherColumns = "*,44,60,124";

    // What a line has besides its bytes: the address, and the room around the characters.
    private const int LineExtra = 8;

    private readonly FontFamily _font;
    private readonly TextBlock _summary = Label(13, Palette.Text);
    private readonly CheckBox _only = new() { Content = "Only Differences", FontSize = 13, MinHeight = 0, Height = 32 };
    private readonly FlatButton _previous = FlatButton.Text("Previous", primary: false, "The difference before (Shift+F8)");
    private readonly FlatButton _next = FlatButton.Text("Next", primary: false, "The next difference (F8)");
    private readonly Panel _reference = new();
    private readonly WrapPanel _tabs = new();
    private readonly ListBox _list = new()
    {
        Background = Brushes.Transparent, BorderThickness = new Thickness(0), Padding = new Thickness(0)
    };

    private readonly TextBlock _empty = Label(13, Palette.Dim);
    private readonly TextBlock _firstSummary = Label(12, Palette.Dim);
    private readonly TextBlock _secondSummary = Label(12, Palette.Dim);
    private readonly TextBlock _firstBytes = Label(12, Palette.Text);
    private readonly TextBlock _secondBytes = Label(12, Palette.Text);
    private readonly ItemsControl _lines = new();
    private readonly ScrollViewer _bytes = new() { Focusable = true };

    private IReadOnlyList<ComparedImage> _images = [];
    private ComparedPair[] _compared = [];
    private IReadOnlyList<CompareBlock> _blocks = [];
    private int _shown;
    private int _asked;
    private int _length = 16;

    /// <summary>
    ///  Creates it, with nothing to compare.
    /// </summary>
    /// <param name="font">The font of the bytes, whose characters are of one width.</param>
    internal CompareView(FontFamily font)
    {
        _font = font;
        TextBlock comparing = Label(13, Palette.Text);
        comparing.Text = "Comparing";
        comparing.FontWeight = FontWeight.SemiBold;
        FlatButton stop = FlatButton.Text("Stop Comparing", primary: false, "Go back to the image explorer's panes (Escape)");
        stop.Click += (_, _) => Stopped?.Invoke(this, EventArgs.Empty);
        _previous.Click += (_, _) => Step(-1);
        _next.Click += (_, _) => Step(1);
        _only.IsCheckedChanged += (_, _) => Fill();
        StackPanel buttons = new()
        {
            Orientation = Orientation.Horizontal, Spacing = 8, Children = { _only, _previous, _next, stop }
        };

        DockPanel.SetDock(buttons, Dock.Right);
        DockPanel.SetDock(comparing, Dock.Left);
        _summary.Margin = new Thickness(8, 0);
        AddTop(new DockPanel
        {
            Height = 44, Margin = new Thickness(Edge, 0), Children = { buttons, comparing, _summary }
        });

        _reference.HorizontalAlignment = HorizontalAlignment.Left;
        _reference.VerticalAlignment = VerticalAlignment.Top;
        _reference.Margin = _tabs.Margin = new Thickness(Edge - NamePadding, 4);
        AddTop(Halves(_reference, _tabs));
        AddTop(Halves(Headings(Columns, "Name", "Type", "Size"), Headings(OtherColumns, "Name", "Type", "Size", "Against the left")), line: false);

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
        _list.SelectionChanged += (_, _) => ShowBytes();
        _empty.HorizontalAlignment = HorizontalAlignment.Center;
        _firstSummary.Margin = _secondSummary.Margin = new Thickness(Edge, 6);
        Border said = Halves(_firstSummary, _secondSummary);
        DockPanel.SetDock(said, Dock.Bottom);
        DockPanel files = new() { Children = { said, new Panel { Children = { _list, _empty } } } };

        _firstBytes.Margin = _secondBytes.Margin = new Thickness(Edge, 8, Edge, 6);
        Border heading = Halves(_firstBytes, _secondBytes);
        DockPanel.SetDock(heading, Dock.Top);
        _lines.ItemTemplate = new FuncDataTemplate<CompareLine>((line, _) => line is null ? new Panel() : Line(line));
        _lines.ItemsPanel = new FuncTemplate<Panel?>(() => new VirtualizingStackPanel());
        _bytes.Content = _lines;
        AutomationProperties.SetName(_bytes, "Bytes of both");
        _bytes.SizeChanged += (_, _) => FitLines();
        DockPanel bytes = new() { Children = { heading, _bytes } };
        GridSplitter split = new()
        {
            Height = 5, ResizeDirection = GridResizeDirection.Rows, Background = Brushes.Transparent
        };

        Border top = new Border
        {
            BorderThickness = new Thickness(0, 1, 0, 0), Child = bytes
        }.Themed(Border.BorderBrushProperty, Palette.Border);

        Grid parts = new()
        {
            RowDefinitions = RowDefinitions.Parse("*,Auto,*"), Children = { files, split, top }
        };

        Grid.SetRow(split, 1);
        Grid.SetRow(top, 2);
        Children.Add(parts);

        void AddTop(Control part, bool line = true)
        {
            Border border = new Border
            {
                BorderThickness = new Thickness(0, 0, 0, line ? 1 : 0), Child = part
            }.Themed(Border.BorderBrushProperty, Palette.Border);

            DockPanel.SetDock(border, Dock.Top);
            Children.Add(border);
        }
    }

    /// <summary>
    ///  Raised to go back to what was shown before.
    /// </summary>
    internal event EventHandler? Stopped;

    /// <summary>
    ///  Raised to choose another image in place of one: whether it is the one compared against, and its name's
    ///  button.
    /// </summary>
    internal event EventHandler<(bool First, Control At)>? PickAsked;

    /// <summary>
    ///  Raised with why bytes can't be read.
    /// </summary>
    internal event EventHandler<string>? Failed;

    /// <summary>
    ///  Gets the places of the image compared against and of the one shown beside it, or null until both are read.
    /// </summary>
    internal (ImageLocation First, ImageLocation Second)? Places =>
        _compared.ElementAtOrDefault(_shown) is { First: { } first, Second: { } second } ? (first, second) : null;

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
    ///  Gets the row whose bytes show, for the tour, or null.
    /// </summary>
    internal CompareRow? Selected => _list.SelectedItem as CompareRow;

    /// <summary>
    ///  Compares images with the first of them.
    /// </summary>
    /// <param name="images">The images, two or more.</param>
    /// <param name="shown">Which of the others shows, from 0.</param>
    /// <returns>When all are compared.</returns>
    internal async Task Show(IReadOnlyList<ComparedImage> images, int shown = 0)
    {
        int asked = ++_asked;
        string? path = (Selected?.First ?? Selected?.Second)?.Path;
        _images = images;
        _shown = shown;
        ComparedPair[] compared = _compared = [.. images.Skip(1).Select(_ => new ComparedPair())];
        FlatButton against = new(NameOf(images[0], picks: true), "Choose Another Image", rest: null, Palette.ToolbarHover)
        {
            Height = 28, Padding = new Thickness(NamePadding, 0), Tip = TipOf(images[0], problem: null)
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
            ShowTabs();
            if (index == _shown) { Fill(path); }
        }

        static (ImageLocation Place, string Summary) Read(ComparedImage image, int? volume)
        {
            ImageLocation place = image.Read(volume);
            string summary = place.List(CancellationToken.None).Summary;
            return (place, place.Number is { } number ? $"{summary} · {place.Image.ReadingOf(number).Format}" : summary);
        }
    }

    /// <summary>
    ///  Forgets the images, as it is hidden.
    /// </summary>
    internal void Clear()
    {
        _asked++;
        _images = [];
        _compared = [];
        _shown = 0;
        _blocks = [];
        _list.ItemsSource = null;
        _lines.ItemsSource = null;
        _tabs.Children.Clear();
        _reference.Children.Clear();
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
        return Show(images, _shown);
    }

    /// <summary>
    ///  Selects the next row that differs, or the one before.
    /// </summary>
    /// <param name="by">1 or -1.</param>
    internal void Step(int by)
    {
        IReadOnlyList<CompareRow> rows = Rows;
        for (int index = _list.SelectedIndex + by; index >= 0 && index < rows.Count; index += by)
        {
            if (!rows[index].Differs) { continue; }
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
        _previous.Blocked = rows.Take(Math.Max(0, _list.SelectedIndex)).Any(row => row.Differs) ? null : "Nothing differs before this";
        _next.Blocked = rows.Skip(_list.SelectedIndex + 1).Any(row => row.Differs) ? null : "Nothing differs after this";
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
                Tip = TipOf(image, compared.Problem)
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
        string? path = (Selected?.First ?? Selected?.Second)?.Path;
        _shown = index;
        ShowTabs();
        Fill(path);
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

    private static string TipOf(ComparedImage image, string? problem) => Tip.Escape(problem ?? image.Path ?? image.Name);

    // Lists the rows of the tab shown, at the file given or else the first that differs.
    private void Fill(string? path = null)
    {
        if (_compared.ElementAtOrDefault(_shown) is not { } compared) { return; }
        path ??= (Selected?.First ?? Selected?.Second)?.Path;
        _firstSummary.Text = compared.FirstSummary;
        _secondSummary.Text = compared.SecondSummary;
        _summary.Text = compared.Problem ?? compared.Result?.Summary ?? "Reading…";
        ToolTip.SetTip(_summary, compared.Result?.Note is { } note ? Tip.Escape($"{_summary.Text}. {note}") : _summary.Text);
        bool only = _only.IsChecked == true;
        CompareRow[] rows = [.. (compared.Result?.Rows ?? []).Where(row => row.Differs || !only)];
        _list.ItemsSource = rows;
        _empty.Text = compared.Result is null ? "" : compared.Result.IsPartial ? "Nothing that was compared differs." : "Nothing differs.";
        _empty.IsVisible = rows.Length == 0;
        int at = path is null ? -1 : Array.FindIndex(rows, row => (row.First ?? row.Second)?.Path == path);
        if (at < 0) { at = Array.FindIndex(rows, row => row.Differs); }
        if (at < 0 && rows.Length != 0) { at = 0; }
        if (at >= 0) { Select(at); }
        else
        {
            PaintSteps();
            ShowBytes();
        }
    }

    // Reads the bytes of the row selected, unless another is by then.
    private async void ShowBytes()
    {
        PaintSteps();
        CompareRow? row = Selected;
        IReadOnlyList<CompareBlock> blocks = [];
        try
        {
            if (row is not null) { blocks = await Task.Run(row.Read); }
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            Failed?.Invoke(this, exception.Message);
        }

        if (row != Selected) { return; }
        _blocks = blocks;
        (_firstBytes.Text, _secondBytes.Text) = HeadingsOf(row, blocks);
        LayLines();
    }

    private static (string First, string Second) HeadingsOf(CompareRow? row, IReadOnlyList<CompareBlock> blocks)
    {
        if (row is null) { return ("", ""); }
        if (row.Name is { } name) { return (name, row.Tip ?? name); }
        if (blocks is not [var block]) { return (row.First?.Name ?? "", row.Second?.Name ?? ""); }
        (int count, int first) = block.Differing();
        string differ = count == 0 || row.First is null || row.Second is null || block.First is null || block.Second is null
            ? ""
            : string.Create(CultureInfo.CurrentCulture, $", {count:N0} {(count == 1 ? "differs" : "differ")} from ${first:X4}");

        // What is in the file is not all that can differ, such as its type.
        if (count == 0 && row.Tip is { } tip) { differ = $". {tip}"; }
        return (Of(row.First, block.First), $"{Of(row.Second, block.Second)}{(row.Second is null ? "" : differ)}");

        static string Of(MediaFile? file, byte[]? bytes) => file is null
            ? "Not on this image"
            : bytes is null ? $"{file.Name} · can't be read" : $"{file.Name} · {bytes.Length:N0} {(bytes.Length == 1 ? "byte" : "bytes")}";
    }

    // Shows as many bytes to a line as there is room for on both sides.
    private void FitLines()
    {
        double character = new FormattedText("0", CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new Typeface(_font), 13, foreground: null).Width;
        double room = (_bytes.Bounds.Width - 1) / 2 - 2 * Edge;
        int[] lengths = [16, 8];
        int length = lengths.FirstOrDefault(each => (each * 4 + LineExtra) * character <= room, 4);
        if (length == _length) { return; }
        _length = length;
        LayLines();
    }

    private void LayLines()
    {
        (List<CompareLine> lines, int first) = CompareLine.Of(_blocks, _length);
        _lines.ItemsSource = lines;

        // The first difference shows with the lines before it. The lines have to be laid out before they can scroll.
        double to = Math.Max(0, first - 3) * LineHeight;
        Dispatcher.UIThread.Post(() => _bytes.Offset = new Vector(0, to), DispatcherPriority.Loaded);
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

    private Border Line(CompareLine line)
    {
        if (line.Start < 0)
        {
            return Halves(Heading(), Heading());

            TextBlock Heading()
            {
                TextBlock text = Fixed();
                text.Text = line.Block.Heading;
                return text;
            }
        }

        return Halves(Bytes(line.Block.First, line.Block.Second), Bytes(line.Block.Second, line.Block.First));

        TextBlock Bytes(byte[]? own, byte[]? other)
        {
            TextBlock text = Fixed();
            InlineCollection parts = text.Inlines ??= [];
            Run address = new(string.Create(CultureInfo.InvariantCulture, $"{line.Start:X4}  "));
            address.Bind(TextElement.ForegroundProperty, text.GetResourceObservable(Palette.Dim));
            parts.Add(address);
            for (int at = 0; at < line.Length; at++)
            {
                Mark(own is null || line.Start + at >= own.Length ? "  " : own[line.Start + at].ToString("X2", CultureInfo.InvariantCulture), at);
                parts.Add(new Run(at == line.Length - 1 ? "  " : " "));
            }

            for (int at = 0; at < line.Length; at++)
            {
                int character = own is null || line.Start + at >= own.Length ? ' ' : own[line.Start + at] & 0x7F;
                Mark((character is >= 0x20 and < 0x7F ? (char)character : '.').ToString(), at);
            }

            return text;

            void Mark(string shown, int at)
            {
                Run run = new(shown);
                int index = line.Start + at;
                byte? mine = own is not null && index < own.Length ? own[index] : null;
                byte? others = other is not null && index < other.Length ? other[index] : null;
                if (mine is not null && mine != others)
                {
                    run.Bind(TextElement.BackgroundProperty, text.GetResourceObservable(Palette.DifferenceByte));
                }

                parts.Add(run);
            }
        }

        TextBlock Fixed()
        {
            TextBlock text = Label(13, Palette.Text);
            text.FontFamily = _font;
            text.Height = LineHeight;
            text.TextTrimming = TextTrimming.None;
            text.Margin = new Thickness(Edge, 0);
            return text;
        }
    }

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size, TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center
    }.Themed(TextBlock.ForegroundProperty, colour);
}
