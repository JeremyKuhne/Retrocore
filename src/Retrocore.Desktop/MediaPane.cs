// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Hosting;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Documents;
using Avalonia.Controls.Primitives;
using Avalonia.Controls.Selection;
using Avalonia.Controls.Templates;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Styling;
using Avalonia.Threading;
using Avalonia.VisualTree;

namespace Retrocore.Desktop;

/// <summary>
///  A pane of a media window: its tabs, the path and filter over the list, the list, and what the place is under it.
/// </summary>
internal sealed class MediaPane : Border
{
    private const double RowHeight = 22;
    // The class of the grids laid out in these columns.
    private const string ColumnsClass = "mediaColumns";

    private string _columns = ColumnsFor(double.PositiveInfinity);

    /// <summary>
    ///  What a drag between the panes carries: the pane it came from.
    /// </summary>
    internal static readonly DataFormat<MediaPane> Dragged = DataFormat.CreateInProcessFormat<MediaPane>("retrocore.media.pane");

    private static readonly (MediaSort Sort, string Title)[] s_columns =
    [
        (MediaSort.Name, "Name"), (MediaSort.Type, "Type"), (MediaSort.Size, "Size"), (MediaSort.Detail, "Address")
    ];

    private readonly List<MediaTab> _tabs = [];
    private readonly StackPanel _strip = new() { Orientation = Orientation.Horizontal };
    private readonly FlatButton _back = FlatButton.Icon("arrow-left", "Back (Alt+Left)");
    private readonly FlatButton _forward = FlatButton.Icon("arrow-right", "Forward (Alt+Right)");
    private readonly FlatButton _up = FlatButton.Icon("arrow-up", "Up (Backspace)");
    private readonly FlatButton _again = FlatButton.Icon("refresh", "Read Again (Ctrl+R)");
    private readonly TextBlock[] _headings = [.. s_columns.Select(_ => Label(12, Palette.Dim))];
    private readonly TextBlock _path = Label(12, Palette.Text);
    private readonly TextBlock _summary = Label(12, Palette.Dim);
    private readonly TextBlock _empty = Label(13, Palette.Dim);

    // Shown in place of the rows while they are read, unless that takes only a moment.
    private readonly TextBlock _readingText = Label(13, Palette.Dim);
    private readonly StackPanel _readingPart = new()
    {
        Spacing = 12,
        Margin = new Thickness(20, 40),
        HorizontalAlignment = HorizontalAlignment.Center,
        VerticalAlignment = VerticalAlignment.Top,
        IsVisible = false
    };

    private readonly DispatcherTimer _readingTimer = new() { Interval = TimeSpan.FromMilliseconds(150) };
    private readonly TextBox _filter = new()
    {
        PlaceholderText = "Filter",
        FontSize = 12,
        Width = 130,
        MinHeight = 22,
        Height = 22,
        Padding = new Thickness(6, 1),
        CornerRadius = new CornerRadius(2),
        VerticalContentAlignment = VerticalAlignment.Center,
    };

    private readonly ListBox _list = new()
    {
        SelectionMode = SelectionMode.Multiple,
        Background = Brushes.Transparent,
        BorderThickness = new Thickness(0),
        Padding = new Thickness(0),
    };

    // What a library or a title is, over its list.
    private readonly StackPanel _header = new()
    {
        Margin = new Thickness(12, 8, 12, 12), Spacing = 6, IsVisible = false
    };

    // Holds both, as they can be higher than there is room for.
    private readonly ScrollViewer _about = new();

    // The title's box or a screen of it, beside what it is.
    private readonly Border _picture = new()
    {
        Margin = new Thickness(12, 12, 0, 12), VerticalAlignment = VerticalAlignment.Top, IsVisible = false
    };

    // The largest that the picture is, as a box or a screen is wider or higher.
    private const int PictureWidth = 120;
    private const int PictureHeight = 130;

    // How much of the pane what the place is can take, so that the list under it stays in sight.
    private const double MostOfPane = 0.6;

    // Which titles a list of them shows, under what the place is.
    private readonly WrapPanel _titles = new()
    {
        Margin = new Thickness(12, 0, 12, 10), ItemSpacing = 8, LineSpacing = 6, IsVisible = false
    };

    private readonly ComboBox _platform = Options.Choice([], -1);
    private readonly ComboBox _kind = Options.Choice([], -1);
    private readonly CheckBox _canStart = new() { Content = "Can Start", FontSize = 12, MinHeight = 0, Height = 26 };

    // Whether the titles show as a list or by their pictures.
    private readonly StackPanel _looks = new()
    {
        Orientation = Orientation.Horizontal,
        VerticalAlignment = VerticalAlignment.Top,
        Margin = new Thickness(0, 0, 10, 8),
        IsVisible = false
    };

    private readonly Style _rowStyle = new(x => x.OfType<ListBoxItem>())
    {
        Setters =
        {
            new Setter(PaddingProperty, new Thickness(10, 0)),
            new Setter(MinHeightProperty, 0.0),
            new Setter(HeightProperty, RowHeight),
        }
    };

    private readonly Style _cardStyle = new(x => x.OfType<ListBoxItem>())
    {
        Setters =
        {
            new Setter(PaddingProperty, new Thickness(0)),
            new Setter(MarginProperty, new Thickness(3)),
            new Setter(CornerRadiusProperty, new CornerRadius(5)),
        }
    };

    private readonly Grid _columnHeadings;
    private bool _isCovers;

    // While the choices are set to the tab's.
    private bool _choosing;

    private CancellationTokenSource? _reading;

    // What the header is of.
    private string? _aboutTitle;

    // The picture asked for last, as one can be read after another place shows.
    private TitleExtra? _pictureOf;

    // How many of a title's machines its page names, so that its releases stay in sight.
    private const int MostMachines = 4;

    // Whether Find looks inside files.
    private FindOption? _where;

    // The tabs, and what is at their end.
    private readonly DockPanel _top = new() { Height = 30 };
    private readonly StackPanel _buttons;
    private readonly DockPanel _bar = new() { Height = 28, Margin = new Thickness(6, 0) };
    private readonly Border _under;
    private readonly DockPanel _parts;

    // Over the find box of the media library, which drive its titles are listed for.
    private readonly TextBlock _fitName = Label(13, Palette.Text);
    private readonly Border _fitStrip = new()
    {
        Margin = new Thickness(10, 10, 10, 0),
        Padding = new Thickness(10, 6, 6, 6),
        CornerRadius = new CornerRadius(6),
        BorderThickness = new Thickness(1),
        IsVisible = false
    };

    // Over the images in no title, what sorts them into titles.
    private readonly FlatButton _sort = FlatButton.Text("Sort into Titles…", primary: false, "Sort the images shown here into titles, to look at before they are added");
    private readonly Border _sortStrip = new()
    {
        Margin = new Thickness(10, 10, 10, 0),
        Padding = new Thickness(10, 6, 6, 6),
        CornerRadius = new CornerRadius(6),
        BorderThickness = new Thickness(1),
        IsVisible = false
    };

    // Whether the pane is the media library's, which has no tabs.
    private bool _isLibrary;

    // Whether the pane is one of the image explorer's.
    private bool _onlyImages;

    // While rows are put in the list, which drops the selection to make it again.
    private bool _filling;
    private int _asked;
    private int _shown;
    private PointerPressedEventArgs? _pressed;
    private Point _pressedAt;

    // The row of several selected that was pressed, which is selected alone if no drag follows.
    private MediaItem? _alone;

    /// <summary>
    ///  Creates a pane with no tabs.
    /// </summary>
    /// <param name="name">Its name, for a screen reader.</param>
    internal MediaPane(string name)
    {
        AutomationProperties.SetName(_list, name);
        AutomationProperties.SetName(_filter, $"Filter {name}");
        this.Themed(BorderBrushProperty, Palette.Border);

        ScrollViewer strip = new()
        {
            Content = _strip,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Hidden,
            VerticalScrollBarVisibility = ScrollBarVisibility.Disabled
        };

        _back.Click += (_, _) => Back();
        _forward.Click += (_, _) => Forward();
        _up.Click += (_, _) => Up();
        _again.Click += (_, _) => _ = ReadAgain();
        _path.TextTrimming = TextTrimming.PrefixCharacterEllipsis;
        _path.Margin = new Thickness(6, 0);
        _filter.TextChanged += (_, _) =>
        {
            if (Tab is not { } tab || tab.Filter == (_filter.Text ?? ""))
            {
                return;
            }

            tab.Filter = _filter.Text ?? "";
            Fill();
        };

        _filter.KeyDown += OnFilterKey;

        // The three fit a row of a pane that shares the window with another.
        _platform.Width = 140;
        _kind.Width = 110;
        AutomationProperties.SetName(_platform, "Platform");
        AutomationProperties.SetName(_kind, "Kind");
        ToolTip.SetTip(_canStart, "Only titles that start on a machine whose ROMs you have");
        _titles.Children.AddRange([_platform, _kind, _canStart]);
        _platform.SelectionChanged += (_, _) => ChooseTitles();
        _kind.SelectionChanged += (_, _) => ChooseTitles();
        _canStart.IsCheckedChanged += (_, _) => ChooseTitles();
        _buttons = new()
        {
            Orientation = Orientation.Horizontal, Children = { _back, _forward, _up, _again }
        };

        DockPanel.SetDock(_buttons, Dock.Left);
        DockPanel.SetDock(_filter, Dock.Right);
        _bar.Children.AddRange([_buttons, _filter, _path]);

        // So an empty list, or one being read, keeps the keyboard.
        _list.Focusable = true;
        _list.ItemTemplate = new FuncDataTemplate<MediaItem>((item, _) => item is null ? new Panel() : Row(item));
        _list.Styles.Add(_rowStyle);

        Palette.Alias(
            _list,
            ("SystemControlHighlightListLowBrush", Palette.ListHover),
            ("SystemControlHighlightListMediumBrush", Palette.ListHover),
            ("SystemControlHighlightListAccentLowBrush", Palette.ListSelection),
            ("SystemControlHighlightListAccentMediumBrush", Palette.ListSelection),
            ("SystemControlHighlightListAccentHighBrush", Palette.ListSelection));

        _list.SelectionChanged += (_, _) =>
        {
            if (_filling) { return; }
            Tab?.Selected = Selected;
            SelectionChanged?.Invoke(this, EventArgs.Empty);
            Picked?.Invoke(this, EventArgs.Empty);
        };

        _list.DoubleTapped += (_, e) =>
        {
            if (e.Source is Control { DataContext: MediaItem item }) { OpenRow(item); }
        };

        _list.AddHandler(KeyDownEvent, OnListKey, RoutingStrategies.Tunnel);
        _list.AddHandler(ContextRequestedEvent, OnMenu, RoutingStrategies.Tunnel);
        _list.AddHandler(PointerPressedEvent, OnPressed, RoutingStrategies.Tunnel);
        _list.AddHandler(PointerMovedEvent, OnMoved, RoutingStrategies.Tunnel);
        _list.AddHandler(PointerReleasedEvent, OnReleased, RoutingStrategies.Tunnel, handledEventsToo: true);
        _empty.HorizontalAlignment = HorizontalAlignment.Center;
        _empty.Margin = new Thickness(20, 40);
        _empty.TextWrapping = TextWrapping.Wrap;
        _empty.VerticalAlignment = VerticalAlignment.Top;

        _readingText.HorizontalAlignment = HorizontalAlignment.Center;
        _readingPart.Children.Add(new ProgressBar { Width = 280, Height = 4, MinHeight = 4, IsIndeterminate = true });
        _readingPart.Children.Add(_readingText);
        _readingTimer.Tick += (_, _) => ShowReading();
        DetachedFromVisualTree += (_, _) => _readingTimer.Stop();

        _under = new() { Height = 24, Padding = new Thickness(10, 0), Child = _summary };
        Grid headings = _columnHeadings = Headings();
        _top.Children.Add(strip);
        DockPanel.SetDock(_top, Dock.Top);
        DockPanel.SetDock(_bar, Dock.Top);
        DockPanel.SetDock(_picture, Dock.Left);
        _about.Content = new DockPanel { Children = { _picture, _header } };
        DockPanel.SetDock(_about, Dock.Top);
        DockPanel.SetDock(_titles, Dock.Top);
        DockPanel.SetDock(headings, Dock.Top);
        DockPanel.SetDock(_under, Dock.Bottom);
        Panel body = new() { Children = { _list, _empty, _readingPart } };
        Child = _parts = new DockPanel
        {
            Children = { _top, _bar, _about, _titles, headings, _under, body }
        };

        this.Themed(BackgroundProperty, Palette.Editor);
        Active = false;
        SizeChanged += (_, e) =>
        {
            FitColumns(e.NewSize.Width);
            _about.MaxHeight = e.NewSize.Height * MostOfPane;
            Info?.Most = e.NewSize.Height * MostOfPane;
        };

        GotFocus += (_, _) => Focused?.Invoke(this, EventArgs.Empty);
        PointerPressed += (_, _) => Focused?.Invoke(this, EventArgs.Empty);
    }

    /// <summary>
    ///  Raised when the keyboard or a click comes to the pane.
    /// </summary>
    internal event EventHandler? Focused;

    /// <summary>
    ///  Raised when other rows are selected, or the tab shows another place.
    /// </summary>
    internal event EventHandler? SelectionChanged;

    /// <summary>
    ///  Raised when the user picks a row, also the one selected already, and not when a place's first row is selected as
    ///  it opens.
    /// </summary>
    internal event EventHandler? Picked;

    /// <summary>
    ///  Gets or sets what shows a place somewhere else than here, and gives whether it did.
    /// </summary>
    internal Func<MediaLocation, bool>? Elsewhere { get; set; }

    /// <summary>
    ///  Raised with what went wrong when a place does not open.
    /// </summary>
    internal event EventHandler<string>? Failed;

    /// <summary>
    ///  Raised when an image is opened, with its path.
    /// </summary>
    internal event EventHandler<string>? ImageOpened;

    /// <summary>
    ///  Raised when a title or release is to be started, with which of its starts by name, or null for its first.
    /// </summary>
    internal event EventHandler<(TitleEntry Entry, string? Start)>? StartAsked;

    /// <summary>
    ///  Raised when a machine started from a title before is to be gone back to.
    /// </summary>
    internal event EventHandler<(TitleEntry Title, StartedMachine Machine)>? ContinueAsked;

    /// <summary>
    ///  Raised with a release whose images are to be checked out.
    /// </summary>
    internal event EventHandler<TitleEntry>? CheckOutAsked;

    /// <summary>
    ///  Raised with a release to insert in the machine shown.
    /// </summary>
    internal event EventHandler<TitleEntry>? InsertAsked;

    /// <summary>
    ///  Raised to insert a title in the drive that the titles are listed for.
    /// </summary>
    internal event EventHandler<(DriveFit Fit, TitleEntry Title)>? InsertForAsked;

    /// <summary>
    ///  Raised with a library's folder to show.
    /// </summary>
    internal event EventHandler<string>? FolderAsked;

    /// <summary>
    ///  Raised to open a cheat sheet or a manual that goes with a title, or its pictures.
    /// </summary>
    internal event EventHandler<IReadOnlyList<TitleExtra>>? ExtrasAsked;

    /// <summary>
    ///  Raised to add cheat sheets, manuals and pictures to a title.
    /// </summary>
    internal event EventHandler<TitleEntry>? AttachAsked;

    /// <summary>
    ///  Raised with a library's folder when images are to be added to it.
    /// </summary>
    internal event EventHandler<string>? AddImagesAsked;

    /// <summary>
    ///  Raised with a library whose missing images are to be found.
    /// </summary>
    internal event EventHandler<MediaLibrary>? FindMissingAsked;

    /// <summary>
    ///  Raised with a library that is a .zip file, to use a newer one in its place.
    /// </summary>
    internal event EventHandler<MediaLibrary>? ReplaceAsked;

    /// <summary>
    ///  Raised with a library to make a pack of.
    /// </summary>
    internal event EventHandler<MediaLibrary>? MakePackAsked;

    /// <summary>
    ///  Raised with a library that is a .zip file, to extract it to a folder.
    /// </summary>
    internal event EventHandler<MediaLibrary>? ExtractAsked;

    /// <summary>
    ///  Raised with the title whose details are to be edited.
    /// </summary>
    internal event EventHandler<LibraryEntry>? EditAsked;

    /// <summary>
    ///  Raised when a file is opened, which the preview shows.
    /// </summary>
    internal event EventHandler? Viewed;

    /// <summary>
    ///  Gets or sets whether this is the pane commands act on, which its tabs show: the other pane's are dim.
    /// </summary>
    internal bool Active
    {
        get;
        set
        {
            field = value;
            _strip.Opacity = value ? 1 : 0.5;
            if (value || !_onlyImages) { return; }

            // Files are selected in one image at a time. The tab keeps which, for when the keyboard comes back.
            _filling = true;
            _list.Selection.Clear();
            _filling = false;
        }
    }

    /// <summary>
    ///  Makes it a pane of the image explorer, which shows images alone and has its own buttons for each.
    /// </summary>
    /// <param name="tools">The buttons.</param>
    internal void UseFor(ImageTools tools)
    {
        _onlyImages = true;
        _back.IsVisible = _forward.IsVisible = _again.IsVisible = false;
        _buttons.Children.Add(tools);
        _filter.PlaceholderText = "Find";
        _filter.Width = 150;

        // Beside the tabs, as the buttons can take the whole row under them.
        (_filter.Parent as Panel)?.Children.Remove(_filter);
        AddCorner(_filter);
        _where = new FindOption(_filter);
        _where.Changed += (_, _) => Seek();
    }

    /// <summary>
    ///  Makes it the media library's list, which has one box to find titles in over it, and no tabs. What is selected
    ///  has its details and buttons beside the list, not over it.
    /// </summary>
    /// <param name="search">What is at the end of the line under the list.</param>
    internal void UseForLibrary(Control search)
    {
        _isLibrary = true;
        _top.IsVisible = false;
        _bar.Children.Remove(_filter);
        _parts.Children.Remove(_bar);
        _parts.Children.Remove(_titles);
        _filter.Width = double.NaN;
        _filter.Height = 28;
        _filter.FontSize = 13;
        _filter.PlaceholderText = "Find titles";
        _filter.Margin = new Thickness(10, 10, 10, 8);
        _titles.Margin = new Thickness(10, 0, 10, 8);

        FlatButton every = FlatButton.Text("Show All", primary: false, "Show every title, whatever drive it fits");
        every.Click += (_, _) => EveryAsked?.Invoke(this, EventArgs.Empty);
        TextBlock only = Label(12, Palette.Dim);
        only.Text = "Only titles with a disk or tape that fits";
        DockPanel.SetDock(every, Dock.Right);
        _fitStrip.Child = new DockPanel
        {
            Children = { every, new StackPanel { Spacing = 1, Children = { _fitName, only } } }
        };

        _fitStrip.Themed(BackgroundProperty, Palette.SideBar).Themed(BorderBrushProperty, Palette.Border);

        TextBlock group = Label(13, Palette.Text);
        group.Text = "Group these into titles";
        TextBlock check = Label(12, Palette.Dim);
        check.Text = "You check the groups before anything changes";
        _sort.Click += (_, _) => SortAsked?.Invoke(this, EventArgs.Empty);
        _sort.VerticalAlignment = VerticalAlignment.Center;
        DockPanel.SetDock(_sort, Dock.Right);
        _sortStrip.Child = new DockPanel
        {
            Children = { _sort, new StackPanel { Spacing = 1, Children = { group, check } } }
        };

        _sortStrip.Themed(BackgroundProperty, Palette.SideBar).Themed(BorderBrushProperty, Palette.Border);

        // Which titles show is at the left, and how at the right.
        _looks.Children.AddRange([Look("List", covers: false), Look("Covers", covers: true)]);
        DockPanel.SetDock(_looks, Dock.Right);
        DockPanel choices = new() { Children = { _looks, _titles } };
        Control[] over = [_fitStrip, _sortStrip, _filter, choices, _bar];
        foreach (Control part in over) { DockPanel.SetDock(part, Dock.Top); }
        _parts.Children.InsertRange(0, over);

        DockPanel.SetDock(search, Dock.Right);
        _under.Child = null;
        _under.Child = new DockPanel { Children = { search, _summary } };
        _under.Height = 28;
        _list.GotFocus += (_, _) => PaintSelection();
        _list.LostFocus += (_, _) => PaintSelection();
        PaintSelection();
    }

    /// <summary>
    ///  Gets or sets whether the media library's titles show by their pictures, and not as a list.
    /// </summary>
    internal bool Covers
    {
        get;
        set
        {
            field = value;
            PaintLooks();
            if (Tab is not null) { Fill(); }
        }
    }

    /// <summary>
    ///  Raised when the user chooses the list or the covers.
    /// </summary>
    internal event EventHandler? CoversChanged;

    // One of the two buttons side by side, of which the one chosen is in the accent colour.
    private FlatButton Look(string text, bool covers)
    {
        TextBlock label = Label(12, Palette.Text);
        label.Text = text;
        FlatButton look = new(label, covers ? "Show Titles by Their Pictures" : "Show Titles as a List", Palette.SecondaryButton, Palette.SecondaryButtonHover)
        {
            Height = 26,
            Padding = new Thickness(11, 0),
            CornerRadius = covers ? new CornerRadius(0, 2, 2, 0) : new CornerRadius(2, 0, 0, 2)
        };

        look.Click += (_, _) =>
        {
            if (Covers == covers) { return; }
            Covers = covers;
            CoversChanged?.Invoke(this, EventArgs.Empty);
        };

        return look;
    }

    private void PaintLooks()
    {
        for (int index = 0; index < _looks.Children.Count; index++)
        {
            if (_looks.Children[index] is not FlatButton { Child: TextBlock label } look) { continue; }
            bool chosen = index == (Covers ? 1 : 0);
            look.SetColours(chosen ? Palette.Button : Palette.SecondaryButton, chosen ? Palette.ButtonHover : Palette.SecondaryButtonHover);
            label.Themed(TextBlock.ForegroundProperty, chosen ? Palette.ButtonText : Palette.SecondaryButtonText);
        }
    }

    // Only the list that has the keyboard shows its selection in the accent colour, so that one is in use at a time.
    private void PaintSelection()
    {
        string selected = _list.IsKeyboardFocusWithin ? Palette.ListSelection : Palette.ListInactiveSelection;
        if (_painted == selected) { return; }
        _painted = selected;
        Palette.Alias(
            _list,
            ("SystemControlHighlightListLowBrush", Palette.ListHover),
            ("SystemControlHighlightListMediumBrush", Palette.ListHover),
            ("SystemControlHighlightListAccentLowBrush", selected),
            ("SystemControlHighlightListAccentMediumBrush", selected),
            ("SystemControlHighlightListAccentHighBrush", selected));
    }

    private string? _painted;

    /// <summary>
    ///  Raised to show every title in place of those for a drive.
    /// </summary>
    internal event EventHandler? EveryAsked;

    /// <summary>
    ///  Raised to sort the images shown, which are in no title, into titles.
    /// </summary>
    internal event EventHandler? SortAsked;

    /// <summary>
    ///  Gets the images in no title that show, and whether some are left out by what the list is filtered by.
    /// </summary>
    internal (IReadOnlyList<UntitledImage> Images, bool AreSome) UntitledShown =>
        Tab is not { Listing: { } listing } tab
            ? ([], false)
            : ([.. tab.Rows.Select(row => row.Untitled).OfType<UntitledImage>()], tab.Rows.Count != listing.Items.Count);

    /// <summary>
    ///  Gets or sets what opening a title or release does, in place of listing what is in it, or null.
    /// </summary>
    internal Action? Primary { get; set; }

    /// <summary>
    ///  Gets or sets what names the drive that titles are listed for, with its machine.
    /// </summary>
    internal Func<DriveFit, string> NameOf { get; set; } = fit => fit.Name;

    /// <summary>
    ///  Gets what is known of the image shown, in the image explorer, or null.
    /// </summary>
    internal ImageInfo? Info { get; private set; }

    /// <summary>
    ///  Puts what is known of the image under its files, in place of the line there, which is then its header.
    /// </summary>
    /// <returns>What shows it.</returns>
    internal ImageInfo UseInfo()
    {
        _under.Child = null;
        _under.IsVisible = false;
        ImageInfo info = Info = new(_summary);
        DockPanel.SetDock(info, Dock.Bottom);
        _parts.Children.Insert(_parts.Children.IndexOf(_under), info);
        return info;
    }

    /// <summary>
    ///  Puts a button at the end of the tabs.
    /// </summary>
    /// <param name="button">The button.</param>
    internal void AddCorner(Control button)
    {
        button.Margin = new Thickness(4, 0);
        DockPanel.SetDock(button, Dock.Right);
        _top.Children.Insert(0, button);
    }

    /// <summary>
    ///  Raised with what to find in the whole image shown, and where to look for it.
    /// </summary>
    internal event EventHandler<(string Text, FindWhere Where)>? FindAsked;

    // Finds in the whole image what a filter of the names listed does not: in files, and in directories.
    private bool Seek()
    {
        if (!CanSeek || _filter.Text?.Trim() is not { Length: > 0 } text) { return false; }
        FindAsked?.Invoke(this, (text, Where));
        return true;
    }

    private FindWhere Where => _where?.Where ?? FindWhere.Names;

    private bool IsInSectors => Where is FindWhere.SectorText or FindWhere.SectorBytes;

    // Whether there is more to find than the rows' names. A volume with no directories lists every name on it already,
    // but a search of it lists only some.
    private bool CanSeek => _onlyImages && Location switch
    {
        ImageLocation on => IsInSectors || on.Image.Volumes.Count != 0 && (Where == FindWhere.Files || on.Volume?.HasDirectories != false),
        SearchLocation found => found.Within is not null,
        _ => false
    };

    // Why no row is left of a pane of images, or what finds more.
    private string NotFound => !CanSeek
        ? "Nothing has that in its name."
        : Where switch
        {
            FindWhere.Files => "Nothing has that in its name. Press Enter to look inside the files.",
            FindWhere.SectorText or FindWhere.SectorBytes => "Press Enter to look in all sectors.",
            _ => "Nothing here has that in its name. Press Enter to look through the whole image."
        };

    // The place that Up goes to. The image explorer has no folders.
    private (MediaLocation Location, string Name)? Above =>
        Location?.Parent is { } parent && !(_onlyImages && parent.Location is LocalLocation) ? parent : null;

    /// <summary>
    ///  Gets the tab shown, or null when there are none.
    /// </summary>
    internal MediaTab? Tab => _shown < _tabs.Count ? _tabs[_shown] : null;

    /// <summary>
    ///  Gets the place shown, or null.
    /// </summary>
    internal MediaLocation? Location => Tab?.Location;

    /// <summary>
    ///  Gets the rows selected, in the list's order.
    /// </summary>
    internal IReadOnlyList<MediaItem> Selected =>
        [.. _list.Selection.SelectedItems.OfType<MediaItem>()];

    /// <summary>
    ///  Gets the rows shown, for the tour.
    /// </summary>
    internal IEnumerable<MediaItem> Rows => _list.Items.OfType<MediaItem>();

    /// <summary>
    ///  Gets the last reading of a place, for the tour to wait for.
    /// </summary>
    internal Task Settled { get; private set; } = Task.CompletedTask;

    /// <summary>
    ///  Gets the rows' context menu as it last opened, for the tour.
    /// </summary>
    internal ContextMenu? RowMenu { get; private set; }

    /// <summary>
    ///  Gets what the rows' context menu does, asked each time it opens.
    /// </summary>
    internal Func<IReadOnlyList<IReadOnlyList<TreeAction>>>? Menu { get; set; }

    /// <summary>
    ///  Gets what the menu of the whole image does, which opens where no row is, or null when the rows' does that too.
    /// </summary>
    internal Func<IReadOnlyList<IReadOnlyList<TreeAction>>>? ImageMenu { get; set; }

    /// <summary>
    ///  Opens a place in a new tab, or in the tab that has it, which then shows it as it is now.
    /// </summary>
    /// <param name="location">The place.</param>
    /// <param name="show">Whether to show the tab.</param>
    internal void OpenTab(MediaLocation location, bool show = true)
    {
        int at = _tabs.FindIndex(tab => tab.Location.Key == location.Key);
        if (_isLibrary && at < 0 && Tab is not null)
        {
            // Without tabs, Back returns to what this takes the place of.
            if (show) { Go(location); }
            return;
        }

        if (at < 0)
        {
            _tabs.Add(new MediaTab(location));
            at = _tabs.Count - 1;
        }
        else
        {
            _tabs[at].Refresh(location);
        }

        if (show)
        {
            ShowTab(at);
            return;
        }

        // Not asked for last, so it does not count as asked for now.
        BuildTabs();
        if (at == _shown) { Settled = ReadAsync(_tabs[at]); }
    }

    /// <summary>
    ///  Has a folder read again wherever a tab shows it, as files are copied to it.
    /// </summary>
    /// <param name="folder">The folder.</param>
    /// <returns>When the tab shown has read it, if it is one.</returns>
    internal async Task FolderChanged(string folder)
    {
        foreach (MediaTab tab in _tabs)
        {
            if (tab != Tab && Shows(tab)) { tab.Refresh(tab.Location); }
        }

        if (Tab is { } shown && Shows(shown)) { await ReadAgain(); }

        bool Shows(MediaTab tab) => tab.Location is LocalLocation local && string.Equals(local.Folder, folder, LaunchMedia.PathComparison);
    }

    /// <summary>
    ///  Shows other places in tabs whose own are gone. The titles are read again after it, by <see cref="TitlesChanged"/>.
    /// </summary>
    /// <param name="kept">Gives the place to show for one, which is itself when it is still there.</param>
    internal void Replace(Func<MediaLocation, MediaLocation> kept)
    {
        foreach (MediaTab tab in _tabs)
        {
            MediaLocation now = kept(tab.Location);
            if (now == tab.Location) { continue; }
            tab.Refresh(now);
            tab.Filter = "";
        }

        BuildTabs();
    }

    /// <summary>
    ///  Has the titles read again wherever a tab shows them, as they or the machines started from them changed.
    /// </summary>
    /// <returns>When the tab shown has read them, if it shows any.</returns>
    internal async Task TitlesChanged()
    {
        foreach (MediaTab tab in _tabs)
        {
            if (tab != Tab && ShowsTitles(tab.Location)) { tab.Refresh(tab.Location); }
        }

        if (ShowsTitles(Location)) { await ReadAgain(); }

        static bool ShowsTitles(MediaLocation? location) => location is TitlesLocation or UntitledLocation or TitleLocation or ReleaseLocation or ReviewLocation;
    }

    /// <summary>
    ///  Has a library read again wherever a tab shows its titles or a folder in it, as its files have other names.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <returns>When the tab shown has read it, if it shows any.</returns>
    internal async Task LibraryChanged(MediaLibrary library)
    {
        foreach (MediaTab tab in _tabs)
        {
            if (tab != Tab && IsIn(tab.Location)) { tab.Refresh(tab.Location); }
        }

        if (IsIn(Location)) { await ReadAgain(); }
        await TitlesChanged();

        bool IsIn(MediaLocation? location) => location is LocalLocation local
            && (LibraryFile.PathComparer.Equals(local.Folder, library.Root) || library.PathOf(local.Folder) is not null);
    }

    /// <summary>
    ///  Has an image read again wherever a tab shows it, as it changes.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <returns>When the tab shown has read it, if it is one.</returns>
    internal async Task ImageChanged(string path)
    {
        foreach (MediaTab tab in _tabs)
        {
            if (tab != Tab && Shows(tab)) { tab.Refresh(tab.Location); }
        }

        if (Tab is { } shown && Shows(shown))
        {
            shown.Refresh(shown.Location);
            Settled = ReadAsync(shown);

            // A search of many images goes on by itself.
            if (shown.Location is not SearchLocation) { await Settled; }
        }

        BuildTabs();

        bool Shows(MediaTab tab) => tab.Location switch
        {
            ImageLocation on => on.Image.Key is { } image && ImageEdits.IsSame(image, path),
            SearchLocation { Within.Image.Key: { } image } => ImageEdits.IsSame(image, path),
            SearchLocation => tab.Listing is not { } found
                || found.Items.Select(item => item.Image).OfType<string>().Distinct().Any(image => ImageEdits.IsSame(image, path)),
            _ => false
        };
    }

    /// <summary>
    ///  Gets whether a tab shows an image, or a directory on it.
    /// </summary>
    /// <param name="path">The image's path, or a drive's key.</param>
    /// <returns>Whether one does.</returns>
    internal bool HasImage(string path) =>
        _tabs.Exists(tab => tab.Location is ImageLocation { Image.Key: { } key } && ImageEdits.IsSame(key, path));

    /// <summary>
    ///  Marks that a place is asked for, which shows once it has been read unless something else was asked for by then.
    /// </summary>
    /// <returns>The mark, for <see cref="IsLast"/>.</returns>
    internal int Ask() => ++_asked;

    /// <summary>
    ///  Gets whether nothing was asked for since.
    /// </summary>
    /// <param name="asked">What <see cref="Ask"/> gave.</param>
    /// <returns>Whether nothing was.</returns>
    internal bool IsLast(int asked) => asked == _asked;

    /// <summary>
    ///  Stops reading, as the window closes.
    /// </summary>
    internal void Stop() => _reading?.Cancel();

    /// <summary>
    ///  Opens a tab at the place shown.
    /// </summary>
    internal void Duplicate()
    {
        if (_isLibrary || Location is not { } location) { return; }
        _tabs.Insert(_shown + 1, new MediaTab(location));
        ShowTab(_shown + 1);
    }

    /// <summary>
    ///  Gets whether it has several tabs.
    /// </summary>
    internal bool HasTabs => _tabs.Count > 1;

    /// <summary>
    ///  Closes the tab shown. The last one stays.
    /// </summary>
    internal void CloseTab() => CloseTab(_shown);

    /// <summary>
    ///  Closes the tabs that show a library, or a title or release of it, but for the last tab, which stays.
    /// </summary>
    /// <param name="root">The library's folder.</param>
    internal void CloseTabs(string root)
    {
        for (int index = _tabs.Count - 1; index >= 0; index--)
        {
            MediaLocation shows = _tabs[index].Location;
            if (LibraryFile.PathComparer.Equals((shows as TitlesLocation)?.Root ?? shows.Shown?.Root, root))
            {
                CloseTab(index);
            }
        }
    }

    /// <summary>
    ///  Shows the next tab, or the one before.
    /// </summary>
    /// <param name="step">1 or -1.</param>
    internal void NextTab(int step)
    {
        if (_tabs.Count > 1) { ShowTab((_shown + step + _tabs.Count) % _tabs.Count); }
    }

    /// <summary>
    ///  Shows a place in this tab.
    /// </summary>
    /// <param name="location">The place.</param>
    /// <param name="select">The name of the row to select there, or null for the first.</param>
    internal void Go(MediaLocation location, string? select = null) => Navigate(tab => tab.Go(location, select));

    /// <summary>
    ///  Goes back a place.
    /// </summary>
    internal void Back() => Navigate(tab => tab.Back());

    /// <summary>
    ///  Goes forward a place.
    /// </summary>
    internal void Forward() => Navigate(tab => tab.Forward());

    /// <summary>
    ///  Shows the place this one is in, with this one's row selected.
    /// </summary>
    internal void Up()
    {
        if (Above is { } parent) { Go(parent.Location, parent.Name); }
    }

    /// <summary>
    ///  Reads the place again, its image too.
    /// </summary>
    /// <returns>When it is shown.</returns>
    internal async Task ReadAgain()
    {
        if (Tab is not { } tab) { return; }
        MediaLocation from = tab.Location;
        if (await Attempt(from.Again) is not { } now || tab.Location != from) { return; }
        tab.Refresh(now);
        if (Tab == tab)
        {
            BuildTabs();
            Settled = ReadAsync(tab);
            await Settled;
        }
    }

    /// <summary>
    ///  Opens a row that is a place: a folder, an image or a volume.
    /// </summary>
    /// <param name="item">The row.</param>
    internal void Open(MediaItem item)
    {
        if (item.Open is { } open) { Settled = OpenAsync(open); }

        async Task OpenAsync(Func<MediaLocation> open)
        {
            int asked = Ask();
            bool document = false;
            MediaLocation? to = await Attempt(() =>
            {
                document = item.IsDocument();
                return document ? null : open();
            });

            if (!IsLast(asked)) { return; }
            if (document) { Viewed?.Invoke(this, EventArgs.Empty); }
            if (to is null || Elsewhere?.Invoke(to) == true) { return; }
            if (item.LocalPath is { } path && to is ImageLocation) { ImageOpened?.Invoke(this, path); }
            Go(to);
            await Settled;
        }
    }

    /// <summary>
    ///  Opens a row as Enter and a double click do: a place shows, and a file goes to the preview.
    /// </summary>
    /// <param name="item">The row.</param>
    private void OpenRow(MediaItem item)
    {
        if (Primary is { } primary && item.Entry is not null) { primary(); }
        else if (item.Open is null) { Viewed?.Invoke(this, EventArgs.Empty); } else { Open(item); }
    }

    /// <summary>
    ///  Gives the list the keyboard, at its selected row.
    /// </summary>
    internal void FocusList()
    {
        if (_onlyImages && Active && _list.SelectedIndex < 0 && _list.ItemCount != 0) { Fill(); }
        if (_list.SelectedIndex >= 0 && _list.ContainerFromIndex(_list.SelectedIndex) is { } row)
        {
            row.Focus(NavigationMethod.Directional);
        }
        else
        {
            _list.Focus();
        }
    }

    /// <summary>
    ///  Gives the filter the keyboard.
    /// </summary>
    internal void FocusFilter()
    {
        _filter.Focus();
        _filter.SelectAll();
    }

    /// <summary>
    ///  Sorts the rows by a column: up, then down, then as they were listed.
    /// </summary>
    /// <param name="sort">The column.</param>
    internal void SortBy(MediaSort sort)
    {
        Tab?.SortBy(sort);
        Fill();
    }

    /// <summary>
    ///  Selects every row.
    /// </summary>
    internal void SelectAll() => _list.SelectAll();

    /// <summary>
    ///  Selects the row of a name, for the tour.
    /// </summary>
    /// <param name="name">The name.</param>
    internal void SelectRow(string name)
    {
        if (Rows.FirstOrDefault(item => item.Name == name) is { } item) { _list.SelectedItem = item; }
    }

    /// <summary>
    ///  Selects the row of a file on an image.
    /// </summary>
    /// <param name="path">The file's path.</param>
    internal void SelectFile(string path)
    {
        if (Rows.FirstOrDefault(item => item.File?.Path == path) is { } item)
        {
            _list.SelectedItem = item;
        }
    }

    /// <summary>
    ///  Gets whether what is shown is being read, so that there are no rows yet.
    /// </summary>
    internal bool IsReading => Tab is { Listing: null };

    /// <summary>
    ///  Selects a row.
    /// </summary>
    /// <param name="item">The row.</param>
    internal void SelectItem(MediaItem item) => _list.SelectedItem = item;

    /// <summary>
    ///  Selects another row where details that were reviewed leave a row with none.
    /// </summary>
    /// <param name="done">The keys of the details.</param>
    /// <param name="next">Whether to go on to the next row also where some are left.</param>
    internal void SelectAfter(IEnumerable<string> done, bool next)
    {
        HashSet<string> keys = [.. done];
        List<MediaItem> rows = [.. Rows];
        int last = rows.FindLastIndex(item => next ? item.Reviews.Any(IsDone) : IsGoing(item));
        if (last < 0) { return; }
        MediaItem? to = rows.Skip(last + 1).FirstOrDefault() ?? (IsGoing(rows[last]) ? rows.LastOrDefault(item => !IsGoing(item)) : rows[last]);
        if (to is not null) { _list.SelectedItem = to; }

        bool IsDone(ReviewItem review) => keys.Contains(review.Key);

        bool IsGoing(MediaItem item) => item.Reviews.Count != 0 && item.Reviews.All(IsDone);
    }

    // Runs what may read a disk off the window's thread, and says what went wrong, giving null.
    private async Task<T?> Attempt<T>(Func<T?> action) where T : class
    {
        try
        {
            return await Task.Run(action);
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            Failed?.Invoke(this, exception.Message);
            return null;
        }
    }

    private void Navigate(Action<MediaTab> change)
    {
        if (Tab is not { } tab) { return; }
        Ask();
        change(tab);
        BuildTabs();
        Settled = ReadAsync(tab);
    }

    // Reads what the tab's place holds and shows it. A place left while it was read is not shown.
    private async Task ReadAsync(MediaTab tab)
    {
        _reading?.Cancel();
        CancellationTokenSource reading = _reading = new();
        if (tab.Listing is null)
        {
            Fill();
            MediaLocation location = tab.Location;
            MediaLocation now = location;
            string called = location.Title;
            MediaListing listing;
            try
            {
                listing = await Task.Run(
                    () =>
                    {
                        now = location.Current();
                        return now.List(reading.Token);
                    },
                    reading.Token);
            }
            catch (OperationCanceledException)
            {
                return;
            }
            catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
            {
                listing = new([], "", [exception.Message]);
            }

            if (tab.Location != location) { return; }
            tab.Renew(now);
            tab.Listing = listing;

            // A title can have been given another name.
            if (tab.Location.Title != called) { BuildTabs(); }
        }

        if (Tab == tab && !reading.IsCancellationRequested) { Fill(); }
    }

    private void ShowTab(int index)
    {
        _shown = index;
        Navigate(_ => { });
    }

    private void CloseTab(int index)
    {
        if (_tabs.Count < 2) { return; }
        _tabs.RemoveAt(index);
        ShowTab(Math.Min(index < _shown ? _shown - 1 : _shown, _tabs.Count - 1));
    }

    private void BuildTabs()
    {
        _strip.Children.Clear();
        for (int index = 0; index < _tabs.Count; index++)
        {
            int at = index;
            MediaTab tab = _tabs[index];
            bool shown = index == _shown;
            Control icon = Codicon.Create(tab.Location.Icon, shown ? Palette.Icon : Palette.Dim, 14);
            TextBlock title = Label(13, shown ? Palette.Text : Palette.Dim);
            title.Text = tab.Location.IsUnsaved ? $"● {tab.Location.Title}" : tab.Location.Title;
            title.MaxWidth = 180;
            title.Margin = new Thickness(6, 0, 4, 0);
            StackPanel content = new() { Orientation = Orientation.Horizontal, Children = { icon, title } };
            if (_tabs.Count > 1)
            {
                FlatButton close = FlatButton.Icon("close", "Close (Ctrl+W)");
                close.Click += (_, _) => CloseTab(at);
                content.Children.Add(close);
            }

            FlatButton button = new(content, tab.Location.Path, shown ? Palette.Editor : Palette.SideBar, shown ? Palette.Editor : Palette.ListHover)
            {
                Padding = new Thickness(8, 0, 6, 0),
                Height = 30,
                Focusable = false,
            };

            button.Click += (_, _) =>
            {
                ShowTab(at);
                FocusList();
            };

            _strip.Children.Add(button);

            // Once the strip has its size, so a tab past its end scrolls into view.
            if (shown) { Dispatcher.UIThread.Post(button.BringIntoView, DispatcherPriority.Background); }
        }
    }

    // Where on its image a place is, or nothing at its top, as the tab names the image.
    private static string Inside(MediaLocation location)
    {
        if (location is not ImageLocation on) { return ""; }
        if (on.Directory.Length != 0) { return on.Directory.Replace("/", " › ", StringComparison.Ordinal); }
        return on.Number is { } number && on.Image.Volumes.Count > 1 ? $"Volume {number}" : "";
    }

    // Shows the tab's rows, its path and what it is.
    private void Fill()
    {
        if (Tab is not { } tab) { return; }
        bool focused = _list.IsKeyboardFocusWithin;
        _path.Text = _onlyImages ? Inside(tab.Location) : tab.Location.Path;

        ToolTip.SetTip(_path, tab.Location.Path);
        _back.IsEnabled = tab.CanGoBack;
        _forward.IsEnabled = tab.CanGoForward;
        _up.IsEnabled = Above is not null;
        _up.IsVisible = !_onlyImages || _up.IsEnabled;
        foreach (FlatButton button in new[] { _back, _forward, _up }) { button.Opacity = button.IsEnabled ? 1 : 0.4; }
        if (_filter.Text != tab.Filter) { _filter.Text = tab.Filter; }
        for (int column = 0; column < s_columns.Length; column++)
        {
            string title = s_columns[column].Sort switch
            {
                MediaSort.Name => tab.Location.NameHeading,
                MediaSort.Type => tab.Location.TypeHeading,
                MediaSort.Size => tab.Location.SizeHeading,
                MediaSort.Detail => tab.Location.DetailHeading,
                _ => s_columns[column].Title
            };

            if (_headings[column].Parent is Control heading)
            {
                ToolTip.SetTip(heading, $"Sort by {(title.Length == 0 ? s_columns[column].Title : title)}");
            }

            string order = tab.Sort != s_columns[column].Sort ? "" : tab.Descending ? " ↓" : " ↑";
            _headings[column].Text = title + order;
            if (s_columns[column].Sort == MediaSort.Detail)
            {
                _headings[column].HorizontalAlignment = tab.Location.IsDetailText ? HorizontalAlignment.Left : HorizontalAlignment.Right;
                _headings[column].Margin = new Thickness(tab.Location.IsDetailText ? 16 : 0, 0, 0, 0);
            }
        }

        FitColumns(Bounds.Width);
        if (_isLibrary)
        {
            // The left side has a library's buttons, and the right a title's. All of the titles need no path.
            DriveFit? fit = (tab.Location as TitlesLocation)?.Fit;
            _fitStrip.IsVisible = fit is not null;
            _fitName.Text = fit is null ? "" : $"For {NameOf(fit)}";
            _bar.IsVisible = tab.Location is not (TitlesLocation or UntitledLocation);
            _filter.PlaceholderText = tab.Location is TitlesLocation ? "Find titles" : tab.Location is UntitledLocation ? "Find images" : "Find in this list";
            _sortStrip.IsVisible = tab.Location is UntitledLocation;
            _sort.Blocked = UntitledShown.Images is { Count: > 0 } images
                ? images.Any(image => image.CanSort) ? null : UntitledImage.WhyNot(images)
                : "There is nothing to sort";
        }

        ShowHeader(!_isLibrary || tab.Listing?.Header?.Shown == true ? tab.Listing?.Header : null);
        ShowChoices(tab);
        IReadOnlyList<MediaItem> rows = tab.Rows;
        _filling = true;
        bool laidOut = LayOut(IsCovers(tab));
        _list.ItemsSource = rows;
        MediaListing? listing = tab.Listing;
        string problems = listing is { Problems.Count: > 0 } ? $"⚠ {string.Join(" ", listing.Problems)}" : "";
        string counted = listing is null ? "" : !_isLibrary ? listing.Summary : tab.Location switch
        {
            TitlesLocation titled => Counted(titled, rows.Count, listing),
            UntitledLocation when rows.Count != listing.Items.Count => $"{rows.Count:N0} of {listing.Summary}",
            _ => listing.Summary
        };

        _summary.Text = listing is null ? "Reading…" : problems.Length == 0 ? counted : $"{counted}  {problems}".Trim();
        ToolTip.SetTip(_summary, _summary.Text);
        _empty.Text = listing is null ? "" : problems.Length != 0 ? problems : WhyEmpty(tab);
        _empty.IsVisible = rows.Count == 0;
        if (listing is null)
        {
            if (!_readingTimer.IsEnabled) { _readingTimer.Start(); }
        }
        else
        {
            _readingTimer.Stop();
            _readingPart.IsVisible = false;
        }

        if (rows.Count != 0 && (Active || !_onlyImages))
        {
            HashSet<MediaItem> kept = [with(ReferenceEqualityComparer.Instance), .. tab.Selected];
            int[] select = [.. Enumerable.Range(0, rows.Count).Where(index => kept.Contains(rows[index]))];
            if (select.Length == 0)
            {
                HashSet<(string, string?)> asked = [.. tab.Select];

                // A title and its details keep their keys as its name changes.
                HashSet<string> keys = [.. tab.Select.Select(each => each.Key).OfType<string>()];
                select = [.. Enumerable.Range(0, rows.Count).Where(index => IsAsked(rows[index]))];

                // Several files of an image can have one name, but not one path.
                bool IsAsked(MediaItem item) => asked.Contains((item.Name, null))
                    || asked.Contains((item.Name, item.Key))
                    || ((item.Described is not null || item.ReviewKey is not null) && item.Key is { } key && keys.Contains(key));
            }

            if (select.Length == 0) { select = [0]; }
            _list.SelectedIndex = select[0];
            using (_list.Selection.BatchUpdate())
            {
                foreach (int index in select) { _list.Selection.Select(index); }
            }

            _list.ScrollIntoView(select[0]);

            // Another layout has nothing to scroll until it is made.
            if (laidOut)
            {
                Dispatcher.UIThread.Post(() => _list.ScrollIntoView(_list.SelectedIndex), DispatcherPriority.Loaded);
            }

            tab.Selected = Selected;
            tab.Select = [];
        }

        _filling = false;

        // New rows take the keyboard back once they are laid out.
        if (focused) { Dispatcher.UIThread.Post(FocusList, DispatcherPriority.Loaded); }
        SelectionChanged?.Invoke(this, EventArgs.Empty);
    }

    // Says how far reading the rows is, from when it has taken more than a moment.
    private void ShowReading()
    {
        if (!IsReading) { return; }
        LibraryReading? reading = Tab?.Location.IsLibrary == true ? LibraryIndex.Reading : null;
        _readingText.Text = reading is null ? "Reading…" : $"Reading {reading.Library}: {reading.Done:N0} of {reading.Of:N0} files";
        _readingPart.IsVisible = true;
    }

    private bool IsCovers(MediaTab tab) => _isLibrary && Covers && tab.Location is TitlesLocation;

    // Lays the list out as covers or as rows, and gives whether it was the other before.
    private bool LayOut(bool covers)
    {
        if (_isCovers == covers) { return false; }
        _isCovers = covers;
        _list.ItemsSource = null;
        _list.Styles.Clear();
        _list.Styles.Add(covers ? _cardStyle : _rowStyle);
        _list.Padding = new Thickness(covers ? 6 : 0, 0);
        _list.ItemTemplate = new FuncDataTemplate<MediaItem>((item, _) => item is null ? new Panel() : covers ? new TitleCard(item) : Row(item));
        _list.ItemsPanel = new FuncTemplate<Panel?>(() => covers ? new CardPanel() : new VirtualizingStackPanel());
        _columnHeadings.IsVisible = !covers;
        return true;
    }

    private string WhyEmpty(MediaTab tab)
    {
        if (FindsStartable(tab)) { return "Looking for what can start…"; }
        if (tab.Titles != TitleFilter.Every && tab.Listing is not { Items.Count: 0 })
        {
            return tab.Location is UntitledLocation ? "No image here fits." : "No title here fits.";
        }

        if (tab.Filter.Length != 0) { return tab.Location.IsLibrary ? "Nothing here has those words." : NotFound; }
        if (tab.Location is UntitledLocation) { return "Every image is in a title."; }
        return _isLibrary && tab.Location is TitlesLocation titles && titles.Fit is null ? "No titles here yet." : "Nothing here.";
    }

    // How many titles the list shows, of how many while it is filtered.
    private static string Counted(TitlesLocation location, int rows, MediaListing listing) => rows != listing.Items.Count
        ? $"{rows:N0} of {listing.Items.Count:N0} titles"
        : location.Fit is null
            ? listing.Summary
            : $"{rows:N0} {(rows == 1 ? "title fits" : "titles fit")}";

    /// <summary>
    ///  Gets or sets what gives the folders the user keeps ROM files in.
    /// </summary>
    internal Func<IReadOnlyList<string>> RomFolders { get; set; } = () => [];

    // Whether the rows wait for which releases can start.
    private static bool FindsStartable(MediaTab tab) => tab is
        {
        Titles.CanStart: true, Listing.Startable: not null, Startable: null
            or
        {
            IsCompleted: false
        }
    };

    // Sets the choices of titles to the tab's, with every platform and kind that its titles have.
    private void ShowChoices(MediaTab tab)
    {
        // An image in no title has a platform, but no kind nor a way to start.
        _titles.IsVisible = tab.Location is TitlesLocation or UntitledLocation;
        _looks.IsVisible = _kind.IsVisible = _canStart.IsVisible = tab.Location is TitlesLocation;
        if (!_titles.IsVisible) { return; }

        // While the list is read too, so that they are not the last tab's.
        _choosing = true;
        List<TitleEntry> titles = [.. (tab.Listing?.Items ?? []).Select(item => item.Entry).OfType<TitleEntry>()];
        IEnumerable<string> untitled = (tab.Listing?.Items ?? []).Select(item => item.Untitled?.Platform).OfType<string>();
        Set(_platform, "All Platforms", titles.SelectMany(title => title.Platforms).Concat(untitled), tab.Titles.Platform);
        Set(_kind, "All Kinds", titles.Select(title => Capital(LibraryTitles.Text(title.Title, "kind"))), tab.Titles.Kind);
        _canStart.IsChecked = tab.Titles.CanStart;
        _choosing = false;
        if (FindsStartable(tab) && tab.Startable is null && tab.Listing is { } listing)
        {
            _ = FindStartable(tab, listing);
        }

        static void Set(ComboBox choice, string all, IEnumerable<string> values, string? chosen)
        {
            // One chosen stays, though no title has it any more, so that it shows why there are none.
            string[] items =
            [
                all,
                .. values.Concat(chosen is null ? [] : [chosen])
                    .Where(value => value.Length != 0)
                    .Distinct(StringComparer.OrdinalIgnoreCase)
                    .Order(StringComparer.CurrentCultureIgnoreCase)
            ];

            if (choice.ItemsSource is not string[] now || !now.SequenceEqual(items)) { choice.ItemsSource = items; }
            choice.SelectedIndex = chosen is null ? 0 : Array.FindIndex(items, item => string.Equals(item, chosen, StringComparison.OrdinalIgnoreCase));
        }
    }

    private static string Capital(string? text) =>
        string.IsNullOrEmpty(text) ? "" : string.Concat(text[..1].ToUpper(CultureInfo.CurrentCulture), text.AsSpan(1));

    private void ChooseTitles()
    {
        if (_choosing || Tab is not { } tab) { return; }
        ShowOnly(new(
            _platform.SelectedIndex > 0 ? _platform.SelectedItem as string : null,
            _kind.SelectedIndex > 0 ? _kind.SelectedItem as string : null,
            _canStart.IsChecked == true));
    }

    /// <summary>
    ///  Shows only some of the titles in the tab shown, as choosing them over the list does.
    /// </summary>
    /// <param name="titles">Which.</param>
    internal void ShowOnly(TitleFilter titles)
    {
        if (Tab is not { } tab || tab.Titles == titles) { return; }

        // Asked for anew, it is found anew, as the user can have added ROM files since.
        if (titles.CanStart && !tab.Titles.CanStart) { tab.FindStartableAgain(); }
        tab.Titles = titles;
        Fill();
    }

    /// <summary>
    ///  Finds what can start again where the folders of ROM files are no longer those it was found with.
    /// </summary>
    internal void LookForRoms()
    {
        IReadOnlyList<string> folders = RomFolders();
        foreach (MediaTab tab in _tabs.Where(tab => tab.Startable is not null && !tab.StartableRoms.SequenceEqual(folders)))
        {
            tab.FindStartableAgain();
        }

        if (Tab is { Startable: null, Titles.CanStart: true }) { Fill(); }
    }

    // Finds what can start, once for each time the place is read, and shows the rows then.
    private async Task FindStartable(MediaTab tab, MediaListing listing)
    {
        if (listing.Startable is not { } find) { return; }
        IReadOnlyList<string> folders = tab.StartableRoms = [.. RomFolders()];
        Task<IReadOnlySet<string>> finding = tab.Startable = Task.Run(() => find(folders));
        await finding;
        if (Tab == tab && tab.Startable == finding) { Fill(); }
    }

    // Shows what the place is over its list. The buttons act on the row selected as they are clicked.
    private void ShowHeader(PlaceHeader? header)
    {
        _header.Children.Clear();
        _header.IsVisible = header is not null;
        ShowPicture(header is null ? null : TitleExtra.PictureOf(header.Extras));
        if (header is null) { return; }

        // Another place starts at its top, and the same one read again stays where it is.
        if (_aboutTitle != header.Title) { _about.ScrollToHome(); }
        _aboutTitle = header.Title;
        TextBlock title = Label(20, Palette.Text);
        title.Text = header.Title;
        TextBlock detail = Label(12, Palette.Dim);
        detail.Text = header.Detail;
        _header.Children.AddRange([title, detail]);
        WrapPanel buttons = new() { ItemSpacing = 8, LineSpacing = 6 };
        if (header.Starts)
        {
            // The machine used last takes the place of a new one.
            if (header.Entry is { Machines: [{ } last, ..] } whole)
            {
                FlatButton again = FlatButton.Text("Continue", primary: true, $"Go back to {last.Name}, with what you saved in it");
                again.Click += (_, _) => ContinueAsked?.Invoke(this, (whole, last));
                buttons.Children.Add(again);
                FlatButton another = FlatButton.Text("Start New", primary: false, "Start the release selected in a new machine");
                another.Click += (_, _) => StartSelected(anew: true);
                buttons.Children.Add(another);
            }
            else
            {
                FlatButton start = FlatButton.Text("Start", primary: true, "Start the release selected (Ctrl+Enter)");
                start.Click += (_, _) => StartSelected();
                buttons.Children.Add(start);
            }
        }

        if (header.InsertsIn is { } drive)
        {
            FlatButton insert = FlatButton.Text($"Insert in {drive.Name}", primary: true, "Insert the title selected (Ctrl+Enter)");
            insert.Click += (_, _) => InsertForDrive();
            buttons.Children.Add(insert);
        }

        if (header.Starts)
        {
            FlatButton checkOut = FlatButton.Text("Check Out…", primary: false, "Copy the images of the release selected into a machine or a folder");
            checkOut.Click += (_, _) => CheckOutSelected();
            FlatButton insert = FlatButton.Text("Insert…", primary: false, "Insert the release selected in the machine shown");
            insert.Click += (_, _) => InsertSelected();
            buttons.Children.AddRange([checkOut, insert]);
        }

        if (header.Edits is { } edits && !LibraryFolders.IsReadOnly(edits.Library.Root))
        {
            FlatButton edit = FlatButton.Text("Edit Details…", primary: false, "Change the title's name, publisher, year and what else the library says of it");
            edit.Click += (_, _) =>
            {
                FocusList();
                EditAsked?.Invoke(this, edits);
            };

            buttons.Children.Add(edit);
        }

        if (header.Edits is { } attached && header.Entry is { } to && !LibraryFolders.IsReadOnly(attached.Library.Root))
        {
            FlatButton attach = FlatButton.Text("Attach…", primary: false, "Add a cheat sheet, a manual or pictures to the title");
            attach.Click += (_, _) => AttachAsked?.Invoke(this, to);
            buttons.Children.Add(attach);
        }

        if (header is { Adds: true, Folder: { } library })
        {
            FlatButton add = FlatButton.Text("Add Files…", primary: false, "Sort disks and tapes into titles, and copy or move them into the library");
            add.Click += (_, _) => AddImagesAsked?.Invoke(this, library);
            buttons.Children.Add(add);
        }

        if (header.Packs is { } packed)
        {
            FlatButton make = FlatButton.Text("Make Zip Pack…", primary: false, "Make one .zip file of the library, to give to someone or keep");
            make.Click += (_, _) => MakePackAsked?.Invoke(this, packed);
            buttons.Children.Add(make);
        }

        if (header.Lacks is { } lacking)
        {
            FlatButton find = FlatButton.Text("Find Missing Files…", primary: false, "Look for them by their hashes in a folder of yours, and copy them into the library");
            find.Click += (_, _) => FindMissingAsked?.Invoke(this, lacking);
            buttons.Children.Add(find);
        }

        if (header.Extracts is { } pack)
        {
            FlatButton extract = FlatButton.Text("Extract to Folder…", primary: false, "Copy it out of the .zip file into a folder, where it can be changed");
            extract.Click += (_, _) => ExtractAsked?.Invoke(this, pack);
            FlatButton replace = FlatButton.Text("Replace with Newer Version…", primary: false, "Use another .zip file of the same library, after seeing what changed");
            replace.Click += (_, _) => ReplaceAsked?.Invoke(this, pack);
            buttons.Children.AddRange([extract, replace]);
        }

        if (header.Folder is { } folder)
        {
            FlatButton show = FlatButton.Text("Show Folder", primary: false, folder);
            show.Click += (_, _) => FolderAsked?.Invoke(this, folder);
            buttons.Children.Add(show);
        }

        _header.Children.Add(buttons);
        if (header.Note is { } note)
        {
            TextBlock said = Label(12, Palette.Dim);
            said.Text = note;
            said.TextWrapping = TextWrapping.Wrap;
            _header.Children.Add(said);
        }

        ShowExtras(header.Extras);

        // One machine has its button above.
        if (header.Entry is not { Machines.Count: > 1 } entry) { return; }
        TextBlock heading = Label(12, Palette.Text);
        heading.Text = "Your machines";
        heading.Margin = new Thickness(0, 6, 0, 0);
        _header.Children.Add(heading);
        foreach (StartedMachine machine in entry.Machines.Take(MostMachines))
        {
            FlatButton go = FlatButton.Text("Continue", primary: false, $"Continue {machine.Name}");
            AutomationProperties.SetName(go, $"Continue {machine.Name}");
            go.Click += (_, _) => ContinueAsked?.Invoke(this, (entry, machine));
            TextBlock name = Label(12, Palette.Text);
            name.Text = machine.Name;
            DockPanel.SetDock(go, Dock.Right);
            _header.Children.Add(new DockPanel { Children = { go, name } });
        }

        if (entry.Machines.Count > MostMachines)
        {
            TextBlock more = Label(12, Palette.Dim);
            more.Text = $"{entry.Machines.Count - MostMachines} more in the Machine Library.";
            _header.Children.Add(more);
        }
    }

    // What goes with the title, to open.
    private void ShowExtras(IReadOnlyList<TitleExtra> extras)
    {
        if (extras.Count == 0) { return; }
        TextBlock heading = Label(12, Palette.Dim);
        heading.Text = "With it";
        heading.VerticalAlignment = VerticalAlignment.Center;
        heading.Margin = new Thickness(0, 0, 4, 0);
        WrapPanel links = new() { ItemSpacing = 4, LineSpacing = 2, Children = { heading } };
        foreach (ExtraLink link in ExtraLink.Of(extras))
        {
            FlatButton button = link.Button();
            button.Click += (_, _) => ExtrasAsked?.Invoke(this, link.Extras);
            links.Children.Add(button);
        }

        _header.Children.Add(links);
    }

    // Shows a title's picture once it is read. The page shows without it until then, and when it cannot be.
    private async void ShowPicture(TitleExtra? extra)
    {
        _pictureOf = extra;
        _picture.IsVisible = false;
        _picture.Child = null;
        if (extra is null) { return; }
        Bitmap? picture = null;
        try
        {
            // Twice as large as it shows, for a screen of twice the pixels.
            picture = await Task.Run(() => ExtraView.ReadPicture(extra, Math.Max(PictureWidth, PictureHeight) * 2));
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // Opening it says why.
        }

        if (picture is null || _pictureOf != extra) { return; }
        Image image = new()
        {
            Source = picture, Stretch = Stretch.Uniform, MaxWidth = PictureWidth, MaxHeight = PictureHeight
        };

        RenderOptions.SetBitmapInterpolationMode(image, BitmapInterpolationMode.HighQuality);
        AutomationProperties.SetName(image, extra.Name);
        _picture.Child = image;
        _picture.IsVisible = true;
    }

    /// <summary>
    ///  Filters the tab shown, as typing in its filter does.
    /// </summary>
    /// <param name="text">The words.</param>
    internal void FilterBy(string text)
    {
        // The box says that its text changed later, and a list read meanwhile would put the tab's own back.
        if (Tab is not { } tab) { return; }
        tab.Filter = text;
        Fill();
    }

    /// <summary>
    ///  Starts the title or release selected, or goes back to the machine last used of those started from it. A title
    ///  with several releases and no machine opens, to choose one of them. In a list for a drive, the title is inserted
    ///  in it instead.
    /// </summary>
    /// <param name="start">Which of its starts, by name, or null for its first.</param>
    /// <param name="anew">Whether to start a new machine though there is one to go back to.</param>
    internal void StartSelected(string? start = null, bool anew = false)
    {
        if (Selected is not [{ Entry: { } entry } item, ..]) { return; }
        if (!anew && start is null && InsertForDrive()) { return; }
        if (!anew && start is null && entry.Machines is [{ } last, ..]) { ContinueAsked?.Invoke(this, (entry, last)); }
        else if (entry.Startable is null) { Open(item); }
        else { StartAsked?.Invoke(this, (entry, start)); }
    }

    /// <summary>
    ///  Inserts the title selected in the drive that the titles are listed for.
    /// </summary>
    /// <returns>Whether they are listed for one.</returns>
    internal bool InsertForDrive()
    {
        if (Location is not TitlesLocation { Fit: { } fit }) { return false; }
        if (Selected is [{ Entry: { } entry }, ..]) { InsertForAsked?.Invoke(this, (fit, entry)); }
        return true;
    }

    /// <summary>
    ///  Checks out the images of the release selected. A title with several opens, to choose one of them.
    /// </summary>
    internal void CheckOutSelected() => AskOfSelected(CheckOutAsked);

    /// <summary>
    ///  Inserts the release selected in the machine shown. A title with several opens, to choose one of them.
    /// </summary>
    internal void InsertSelected() => AskOfSelected(InsertAsked);

    private void AskOfSelected(EventHandler<TitleEntry>? asked)
    {
        if (Selected is not [{ Entry: { } entry } item, ..]) { return; }
        if (entry.Startable is null) { Open(item); }
        else { asked?.Invoke(this, entry); }
    }

    private Grid Headings()
    {
        Grid headings = new()
        {
            Classes = { ColumnsClass },
            ColumnDefinitions = ColumnDefinitions.Parse(_columns),
            Height = 24,
            Margin = new Thickness(10, 0),
        };

        for (int column = 0; column < s_columns.Length; column++)
        {
            MediaSort sort = s_columns[column].Sort;
            TextBlock text = _headings[column];
            text.HorizontalAlignment = sort is MediaSort.Size or MediaSort.Detail ? HorizontalAlignment.Right : HorizontalAlignment.Left;
            FlatButton heading = new(text, $"Sort by {s_columns[column].Title}", rest: null, Palette.ListHover)
            {
                Focusable = false
            };

            heading.Click += (_, _) =>
            {
                SortBy(sort);
            };

            Grid.SetColumn(heading, column);
            headings.Children.Add(heading);
        }

        return headings;
    }

    /// <summary>
    ///  Gets the widths of the name, type, size and address columns in a pane: a narrow or zoomed one leaves out the
    ///  address, then the type, then the size, so the names stay readable.
    /// </summary>
    /// <param name="width">The pane's width.</param>
    /// <returns>The widths, as <see cref="ColumnDefinitions"/> has them.</returns>
    internal static string ColumnsFor(double width) => width switch
    {
        >= 450 => "*,96,84,120",
        >= 330 => "*,96,84,0",
        >= 234 => "*,0,84,0",
        _ => "*,0,0,0",
    };

    // The same for a library's list, whose last column is what a title is chosen by, so it goes last.
    private static string LibraryColumnsFor(double width) => width switch
    {
        >= 700 => "*,140,70,230",
        >= 540 => "*,130,50,150",
        >= 420 => "*,0,70,170",
        >= 300 => "*,0,0,150",
        _ => "*,0,0,0",
    };

    // Lays the headings and the rows shown out for the pane's width and place; rows made later take the columns then.
    private void FitColumns(double width)
    {
        string columns = Location?.ColumnsFor(width) is { } own ? own : Location is
            {
            IsLibrary: true
        } ? LibraryColumnsFor(width) : ColumnsFor(width);

        if (columns == _columns) { return; }
        _columns = columns;
        foreach (Grid grid in this.GetVisualDescendants().OfType<Grid>().Where(grid => grid.Classes.Contains(ColumnsClass)).ToList())
        {
            grid.ColumnDefinitions = ColumnDefinitions.Parse(columns);
        }
    }

    private Grid Row(MediaItem item)
    {
        string icon = item.Kind switch
        {
            MediaItemKind.Folder => "folder",
            MediaItemKind.Volume => "database",
            MediaItemKind.Image => item.DriveIcon ?? "save",
            MediaItemKind.Title => "extensions",
            MediaItemKind.Release => "play",
            MediaItemKind.Detail => "edit",
            _ => "file"
        };

        TextBlock name = Label(13, Palette.Text);
        ShowName(name, item);
        name.Margin = new Thickness(22, 0, 8, 0);
        TextBlock type = Label(12, Palette.Dim);
        type.Text = item.Type;
        TextBlock size = Label(12, Palette.Dim);
        size.Text = item.Amount ?? item.Size?.ToString("N0", CultureInfo.CurrentCulture) ?? "";
        size.HorizontalAlignment = HorizontalAlignment.Right;
        TextBlock detail = Label(12, Palette.Dim);
        detail.Text = item.Detail;
        if (item.Sector is { } sector)
        {
            // What was found stands out of what is around it.
            Run found = new(sector.Match.Found);
            found.Bind(TextElement.ForegroundProperty, detail.GetResourceObservable(Palette.Text));
            string more = sector.Match.Count > 1 ? $"  and {sector.Match.Count - 1:N0} more" : "";
            detail.Inlines = [new Run(sector.Match.Before), found, new Run($"{sector.Match.After}{more}")];

            // It is no file, so it has no icon, and its name starts the row.
            name.Margin = new Thickness(0, 0, 8, 0);
        }

        bool isText = Location is { IsDetailText: true };
        detail.HorizontalAlignment = isText ? HorizontalAlignment.Left : HorizontalAlignment.Right;
        if (isText) { detail.Margin = new Thickness(16, 0, 0, 0); }
        Control glyph = item is { Kind: MediaItemKind.Image, Problem: null, LocalPath: { } image }
            ? MediumIcon.Create(image)
            : Codicon.Create(item.Problem is null ? icon : "warning", item.Problem is null ? Palette.Icon : Palette.Seeking);

        glyph.HorizontalAlignment = HorizontalAlignment.Left;

        // The whole row takes the pointer, not only its text.
        Grid row = new()
        {
            Classes = { ColumnsClass },
            ColumnDefinitions = ColumnDefinitions.Parse(_columns),
            Background = Brushes.Transparent,
        };

        Grid.SetColumn(type, 1);
        Grid.SetColumn(size, 2);
        Grid.SetColumn(detail, 3);

        // A volume's description takes the columns after its name.
        if (item.Kind == MediaItemKind.Volume) { Grid.SetColumnSpan(type, 3); }
        row.Children.AddRange([name, type, size, detail]);
        if (item.Sector is null) { row.Children.Insert(0, glyph); }
        string? tip = item.Problem ?? (item.IsStartup ? "Runs when the disk starts" : null);
        if (tip is not null) { ToolTip.SetTip(row, tip); }
        AutomationProperties.SetName(row, $"{item.Name} {item.Type}{(item.Locked ? " locked" : "")}{(item.IsStartup ? " startup" : "")}");
        return row;
    }

    // A file's name, with the characters that its computer shows in inverse shown so. After it are a lock on a locked file, and
    // a word on the program that the disk runs first.
    private static void ShowName(TextBlock name, MediaItem item)
    {
        uint inverse = item.File?.Inverse ?? 0;
        if (inverse == 0 && !item.IsStartup && !item.Locked)
        {
            name.Text = item.Name;
            return;
        }

        InlineCollection parts = name.Inlines ??= [];
        for (int start = 0, end; start < item.Name.Length; start = end)
        {
            bool isInverse = IsInverse(start);
            for (end = start + 1; end < item.Name.Length && IsInverse(end) == isInverse; end++) { }
            Run part = new(item.Name[start..end]);
            if (isInverse)
            {
                part.Bind(TextElement.BackgroundProperty, name.GetResourceObservable(Palette.Text));
                part.Bind(TextElement.ForegroundProperty, name.GetResourceObservable(Palette.Editor));
            }

            parts.Add(part);
        }

        if (item.Locked)
        {
            Control icon = Codicon.Create("lock", Palette.Dim, 12);
            icon.Margin = new Thickness(6, 0, 0, 0);

            // So small, and between pixels after a name, it would have coloured edges as text has.
            TextOptions.SetTextRenderingMode(icon, TextRenderingMode.Antialias);
            parts.Add(new InlineUIContainer(icon) { BaselineAlignment = BaselineAlignment.Center });
        }

        if (item.IsStartup)
        {
            Run word = new("  startup") { FontSize = 12 };
            word.Bind(TextElement.ForegroundProperty, name.GetResourceObservable(Palette.Dim));
            parts.Add(word);
        }

        bool IsInverse(int index) => index < 32 && (inverse & (1u << index)) != 0;
    }

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size,
        VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis,
    }.Themed(TextBlock.ForegroundProperty, colour);

    private void OnFilterKey(object? sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter && Seek())
        {
            FocusList();
            e.Handled = true;
            return;
        }

        if (e.Key == Key.Escape) { _filter.Text = ""; }
        if (e.Key is not (Key.Escape or Key.Enter or Key.Down)) { return; }
        FocusList();
        e.Handled = true;
    }

    private void OnListKey(object? sender, KeyEventArgs e)
    {
        switch (e.Key)
        {
            case Key.Enter when e.KeyModifiers == KeyModifiers.None && Selected is [{ } item]:
                OpenRow(item);
                break;
            case Key.Enter when e.KeyModifiers == KeyModifiers.Control && Selected is [{ Entry: not null }]:
                if (Primary is { } primary) { primary(); } else { StartSelected(); }
                break;
            case Key.Enter when e.KeyModifiers == KeyModifiers.Control && Selected is [{ Untitled: not null }]:
                Primary?.Invoke();
                break;
            case Key.Back when e.KeyModifiers == KeyModifiers.None:
                Up();
                break;
            default:
                return;
        }

        e.Handled = true;
    }

    // The menu for what is selected as it opens, by the mouse or the keyboard.
    private void OnMenu(object? sender, ContextRequestedEventArgs e)
    {
        bool isPointed = e.TryGetPosition(_list, out _);
        bool isOnRow = isPointed ? (e.Source as Control)?.DataContext is MediaItem : Selected.Count != 0;
        if ((isOnRow ? Menu : ImageMenu ?? Menu) is not { } menu) { return; }
        RowMenu = ViewTree.Menu(menu());

        // Nothing is done to some rows, such as several volumes.
        if (RowMenu.ItemCount == 0) { return; }
        if (!isPointed) { RowMenu.Placement = PlacementMode.Center; }
        RowMenu.Open(_list);
        e.Handled = true;
    }

    /// <summary>
    ///  Opens the image's menu under a button.
    /// </summary>
    /// <param name="under">The button.</param>
    internal void OpenMenu(Control under)
    {
        if ((ImageMenu ?? Menu) is not { } menu) { return; }
        RowMenu = ViewTree.Menu(menu());
        RowMenu.Placement = PlacementMode.BottomEdgeAlignedLeft;
        RowMenu.Open(under);
    }

    private void OnPressed(object? sender, PointerPressedEventArgs e)
    {
        Focused?.Invoke(this, EventArgs.Empty);
        PointerPointProperties properties = e.GetCurrentPoint(_list).Properties;
        MediaItem? item = (e.Source as Control)?.DataContext as MediaItem;
        if (properties.IsRightButtonPressed)
        {
            // The row under the pointer is the one meant, unless it is among several selected.
            if (item is not null && !Selected.Contains(item)) { _list.SelectedItem = item; }
            return;
        }

        if (!properties.IsLeftButtonPressed || item is null) { return; }
        _pressed = e;
        _pressedAt = e.GetPosition(_list);

        // Pressing one of several rows selected may start a drag of them all, so it does not select it alone yet.
        if (e.KeyModifiers == KeyModifiers.None && e.ClickCount == 1 && Selected.Count > 1 && Selected.Contains(item))
        {
            _alone = item;
            e.Handled = true;
        }
    }

    private void OnReleased(object? sender, PointerReleasedEventArgs e)
    {
        if (_alone is { } item) { _list.SelectedItem = item; }

        // A click, as a drag has let go of it. The row can be selected already, which changes no selection.
        if (_pressed is not null) { Picked?.Invoke(this, EventArgs.Empty); }
        _alone = null;
        _pressed = null;
    }

    private async void OnMoved(object? sender, PointerEventArgs e)
    {
        if (_pressed is not { } pressed || Selected.Count == 0) { return; }
        Point moved = e.GetPosition(_list) - _pressedAt;
        if (Math.Abs(moved.X) < 6 && Math.Abs(moved.Y) < 6) { return; }
        _pressed = null;
        _alone = null;
        DataTransfer data = new();
        data.Add(DataTransferItem.Create(Dragged, this));
        if (TopLevel.GetTopLevel(this)?.StorageProvider is { } storage) { DraggedFiles.Add(data, Selected, storage); }

        // Only a copy, as another program that moved the files would leave them in the image.
        await DragDrop.DoDragDropAsync(pressed, data, DragDropEffects.Copy);
    }
}
