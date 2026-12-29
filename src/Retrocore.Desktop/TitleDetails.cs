// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  The media library's right side: what is selected in its list, with the buttons to start it and to insert it, and a
///  title's machines, details and releases.
/// </summary>
internal sealed class TitleDetails : ScrollViewer
{
    // Where the text starts, which lines up with the chevrons of the sections under it.
    private const double Edge = 8;

    // The largest that a title's picture is.
    private const int PictureWidth = 200;
    private const int PictureHeight = 130;

    // How many of a title's machines it names, so that what is under them stays in sight.
    private const int MostMachines = 4;

    // How long a row stays selected before it is read, so that going down the list with the keys does not read each.
    private static readonly TimeSpan s_settle = TimeSpan.FromMilliseconds(60);

    private readonly TextBlock _name = Label(20, Palette.Text);
    private readonly TextBlock _by = Label(12, Palette.Dim);
    private readonly TextBlock _note = Label(12, Palette.Dim);
    private readonly Border _picture = new()
    {
        Margin = new Thickness(Edge, 0, 12, 12), HorizontalAlignment = HorizontalAlignment.Left, IsVisible = false
    };

    private readonly WrapPanel _buttons = new()
    {
        Margin = new Thickness(Edge, 0, 12, 12), ItemSpacing = 6, LineSpacing = 6
    };

    private readonly StackPanel _sections = new();
    private readonly ViewTree _machineTree = new() { Flat = true, InBox = true };
    private readonly ViewTree _releaseTree = new() { Flat = true, InBox = true };
    private readonly InfoRows _info = new() { Margin = new Thickness(20, 4, 12, 4) };
    private readonly WrapPanel _links = new() { Margin = new Thickness(15, 2, 8, 4), ItemSpacing = 4, LineSpacing = 2 };
    private readonly ViewSection _machinesSection;
    private readonly ViewSection _infoSection;
    private readonly ViewSection _releasesSection;
    private readonly InfoRows _startup = new() { Margin = new Thickness(20, 4, 12, 4) };
    private readonly ViewSection _startupSection;
    private readonly FlatButton _editStartup;
    private readonly ViewSection _linksSection;
    private readonly FlatButton _edit;
    private readonly FlatButton _more;
    private readonly Func<IReadOnlyList<DriveFit>> _drives;
    private readonly Func<string> _machine;

    private CancellationTokenSource? _reading;
    private MediaItem? _item;
    private int _selected;
    private DriveFit? _fit;

    // What is shown of a title: it, its releases, and the one of them that the buttons act on.
    private MediaListing? _listing;
    private string? _titleShown;
    private MediaItem? _release;

    // The row of the list that the release was last chosen for.
    private string? _chosenFor;
    private TitleExtra? _pictureOf;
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
        HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled;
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
        _editStartup = _startupSection.AddButton("edit", "Edit Startup…", () =>
        {
            if (_release?.Entry is { } entry) { StartupAsked?.Invoke(this, entry); }
        });

        _linksSection = new("With It", _links);
        Preview = new("Preview", preview, open: false);
        _sections.Children.AddRange([_machinesSection, _infoSection, _releasesSection, _startupSection, _linksSection, Preview]);
        _info.Failed += why => Refused?.Invoke(this, why);

        // Beside the name, as the Machine pane has its own, so that it stays in place whatever the buttons say.
        _more = FlatButton.Icon("ellipsis", "More Actions…");
        _more.Margin = new Thickness(0, 15, 8, 0);
        _more.VerticalAlignment = VerticalAlignment.Top;
        _more.Focusable = true;
        _more.Click += (_, _) => OpenMenu();
        DockPanel.SetDock(_more, Dock.Right);
        DockPanel top = new() { Children = { _more, _name } };
        Content = new StackPanel
        {
            Children = { top, _by, _picture, _buttons, _note, _sections }
        };

        Show([], fit: null);
    }

    /// <inheritdoc/>
    protected override Type StyleKeyOverride => typeof(ScrollViewer);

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
    ///  Raised to edit the title's details.
    /// </summary>
    internal event EventHandler<LibraryEntry>? EditAsked;

    /// <summary>
    ///  Raised to edit how a release starts.
    /// </summary>
    internal event EventHandler<TitleEntry>? StartupAsked;

    /// <summary>
    ///  Raised to open a cheat sheet, a manual or pictures.
    /// </summary>
    internal event EventHandler<IReadOnlyList<TitleExtra>>? ExtrasAsked;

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
        MediaItem? item = selected.Count == 1 ? selected[0] : null;
        if (_sections.IsVisible && item is not null && ReferenceEquals(item, _item) && fit == _fit) { return; }

        // By the title that is drawn, as the one selected before may not have been read yet.
        bool isSame = item?.Entry is { } now && TitleKey(now) == _titleShown;
        (_item, _fit, _selected) = (item, fit, selected.Count);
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

        // The rest is read, and what is of the title before does nothing until then.
        string by = LibraryTitles.By(entry.Title);
        ShowName(entry.Name, by.Length == 0 ? entry.Library.Name : by);
        _note.IsVisible = false;
        _buttons.IsHitTestVisible = _sections.IsHitTestVisible = isSame;
        _buttons.IsVisible = _sections.IsVisible = _more.IsVisible = true;
        _reading = new();
        Settled = Read(entry, _reading.Token);
    }

    /// <summary>
    ///  Shows the drives again when the machine shown has others now.
    /// </summary>
    internal void FollowMachine()
    {
        if (_item is null || _fit is not null) { return; }
        IReadOnlyList<DriveFit> now = _drives();
        if (now.Count == _drivesShown.Count && now.Zip(_drivesShown).All(pair => pair.First.IsSame(pair.Second)))
        {
            return;
        }

        if (_release is not null) { ShowButtons(); }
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
            ShowPicture(extra: null);
            ShowNote(exception.Message);
            return;
        }

        if (cancellation.IsCancellationRequested) { return; }
        string? chosen = _release?.Key;
        _listing = listing;
        _titleShown = TitleKey(entry);
        _release = Choose(entry, listing.Items, chosen);
        _buttons.IsHitTestVisible = _sections.IsHitTestVisible = true;
        ShowPicture(listing.Header is { } header ? TitleExtra.PictureOf(header.Extras) : null);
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
        IReadOnlyList<DriveFit> fits = _fit is { } only
            ? (only.ImagesOf(entry).Count == 0 ? [] : [only])
            : [.. _drivesShown.Where(drive => drive.ImagesOf(entry).Count != 0)];

        Control insert = Insert(fits, drive => InsertAsked?.Invoke(this, (drive, entry)), "this release", primary: !first);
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
        _releaseTree.Show([.. listing.Items.Select(ReleaseNode)]);
        _releaseTree.Mark(_release?.Key);
        ShowStartup();

        _linksSection.IsVisible = header.Extras.Count != 0;
        _links.Children.Clear();
        foreach (ExtraLink link in ExtraLink.Of(header.Extras))
        {
            FlatButton button = link.Button();
            button.Click += (_, _) => ExtrasAsked?.Invoke(this, link.Extras);
            _links.Children.Add(button);
        }
    }

    private TreeNode ReleaseNode(MediaItem release)
    {
        bool fits = Fits(release);
        string says = !fits ? $"Doesn't fit {_fit?.Name}" : release.Problem is null ? release.Detail : "Can't start";
        return new TreeNode
        {
            Id = release.Key ?? release.Name,
            Label = release.Name,
            Detail = $"{says} · {release.Type}",
            Icon = release.Problem is null ? "save" : "warning",
            IconColour = release.Problem is null ? Palette.Icon : Palette.Seeking,
            Dim = !fits,
            Tooltip = release.Problem is { } problem ? Tip.Escape(problem) : null,
            Command = () =>
            {
                // The row can be from before the title was last read.
                _release = _listing?.Items.FirstOrDefault(each => each.Key == release.Key) ?? release;
                ShowButtons();
                if (_listing?.Header?.Entry is { } title) { ShowInfo(title); }
                ShowStartup();
            }
        };
    }

    private void ShowInfo(TitleEntry title)
    {
        JsonObject? release = _release?.Entry?.Release;
        List<InfoRow> rows = [];
        Add("Kind", title.Title["kind"]);
        Add("Needs", release?["system"] ?? title.Title["system"]);
        Add("Language", release?["language"]);
        Add("Tags", title.Title["tags"]);
        rows.Add(new("Library", title.Library.Name, File: null));
        Add("Notes", title.Title["notes"]);
        int toReview = LibraryEditor.Within(title.Title).Sum(entry => LibraryEditor.Unreviewed(entry).Count());
        if (toReview != 0) { Add("To review", $"{toReview:N0} {(toReview == 1 ? "detail" : "details")}"); }
        _infoSection.IsVisible = true;
        _info.Show(rows);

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
        _editStartup.IsVisible = !LibraryFolders.IsReadOnly(entry.Library.Root);
        List<JsonObject> starts = [.. LibraryTitles.Starts(release)];
        List<InfoRow> rows = [];
        if (entry.Start is { } start)
        {
            rows.Add(new("Machine", start.Machine.Label, File: null));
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
        }

        if (starts.Count > 1)
        {
            rows.Add(new("Also", string.Join(", ", starts.Skip(1).Select(each => LibraryTitles.Text(each, "name"))), File: null));
        }

        _startup.Show(rows);
    }

    // What is selected when that is no title: an image or a folder, a detail to review, several rows, or nothing.
    private void ShowOther()
    {
        _titleShown = null;
        ShowPicture(extra: null);
        ShowNote(note: null);
        _buttons.Children.Clear();
        _primary = null;
        _buttons.IsHitTestVisible = _sections.IsHitTestVisible = true;
        _machinesSection.IsVisible = _releasesSection.IsVisible = _startupSection.IsVisible = _linksSection.IsVisible = false;
        _edit.IsVisible = false;
        if (_item is not { } item)
        {
            _buttons.IsVisible = _sections.IsVisible = _more.IsVisible = false;
            ShowName(_selected == 0 ? "" : $"{_selected:N0} selected", "");
            if (_selected == 0) { ShowNote("Select a title to see its details."); }
            return;
        }

        _sections.IsVisible = true;
        string? folder = item.LocalPath is { } path ? System.IO.Path.GetDirectoryName(path) : null;
        ShowName(item.Name, item.Review is null ? folder is null ? item.Type : System.IO.Path.GetFileName(folder) : item.Type);
        List<InfoRow> rows = [];
        if (item.Size is { } size) { rows.Add(new("Size", $"{size:N0} bytes", File: null)); }
        string kind = item.Kind == MediaItemKind.Folder ? "Folder" : "File";
        if (item.LocalPath is { } file) { rows.Add(new(kind, file, file)); }
        if (item.Review is not null && item.Detail.Length != 0) { rows.Add(new("Says", item.Detail, File: null)); }
        if (item.Problem is { } problem) { ShowNote(problem); }
        _infoSection.IsVisible = rows.Count != 0;
        _info.Show(rows);
        _buttons.IsVisible = item is { Kind: MediaItemKind.Image, LocalPath: not null };
        _more.IsVisible = _buttons.IsVisible;
        if (!_buttons.IsVisible || item.LocalPath is not { } image) { return; }
        _drivesShown = _drives();
        _buttons.Children.Add(Insert(
            [.. (_fit is { } only ? [only] : _drivesShown).Where(drive => drive.Takes(image))],
            drive => InsertFileAsked?.Invoke(this, (drive, image)),
            "this image",
            primary: true));

        FlatButton explore = Worded(icon: null, "Explore Files", primary: false, "Show the files on it in the image explorer (Enter)");
        explore.Click += (_, _) => ExploreAsked?.Invoke(this, item);
        _buttons.Children.Add(explore);
    }

    // Shows a title's picture once it is read. The rest shows without it until then, and when it cannot be.
    private async void ShowPicture(TitleExtra? extra)
    {
        if (extra is not null && extra == _pictureOf) { return; }
        _pictureOf = extra;
        _picture.IsVisible = false;
        _picture.Child = null;
        if (extra is null) { return; }
        Bitmap? picture = null;
        try
        {
            // Twice as large as it shows, for a screen of twice the pixels.
            picture = await Task.Run(() => ExtraView.ReadPicture(extra, PictureWidth * 2));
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
