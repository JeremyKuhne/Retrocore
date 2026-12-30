// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

// The media library's window: its libraries on the left, the list of titles, and on the right what is selected in it.
internal sealed partial class MediaWindow
{
    // How wide the sides are at first, and at least.
    private const double SideWidth = 246;
    private const double DetailsWidth = 340;
    private const double LeastDetails = 230;

    private readonly ViewTree _groupTree = new() { Flat = true, InBox = true };
    private readonly ViewTree _libraryTree = new() { Flat = true, InBox = true };
    private Border? _libraryBox;
    private ViewSection? _librarySection;
    private TitleDetails? _details;

    // What each library has, by its folder. The left side is drawn often, so none of it is read there.
    private Dictionary<string, HeldLibrary> _held = [];

    // Whether the libraries were looked through once.
    private bool _areCounted;

    /// <summary>
    ///  Gets or sets what gives the drives of the machine shown that a disk or tape can be put in.
    /// </summary>
    internal Func<IReadOnlyList<DriveFit>> Drives { get; set; } = () => [];

    /// <summary>
    ///  Raised to insert an image that is in no title in a drive.
    /// </summary>
    internal event EventHandler<(DriveFit Fit, string File)>? InsertFileAsked;

    /// <summary>
    ///  Gets what is on the right of the media library, or null in the image explorer.
    /// </summary>
    internal TitleDetails? Details => _details;

    private Grid LibraryLayout()
    {
        FlatButton inside = new(Link("Search inside images…"), "Search Inside Images… (Ctrl+Shift+F)", rest: null, Palette.ToolbarHover)
        {
            Padding = new Thickness(4, 0), CornerRadius = new CornerRadius(3), Focusable = false
        };

        inside.Click += (_, _) => _ = SearchInside();
        _left.UseForLibrary(inside);
        _left.Covers = _settings.Covers;
        _left.CoversChanged += (_, _) =>
        {
            _settings.Covers = _left.Covers;
            _settings.Save();
        };

        _left.EveryAsked += (_, _) => ShowTitles();
        _left.SortAsked += (_, _) => _ = SortShown();
        _left.NameOf = fit => fit.Owner == _session.MediaKey ? $"{fit.Name} on {_session.Name}" : fit.Name;

        _preview.Height = 260;
        _previewed.Children.AddRange([_preview, _map, _tape]);
        TitleDetails details = _details = new(() => Drives(), () => _session.Name, _previewed);
        details.StartAsked += (_, entry) => _ = StartEntry(entry, name: null);
        details.ContinueAsked += (_, asked) => ContinueAsked?.Invoke(this, asked);
        details.InsertAsked += (_, asked) => InsertForAsked?.Invoke(this, asked);
        details.InsertFileAsked += (_, asked) => InsertFileAsked?.Invoke(this, asked);
        details.ExploreAsked += (_, item) => _left.Open(item);
        details.ExploreReleaseAsked += (_, entry) => _ = Explore(entry);
        details.EditAsked += (_, title) => _ = EditDetails(title);
        details.MachineAsked += (_, asked) => _ = PickMachine(asked.Release, asked.At);
        details.StartWithAsked += (_, asked) => _ = StartWith(asked.Release, asked.Image);
        details.ExtrasAsked += (_, extras) => _ = OpenExtras(extras);
        details.PicturesAsked += (_, asked) => _ = OpenPictures(asked.Title, LibraryTitles.Text(asked.Picture.Extra, "id"));
        details.AddAsked += (_, asked) => _ = Attach(asked.Title, onlyPictures: asked.OnlyPictures);
        details.RemoveAsked += (_, extra) => _ = RemoveExtra(extra);
        details.ConvertAsked += (_, entry) => _ = ConvertEntries([entry]);
        details.RemoveEntryAsked += (_, entry) => _ = RemoveEntries([entry]);
        details.CompareAsked += (_, entry) => _ = CompareWith(entry);
        details.CompareImageAsked += (_, asked) => _ = CompareWith(asked.Title.Library, asked.Image, asked.Image.Path ?? "", asked.Title);
        details.CompareFilesAsked += (_, images) => CompareAsked?.Invoke(this, images);
        details.ReviewAsked += (_, asked) => _ = Review(asked.Action, asked.Items);
        details.Refused += (_, why) => Notify(why, "info");
        details.Menu = DetailsMenu;
        details.Preview.OpenChanged += (_, _) =>
        {
            if (details.Preview.Open == _isCollapsed) { FoldPreview(); }
        };

        _left.Primary = () => _ = details.Press();
        _left.SelectionChanged += (_, _) =>
        {
            // A list that is read again has its row back in a moment, so its details stay until then.
            if (_left.IsReading) { details.Wait(); }
            else { details.Show(_left.Selected, (_left.Location as TitlesLocation)?.Fit); }
        };

        // The preview is only shown when it is asked for.
        _isCollapsed = _staysCollapsed = true;

        // In a panel, as the section hides what is in it when it is closed, and the box is hidden while it is empty.
        _libraryBox = RowBox.Around(_libraryTree);
        ViewSection libraries = _librarySection = new("Libraries", new Panel { Children = { _libraryBox } });
        libraries.AddButton("new-folder", "Add Library…", () => _ = AddLibraryFolder());
        Border places = new Border
        {
            Child = new ScrollViewer
            {
                Padding = new Thickness(0, 6),
                Content = new StackPanel { Spacing = 4, Children = { RowBox.Around(_groupTree), libraries } }
            },
            BorderThickness = new Thickness(0, 0, 1, 0)
        }.Themed(Border.BackgroundProperty, Palette.SideBar).Themed(Border.BorderBrushProperty, Palette.Border);

        Border right = new Border
        {
            Child = details, BorderThickness = new Thickness(1, 0, 0, 0)
        }.Themed(Border.BackgroundProperty, Palette.SideBar).Themed(Border.BorderBrushProperty, Palette.Border);

        AutomationProperties.SetName(right, "Details");
        _panes.ColumnDefinitions = ColumnDefinitions.Parse("*,Auto,0");
        _between.Width = 0;
        Grid.SetColumn(_between, 1);
        Grid.SetColumn(_right, 2);
        _panes.Children.AddRange([_left, _between, _right]);

        Grid parts = new()
        {
            ColumnDefinitions =
            [
                new(new GridLength(SideWidth)) { MinWidth = LeastPlaces },
                new(GridLength.Auto),
                new(GridLength.Star) { MinWidth = LeastPlaces },
                new(GridLength.Auto),
                new(new GridLength(DetailsWidth)) { MinWidth = LeastDetails }
            ]
        };

        Control[] across = [places, Side(), _panes, Side(), right];
        for (int column = 0; column < across.Length; column++) { Grid.SetColumn(across[column], column); }
        parts.Children.AddRange(across);
        return parts;

        static GridSplitter Side() => new()
        {
            Width = 4, ResizeDirection = GridResizeDirection.Columns, Background = Brushes.Transparent
        };
    }

    private static TextBlock Link(string text) => new TextBlock
    {
        Text = text, FontSize = 12, VerticalAlignment = Avalonia.Layout.VerticalAlignment.Center, TextDecorations = TextDecorations.Underline
    }.Themed(TextBlock.ForegroundProperty, Palette.Dim);

    // What is on the left, with the row of what the list shows marked. Drawing the same again draws nothing.
    private void ShowLibrarySide()
    {
        int titles = _held.Values.Sum(held => held.Titles);
        List<TreeNode> groups =
        [
            new()
            {
                Id = "library/",
                Label = TitlesLocation.All,
                Description = _areCounted ? $"{titles:N0}" : null,
                Icon = "extensions",
                Command = ShowTitles
            },
            new()
            {
                Id = "library/untitled",
                Label = UntitledLocation.Name,
                Description = _areCounted ? $"{_held.Values.Sum(held => held.Images):N0}" : null,
                Icon = "untitled",
                Tooltip = "Images in your libraries that are in no title yet",
                Command = ShowUntitled
            },
            .. ReviewNodes()
        ];

        _groupTree.Show(groups);
        _libraryTree.Show([.. _libraries.Select(place => LibraryNode(place.Label, place.Icon, place.Library))]);
        _librarySection?.SetMessage(_areCounted && _libraries.Count == 0 ? "No libraries yet. Add a folder of disks and tapes, or a pack." : null);
        _libraryBox?.IsVisible = _libraries.Count != 0;

        MediaLocation? shown = _left.Location;
        _groupTree.Mark(shown switch
        {
            TitlesLocation { Root: null, Fit: null } => "library/",
            UntitledLocation => "library/untitled",
            ReviewLocation => "library/review",
            _ => null
        });

        string? root = (shown as TitlesLocation)?.Root ?? shown?.Shown?.Root;
        if (shown is LocalLocation local)
        {
            root = _libraries.Select(place => place.Path).FirstOrDefault(path => LibraryFile.PathComparer.Equals(path, local.Folder));
        }

        _libraryTree.Mark(root is null ? null : $"library/{root}");
        _details?.FollowMachine();
    }

    private TreeNode LibraryNode(string name, string icon, MediaLibrary library)
    {
        bool isPack = library.Zip is not null;
        HeldLibrary? held = _held.GetValueOrDefault(library.Root);
        (int titles, int images, bool isReadOnly) = held ?? new(0, 0, isPack);
        string holds = held is null ? "Reading…" : titles != 0 || images == 0
            ? $"{titles:N0} {(titles == 1 ? "title" : "titles")}"
            : $"{images:N0} {(images == 1 ? "image" : "images")}";

        string? form = isPack ? "Pack" : library.Archive ? "Archive" : isReadOnly ? "Read-only" : null;
        if (library.Compress) { holds += " · compressed"; }
        TreeAction add = new("library-add", "Add Files…", () => _ = PickImages(library.Root));
        TreeAction check = new(Icon: null, "Check Library…", () => _ = CheckLibrary(library));
        TreeAction convert = new(Icon: null, "Convert Image Formats…", () => _ = ConvertLibrary(library));
        TreeAction find = new(Icon: null, "Find Missing Files…", () => _ = FindMissing(library));

        // What is in it, then the library itself.
        IReadOnlyList<TreeAction> has = isPack ? [find, check] : isReadOnly ? [check] : [add, find, check, Compressing(library), convert];
        IReadOnlyList<TreeAction> itself = isPack
            ?
            [
                new(Icon: null, "Extract to Folder…", () => _ = Extract(library)),
                new(Icon: null, "Replace with Newer Version…", () => _ = ReplacePack(library))
            ]
            : isReadOnly ? [ZipPack(library)] : [new(Icon: null, "Edit Details…", () => _ = EditLibrary(library)), Sharing(library), ZipPack(library)];

        return new TreeNode
        {
            Id = $"library/{library.Root}",
            Label = name,
            Detail = form is null ? holds : $"{form} · {holds}",
            Icon = icon,
            Tooltip = $"{Tip.Escape(library.Place)}\n\n{SaysOf(library, isReadOnly)}",
            Command = () => OpenLibrary(library.Root),
            Inline = isReadOnly ? [] : [add],
            ShowsActions = true,
            Menu =
            [
                has,
                itself,
                [new(Icon: null, FileManager.Open, () => _ = ShowFolder(library.Zip is null ? library.Root : Path.GetDirectoryName(library.Place)))],
                [new(Icon: null, "Remove from List…", () => _ = RemoveLibrary(library))]
            ]
        };
    }

    private TreeAction ZipPack(MediaLibrary library) => new(Icon: null, "Make Zip Pack…", () => _ = MakePack(library));

    private TreeAction Sharing(MediaLibrary library) => new(
        Icon: null,
        library.Archive ? "Make Shared" : "Make Archive",
        () => _ = SetArchive(library, !library.Archive))
    {
        Blocked = library.Compress ? "Machines can't save to compressed disks and tapes. Decompress its contents first." : null
    };

    private TreeAction Compressing(MediaLibrary library) => new(
        Icon: null,
        library.Compress ? "Decompress Contents…" : "Compress Contents…",
        () => _ = CompressLibrary(library, !library.Compress))
    {
        Blocked = library.Archive || library.Compress ? null : "Machines save to a shared library's disks and tapes, so only an archive can be compressed."
    };

    private static string SaysOf(MediaLibrary library, bool isReadOnly) => library.Zip is not null
        ? "A pack, in a .zip file. Machines save to copies of their own."
        : library.Archive
            ? $"An archive{(library.Compress ? " with its contents compressed" : "")}. Machines save to copies of their own."
            : isReadOnly
                ? "A shared library that is read-only. Machines can't save to its images."
                : "A shared library. Machines save to its images.";

    private async Task ShowFolder(string? folder)
    {
        if (folder is null || !await Launcher.LaunchDirectoryInfoAsync(new DirectoryInfo(folder)))
        {
            Notify($"Could not show {folder}.");
        }
    }

    private static HeldLibrary HeldBy(MediaLibrary library)
    {
        bool isReadOnly = library.Zip is not null || LibraryFolders.IsReadOnly(library.Root);
        try
        {
            int titles = new LibraryEditor(library).Read().Titles.Count;
            return new(titles, UntitledImages.Of(library, RetrocorePlaces.Current.LocalData, []).Count, isReadOnly);
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            // Its titles' list says why.
            return new(0, 0, isReadOnly);
        }
    }

    // What the dots beside the buttons offer: what the buttons do not, for the release chosen, then what the row's menu has.
    private List<IReadOnlyList<TreeAction>> DetailsMenu(TitleEntry? release)
    {
        List<IReadOnlyList<TreeAction>> menu = [];
        if (release is not null)
        {
            menu.Add([.. release.Starts.Select(start => new TreeAction(Icon: null, $"Start: {start}", () => _ = StartEntry(release, start)))]);
            menu.Add([new(Icon: null, "Check Out…", () => CheckOutAsked?.Invoke(this, release))]);
            TitleEntry whole = release with { Release = null };
            List<TreeAction> title = [new(Icon: null, "Show Releases and Images", () => _ = OpenAsync(whole.Open, path: null))];
            if (!LibraryFolders.IsReadOnly(release.Library.Root))
            {
                title.Insert(0, new(Icon: null, "Attach…", () => _ = Attach(whole)));
            }

            menu.Add(title);
        }

        string[] had = ["New Tab", "Read Again", "Select All", "Start", "Continue", "Insert", "Check Out", "Explore", "Show Releases", "Show Images"];
        menu.AddRange(RowMenu()
            .Select(group => (IReadOnlyList<TreeAction>)[.. group.Where(action => action.Title != "Open" && !had.Any(word => action.Title.StartsWith(word, StringComparison.Ordinal)))])
            .Where(group => group.Count != 0));

        return menu;
    }

    // Shows the files on an image of a title or release in the image explorer, asking which when there are several.
    private async Task Explore(TitleEntry entry)
    {
        if (_overlay.Children.Count != 0) { return; }
        IReadOnlyList<(JsonObject Release, JsonObject Image, string File)> images = entry.Images;
        List<QuickPickItem<string>> items =
        [
            .. images.Select(each => new QuickPickItem<string>
            {
                Label = LibraryTitles.Place(each.Image) ?? Path.GetFileName(each.File),
                Description = entry.Release is null ? LibraryTitles.Edition(each.Release) : null,
                Detail = LibraryTitles.Place(each.Image) is null ? null : Path.GetFileName(each.File),
                Image = each.File,
                Value = each.File
            })
        ];

        string? file = items is [{ } only]
            ? only.Value
            : (await QuickPick.Show(_overlay, items, $"Explore {entry.Label}", "Select the image whose files to show"))?.Value;

        if (file is null) { return; }
        _left.Open(new(MediaItemKind.Image, Path.GetFileName(file))
        {
            LocalPath = file,
            Open = () => MediaLocation.Of(file)
        });
    }

    // Asks what to look for in one library's images, and shows what is found in the image explorer.
    private async Task SearchInside()
    {
        if (_overlay.Children.Count != 0) { return; }
        string? root = _left.Location?.SearchPath;
        if (root is null)
        {
            if (_libraries.Count == 0)
            {
                Notify("There is no library to search. Add one first.", "info");
                return;
            }

            root = _libraries is [{ } only]
                ? only.Path
                : (await QuickPick.Show(
                    _overlay,
                    [.. _libraries.Select(place => new QuickPickItem<string>
                    {
                        Label = place.Label, Description = place.Library.Place, Icon = place.Icon, Value = place.Path
                    })],
                    "Search Inside Images",
                    "Select the library"))?.Value;
        }

        if (root is null) { return; }
        string? text = await InputBox.Show(
            _overlay,
            "Search Inside Images",
            "What to find in the names and contents of the files on its images",
            _left.Tab?.Filter ?? "",
            typed => string.IsNullOrWhiteSpace(typed) ? "Type what to find." : null);

        if (text is not null) { ExploreAsked?.Invoke(this, new SearchLocation(text.Trim(), root, contents: true)); }
    }
}
