// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  The media library's right side: what is selected in its list, with the buttons to start it and to insert it, and a
///  title's machines, details and releases. The name and the buttons stay as the rest scrolls under them.
/// </summary>
internal sealed class TitleDetails : DockPanel
{
    // Where the text starts, which lines up with the chevrons of the sections under it.
    private const double Edge = 8;

    // How high the place of a title's picture is.
    private const int PictureHeight = 170;

    // How many small pictures show, which is two rows of them with the place to add one.
    private const int MostPictures = 9;

    // How many of a title's machines it names, so that what is under them stays in sight.
    private const int MostMachines = 4;

    /// <summary>
    ///  How many images are compared at once, each of which is read and has a tab.
    /// </summary>
    internal const int MostCompared = 8;

    // How long a row stays selected before it is read, so that going down the list with the keys does not read each.
    private static readonly TimeSpan s_settle = TimeSpan.FromMilliseconds(60);

    private readonly TextBlock _name = Label(20, Palette.Text);
    private readonly TextBlock _by = Label(12, Palette.Dim);
    private readonly TextBlock _note = Label(12, Palette.Dim);
    private readonly ContentControl _picture = new()
    {
        Height = PictureHeight,
        HorizontalContentAlignment = HorizontalAlignment.Center,
        VerticalContentAlignment = VerticalAlignment.Center
    };

    private readonly FlatButton _pictureButton;
    private readonly PictureStrip _strip = new() { Margin = new Thickness(Edge - 2, 0, 8, 12) };

    private readonly WrapPanel _buttons = new()
    {
        Margin = new Thickness(Edge, 0, 12, 12), ItemSpacing = 6, LineSpacing = 6
    };

    private readonly StackPanel _sections = new();
    private readonly ReviewBoxes _reviews = new();
    private readonly ViewTree _machineTree = new() { Flat = true, InBox = true };
    private readonly ViewTree _releaseTree = new() { Flat = true, InBox = true };
    private readonly InfoRows _info = new() { Margin = new Thickness(20, 4, 12, 4) };
    private readonly ViewTree _paperTree = new() { Flat = true, InBox = true };
    private readonly ViewSection _machinesSection;
    private readonly ViewSection _infoSection;
    private readonly ViewSection _releasesSection;
    private readonly InfoRows _startup = new() { Margin = new Thickness(20, 4, 12, 4) };
    private readonly ViewSection _startupSection;
    private readonly ViewSection _papersSection;
    private readonly Border _paperBox;
    private readonly FlatButton _addPaper;
    private readonly FlatButton _edit;
    private readonly FlatButton _more;
    private readonly FlatButton _back;
    private readonly ScrollViewer _body;
    private readonly Func<IReadOnlyList<DriveFit>> _drives;
    private readonly Func<string> _machine;

    private CancellationTokenSource? _reading;
    private MediaItem? _item;
    private IReadOnlyList<MediaItem> _several = [];
    private int _selected;
    private IReadOnlyList<ReviewItem> _toReview = [];
    private DriveFit? _fit;

    // What is shown of a title: it, its releases, and the one of them that the buttons act on.
    private MediaListing? _listing;
    private string? _titleShown;
    private MediaItem? _release;
    private JsonObject? _image;

    // The row of the list that the release was last chosen for.
    private string? _chosenFor;

    // While a title's details are reviewed here: a row for the title and each release with some left, and the one shown.
    private bool _isReviewing;
    private IReadOnlyList<MediaItem> _reviewRows = [];
    private string? _reviewAt;

    // The row whose details were accepted, and how many it has once they are, until the rows are read again.
    private (string Key, int Left)? _accepted;
    private TitleExtra? _pictureOf;
    private bool _hasPictures;
    private FlatButton? _primary;
    private IReadOnlyList<DriveFit> _drivesShown = [];

    /// <summary>
    ///  Creates it, with nothing selected.
    /// </summary>
    /// <param name="drives">Gives the drives of the machine shown that a disk or tape can be put in.</param>
    /// <param name="machine">Gives the name of that machine.</param>
    /// <param name="preview">What the section at its end shows.</param>
    internal TitleDetails(Func<IReadOnlyList<DriveFit>> drives, Func<string> machine, Control preview)
    {
        _drives = drives;
        _machine = machine;
        _name.Margin = new Thickness(Edge, 12, 8, 0);
        _name.TextWrapping = TextWrapping.Wrap;
        _name.MaxLines = 3;
        _by.Margin = new Thickness(Edge, 2, 12, 12);
        _by.TextWrapping = TextWrapping.Wrap;
        _note.Margin = new Thickness(Edge, 0, 12, 12);
        _note.TextWrapping = TextWrapping.Wrap;

        _machinesSection = new("Your Machines", RowBox.Around(_machineTree));
        _infoSection = new("Info", _info);
        _edit = _infoSection.AddButton("edit", "Edit Details… (F2)", () =>
        {
            if (_listing?.Header?.Edits is { } edits) { EditAsked?.Invoke(this, edits); }
        });

        _releasesSection = new("Releases", RowBox.Around(_releaseTree));
        _startupSection = new("Startup", _startup);
        _paperBox = RowBox.Around(_paperTree);
        _papersSection = new("Manuals and Cheat Sheets", new Panel { Children = { _paperBox } });
        _addPaper = _papersSection.AddButton("add", "Add a Manual or Cheat Sheet…", () => AskToAdd(onlyPictures: false));
        _pictureButton = new(_picture, "Show the Pictures", Palette.Editor, Palette.Editor)
        {
            Margin = new Thickness(Edge, 0, 12, 6),
            CornerRadius = new CornerRadius(4),
            ClipToBounds = true,
            Cursor = new Cursor(StandardCursorType.Hand)
        };

        _pictureButton.Click += (_, _) =>
        {
            if (_pictureOf is { } extra) { OpenPicture(extra); }
        };

        _strip.Chosen += (_, extra) =>
        {
            // One of those that do not fit here shows with the others.
            if (_strip.Has(extra)) { ShowPicture(extra); }
            else { OpenPicture(extra); }
        };

        _strip.AddAsked += (_, _) => AskToAdd(onlyPictures: true);
        Preview = new("Preview", preview, open: false);
        _sections.Children.AddRange([_machinesSection, _infoSection, _papersSection, _startupSection, _releasesSection, Preview]);
        _reviews.Changed += (_, _) => ShowAccept();
        _reviews.Asked += (_, asked) => ReviewAsked?.Invoke(this, (asked.Action, [asked.Item]));
        _info.Failed += why => Refused?.Invoke(this, why);

        // Beside the name, as the Machine pane has its own, so that it stays in place whatever the buttons say.
        _more = FlatButton.Icon("ellipsis", "More Actions…");
        _more.Margin = new Thickness(0, 15, 8, 0);
        _more.VerticalAlignment = VerticalAlignment.Top;
        _more.Focusable = true;
        _more.Click += (_, _) => OpenMenu();
        DockPanel.SetDock(_more, Dock.Right);
        _back = FlatButton.Icon("arrow-left", "Back to the Title");
        _back.Margin = new Thickness(Edge - 3, 15, 0, 0);
        _back.VerticalAlignment = VerticalAlignment.Top;
        _back.Focusable = true;
        _back.IsVisible = false;
        _back.Click += (_, _) => EndReview();
        DockPanel.SetDock(_back, Dock.Left);
        DockPanel top = new() { Children = { _more, _back, _name } };
        StackPanel head = new() { Children = { top, _by, _buttons } };
        DockPanel.SetDock(head, Dock.Top);
        _body = new()
        {
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
            Content = new StackPanel { Children = { _note, _pictureButton, _strip, _reviews, _sections } }
        };

        Children.AddRange([head, _body]);

        Show([], fit: null);
    }

    /// <summary>
    ///  Raised when a release is to be started in a new machine.
    /// </summary>
    internal event EventHandler<TitleEntry>? StartAsked;

    /// <summary>
    ///  Raised when a machine started from the title before is to be gone back to.
    /// </summary>
    internal event EventHandler<(TitleEntry Title, StartedMachine Machine)>? ContinueAsked;

    /// <summary>
    ///  Raised to insert a release in a drive.
    /// </summary>
    internal event EventHandler<(DriveFit Fit, TitleEntry Title)>? InsertAsked;

    /// <summary>
    ///  Raised to insert an image that is in no title in a drive.
    /// </summary>
    internal event EventHandler<(DriveFit Fit, string File)>? InsertFileAsked;

    /// <summary>
    ///  Raised to list what an image holds.
    /// </summary>
    internal event EventHandler<MediaItem>? ExploreAsked;

    /// <summary>
    ///  Raised to list what one of a release's images holds, which is asked for when it has several.
    /// </summary>
    internal event EventHandler<TitleEntry>? ExploreReleaseAsked;

    /// <summary>
    ///  Raised to compare one of a release's images with another.
    /// </summary>
    internal event EventHandler<TitleEntry>? CompareAsked;

    /// <summary>
    ///  Raised with images to compare in the image explorer.
    /// </summary>
    internal event EventHandler<IReadOnlyList<ComparedImage>>? CompareFilesAsked;

    /// <summary>
    ///  Raised to edit the title's details.
    /// </summary>
    internal event EventHandler<LibraryEntry>? EditAsked;

    /// <summary>
    ///  Raised to choose the machine that a release starts on, with the control to show the choices under.
    /// </summary>
    internal event EventHandler<(TitleEntry Release, Control At)>? MachineAsked;

    /// <summary>
    ///  Raised to have a release start with one of its images, by its id.
    /// </summary>
    internal event EventHandler<(TitleEntry Release, string Image)>? StartWithAsked;

    /// <summary>
    ///  Raised to compare one image of a title with another.
    /// </summary>
    internal event EventHandler<(TitleEntry Title, ComparedImage Image)>? CompareImageAsked;

    /// <summary>
    ///  Raised to open a cheat sheet, a manual or pictures.
    /// </summary>
    internal event EventHandler<IReadOnlyList<TitleExtra>>? ExtrasAsked;

    /// <summary>
    ///  Raised to show a title's pictures, with the one to start at.
    /// </summary>
    internal event EventHandler<(TitleEntry Title, TitleExtra Picture)>? PicturesAsked;

    /// <summary>
    ///  Raised to add pictures to a title, or also manuals and cheat sheets.
    /// </summary>
    internal event EventHandler<(TitleEntry Title, bool OnlyPictures)>? AddAsked;

    /// <summary>
    ///  Raised to take a manual or a cheat sheet out of its title.
    /// </summary>
    internal event EventHandler<TitleExtra>? RemoveAsked;

    /// <summary>
    ///  Occurs when a release's images, or one of them, are to be stored in another format.
    /// </summary>
    internal event EventHandler<LibraryEntry>? ConvertAsked;

    /// <summary>
    ///  Occurs when a release or an image is to be taken out of the library.
    /// </summary>
    internal event EventHandler<LibraryEntry>? RemoveEntryAsked;

    /// <summary>
    ///  Raised to accept, correct or clear details that wait to be reviewed.
    /// </summary>
    internal event EventHandler<(ReviewAction Action, IReadOnlyList<ReviewItem> Items)>? ReviewAsked;

    /// <summary>
    ///  Raised with why what was asked for cannot be done.
    /// </summary>
    internal event EventHandler<string>? Refused;

    /// <summary>
    ///  Gets or sets what the button of three dots offers, for the release that the buttons act on, or null for a row
    ///  that is no title.
    /// </summary>
    internal Func<TitleEntry?, IReadOnlyList<IReadOnlyList<TreeAction>>>? Menu { get; set; }

    /// <summary>
    ///  Gets the section that shows the preview.
    /// </summary>
    internal ViewSection Preview { get; }

    /// <summary>
    ///  Gets the details to review, with a check for each.
    /// </summary>
    internal ReviewBoxes Reviewed => _reviews;

    /// <summary>
    ///  Gets whether the title's details are reviewed in place of what is known of it.
    /// </summary>
    internal bool IsReviewing => _isReviewing;

    /// <summary>
    ///  Gets the last reading of a title, for the tour to wait for.
    /// </summary>
    internal Task Settled { get; private set; } = Task.CompletedTask;

    /// <summary>
    ///  Shows what is selected.
    /// </summary>
    /// <param name="selected">The rows.</param>
    /// <param name="fit">The drive that the titles are listed for, or null.</param>
    internal void Show(IReadOnlyList<MediaItem> selected, DriveFit? fit)
    {
        IsHitTestVisible = true;
        MediaItem? item = selected.Count == 1 ? selected[0] : null;
        if (_isReviewing)
        {
            // The same row again is after a change, which can have left a release with nothing to review.
            if (item?.Entry is { } reviewed && item.Key == _item?.Key)
            {
                (_item, _fit) = (item, fit);
                Settled = ReadReviews(reviewed);
                return;
            }

            LeaveReview();
        }

        if (selected.Count != 0 && selected.All(each => each.ReviewKey is not null))
        {
            ShowReviews(selected, item);
            return;
        }

        _toReview = [];
        _reviews.Show([]);
        if (_sections.IsVisible && item is not null && ReferenceEquals(item, _item) && fit == _fit) { return; }

        // By the title that is drawn, as the one selected before may not have been read yet.
        bool isSame = item?.Entry is { } now && TitleKey(now) == _titleShown;
        (_item, _fit, _selected) = (item, fit, selected.Count);
        _several = selected.Count > 1 ? selected : [];
        _reading?.Cancel();
        _reading = null;
        if (!isSame) { _primary = null; }
        if (item?.Entry is not { } entry)
        {
            _listing = null;
            _release = null;
            ShowOther();
            return;
        }

        ShowTitle(entry, isSame);
    }

    /// <summary>
    ///  Keeps what is shown, which does nothing until <see cref="Show"/> has what is selected.
    /// </summary>
    internal void Wait() => IsHitTestVisible = false;

    // The rest is read, and what is of the title before does nothing until then.
    private void ShowTitle(TitleEntry entry, bool isSame)
    {
        _reading?.Cancel();
        string by = LibraryTitles.By(entry.Title);
        ShowName(entry.Name, by.Length == 0 ? entry.Library.Name : by);
        _note.IsVisible = false;
        Works(isSame);
        _buttons.IsVisible = _sections.IsVisible = _more.IsVisible = true;
        _reading = new();
        Settled = Read(entry, _reading.Token);
    }

    /// <summary>
    ///  Shows the drives again when the machine shown has others now.
    /// </summary>
    internal void FollowMachine()
    {
        if (_item is null || _fit is not null || _isReviewing || _item.Reviews.Count != 0) { return; }
        IReadOnlyList<DriveFit> now = _drives();
        if (now.Count == _drivesShown.Count && now.Zip(_drivesShown).All(pair => pair.First.IsSame(pair.Second)))
        {
            return;
        }

        if (_release is not null)
        {
            ShowButtons();
            ShowReleases();
        }
        else if (_item.Entry is null) { ShowOther(); }
    }

    /// <summary>
    ///  Does what the first button does, once what is selected is read.
    /// </summary>
    /// <returns>When it is asked for.</returns>
    internal async Task Press()
    {
        MediaItem? item = _item;
        await Settled;
        if (item != _item || _primary is not { } primary) { return; }
        if (primary.Blocked is { } why) { Refused?.Invoke(this, why); }
        else { primary.Press(); }
    }

    private static string TitleKey(TitleEntry entry) => TitleEntry.KeyOf(entry.Library.Root, LibraryTitles.Text(entry.Title, "id"));

    private async Task Read(TitleEntry entry, CancellationToken cancellation)
    {
        MediaListing listing;
        try
        {
            await Task.Delay(s_settle, cancellation);
            listing = await Task.Run(() => entry.Open().List(cancellation), cancellation);
        }
        catch (OperationCanceledException)
        {
            return;
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            if (cancellation.IsCancellationRequested) { return; }
            _listing = null;
            _release = null;
            _primary = null;
            _titleShown = null;
            _buttons.IsVisible = _sections.IsVisible = _more.IsVisible = false;
            HidePictures();
            ShowNote(exception.Message);
            return;
        }

        if (cancellation.IsCancellationRequested) { return; }
        string? chosen = _release?.Key;
        _listing = listing;
        _titleShown = TitleKey(entry);
        _release = Choose(entry, listing.Items, chosen);
        string? image = ImageKey;
        _image = image is null || _release?.Entry?.Release is not { } its
            ? null
            : LibraryTitles.Images(its).FirstOrDefault(each => KeyOf(each) == image);

        Works(does: true);
        ShowPictures();
        ShowButtons();
        ShowSections();
    }

    // The release that the buttons act on at first: the one selected, or the one chosen before; one that fits the drive;
    // the one last used; or the first that starts.
    private MediaItem? Choose(TitleEntry entry, IReadOnlyList<MediaItem> releases, string? chosen)
    {
        // Read again, the row selected is not chosen anew over the release chosen here since.
        bool isAgain = _chosenFor == entry.Key;
        _chosenFor = entry.Key;
        MediaItem? same = releases.FirstOrDefault(release => release.Key == chosen);
        if (isAgain && same is not null) { return same; }
        if (entry.Release is not null && releases.FirstOrDefault(release => release.Key == entry.Key) is { } selected)
        {
            return selected;
        }

        if (same is not null) { return same; }
        if (_fit is not null && releases.FirstOrDefault(Fits) is { } fitting) { return fitting; }
        string? last = entry.Machines.FirstOrDefault()?.Title.Release;
        return releases.FirstOrDefault(release => release.Entry?.Startable is { } id && id == last)
            ?? releases.FirstOrDefault(release => release.Problem is null)
            ?? releases.FirstOrDefault();
    }

    private bool Fits(MediaItem release) => _fit is null || (release.Entry is { } entry && _fit.ImagesOf(entry).Count != 0);

    private void ShowName(string name, string by)
    {
        _name.Text = name;
        _by.Text = by;
        _by.IsVisible = by.Length != 0;
    }

    private void ShowNote(string? note)
    {
        _note.Text = note;
        _note.IsVisible = !string.IsNullOrEmpty(note);
    }

    // The buttons for the release chosen: what to do first, then the other things, then the rest behind the dots.
    private void ShowButtons()
    {
        _primary = null;
        _buttons.Children.Clear();
        if (_release?.Entry is not { } entry) { return; }
        List<FlatButton> start = [];
        bool first = _fit is null;
        if (entry.Machines is [{ } last, ..])
        {
            FlatButton again = Worded("play", $"Continue {last.Name}", first, $"Go back to {last.Name}, with what you saved in it");
            again.Click += (_, _) => ContinueAsked?.Invoke(this, (entry, last));
            FlatButton anew = Worded(icon: null, "Start New", primary: false, "Start it in a new machine");
            anew.Click += (_, _) => StartAsked?.Invoke(this, entry);
            anew.Blocked = _release.Problem;
            start.AddRange([again, anew]);
        }
        else
        {
            string text = entry.Start is { } starts ? $"Start on {starts.Machine.Label}" : "Start";
            FlatButton begin = Worded("play", text, first, $"{text} (Ctrl+Enter)");
            begin.Click += (_, _) => StartAsked?.Invoke(this, entry);
            begin.Blocked = _release.Problem;
            start.Add(begin);
        }

        _drivesShown = _drives();
        string? file = LibraryTitles.Text(_image ?? [], "file");
        Control insert = Insert(
            [.. FitsOf(entry, file)],
            drive =>
            {
                if (file is null) { InsertAsked?.Invoke(this, (drive, entry)); }
                else { InsertFileAsked?.Invoke(this, (drive, file)); }
            },
            file is null ? "this release" : "this image",
            primary: !first);

        if (first)
        {
            _buttons.Children.AddRange(start);
            _buttons.Children.Add(insert);
            _primary = start[0];
        }
        else
        {
            _buttons.Children.Add(insert);
            _buttons.Children.AddRange(start);
        }

        int images = file is null ? entry.Images.Count : 1;
        FlatButton explore = Worded(icon: null, "Explore Files", primary: false, images > 1
            ? "Show the files on one of its images in the image explorer"
            : "Show the files on it in the image explorer");

        explore.Blocked = images == 0 ? "The library does not have this release's images" : null;
        explore.Click += (_, _) =>
        {
            if (file is null) { ExploreReleaseAsked?.Invoke(this, entry); }
            else { ExploreFile(file); }
        };

        _buttons.Children.Add(explore);
    }

    // A button that inserts in the first drive that fits, with another beside it for the rest when there are several.
    private Control Insert(IReadOnlyList<DriveFit> fits, Action<DriveFit> insert, string what, bool primary)
    {
        string text = fits is [{ } drive, ..] ? $"Insert in {drive.Name}" : _fit is { } wanted ? $"Insert in {wanted.Name}" : "Insert";
        FlatButton button = Worded(icon: null, text, primary, fits.Count == 0 ? text : $"{text} of {_machine()}");
        if (primary) { _primary = button; }
        if (fits.Count == 0)
        {
            button.Blocked = _fit is null ? $"{_machine()} has no drive that takes {what}" : $"{_fit.Name} doesn't take {what}";
            return button;
        }

        button.Click += (_, _) => insert(fits[0]);
        if (fits.Count == 1) { return button; }
        FlatButton other = new(
            Codicon.Create("chevron-down", primary ? Palette.ButtonText : Palette.SecondaryButtonText),
            "Insert in Another Drive",
            primary ? Palette.Button : Palette.SecondaryButton,
            primary ? Palette.ButtonHover : Palette.SecondaryButtonHover)
        {
            Height = 26, Padding = new Thickness(3, 0), CornerRadius = new CornerRadius(0, 2, 2, 0)
        };

        other.Click += (_, _) => ViewTree.Menu(
        [
            [.. fits.Select(fit => new TreeAction(Icon: null, $"Insert in {fit.Name}", () => insert(fit)))]
        ]).Open(other);

        button.CornerRadius = new CornerRadius(2, 0, 0, 2);
        return new StackPanel { Orientation = Orientation.Horizontal, Spacing = 1, Children = { button, other } };
    }

    // What is of the title before is not offered while this one is read.
    private void OpenMenu()
    {
        if (!_buttons.IsHitTestVisible || Menu?.Invoke(_release?.Entry) is not { } groups) { return; }
        ContextMenu menu = ViewTree.Menu(groups);
        menu.Placement = PlacementMode.BottomEdgeAlignedRight;
        menu.Open(_more);
    }

    private void AskToAdd(bool onlyPictures)
    {
        if (_listing?.Header?.Entry is not { } title) { return; }

        // A picture is of the release that shows, where there are several.
        TitleEntry to = onlyPictures && _listing.Items.Count > 1 && _release?.Entry is { } release ? release : title;
        AddAsked?.Invoke(this, (to, onlyPictures));
    }

    // A title's sections. Those with nothing in them are left out.
    private void ShowSections()
    {
        if (_listing is not { Header: { Entry: { } title } header } listing) { return; }
        IReadOnlyList<StartedMachine> machines = title.Machines;
        List<TreeNode> continued =
        [
            .. machines.Take(MostMachines).Select(machine => new TreeNode
            {
                Id = $"machine/{machine.Path}",
                Label = machine.Name,
                Icon = "machine",
                Tooltip = $"Continue {Tip.Escape(machine.Name)}",
                Command = () => ContinueAsked?.Invoke(this, (title, machine))
            })
        ];

        if (machines.Count > MostMachines)
        {
            continued.Add(new()
            {
                Id = "machine/more", Label = $"{machines.Count - MostMachines} more in the Machine Library", Dim = true
            });
        }

        _machinesSection.IsVisible = machines.Count > 1;
        _machinesSection.SetBadge(machines.Count, "Machines started from this title");
        _machineTree.Show(continued);

        _edit.IsVisible = header.Edits is { } edits && !LibraryFolders.IsReadOnly(edits.Library.Root);
        ShowInfo(title);

        int fit = listing.Items.Count(Fits);
        _releasesSection.IsVisible = true;
        _releasesSection.SetBadge(listing.Items.Count, _fit is { } drive ? $"{fit} of {listing.Items.Count} fit {drive.Name}" : "Releases");
        ShowReleases();
        ShowStartup();

        bool isReadOnly = LibraryFolders.IsReadOnly(title.Library.Root);
        List<TitleExtra> papers =
        [
            .. header.Extras.Where(extra => extra.Type != ExtraType.Picture).OrderBy(extra => extra.Kind == LibraryExtras.CheatSheet)
        ];

        _papersSection.IsVisible = papers.Count != 0 || !isReadOnly;
        _papersSection.SetBadge(papers.Count, "Manuals and cheat sheets");
        _papersSection.SetMessage(papers.Count == 0 ? "None yet." : null);
        _addPaper.IsVisible = !isReadOnly;
        _paperBox.IsVisible = papers.Count != 0;
        _paperTree.Show([.. papers.Select(extra => PaperNode(extra, isReadOnly))]);
    }

    // Lists the title's releases, whose images name the drives they can be inserted in.
    private void ShowReleases()
    {
        _drivesShown = _drives();
        _releaseTree.Show([.. (_listing?.Items ?? []).Select(ReleaseNode)]);
        _releaseTree.Mark(ImageKey ?? _release?.Key);
    }

    private TreeNode ReleaseNode(MediaItem release)
    {
        bool fits = Fits(release);
        int images = release.Entry?.Images.Count ?? 0;
        List<JsonObject> all = [.. LibraryTitles.Images(release.Entry?.Release ?? [])];
        string formats = string.Join(", ", all.Select(FormatOf).Distinct());
        List<TreeAction> shows = [];
        if (images != 0 && release.Entry is { } shown)
        {
            shows.Add(new(Icon: null, images == 1 ? "Explore Files" : "Explore Files…", () => ExploreReleaseAsked?.Invoke(this, shown)));
            shows.Add(new(Icon: null, "Compare With…", () => CompareAsked?.Invoke(this, shown)));
        }

        List<TreeAction> changes = release.Entry is { } changed
            ? ChangesOf(changed, changed.Release, LibraryTitles.ReleaseKeys, release.Name, canConvert: images != 0)
            : [];

        string? says = !fits ? $"Doesn't fit {_fit?.Name}" : release.Problem is null ? null : "Can't start";
        return new TreeNode
        {
            Id = release.Key ?? release.Name,
            Label = release.Name,
            Detail = says is null ? formats : formats.Length == 0 ? says : $"{says} · {formats}",
            Trailing = all.Count > 1 ? $"{all.Count:N0} images" : null,
            State = all.Count > 1 ? TreeState.Collapsed : TreeState.None,
            Children = all.Count > 1 && release.Entry is { } several ? [.. all.Select(image => ImageNode(release, several, image))] : [],
            Icon = release.Problem is null ? "save" : "warning",
            IconColour = release.Problem is null ? Palette.Icon : Palette.Seeking,
            Dim = !fits,
            Tooltip = release.Problem is { } problem ? Tip.Escape(problem) : null,
            Command = () => Select(release, image: null),
            Menu = [shows, changes]
        };
    }

    // What changes how a library has a release or an image.
    private List<TreeAction> ChangesOf(TitleEntry title, JsonObject? entry, IReadOnlyList<string> keys, string name, bool canConvert)
    {
        if (entry is null || LibraryFolders.IsReadOnly(title.Library.Root)) { return []; }
        LibraryEntry changed = new(title.Library, entry, keys, name);
        List<TreeAction> actions = [new(Icon: null, "Remove from Library…", () => RemoveEntryAsked?.Invoke(this, changed))];
        if (canConvert)
        {
            actions.Insert(0, new(Icon: null, "Convert Image Format…", () => ConvertAsked?.Invoke(this, changed)));
        }

        return actions;
    }

    // Such as WOZ, or WOZ.GZ for one that is stored compressed.
    private static string FormatOf(JsonObject image)
    {
        string path = LibraryTitles.Text(image, "path") ?? "";
        return $"{PackedImage.KindOf(path).TrimStart('.')}{(PackedImage.IsCompressed(path) ? ".gz" : "")}".ToUpperInvariant();
    }

    private static string KeyOf(JsonObject image) => $"image/{LibraryTitles.Text(image, "id") ?? LibraryTitles.Text(image, "path")}";

    private string? ImageKey => _image is { } image ? KeyOf(image) : null;

    // One of a release's images. The buttons that are of an image act on the one chosen.
    private TreeNode ImageNode(MediaItem release, TitleEntry entry, JsonObject image)
    {
        string? file = LibraryTitles.Text(image, "file");
        string name = LibraryTitles.Place(image) ?? System.IO.Path.GetFileName(LibraryTitles.Text(image, "path") ?? "");
        List<DriveFit> fits = file is null ? [] : [.. FitsOf(entry, file)];
        List<TreeAction> insert = file is null
            ? []
            : [.. fits.Select(fit => new TreeAction(Icon: null, $"Insert in {fit.Name}", () => InsertFileAsked?.Invoke(this, (fit, file))))];

        ComparedImage? compared = file is null ? null : ComparedImage.Of($"{entry.Label}, {name}", file);
        TitleEntry whole = entry with { Release = null };
        return new TreeNode
        {
            Id = KeyOf(image),

            // Another machine's drives can have the same names.
            RefreshKey = string.Join('|', fits.Select(fit => $"{fit.Owner}/{fit.Id}").Prepend(file)),
            Label = name,
            Trailing = FormatOf(image),
            Icon = "save",
            Dim = file is null,
            Tooltip = file is null ? "The library does not have this image" : Tip.Escape(System.IO.Path.GetFileName(file)),
            Command = () => Select(release, image),
            Menu = file is null || compared is null
                ? [ChangesOf(entry, image, LibraryTitles.ImageKeys, name, canConvert: false)]
                :
                [
                    [
                        new(Icon: null, "Explore Files", () => ExploreFile(file)),
                        new(Icon: null, "Compare With…", () => CompareImageAsked?.Invoke(this, (whole, compared)))
                    ],
                    insert,
                    LibraryTitles.Text(image, "id") is { } id && !LibraryFolders.IsReadOnly(entry.Library.Root)
                        ? [new(Icon: null, "Start with This Image", () => StartWithAsked?.Invoke(this, (entry, id)))]
                        : [],
                    ChangesOf(entry, image, LibraryTitles.ImageKeys, name, canConvert: true)
                ]
        };
    }

    private void Select(MediaItem release, JsonObject? image)
    {
        // What shows above the rows changes with the one chosen, which stays where it was pressed.
        string? key = image is null ? release.Key : KeyOf(image);
        double? was = Top();

        // The row can be from before the title was last read.
        bool isOther = _release?.Key != release.Key;
        (_release, _image) = (_listing?.Items.FirstOrDefault(each => each.Key == release.Key) ?? release, image);
        if (isOther)
        {
            // Another release is known by a picture of its own.
            _pictureOf = null;
            ShowPictures();
        }

        if (key is not null && image is null) { _releaseTree.Expand(key); }
        ShowButtons();
        if (_listing?.Header?.Entry is { } title) { ShowInfo(title); }
        ShowStartup();
        _body.UpdateLayout();
        if (was is { } before && Top() is { } now)
        {
            _body.Offset = new(_body.Offset.X, Math.Max(0, _body.Offset.Y + now - before));
        }

        double? Top() => _releaseTree.RowOf(key)?.TranslatePoint(point: default, _body)?.Y;
    }

    private void ExploreFile(string file) => ExploreAsked?.Invoke(this, new(MediaItemKind.Image, System.IO.Path.GetFileName(file))
    {
        LocalPath = file, Open = () => MediaLocation.Of(file)
    });

    // The drives that take a release, or one of its images.
    private IEnumerable<DriveFit> FitsOf(TitleEntry entry, string? file) => (_fit is { } only ? [only] : _drivesShown)
        .Where(drive => drive.ImagesOf(entry).Any(image => file is null || image.File == file));

    private void ShowInfo(TitleEntry title)
    {
        JsonObject? release = _release?.Entry?.Release;
        List<InfoRow> rows = [];
        Add("Kind", title.Title["kind"]);
        if (LibraryTitles.Text(title.Title, "developer") != LibraryTitles.Text(title.Title, "publisher"))
        {
            Add("Developer", title.Title["developer"]);
        }

        string? version = LibraryTitles.Text(release ?? [], "version");
        string? language = LibraryTitles.Text(release ?? [], "language");
        Add(version is null ? "Language" : "Version", version is null || language is null ? version ?? language : $"{version}, {language}");
        Add("Needs", release?["system"] ?? title.Title["system"]);
        Add("Tags", release?["tags"] ?? title.Title["tags"]);
        AddOrigin(LibraryTitles.Text(release ?? [], "origin") ?? LibraryTitles.Text(title.Title, "origin"));
        Add("Rights", release?["rights"] ?? title.Title["rights"]);
        rows.Add(new("Library", title.Library.Name, title.Library.Zip ?? title.Library.Root));
        Add("Notes", title.Title["notes"]);
        Add("Release", release?["notes"]);
        int toReview = LibraryEditor.Within(title.Title).Sum(entry => LibraryEditor.Unreviewed(entry).Count());
        if (toReview != 0)
        {
            (Action, string)? review = LibraryFolders.IsReadOnly(title.Library.Root) ? null : (StartReview, "Review them here");
            rows.Add(new("To review", Details(toReview), File: null) { Act = review });
        }

        _infoSection.IsVisible = true;
        _info.Show(rows);

        // A web address shows by its site, as the whole can be long. Only those of the web are opened.
        void AddOrigin(string? origin)
        {
            Uri? page = Uri.TryCreate(origin, UriKind.Absolute, out Uri? parsed) && parsed.Scheme is "http" or "https" ? parsed : null;
            if (page is null) { Add("From", origin); }
            else { rows.Add(new("From", page.Host, File: null) { Page = page }); }
        }

        void Add(string name, JsonNode? value)
        {
            string text = value is JsonArray several ? string.Join(", ", LibraryTitles.Texts(several)) : value?.ToString() ?? "";
            if (text.Length != 0) { rows.Add(new(name, char.ToUpperInvariant(text[0]) + text[1..], File: null)); }
        }
    }

    // How the release chosen starts: its machine, what is in the drives, the settings it changes, and what is typed.
    private void ShowStartup()
    {
        _startupSection.IsVisible = _release?.Entry is not null;
        if (_release?.Entry is not { Release: { } release } entry) { return; }
        (Action<Control>, string)? pick = LibraryFolders.IsReadOnly(entry.Library.Root) ? null : (PickMachine, "Choose the machine that Start uses");
        List<JsonObject> starts = [.. LibraryTitles.Starts(release)];
        List<InfoRow> rows = [];
        if (entry.Start is { } start)
        {
            rows.Add(new("Machine", start.Machine.Label, File: null) { Pick = pick });
            string[] images = [.. LibraryTitles.Texts(starts.FirstOrDefault()?["images"])
                .Select(id => LibraryTitles.Images(release).FirstOrDefault(image => LibraryTitles.Text(image, "id") == id))
                .OfType<JsonObject>()
                .Select(image => LibraryTitles.Place(image) ?? System.IO.Path.GetFileName(LibraryTitles.Text(image, "path") ?? ""))];

            if (images.Length != 0)
            {
                rows.Add(new(images.Length == 1 ? "Drive" : "Drives", string.Join(", ", images), File: null));
            }

            foreach ((string option, JsonNode? value) in starts.FirstOrDefault()?["settings"] as JsonObject ?? [])
            {
                MachineChoice? choice = LibraryStart.Settings(start.Machine).FirstOrDefault(each => each.Option == option);
                string text = value?.ToString() ?? "";
                ChoiceValue? chosen = (choice?.Values ?? [])
                    .FirstOrDefault(each => string.Equals(MachineCatalog.Node(each.Value).ToString(), text, StringComparison.OrdinalIgnoreCase));

                rows.Add(new(choice?.Label ?? option, chosen?.Label ?? text, File: null));
            }

            string typed = string.Join("\n", (start.Script?.Steps ?? []).Select(step => step.Text?.Trim()).Where(text => !string.IsNullOrEmpty(text)));
            rows.Add(new("Types", typed.Length == 0 ? "Nothing. It starts by itself." : typed, File: null));
        }
        else if (_release.Problem is { } problem)
        {
            rows.Add(new("Problem", problem, File: null));
            if (pick is not null) { rows.Add(new("Machine", "Choose…", File: null) { Pick = pick }); }
        }

        if (starts.Count > 1)
        {
            rows.Add(new("Also", string.Join(", ", starts.Skip(1).Select(each => LibraryTitles.Text(each, "name"))), File: null));
        }

        _startup.Show(rows);
    }

    // Whether what shows does something, which it does not while it is of the title before.
    private void Works(bool does) =>
        _pictureButton.IsHitTestVisible = _strip.IsHitTestVisible = _buttons.IsHitTestVisible = _sections.IsHitTestVisible = does;

    /// <summary>
    ///  Gets whether what shows under Startup is of a release.
    /// </summary>
    /// <param name="entry">The release.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsStartOf(TitleEntry entry) => _release?.Entry?.Startable is { } shown && shown == entry.Startable;

    private void PickMachine(Control at)
    {
        if (_release?.Entry is { } entry) { MachineAsked?.Invoke(this, (entry, at)); }
    }

    // Details to review: those of the row selected, or only the button to accept them where several rows are.
    private void ShowReviews(IReadOnlyList<MediaItem> selected, MediaItem? item)
    {
        _reading?.Cancel();
        _reading = null;

        // Another release's details start at the top, so that none is accepted unseen.
        if (item?.ReviewKey != _item?.ReviewKey) { _body.Offset = default; }
        (_item, _selected, _listing, _release) = (item, selected.Count, null, null);
        _titleShown = null;
        HidePictures();
        _sections.IsVisible = _more.IsVisible = false;
        _buttons.IsVisible = true;
        Works(does: true);
        _toReview = [.. selected.SelectMany(each => each.Reviews)];
        string[] of = [item?.Type ?? "", item?.Amount ?? ""];
        ShowName(item?.Name ?? $"{selected.Count:N0} selected", string.Join(" · ", of.Where(text => text.Length != 0)));

        _reviews.Show(item?.Reviews ?? []);
        ShowAccept();
    }

    private static string Details(int count) => $"{count:N0} {(count == 1 ? "detail" : "details")}";

    // Reviews the title's details here, from the release chosen.
    private void StartReview()
    {
        if (_item?.Entry is not { } entry) { return; }
        _isReviewing = true;
        _reviewRows = [];
        _reviewAt = _release?.Entry?.Release is { } release ? $"review/{entry.Library.Root}/{LibraryTitles.Text(release, "id")}" : null;
        Settled = ReadReviews(entry);
    }

    private void LeaveReview()
    {
        _isReviewing = false;
        _reviewRows = [];
        _reviewAt = null;
        _accepted = null;
        _back.IsVisible = false;
        _name.Margin = new Thickness(Edge, 12, 8, 0);
    }

    /// <summary>
    ///  Stays at the release under review when it is read again, as what was accepted before is not what changes it.
    /// </summary>
    internal void ForgetAccept() => _accepted = null;

    private void EndReview()
    {
        LeaveReview();
        if (_item?.Entry is not { } entry) { return; }
        _toReview = [];
        _reviews.Show([]);
        _body.Offset = default;
        ShowTitle(entry, isSame: false);
    }

    private async Task ReadReviews(TitleEntry entry)
    {
        _reading?.Cancel();
        CancellationTokenSource reading = _reading = new();
        ReviewLocation place = new(entry.Library.Root, LibraryTitles.Text(entry.Title, "id"), entry.Name);
        MediaListing listing;
        try
        {
            listing = await Task.Run(() => place.List(reading.Token), reading.Token);
        }
        catch (OperationCanceledException)
        {
            return;
        }

        if (reading.IsCancellationRequested) { return; }
        if (listing.Problems.Count != 0) { Refused?.Invoke(this, string.Join("\n", listing.Problems)); }

        // What is left of a row whose details were accepted is for later, so the one after it shows. One whose details
        // could not be accepted has more, and stays.
        if (_accepted is { } accepted && accepted.Key == _reviewAt)
        {
            _accepted = null;
            int left = listing.Items.FirstOrDefault(row => row.ReviewKey == accepted.Key)?.Reviews.Count ?? 0;
            if (left <= accepted.Left) { _reviewAt = NextReview?.ReviewKey; }
        }

        // A row that has nothing left is not there any more, and the one after it takes its place.
        string? at = _reviewRows.SkipWhile(row => row.ReviewKey != _reviewAt)
            .Select(row => row.ReviewKey)
            .Prepend(_reviewAt)
            .FirstOrDefault(key => listing.Items.Any(row => row.ReviewKey == key));

        bool isFirst = _reviewRows.Count == 0;
        _reviewRows = listing.Items;
        if ((listing.Items.FirstOrDefault(row => row.ReviewKey == at) ?? (isFirst ? listing.Items.FirstOrDefault() : null)) is { } shown)
        {
            ShowReview(shown);
        }
        else
        {
            EndReview();
        }
    }

    // One release's details, or the title's own, in place of the title's sections.
    private void ShowReview(MediaItem row)
    {
        if (row.ReviewKey != _reviewAt || !_back.IsVisible) { _body.Offset = default; }
        _reviewAt = row.ReviewKey;
        _titleShown = null;
        HidePictures();
        _sections.IsVisible = _more.IsVisible = false;
        _buttons.IsVisible = _buttons.IsHitTestVisible = _back.IsVisible = true;
        _name.Margin = new Thickness(4, 12, 8, 0);
        ShowName(row.Name, $"{Details(_reviewRows.Sum(each => each.Reviews.Count))} left in this title");
        _toReview = row.Reviews;
        _reviews.Show(row.Reviews);
        ShowAccept();
    }

    // Goes on to the row after the one shown, or back to the title after the last.
    private void SkipReview()
    {
        if (NextReview is { } next) { ShowReview(next); }
        else { EndReview(); }
    }

    private MediaItem? NextReview => _reviewRows.SkipWhile(row => row.ReviewKey != _reviewAt).Skip(1).FirstOrDefault();

    private void ShowAccept()
    {
        if (_toReview.Count == 0) { return; }
        IReadOnlyList<ReviewItem> right = _reviews.Checked(_toReview);
        ShowNote(_item is null ? null : right.Count == 0 ? "Tick what is right." : "Untick what you want to come back to.");
        string text = right.Count != _toReview.Count
            ? $"Accept {right.Count:N0} of {_toReview.Count:N0}"
            : right.Count == 1 ? "Accept" : $"Accept All {right.Count:N0}";

        FlatButton accept = Worded(icon: null, text, primary: true, "What is ticked is right (Ctrl+Enter)");
        accept.Blocked = right.Count == 0 ? "Tick what is right first" : null;
        accept.Click += (_, _) =>
        {
            if (_isReviewing && _reviewAt is { } key) { _accepted = (key, _toReview.Count - right.Count); }
            ReviewAsked?.Invoke(this, (ReviewAction.Accept, right));
        };

        _buttons.Children.Clear();
        _buttons.Children.Add(accept);
        if (_isReviewing)
        {
            FlatButton skip = Worded(icon: null, "Skip", primary: false, NextReview is { } next
                ? $"Leave these for later, and go on to {next.Name}"
                : "Leave these for later, and go back to the title");

            skip.Click += (_, _) => SkipReview();
            _buttons.Children.Add(skip);
        }

        _primary = accept;
    }

    // What is selected when that is no title: an image or a folder, several rows, or nothing.
    private void ShowOther()
    {
        _titleShown = null;
        HidePictures();
        ShowNote(note: null);
        _buttons.Children.Clear();
        _primary = null;
        Works(does: true);
        _machinesSection.IsVisible = _releasesSection.IsVisible = _startupSection.IsVisible = _papersSection.IsVisible = false;
        _edit.IsVisible = false;
        if (_item is not { } item)
        {
            _buttons.IsVisible = _sections.IsVisible = _more.IsVisible = false;
            ShowName(_selected == 0 ? "" : $"{_selected:N0} selected", "");
            if (_selected == 0) { ShowNote("Select a title or an image to see its details."); }
            else { ShowCompare(); }
            return;
        }

        _sections.IsVisible = true;
        string? folder = item.LocalPath is { } path ? System.IO.Path.GetDirectoryName(path) : null;
        ShowName(item.Name, folder is null ? item.Type : System.IO.Path.GetFileName(folder));
        List<InfoRow> rows = [];
        if (item.Untitled is { } untitled)
        {
            ShowName(item.Name, "Not in a title");
            if (untitled.Platform is { } platform) { rows.Add(new("Platform", platform, File: null)); }
            if (untitled.Holds is { } holds) { rows.Add(new("Holds", holds, File: null)); }
        }

        if (item.Size is { } size) { rows.Add(new("Size", $"{size:N0} bytes", File: null)); }
        string kind = item.Kind == MediaItemKind.Folder ? "Folder" : "File";
        if (item.Untitled is { } image)
        {
            if (image.Folder.Length != 0) { rows.Add(new("Folder", image.Folder, item.LocalPath)); }
            rows.Add(new("Library", image.Library.Name, image.Library.Zip ?? image.Library.Root));
        }
        else if (item.LocalPath is { } file)
        {
            rows.Add(new(kind, file, file));
        }

        if (item.Problem is { } problem) { ShowNote(problem); }
        _infoSection.IsVisible = rows.Count != 0;
        _info.Show(rows);
        _buttons.IsVisible = item is { Kind: MediaItemKind.Image, LocalPath: not null };
        _more.IsVisible = _buttons.IsVisible;
        if (!_buttons.IsVisible || item.LocalPath is not { } taken) { return; }
        _drivesShown = _drives();
        _buttons.Children.Add(Insert(
            [.. (_fit is { } only ? [only] : _drivesShown).Where(drive => drive.Takes(taken))],
            drive => InsertFileAsked?.Invoke(this, (drive, taken)),
            "this image",
            primary: true));

        FlatButton explore = Worded(icon: null, "Explore Files", primary: false, "Show the files on it in the image explorer (Enter)");
        explore.Click += (_, _) => ExploreAsked?.Invoke(this, item);
        _buttons.Children.Add(explore);
    }

    // Several titles, releases or images can be compared, by the first image of each.
    private void ShowCompare()
    {
        if (_several.Any(each => each.Entry is null && each.Kind != MediaItemKind.Image)) { return; }
        FlatButton compare = Worded(icon: null, "Compare Files", primary: true, "Show what differs between them in the image explorer");
        compare.Blocked = _several.Count > MostCompared ? $"Select {MostCompared} or fewer to compare them" : null;
        List<ComparedImage> images = compare.Blocked is null ? MediaWindow.Compared(_several) : [];
        if (compare.Blocked is null && images.Count < 2) { return; }
        ShowName(
            $"{_selected:N0} selected",
            compare.Blocked is { } why ? $"{why}." : string.Join(", ", images.Select(image => image.Name)));

        compare.Click += (_, _) => CompareFilesAsked?.Invoke(this, images);
        _buttons.Children.Add(compare);
        _buttons.IsVisible = true;
        _primary = compare;
    }

    // Shows a title's pictures: the one it is known by large, or the one chosen before of the same title.
    private void ShowPictures()
    {
        TitleEntry? title = _listing?.Header?.Entry;
        bool adds = title is not null && !LibraryFolders.IsReadOnly(title.Library.Root);
        IReadOnlyList<TitleExtra> all = TitleExtra.PicturesOf(_listing?.Header?.Extras ?? []);

        // Those of the title itself, and of the release chosen, whose own come first where there are others.
        bool isOne = _listing?.Items.Count <= 1;
        HashSet<string?> own = [.. LibraryTitles.Extras(_release?.Entry?.Release ?? []).Select(extra => LibraryTitles.Text(extra, "id"))];
        List<TitleExtra> pictures =
        [
            .. all.Where(each => isOne || each.Edition is null || own.Contains(IdOf(each))).OrderBy(each => !isOne && each.Edition is null)
        ];

        _hasPictures = all.Count != 0;
        _strip.IsVisible = pictures.Count > 1 || adds;
        _strip.Show(pictures, adds, MostPictures);
        ShowPicture(pictures.FirstOrDefault(each => IdOf(each) == IdOf(_pictureOf)) ?? pictures.FirstOrDefault());

        static string? IdOf(TitleExtra? extra) => extra is null ? null : LibraryTitles.Text(extra.Extra, "id");
    }

    private void HidePictures()
    {
        _hasPictures = false;
        _strip.IsVisible = false;
        ShowPicture(extra: null);
    }

    // Shows one large once it is read. Its place is always as high, so that what is under it stays in place.
    private async void ShowPicture(TitleExtra? extra)
    {
        _strip.Mark(extra);
        if (extra is not null && extra == _pictureOf) { return; }
        _pictureOf = extra;

        // Its place stays while another release has pictures, so that the rows do not move from one to the next.
        _pictureButton.IsVisible = extra is not null || _hasPictures;
        _pictureButton.IsHitTestVisible = extra is not null;
        if (extra is null)
        {
            _picture.Content = _hasPictures ? Said("No pictures of this release.") : null;
            return;
        }

        // Twice as large as it shows, for a screen of twice the pixels.
        Bitmap? picture = await PictureCache.Read(extra, PictureHeight * 4);
        if (_pictureOf != extra) { return; }
        if (picture is null)
        {
            _picture.Content = Said("The picture can't be read.");
            return;
        }

        Image image = new() { Source = picture, Stretch = Stretch.Uniform };
        RenderOptions.SetBitmapInterpolationMode(image, BitmapInterpolationMode.HighQuality);
        AutomationProperties.SetName(image, extra.Name);
        _picture.Content = image;

        static TextBlock Said(string what)
        {
            TextBlock said = Label(12, Palette.Dim);
            said.Text = what;
            said.HorizontalAlignment = HorizontalAlignment.Center;
            return said;
        }
    }

    private void OpenPicture(TitleExtra extra)
    {
        if (_listing?.Header?.Entry is { } title) { PicturesAsked?.Invoke(this, (title, extra)); }
    }

    private TreeNode PaperNode(TitleExtra extra, bool isReadOnly) => new()
    {
        Id = LibraryTitles.Text(extra.Extra, "id") ?? extra.Path,
        Label = LibraryExtras.NameOf(extra.Extra),
        Description = extra.Edition,
        Icon = extra.Type == ExtraType.Pdf ? "file-pdf" : "file-text",
        Tooltip = Tip.Escape(extra.Path),
        Command = () => ExtrasAsked?.Invoke(this, [extra]),
        Menu =
        [
            [new(Icon: null, "Open", () => ExtrasAsked?.Invoke(this, [extra]))],
            .. isReadOnly
                ? (IReadOnlyList<TreeAction>[])[]
                : [[new(Icon: null, "Remove from Title", () => RemoveAsked?.Invoke(this, extra))]]
        ]
    };

    // A button with words, which are cut off where a machine's name is too long for it.
    private static FlatButton Worded(string? icon, string text, bool primary, string tip)
    {
        string colour = primary ? Palette.ButtonText : Palette.SecondaryButtonText;
        TextBlock label = Label(13, colour);
        label.Text = text;
        label.MaxWidth = 230;
        StackPanel content = new() { Orientation = Orientation.Horizontal, Spacing = 6 };
        if (icon is not null) { content.Children.Add(Codicon.Create(icon, colour)); }
        content.Children.Add(label);
        return new(content, text, primary ? Palette.Button : Palette.SecondaryButton, primary ? Palette.ButtonHover : Palette.SecondaryButtonHover)
        {
            Height = 26,
            Padding = new Thickness(icon is null ? 12 : 8, 0, 12, 0),
            CornerRadius = new CornerRadius(2),
            Tip = tip
        };
    }

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size, TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center
    }.Themed(TextBlock.ForegroundProperty, colour);
}
