// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Layout;
using Avalonia.Media;
using Retrocore.Machines.Devices;

namespace Retrocore.Desktop;

/// <summary>
///  The side pane of one drive: what is in it, a row of buttons that act on it, the other disks of its title, and
///  suggestions of what to put in it, with a search of every library.
/// </summary>
internal sealed class DrivePane : ScrollViewer
{
    /// <summary>
    ///  How wide it is until someone resizes the side pane, so that a long name doesn't widen it.
    /// </summary>
    internal const double UsualWidth = 300;

    // How many suggestions show, as more than that are found by typing.
    private const int Most = 60;

    private readonly MainWindow _window;
    private readonly MachinePane _pane;
    private readonly TextBlock _caption = Line(11, Palette.Text);
    private readonly TextBlock _name = Line(15, Palette.Text);
    private readonly TextBlock _place = Line(12, Palette.Dim);
    private readonly FlatButton _new = Button("new-file", "New Disk");
    private readonly FlatButton _open = Button("folder-opened", "Open File");
    private readonly FlatButton _library = Button("library-disk", "Media Library");
    private readonly FlatButton _eject = Button("eject", "Eject");
    private readonly FlatButton _save = Button("save", "Save Image");
    private readonly FlatButton _explore = Button("files", "Explore Files");
    private readonly FlatButton _more = Button("ellipsis", "More");
    private readonly ViewTree _sameTree = new() { Flat = true };
    private readonly ViewTree _suggestedTree = new() { Flat = true };
    private readonly ViewSection _same;
    private readonly ViewSection _suggested;
    private readonly TextBox _search = new()
    {
        PlaceholderText = "Search the media libraries",
        FontSize = 13,
        MinHeight = 26,
        Height = 26,
        Padding = new Thickness(6, 2),
        Margin = new Thickness(20, 2, 12, 6),
        CornerRadius = new CornerRadius(2),
        VerticalContentAlignment = VerticalAlignment.Center,
    };

    private MachineHost? _host;
    private string? _id;
    private DeviceState? _drive;
    private DriveFit? _fit;
    private DriveOffers _offers = DriveOffers.None;

    // What was in the drive when the offers were read, and when they were last asked for.
    private string? _offersFor;
    private string? _askedFor;
    private bool _hasOffers;
    private bool _isStale = true;
    private bool _reading;
    private int _asked;

    /// <summary>
    ///  Creates the pane, with no drive.
    /// </summary>
    /// <param name="window">The window, whose other windows it opens.</param>
    /// <param name="pane">The machine's pane, which acts on the drive.</param>
    internal DrivePane(MainWindow window, MachinePane pane)
    {
        _window = window;
        _pane = pane;
        HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled;
        _caption.VerticalAlignment = VerticalAlignment.Center;
        AutomationProperties.SetName(_search, "Search the media libraries");
        _same = new ViewSection("Same Title", _sameTree) { IsVisible = false };
        _suggested = new ViewSection("Suggested", new StackPanel { Children = { _search, _suggestedTree } });

        Border divider = new()
        {
            Width = 1,
            Height = 20,
            Margin = new Thickness(3, 0),
            VerticalAlignment = VerticalAlignment.Center,
        };

        // One row, which wraps only in a side pane made too narrow for it.
        WrapPanel buttons = new()
        {
            Margin = new Thickness(14, 8, 8, 12),
            Children =
            {
                _new, _open, _library, divider.Themed(Border.BackgroundProperty, Palette.Border), _eject, _save, _explore, _more
            }
        };

        Border header = new() { Height = 35, Padding = new Thickness(20, 0, 12, 0), Child = _caption };
        _name.Margin = _place.Margin = new Thickness(20, 0, 12, 0);
        Content = new StackPanel
        {
            Children =
            {
                header, _name, _place, buttons, _same, _suggested
            }
        };

        _new.Click += (_, _) => Run("new-file");
        _eject.Click += (_, _) => Run("eject");
        _save.Click += (_, _) => Run("save");
        _explore.Click += (_, _) => Run("files");
        _open.Click += (_, _) =>
        {
            if (_host is { } host && _id is { } id) { _ = pane.OpenInDrive(host, id); }
        };

        _library.Click += (_, _) =>
        {
            if (_fit is { } fit) { window.ShowMediaLibrary().ShowFor(fit); }
        };

        _more.Click += (_, _) =>
        {
            // Made as it opens, as what a drive offers changes with its disk.
            if (More() is { Count: not 0 } groups) { ViewTree.Menu(groups).Open(_more); }
        };

        _search.TextChanged += (_, _) => ShowSuggested();

        // One that isn't shown reads them once it is.
        window.LibrariesChanged += () =>
        {
            if (IsEffectivelyVisible) { ReadLibraries(); }
        };
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The theme's scroll viewer template, which a type of its own would not otherwise get.
    ///  </para>
    /// </remarks>
    protected override Type StyleKeyOverride => typeof(ScrollViewer);

    /// <summary>
    ///  Gets the id of the drive shown, or null before one is.
    /// </summary>
    internal string? Id => _id;

    /// <summary>
    ///  Gets the buttons, in their order, for the tour.
    /// </summary>
    internal IReadOnlyList<FlatButton> Buttons => [_new, _open, _library, _eject, _save, _explore, _more];

    /// <summary>
    ///  Gets the rows of the title's other disks, for the tour.
    /// </summary>
    internal ViewTree SameTitle => _sameTree;

    /// <summary>
    ///  Gets the rows of the suggestions, for the tour.
    /// </summary>
    internal ViewTree Suggested => _suggestedTree;

    /// <summary>
    ///  Gets the search box, for the tour.
    /// </summary>
    internal TextBox Search => _search;

    /// <summary>
    ///  Gets the name and place shown of what is in the drive, for the tour.
    /// </summary>
    internal (string? Name, string? Place) Said => (_name.Text, _place.Text);

    /// <summary>
    ///  Chooses the drive to show. Another than before starts with nothing sought.
    /// </summary>
    /// <param name="id">The drive's id.</param>
    internal void Choose(string id)
    {
        if (id == _id) { return; }
        _id = id;
        Reset();
    }

    /// <summary>
    ///  Shows the drive chosen, with what the libraries have now.
    /// </summary>
    /// <param name="host">The machine shown.</param>
    /// <returns>Whether the machine has the drive.</returns>
    internal bool Show(MachineHost host)
    {
        _isStale = true;
        return Refresh(host, host.DeviceStates());
    }

    /// <summary>
    ///  Shows the drive as it is now.
    /// </summary>
    /// <param name="host">The machine shown.</param>
    /// <param name="devices">Its devices now.</param>
    /// <returns>Whether it still has the drive; a machine in its place can have one with the same id.</returns>
    internal bool Refresh(MachineHost host, IReadOnlyList<DeviceState> devices)
    {
        if (_id is null || devices.FirstOrDefault(device => device.Id == _id) is not { } drive) { return false; }
        if (_pane.DriveNode(drive) is not { } node) { return false; }
        bool isTape = drive.Kind == DeviceKind.TapeDrive;
        DriveFit fit = _pane.FitOf(drive);

        // Another machine's drive can have the same id, and isn't offered what this one's was.
        if (_fit is { } before && !before.IsSame(fit)) { Reset(); }
        (_host, _drive, _fit) = (host, drive, fit);
        _caption.Text = drive.Info.Name.ToUpperInvariant();
        _name.Text = HeldBy(drive)?.Label ?? node.Label;
        ToolTip.SetTip(_name, drive.Media?.Label);
        _place.Text = PlaceOf(drive);

        // The buttons keep their places, and one that has nothing to do now says why.
        string medium = isTape ? "tape" : "disk";
        string empty = $"No {medium} in the drive";
        Name(_new, isTape ? "New Tape" : "New Disk");
        TreeAction[] actions = [.. node.AllActions.SelectMany(group => group)];
        Block(_new, "new-file", $"The drive has no blank {medium} to make here");
        Block(_eject, "eject", drive.Media is null ? empty : $"The {medium} stays in the drive");
        Block(_save, "save", drive.Media is null ? empty : "No changes to save");
        Block(_explore, "files", drive.Media is null ? empty : $"The {medium} has no files to explore");
        _more.Blocked = More(node).Count == 0 ? "Nothing more to do with the drive now" : null;

        if (_isStale || _askedFor != drive.Media?.Label) { ReadLibraries(); }
        return true;

        void Block(FlatButton button, string icon, string reason) =>
            button.Blocked = Array.Find(actions, action => action.Icon == icon) is { } action ? action.Blocked : reason;

        static void Name(FlatButton button, string name)
        {
            if (AutomationProperties.GetName(button) == name) { return; }
            AutomationProperties.SetName(button, name);
            button.Tip = name;
        }
    }

    private static TextBlock Line(double size, string colour) => new TextBlock
    {
        FontSize = size, MinHeight = size * 1.5, TextTrimming = TextTrimming.CharacterEllipsis, TextWrapping = TextWrapping.NoWrap,
    }.Themed(TextBlock.ForegroundProperty, colour);

    private static FlatButton Button(string icon, string name)
    {
        Control glyph = Codicon.Create(icon, Palette.Icon, 24);
        return new(glyph, name, rest: null, Palette.ToolbarHover)
        {
            Width = 36,
            Height = 34,
            Padding = new Thickness(0),

            // What is typed next is for the machine, not for the button clicked.
            Focusable = false,
            CornerRadius = new CornerRadius(5),
        };
    }

    // Forgets the drive or machine shown before, whose disks would otherwise be offered until the libraries are read.
    private void Reset()
    {
        (_drive, _fit) = (null, null);
        _offers = DriveOffers.None;
        _hasOffers = false;

        // What is being read is for what was shown before.
        _asked++;
        _isStale = true;
        _search.Text = "";
        _same.IsVisible = false;
        _sameTree.Show([]);
        ShowSuggested();
        this.ScrollToHome();
    }

    // What the libraries say of what is in the drive, once they were read for it.
    private DriveOffer? HeldBy(DeviceState drive) => _hasOffers && _offersFor == drive.Media?.Label ? _offers.Held : null;

    // Where what is in the drive is from, its file, and whether it has changes to save.
    private string PlaceOf(DeviceState drive)
    {
        if (drive.Media is not { } media) { return ""; }
        List<string> parts = [];
        bool isFile = Path.IsPathFullyQualified(media.Label);
        if (HeldBy(drive) is { } held)
        {
            parts.AddRange([held.Library ?? held.Place, Path.GetFileName(media.Label)]);
        }
        else if (isFile && Path.GetFileName(Path.GetDirectoryName(media.Label)) is { Length: > 0 } folder)
        {
            parts.Add(folder);
        }

        if (media.Changed) { parts.Add("changed"); }
        return string.Join(" · ", parts);
    }

    // Does what the drive's row in the machine's pane does.
    private void Run(string icon)
    {
        if (Now() is not { } node) { return; }
        node.AllActions.SelectMany(group => group).FirstOrDefault(action => action.Icon == icon && action.Blocked is null)?.Run();
    }

    private TreeNode? Now() => _host is { } host && _id is { } id ? _pane.DriveNode(host, id) : null;

    private List<IReadOnlyList<TreeAction>> More() => Now() is { } node ? More(node) : [];

    // The rest of the drive's menu: what has no button, but for the list of images to insert, which is in the pane.
    private static List<IReadOnlyList<TreeAction>> More(TreeNode node) =>
    [
        .. node.AllActions
            .Select(group => (IReadOnlyList<TreeAction>)[.. group.Where(action => action.Icon is not ("new-file" or "eject" or "save" or "files" or "add"))])
            .Where(group => group.Count != 0)
    ];

    // Reads the libraries for the drive as it is now, on another thread, and shows what they have once they are read. What
    // is asked meanwhile is read after that, so that they are read once at a time.
    private async void ReadLibraries()
    {
        _asked++;
        _isStale = false;
        _askedFor = _drive?.Media?.Label;
        if (_reading) { return; }
        _reading = true;
        try
        {
            for (int asked = -1; asked != _asked;)
            {
                asked = _asked;
                if (_host is not { } host || _fit is not { } fit) { return; }
                string? label = _askedFor;
                string? held = label is not null && Path.IsPathFullyQualified(label) ? label : null;
                (IReadOnlyList<string> own, IReadOnlyList<string> recent) = _pane.MediaHeld;
                DriveOffers offers;
                try
                {
                    offers = await Task.Run(() => DriveOffers.Find(fit, held, host.OriginalOf, own, recent));
                }
                catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
                {
                    // The media library says what is wrong with them. The drive still takes files.
                    offers = DriveOffers.None;
                }

                // The drive can have changed meanwhile, which asked again.
                if (asked != _asked) { continue; }
                (_offers, _offersFor, _hasOffers) = (offers, label, true);
                ShowOffers();
            }
        }
        finally
        {
            _reading = false;
        }
    }

    private void ShowOffers()
    {
        _same.IsVisible = _offers.SameTitle.Count != 0;
        _sameTree.Show([.. _offers.SameTitle.Select(Row)]);
        ShowSuggested();
        if (_host is { } host) { Refresh(host, host.DeviceStates()); }
    }

    private void ShowSuggested()
    {
        string words = _search.Text ?? "";
        DriveOffer[] found = [.. _offers.Suggested(words).Take(Most + 1)];
        _suggestedTree.Show([.. found.Take(Most).Select(Row)]);
        string medium = _drive?.Kind == DeviceKind.TapeDrive ? "tapes" : "disks";
        _suggested.SetMessage(found.Length switch
        {
            _ when !_hasOffers => "Reading the media libraries…",
            0 when !string.IsNullOrWhiteSpace(words) => $"No {medium} for this drive have those words.",
            0 when _offers.SameTitle.Count != 0 => $"No other titles' {medium} for this drive in the media libraries.",
            0 => $"No {(_drive?.Media is null ? "" : "other ")}{medium} for this drive in the media libraries.",
            > Most => $"The first {Most}. Type to find others.",
            _ => null,
        });
    }

    // A row inserts in the drive shown as it is clicked, as a machine is another object each time it stops.
    private TreeNode Row(DriveOffer offer) => new()
    {
        Id = offer.File,
        Label = offer.Label,
        Detail = offer.Place.Length == 0 ? null : offer.Place,
        Icon = offer.InCloud ? "cloud" : _drive is { } drive ? DriveBar.IconOf(drive) : null,
        Tooltip = $"**Insert** {Tip.Escape(offer.Label)}\n\n{Tip.Escape(offer.File)}",
        Command = () =>
        {
            if (_host is { } host && _id is { } id) { _ = _pane.DropOnDrive(host, id, offer.File); }
        },
    };
}
