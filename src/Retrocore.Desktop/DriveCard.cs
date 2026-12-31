// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;

namespace Retrocore.Desktop;

/// <summary>
///  A drive and what is in it, the same in the side pane of a drive and under its row in the machine's pane: a row of
///  buttons that act on it, what is known of its disk, the other disks of that one's title, and suggestions of what to
///  put in it, with a search of every library.
/// </summary>
internal sealed class DriveCard : StackPanel
{
    /// <summary>
    ///  How wide it is until someone resizes the side pane, so that a long name doesn't widen it.
    /// </summary>
    internal const double UsualWidth = 300;

    // Where what is above the sections starts: under it are the sections' chevrons.
    private const double Edge = 8;

    // How far in from its button's edge an icon starts.
    private const double Inset = 4;

    // Where what is in a section, such as Info's rows, starts.
    private const double Nested = 20;

    // How many suggestions show, as more than that are found by typing.
    private const int Most = 60;

    // A hard disk of more blocks than this, 32 MB, isn't read for what it holds.
    private const int MostBlocks = 65536;

    private const double Glyph = 20;

    private readonly MainWindow _window;
    private readonly MachinePane _pane;
    private readonly bool _isUnderRow;
    private readonly TextBlock _caption = Line(11, Palette.Text);
    private readonly TextBlock _status = Line(11, Palette.Dim);
    private readonly TextBlock _name = Line(15, Palette.Text);
    private readonly Control _unsaved = Codicon.Create("circle-filled", Palette.Icon, 10);
    private readonly DockPanel _title = new()
    {
        Margin = new Thickness(Edge, 0, 12, 0),
        HorizontalAlignment = HorizontalAlignment.Left,
    };

    private readonly TextBlock _place = Line(12, Palette.Dim);
    private readonly TextBlock _warning = Line(12, Palette.Seeking);
    private readonly FlatButton _new = Button("new-file", "New Disk");
    private readonly FlatButton _open = Button("folder-opened", "Open File");
    private readonly FlatButton _library = Button("library-disk", "Open from Media Library");
    private readonly FlatButton _eject = Button("eject", "Eject");
    private readonly FlatButton _save = Button("save", "Save Image");
    private readonly FlatButton _lock = Button("unlock", "Write Protect");
    private readonly FlatButton _explore = Button("files", "Explore Files");
    private readonly FlatButton _history = Button("history", "Show History");
    private readonly FlatButton _more = Button("ellipsis", "More");
    private readonly FlatButton _record = Button("record", "Record");
    private readonly FlatButton _play = Button("play", "Play");
    private readonly FlatButton _rewind = Button("rewind", "Rewind");
    private readonly WrapPanel _keys = new() { Margin = new Thickness(Edge - Inset, 0, 8, 12), IsVisible = false };
    private readonly StackPanel _fixes = new() { Margin = new Thickness(Edge, 8, 12, 0), IsVisible = false };
    private TreeAction? _fix;
    private double _arrangedWidth;
    private bool _isUnbounded;
    private readonly InfoRows _infoRows = new() { Margin = new Thickness(Nested, 2, 12, 4) };
    private readonly ViewSection _info;
    private readonly FlatButton _edit;
    private string _editIcon = "edit";
    private string? _mediumIcon;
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

    // What the libraries say of the disk, and what it holds, with which disk that was read of.
    private ImageFacts _facts = ImageFacts.None;
    private string? _holds;
    private (string? Label, DiskStamp? Stamp)? _heldOf;
    private long _stampedAt;
    private int _holdsAsked;
    private bool _isMoving;
    private string _lockIcon = "unlock";
    private string _playIcon = "play";

    /// <summary>
    ///  Creates the card, with no drive.
    /// </summary>
    /// <param name="window">The window, whose other windows it opens.</param>
    /// <param name="pane">The machine's pane, which acts on the drive.</param>
    /// <param name="isUnderRow">
    ///  Whether it is under the drive's own row, which has the drive's name and its disk's. The lists of other disks start
    ///  closed there, to leave room for the other drives.
    /// </param>
    internal DriveCard(MainWindow window, MachinePane pane, bool isUnderRow = false)
    {
        _window = window;
        _pane = pane;
        _isUnderRow = isUnderRow;

        // As large as the row's own line, which it is on.
        if (isUnderRow) { _status.FontSize = 12; }
        _caption.VerticalAlignment = VerticalAlignment.Center;
        AutomationProperties.SetName(_search, "Search the media libraries");
        _same = new ViewSection("Same Title", _sameTree, open: !isUnderRow) { IsVisible = false };
        StackPanel found = new() { Children = { _search, _suggestedTree } };
        _suggested = new ViewSection("Suggested", found, open: false);
        _info = new ViewSection("Info", _infoRows, open: false);
        _edit = _info.AddButton("edit", "Edit…", () => _window.EditInfo(_facts));
        _infoRows.Failed += message => window.Notify(message);
        _status.VerticalAlignment = VerticalAlignment.Center;
        _warning.TextWrapping = TextWrapping.Wrap;
        _warning.IsVisible = false;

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
            Margin = isUnderRow ? new Thickness(Nested - Inset, 6, 4, 8) : new Thickness(Edge - Inset, 8, 8, 12),
            Children =
            {
                _new, _open, _library, divider.Themed(Border.BackgroundProperty, Palette.Border), _eject, _save, _lock, _explore, _history, _more
            }
        };

        _keys.Children.AddRange([_record, _play, _rewind]);
        _place.Margin = _warning.Margin = new Thickness(Edge, 0, 12, 0);
        if (isUnderRow)
        {
            // Under its row, what is over the sections lines up with what is in them.
            _title.Margin = _place.Margin = _warning.Margin = new Thickness(Nested, 0, 12, 0);
            _fixes.Margin = new Thickness(Nested, 8, 12, 0);
            _keys.Margin = new Thickness(Nested - Inset, 0, 8, 12);
        }

        _unsaved.Margin = new Thickness(8, 0, 0, 0);
        _unsaved.VerticalAlignment = VerticalAlignment.Center;
        AutomationProperties.SetName(_unsaved, "Unsaved changes");
        ToolTip.SetTip(_unsaved, "Unsaved changes");
        DockPanel.SetDock(_unsaved, Dock.Right);
        _title.Children.AddRange([_unsaved, _name]);
        if (!isUnderRow)
        {
            DockPanel.SetDock(_status, Dock.Right);
            DockPanel top = new() { Children = { _status, _caption } };
            Children.Add(new Border { Height = 35, Padding = new Thickness(Edge, 0, 12, 0), Child = top });
        }

        Children.AddRange([_title, _place, _warning, _fixes, buttons, _keys, _info, _same, _suggested]);

        _new.Click += (_, _) => Run("new-file");
        _eject.Click += (_, _) => Run("eject");
        _save.Click += (_, _) => Run("save");
        _lock.Click += (_, _) => Run(_lockIcon);
        _explore.Click += (_, _) => Run("files");
        _history.Click += (_, _) => Run("history");
        _record.Click += (_, _) => Run("record");
        _play.Click += (_, _) => Run(_playIcon);
        _rewind.Click += (_, _) => Run("rewind");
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
        window.LibrariesChanged += ReadAgain;
    }

    /// <summary>
    ///  Gets whether it shows. One under a closed row is in no window.
    /// </summary>
    internal bool IsShown => TopLevel.GetTopLevel(this) is not null && IsEffectivelyVisible;

    /// <summary>
    ///  Reads the libraries again, as they changed, or once it shows.
    /// </summary>
    internal void ReadAgain()
    {
        if (IsShown) { ReadLibraries(); }
        else { _isStale = true; }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A long name doesn't widen a side pane that is as wide as what is in it.
    ///  </para>
    /// </remarks>
    protected override Size MeasureOverride(Size availableSize)
    {
        _isUnbounded = double.IsInfinity(availableSize.Width);
        if (!_isUnbounded) { return base.MeasureOverride(availableSize); }

        // It asks for its usual width, but is as tall as its text is at the width it was given last: text that wraps only
        // at the usual width would leave an empty line under it in a wider pane.
        Size size = base.MeasureOverride(availableSize.WithWidth(Math.Max(UsualWidth, _arrangedWidth)));
        return size.WithWidth(Math.Min(size.Width, UsualWidth));
    }

    /// <inheritdoc/>
    protected override Size ArrangeOverride(Size finalSize)
    {
        if (finalSize.Width != _arrangedWidth)
        {
            _arrangedWidth = finalSize.Width;
            if (_isUnbounded) { InvalidateMeasure(); }
        }

        return base.ArrangeOverride(finalSize);
    }

    /// <summary>
    ///  Raised when another drive's things show, from the top.
    /// </summary>
    internal event Action? Renewed;

    /// <summary>
    ///  Gets the drive's track or its tape's place, which the drive's row shows in the card's place when it has one.
    /// </summary>
    internal TextBlock Status => _status;

    /// <summary>
    ///  Gets what is known of the disk, for the tour.
    /// </summary>
    internal InfoRows Info => _infoRows;

    /// <summary>
    ///  Gets the id of the drive shown, or null before one is.
    /// </summary>
    internal string? Id => _id;

    /// <summary>
    ///  Gets the buttons, in their order, for the tour.
    /// </summary>
    internal IReadOnlyList<FlatButton> Buttons => [_new, _open, _library, _eject, _save, _lock, _explore, _history, _more];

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
        _unsaved.IsVisible = drive.Media?.Changed == true;

        // Its row says the file's name already, and has the dot.
        _title.IsVisible = !_isUnderRow || (drive.Media is not null && _name.Text != node.Label);
        if (_isUnderRow) { _unsaved.IsVisible = false; }
        _place.Text = PlaceOf(drive);
        _place.IsVisible = _place.Text.Length != 0;
        ShowStatus(drive);
        bool isBehind = drive.Media?.Changed == true && drive.Recovery?.Behind == true;
        _warning.Text = isBehind ? $"⚠ Recovery is {drive.RecoveryLine(DateTime.Now)}" : null;
        _warning.IsVisible = !string.IsNullOrEmpty(_warning.Text);

        // The buttons keep their places, and one that has nothing to do now says why.
        string medium = Medium(drive);
        string place = drive.Kind == DeviceKind.Cartridge ? "port" : "drive";
        string empty = $"No {medium} in the {place}";
        Name(_new, isTape ? "New Tape" : "New Disk");
        ShowMedium(drive);
        TreeAction[] actions = [.. node.AllActions.SelectMany(group => group)];
        Block(_new, "new-file", $"The drive has no blank {medium} to make here");
        Block(_open, "add", $"The {place} takes a {medium} only as the machine starts");
        Block(_library, "add", $"The {place} takes a {medium} only as the machine starts");
        Block(_eject, "eject", drive.Media is null ? empty : $"The {medium} stays in the {place}");
        Block(_save, "save", drive.Media is null ? empty : "No changes to save");
        Block(_explore, "files", drive.Media is null ? empty : $"The {medium} has no files to explore");
        Block(_history, "history", drive.Media is null ? empty : $"The {medium} isn't saved, so it has no history");
        ShowLock(drive, Array.Find(actions, action => action.Icon is "lock" or "unlock"), empty);
        ShowKeys(drive, actions);
        ShowFix(actions);

        // A cartridge isn't written, and has no files.
        bool isCartridge = drive.Kind == DeviceKind.Cartridge;
        _save.IsVisible = _lock.IsVisible = _explore.IsVisible = _history.IsVisible = !isCartridge;
        _new.IsVisible = !isCartridge || _new.Blocked is null;

        // Last in the bar, so nothing moves when it goes for want of anything to list.
        _more.IsVisible = More(node).Count != 0;

        if (_isStale || _askedFor != drive.Media?.Label) { ReadLibraries(); }
        FollowHolds(host, drive);
        ShowInfo();
        return true;

        void Block(FlatButton button, string icon, string reason) =>
            button.Blocked = Array.Find(actions, action => action.Icon == icon) is { } action ? action.Blocked : reason;

        static void Name(FlatButton button, string name)
        {
            if (AutomationProperties.GetName(button) == name) { return; }
            AutomationProperties.SetName(button, name);
            button.Tip = Tip.OfTitle(name);
        }
    }

    /// <summary>
    ///  Shows only where the drive is on its disk, as its row does while the card is closed.
    /// </summary>
    /// <param name="drive">The drive now.</param>
    internal void ShowStatus(DeviceState drive)
    {
        _status.Text = drive.Status;
        if (_isMoving == drive.IsMoving) { return; }
        _isMoving = drive.IsMoving;
        _status.Themed(TextBlock.ForegroundProperty, _isMoving ? Palette.Reading : Palette.Dim);
    }

    // What the drive needs before anything else: its image found, or a reset for its new cartridge.
    private void ShowFix(TreeAction[] actions)
    {
        TreeAction? fix = Array.Find(actions, NeedsDoing);
        if (_fix?.Title == fix?.Title) { return; }
        _fix = fix;
        _fixes.Children.Clear();
        _fixes.IsVisible = fix is not null;
        if (fix is null) { return; }
        FlatButton button = FlatButton.Text(fix.Title, primary: true);
        button.HorizontalAlignment = HorizontalAlignment.Left;
        button.Click += (_, _) => Run(fix.Icon ?? "", fix.Title);
        _fixes.Children.Add(button);
    }

    private static bool NeedsDoing(TreeAction action) => action.Icon is "search" or "debug-restart";

    // New and Open show what the drive takes.
    private void ShowMedium(DeviceState drive)
    {
        string icon = DriveBar.IconOf(drive) ?? drive.Kind switch
        {
            DeviceKind.Cartridge => "cartridge",
            DeviceKind.BlockStorage => "database",
            _ => "floppy-35"
        };

        if (_mediumIcon == icon) { return; }
        _mediumIcon = icon;
        (string add, string open) = Codicon.ForMedium(icon);
        Put(_new, add);
        Put(_open, open);

        // A dimmed button's new icon is dimmed too.
        static void Put(FlatButton button, string icon)
        {
            Control glyph = Codicon.Create(icon, Palette.Icon, Glyph);
            glyph.Opacity = button.Blocked is null ? 1 : 0.35;
            button.Child = glyph;
        }
    }

    // The lock shows how the disk is now, and a click switches it.
    private void ShowLock(DeviceState drive, TreeAction? action, string empty)
    {
        bool isLocked = drive.Media?.WriteProtected == true;
        string icon = isLocked ? "lock" : "unlock";
        if (_lockIcon != icon)
        {
            _lockIcon = icon;
            _lock.Child = Codicon.Create(icon, Palette.Icon, Glyph);
        }

        AutomationProperties.SetName(_lock, action?.Title ?? "Write Protect");
        _lock.Tip = isLocked ? "Write protected. Click to allow writes." : "Writes allowed. Click to write protect.";
        _lock.Down = isLocked;
        _lock.Blocked = action is not null
            ? action.Blocked
            : drive.Media is null ? empty : isLocked ? "Write protected, and the drive can't change that" : "The drive has no write protection";

        // The glyph can be another than the one that was dimmed.
        if (_lock.Child is { } glyph) { glyph.Opacity = _lock.Blocked is null ? 1 : 0.35; }
    }

    // A tape drive's keys, which only press while the machine is on.
    private void ShowKeys(DeviceState drive, TreeAction[] actions)
    {
        bool hasKeys = drive.Can(MediaOperations.Keys);
        _keys.IsVisible = drive.Kind == DeviceKind.TapeDrive && (hasKeys || drive.Can(MediaOperations.Record));
        if (!_keys.IsVisible) { return; }
        _play.IsVisible = _rewind.IsVisible = hasKeys;
        string icon = drive.Transport is { Mode: not TapeMode.Stopped } ? "debug-stop" : "play";
        if (_playIcon != icon)
        {
            _playIcon = icon;
            _play.Child = Codicon.Create(icon, Palette.Icon, Glyph);
            AutomationProperties.SetName(_play, icon == "play" ? "Play" : "Stop");
            _play.Tip = icon == "play" ? "Play" : "Stop";
        }

        const string Off = "The machine is off";
        _record.Blocked = Array.Exists(actions, action => action.Icon == "record") ? null : Off;
        _play.Blocked = Array.Exists(actions, action => action.Icon == icon) ? null : drive.Media is null ? "No tape in the drive" : Off;
        _rewind.Blocked = Array.Exists(actions, action => action.Icon == "rewind") ? null : drive.Media is null ? "No tape in the drive" : Off;
        if (_play.Child is { } glyph) { glyph.Opacity = _play.Blocked is null ? 1 : 0.35; }
    }

    // What the disk holds is read again as another is put in, and once the drive rests after the machine wrote to it,
    // which can have been while the card was closed. A stamp interrupts the machine, so the same disk is asked for one
    // only once a second.
    private void FollowHolds(MachineHost host, DeviceState drive)
    {
        long time = Environment.TickCount64;
        if (_heldOf is { } last && last.Label == drive.Media?.Label && time - _stampedAt < 1000) { return; }
        _stampedAt = time;
        (string? Label, DiskStamp? Stamp) now = (drive.Media?.Label, host.StampOf(drive.Id));
        bool isSame = _heldOf is { } before && before.Label == now.Label && ReferenceEquals(before.Stamp?.Disk, now.Stamp?.Disk);
        if (isSame && (_heldOf == now || drive.IsMoving)) { return; }
        if (!isSame) { _holds = null; }
        _heldOf = now;
        int asked = ++_holdsAsked;
        if (!drive.CanBrowse || drive.Blocks?.Count > MostBlocks) { return; }
        ReadHolds(host, drive.Id, asked);
    }

    private async void ReadHolds(MachineHost host, string id, int asked)
    {
        string? holds = null;
        try
        {
            holds = await Task.Run(() => ImageFacts.HoldsOf(host.DiskImage(id, () => host, () => throw new NotSupportedException())));
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            // The image explorer says what is wrong with it.
        }

        if (asked != _holdsAsked) { return; }
        _holds = holds;
        ShowInfo();
    }

    private void ShowInfo()
    {
        string? label = _drive?.Media?.Label;
        _info.IsVisible = label is not null;
        if (label is null) { return; }
        bool isRead = _hasOffers && _offersFor == label;
        ImageFacts facts = isRead ? _facts : ImageFacts.None;
        _infoRows.Show(facts.Rows(Path.IsPathFullyQualified(label) ? label : null, _holds, isNamed: _isUnderRow || facts.Title is null));

        // One with no title has no details to edit yet, so it is offered to a library in their place.
        _edit.IsVisible = isRead;
        if (!isRead) { return; }
        string icon = facts.Title is null ? Codicon.LibraryAdd : "edit";
        if (_editIcon != icon)
        {
            _editIcon = icon;
            _edit.Child = Codicon.Create(icon);
            AutomationProperties.SetName(_edit, facts.EditTip);
        }

        _edit.Tip = facts.EditTip;
        _edit.Blocked = facts.Blocked;
        if (_edit.Child is { } glyph) { glyph.Opacity = facts.Blocked is null ? 1 : 0.35; }
    }

    private static TextBlock Line(double size, string colour) => new TextBlock
    {
        FontSize = size, MinHeight = size * 1.5, TextTrimming = TextTrimming.CharacterEllipsis, TextWrapping = TextWrapping.NoWrap,
    }.Themed(TextBlock.ForegroundProperty, colour);

    private static FlatButton Button(string icon, string name)
    {
        Control glyph = Codicon.Create(icon, Palette.Icon, Glyph);
        return new(glyph, name, rest: null, Palette.ToolbarHover)
        {
            Width = 28,
            Height = 34,
            Padding = new Thickness(0),

            // What is typed next is for the machine, not for the button clicked.
            Focusable = false,
            CornerRadius = new CornerRadius(5),
            Tip = Tip.OfTitle(name),
        };
    }

    // Forgets the drive or machine shown before, whose disks would otherwise be offered until the libraries are read.
    private void Reset()
    {
        (_drive, _fit) = (null, null);
        _offers = DriveOffers.None;
        _hasOffers = false;
        _facts = ImageFacts.None;
        (_holds, _heldOf) = (null, null);
        _holdsAsked++;

        // What is being read is for what was shown before.
        _asked++;
        _isStale = true;
        _search.Text = "";
        _same.IsVisible = false;
        _sameTree.Show([]);
        ShowSuggested();
        Renewed?.Invoke();
    }

    // What the libraries say of what is in the drive, once they were read for it.
    private DriveOffer? HeldBy(DeviceState drive) => _hasOffers && _offersFor == drive.Media?.Label ? _offers.Held : null;

    // The library that what is in the drive is from, and its file. Info has the folder of one in no library.
    private string PlaceOf(DeviceState drive)
    {
        if (drive.Media is not { } media) { return ""; }
        List<string> parts = [];
        if (HeldBy(drive) is { } held)
        {
            parts.Add(held.Library ?? held.Place);
            if (!_isUnderRow) { parts.Add(Path.GetFileName(media.Label)); }
        }

        return string.Join(" · ", parts);
    }

    // Does what the drive's row in the machine's pane does.
    private void Run(string icon, string? title = null)
    {
        if (Now() is not { } node) { return; }
        node.AllActions.SelectMany(group => group).FirstOrDefault(action => action.Icon == icon && (title is null || action.Title == title) && action.Blocked is null)?.Run();
    }

    private TreeNode? Now() => _host is { } host && _id is { } id ? _pane.DriveNode(host, id) : null;

    private List<IReadOnlyList<TreeAction>> More() => Now() is { } node ? More(node) : [];

    // The rest of the drive's menu: what has no button, but for the list of images to insert, which is in the pane.
    private static List<IReadOnlyList<TreeAction>> More(TreeNode node) =>
    [
        .. node.AllActions
            .Select(group => (IReadOnlyList<TreeAction>)[.. group.Where(action => !HasButton(action))])
            .Where(group => group.Count != 0)
    ];

    private static string Medium(DeviceState drive) => drive.Kind switch
    {
        DeviceKind.TapeDrive => "tape",
        DeviceKind.Cartridge => "cartridge",
        _ => "disk"
    };

    private static bool HasButton(TreeAction action) => NeedsDoing(action)
        || action.Icon is "history" or "rewind" or "new-file" or "eject" or "save" or "lock" or "unlock" or "files" or "add" or "record" or "play" or "debug-stop";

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
                ImageFacts facts = ImageFacts.None;
                try
                {
                    offers = await Task.Run(() => DriveOffers.Find(fit, held, host.OriginalOf, own, recent));
                }
                catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
                {
                    // The media library says what is wrong with them. The drive still takes files.
                    offers = DriveOffers.None;
                }

                try
                {
                    if (held is not null) { facts = await Task.Run(() => ImageFacts.Of(held, host.OriginalOf)); }
                }
                catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
                {
                    // The disk's own library doesn't read. The others still offer theirs.
                    facts = ImageFacts.Unread;
                }

                // The drive can have changed meanwhile, which asked again.
                if (asked != _asked) { continue; }
                (_offers, _offersFor, _hasOffers, _facts) = (offers, label, true, facts);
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
        string medium = _drive is { } drive ? $"{Medium(drive)}s" : "disks";
        string place = _drive?.Kind == DeviceKind.Cartridge ? "port" : "drive";
        _suggested.SetMessage(found.Length switch
        {
            _ when !_hasOffers => "Reading the media libraries…",
            0 when !string.IsNullOrWhiteSpace(words) => $"No {medium} for this {place} have those words.",
            0 when _offers.SameTitle.Count != 0 => $"No other titles' {medium} for this {place} in the media libraries.",
            0 => $"No {(_drive?.Media is null ? "" : "other ")}{medium} for this {place} in the media libraries.",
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
