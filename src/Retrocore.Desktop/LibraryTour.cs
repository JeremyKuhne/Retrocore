// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Input;
using Avalonia.LogicalTree;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Threading;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  Walks through what the libraries do in the app, and saves a picture at each step: a folder added as an archive, the
///  settings, a drive's Insert with the archive's disks, a save that makes the machine's own copy, and the original put
///  in again. Checks each, and ends the app with exit code 1 when a check fails: <c>--library-tour folder</c>. The
///  folder holds its data folder, local data and settings too, so the person's own are left alone.
/// </summary>
internal static class LibraryTour
{
    /// <summary>
    ///  Has the app keep all it writes in the tour's folder. It is called before anything asks for the user's places.
    /// </summary>
    /// <param name="folder">The tour's folder, with no <c>places</c> folder in it yet.</param>
    /// <exception cref="IOException">It has one, which can be the person's, or it cannot be made.</exception>
    /// <exception cref="UnauthorizedAccessException">The folders cannot be made.</exception>
    internal static void UsePlaces(string folder)
    {
        string places = Path.Join(Path.GetFullPath(folder), "places");
        if (Directory.Exists(places))
        {
            throw new IOException($"{places} is there already. Give the tour an empty folder.");
        }

        Environment.SetEnvironmentVariable(RetrocorePlaces.SettingsVariable, Path.Join(places, "settings.json"));
        Environment.SetEnvironmentVariable(RetrocorePlaces.DataFolderVariable, Directory.CreateDirectory(Path.Join(places, "Data")).FullName);
        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, Directory.CreateDirectory(Path.Join(places, "Local")).FullName);
    }

    /// <summary>
    ///  Starts the tour once the window has opened.
    /// </summary>
    /// <param name="window">The window.</param>
    /// <param name="session">The machine, whose first drive takes the disks.</param>
    /// <param name="folder">Where the pictures and the library go.</param>
    /// <param name="desktop">The application, to shut down at the end.</param>
    internal static void Start(MainWindow window, MachineSession session, string folder, IClassicDesktopStyleApplicationLifetime desktop) =>
        window.Opened += async (_, _) =>
        {
            int code = 1;
            try
            {
                await Walk(window, session, Path.GetFullPath(folder));
                code = 0;
            }
            catch (Exception exception) when (exception is TourCheckException
                or IOException
                or UnauthorizedAccessException
                or InvalidDataException
                or InvalidOperationException
                or ArgumentException)
            {
                Console.Error.WriteLine(exception.Message);
            }

            desktop.Shutdown(code);
        };

    private static async Task Walk(MainWindow window, MachineSession session, string folder)
    {
        // Zoomed, so that what the pictures show is as large on a screen of any size.
        window.Width *= window.Zoom;
        window.Height *= window.Zoom;
        string library = Path.Join(folder, "places", "Apple II System Disks");
        string first = Image(library, "DOS 3.3/Sample Master.dsk");
        Image(library, "DOS 3.3/Sample Utilities.dsk");
        Image(library, "DOS 3.2/Sample Master.dsk");
        Image(library, "ProDOS/Sample User's Disk.dsk");
        byte[] original = File.ReadAllBytes(first);

        if (session.Host.DeviceStates().Count == 0)
        {
            session.Hardware("slot6", new JsonObject { ["action"] = "addDiskII", ["sectors"] = 16 });
        }

        Task adding = window.AddLibraryFolder(library);
        await Shot("l01-add");
        Pick(window, "Archive");
        await adding;
        Expect(MediaLibraries.ArchiveOf(first) is not null, "the folder is an archive");

        window.Reveal(PaneView.Settings);
        await Settle();
        window.GetLogicalDescendants().OfType<FolderList>().First(list => list.AddLabel == "Add Library...").BringIntoView();
        await Shot("l02-settings");

        window.Reveal(PaneView.Machine);
        DeviceState drive = session.Host.DeviceStates()[0];
        Task inserting = window.Pane.Insert(drive);
        await Shot("l03-insert");
        TextBox filter = window.GetLogicalDescendants().OfType<TextBox>().Last();
        filter.Text = "3.3";
        await Shot("l04-search");
        Pick(window, "3.3/Sample Master");
        await inserting;
        await Shot("l05-inserted");
        Expect(MediaOf(session, drive.Id) == first, "the disk picked is in the drive");

        Change(session, drive.Id);
        await window.Pane.Save(session.Host.DeviceStates().First(state => state.Id == drive.Id));
        await Shot("l06-own-copy");
        Expect(File.ReadAllBytes(first).AsSpan().SequenceEqual(original), "the original stays as it is");
        string? copy = session.Host.OwnCopyOf(first);
        Expect(copy is not null, "the machine has a copy of its own");

        session.Device(drive.Id, "eject", []);
        inserting = window.Pane.Insert(session.Host.DeviceStates().First(state => state.Id == drive.Id));
        await Settle();
        Pick(window, "3.3/Sample Master");
        await inserting;
        await Shot("l07-copy-again");
        Expect(MediaOf(session, drive.Id) == copy, "the original put in again is the copy");

        MediaWindow media = window.ShowMediaLibrary();
        media.Width *= window.Zoom;
        media.Height *= window.Zoom;
        media.OpenPath(library);

        // Without a window manager, no window is activated, which is when it looks for them.
        media.FindPlaces();

        for (int wait = 0; !media.LibraryNames.Any() && wait < 20; wait++) { await Settle(); }
        Expect(media.LibraryNames.Contains("Apple II System Disks"), "the media library has the library");
        await Settle();
        Save(media, Path.Join(folder, "l08-media-library.png"));

        // Its images are stored compressed, and as they were again.
        MediaLibrary archive = MediaLibrary.Read(library, "Apple II System Disks", readOnly: false, []);
        Task storing = media.CompressLibrary(archive, compress: true);
        await ShotOf("l08a-compress");
        Answer(media, "Compress");
        await storing;
        await ShotOf("l08b-compressed");
        Expect(File.Exists($"{Path.Join(library, "DOS 3.2", "Sample Master.dsk")}.gz"), "the archive's images are compressed");
        storing = media.CompressLibrary(archive, compress: false);
        await Settle();
        Answer(media, "Decompress");
        await storing;
        Expect(File.Exists(Path.Join(library, "DOS 3.2", "Sample Master.dsk")), "the archive's images are decompressed");

        AddTitles(library, folder);
        media.ShowTitles();
        await ShotOf("l09-all-titles");
        Expect(media.Left.Rows.Select(row => row.Name).SequenceEqual(["Apple DOS", "Sample Adventure", "Sample Quest"]), "every title is listed");

        // The machine's copy of a library's disk has that disk's title.
        window.Pane.ShowDrive(session.Host, drive.Id);
        for (int wait = 0; !window.DriveCard.SameTitle.Shown.Any() && wait < 100; wait++) { await Task.Delay(50); }
        await Shot("l09a-same-title");
        Expect(window.DriveCard.Said.Name?.StartsWith("Apple DOS", StringComparison.Ordinal) == true, "the drive's pane has the title of a copy's original");
        Expect(window.DriveCard.SameTitle.Shown.Count() == 1, "and the title's other disk");
        window.Reveal(PaneView.Machine);
        media.Left.Tab?.Filter = "commodore adventure";
        media.Left.SortBy(MediaSort.None);
        Expect(media.Left.Rows.Select(row => row.Name).SequenceEqual(["Sample Adventure"]), "a filter finds a title by its platform");
        media.Left.Tab?.Filter = "";
        media.Left.ShowOnly(new("Apple II", "Game", CanStart: true));
        for (int wait = 0; !media.Left.Rows.Any() && wait < 40; wait++) { await Settle(); }
        await ShotOf("l21-filters");
        Expect(media.Left.Rows.Select(row => row.Name).SequenceEqual(["Sample Adventure", "Sample Quest"]), "the games that start on an Apple II are listed");
        media.Left.Open(media.Left.Rows.First());
        await Settle();
        Expect(media.Left.Tab?.Titles == TitleFilter.Every, "a title's page has no filters");
        media.Left.Back();
        await Settle();
        Expect(media.Left.Tab?.Titles.Platform == "Apple II", "Back gives the filters again");
        media.Left.ShowOnly(TitleFilter.Every);
        media.OpenLibrary(library);
        await ShotOf("l10-library");
        media.Left.Open(media.Left.Rows.First(row => row.Name == "Sample Adventure"));
        await ShotOf("l11-title");
        Expect(media.Left.Rows.Select(row => row.Detail).First() == "Commodore 64", "a release says what it starts on");
        media.Left.Open(media.Left.Rows.First());
        await Settle();
        await media.Left.Settled;
        media.Left.Open(media.Left.Rows.First());
        await Settle();
        await media.Left.Settled;
        await Settle();
        MediaWindow explorer = window.ShowExplorer();
        Expect(media.Left.Location is ReleaseLocation, "the media library stays at the release as its image is explored");
        Expect(explorer.Left.Location is ImageLocation && explorer.Left.Rows.Any(), "an image's files show in the image explorer");
        Save(explorer, Path.Join(folder, "l11a-explored.png"));

        // The library's commands act on its own panes, so files on an image are not dropped from the explorer's.
        media.Left.OpenTab(new LocalLocation(library));
        await Settle();
        await media.Left.Settled;
        using (DataTransfer dragged = new())
        {
            dragged.Add(DataTransferItem.Create(MediaPane.Dragged, explorer.Left));
            Expect(explorer.Left.Selected.Any(item => item.File is not null) && !media.CanDrop(media.Left, dragged), "the media library takes no files dragged off an image");
        }

        // The library has no tabs, so Back leads to the release, and then to its title.
        explorer.Close();
        media.Left.Back();
        await Settle();
        await media.Left.Settled;
        media.Left.Back();
        await Settle();
        await media.Left.Settled;
        media.Left.StartSelected();
        await Shot("l12-switch");
        window.GetLogicalDescendants().OfType<FlatButton>().First(button => AutomationProperties.GetName(button) == "Switch").Press();
        for (int wait = 0; session.Name != "Sample Adventure on Commodore 64" && wait < 20; wait++) { await Settle(); }
        Expect(session is
            {
            Running: true, Name: "Sample Adventure on Commodore 64"
        }, "the title started in a machine of its name");

        for (int wait = 0; !session.Host.ScreenText().Contains("YOU ARE IN A CAVE", StringComparison.Ordinal) && wait < 200; wait++)
        {
            await Task.Delay(100);
        }

        await Shot("l13-started");
        Expect(session.Host.ScreenText().Contains("YOU ARE IN A CAVE", StringComparison.Ordinal), "its program was loaded and run");
        session.Stop();

        Task going = window.GoToAsync();
        await Shot("l14-go-to");
        window.GetLogicalDescendants().OfType<TextBox>().Last().Text = "adventure commodore";
        await Shot("l15-go-to-typed");
        Pick(window, "adventure commodore", KeyModifiers.Control);
        await going;
        await Settle();
        Expect(session.Running && session.Name == "Sample Adventure on Commodore 64", "Go To starts a machine by the words of its name");
        session.Stop();

        // Its title leads back to it, and it loads its program again.
        media.OpenLibrary(library);
        await Settle();
        await media.Left.Settled;
        media.Left.Open(media.Left.Rows.First(row => row.Name == "Sample Adventure"));
        await ShotOf("l16-continue");
        FlatButton again = media.GetLogicalDescendants().OfType<FlatButton>().First(button => button.IsEffectivelyVisible
            && AutomationProperties.GetName(button) is { } name
            && name.StartsWith("Continue", StringComparison.Ordinal));

        again.Press();
        for (int wait = 0; !(session.Running && session.Host.ScreenText().Contains("YOU ARE IN A CAVE", StringComparison.Ordinal)) && wait < 300; wait++)
        {
            await Task.Delay(100);
        }

        Expect(session.Running && session.Host.ScreenText().Contains("YOU ARE IN A CAVE", StringComparison.Ordinal), "Continue starts the machine and loads its program again");
        session.Stop();

        await DrivePaneOf(window, session, media, ShotOf, Shot);

        // Checked out into a new machine, its disk is in that machine's folder.
        media.Left.CheckOutSelected();
        for (int wait = 0; media.Overlay.Children.Count == 0 && wait < 100; wait++) { await Task.Delay(50); }
        await ShotOf("l17-check-out");
        Pick(media, "new machine");
        for (int wait = 0; !(session.Running && session.Host.ScreenText().Contains("YOU ARE IN A CAVE", StringComparison.Ordinal)) && wait < 300; wait++)
        {
            await Task.Delay(100);
        }

        await Shot("l18-checked-out");
        Expect(session.Running && session.Host.ScreenText().Contains("YOU ARE IN A CAVE", StringComparison.Ordinal), "a title checked out into a new machine starts");
        string emptied = session.Host.DeviceStates().First(state => state.Media is not null).Id;
        string own = MediaOf(session, emptied) ?? "";
        Expect(MediaLibrary.Inside(Path.GetDirectoryName(session.MachineFile) ?? "", own) is not null, "its disk is a copy in the machine's folder");
        session.Device(emptied, "eject", []);
        media.Left.InsertSelected();
        for (int wait = 0; MediaOf(session, emptied) is null && wait < 100; wait++) { await Task.Delay(50); }
        Expect(MediaOf(session, emptied) == own, "Insert puts the title's disk in the machine shown, which has a copy of it");
        session.Stop();

        media.OpenPath(library);
        going = window.GoToAsync(media);
        await ShotOf("l19-go-to-media");
        Pick(media, "sample software quest");
        await going;
        await ShotOf("l20-gone-to");
        Expect(media.Left.Location?.Title == "Sample Quest", "Go To opens a title in the media library");

        going = window.GoToAsync(media);
        await Settle();
        Pick(media, "nothing has these words");
        await going;
        await media.Left.Settled;
        await Settle();
        Expect(media.Left.Location is TitlesLocation && !media.Left.Rows.Any(), "Go To filters All Titles by what was typed");
        await CheatSheets(window, session, media, library, ShotOf, Shot);
        await AddImages(media, folder, library, ShotOf);

        async Task ShotOf(string name)
        {
            await Settle();
            await media.Left.Settled;
            await Settle();
            Save(media, Path.Join(folder, name + ".png"));
        }

        async Task Shot(string name)
        {
            await Settle();
            Save(window, Path.Join(folder, name + ".png"));
        }
    }

    // The side pane of a drive: its buttons, the other disks of its title, the suggestions and their search, and the
    // media library with what fits it.
    private static async Task DrivePaneOf(MainWindow window, MachineSession session, MediaWindow media, Func<string, Task> shotOf, Func<string, Task> shot)
    {
        MachineHost host = session.Host;
        DriveCard pane = window.DriveCard;
        string id = window.Drives.Buttons[0].Drive.Id;
        window.Pane.ShowDrive(host, id);
        await Until(() => pane.Suggested.Shown.Any());
        await shot("l50-drive");
        Expect(window.Drives.Buttons[0].Active, "the drive's icon is marked while its pane shows");
        Expect(pane.Said.Name?.StartsWith("Sample Adventure", StringComparison.Ordinal) == true, "the drive's pane has the title of its disk");
        Expect(pane.Buttons.All(button => !string.IsNullOrEmpty(ToolTip.GetTip(button) as string)), "each button says what it does");
        session.Device(id, "eject", []);
        await Until(() => pane.Buttons[3].Blocked is not null && !pane.SameTitle.Shown.Any());
        await shot("l51-empty");
        Expect(pane.Buttons[3].Blocked == "No disk in the drive", "Eject is dim with no disk, and says why");
        Expect(!pane.SameTitle.Shown.Any(), "an empty drive has no title");
        pane.Search.Text = "adventure";
        await shot("l52-search");
        Expect(pane.Suggested.Shown.Any() && pane.Suggested.Shown.All(row => row.Label.Contains("Adventure", StringComparison.Ordinal)), "the search finds disks by their words");
        pane.Search.Text = "nothing has these words";
        await Settle();
        Expect(!pane.Suggested.Shown.Any(), "and none by words that none has");
        pane.Search.Text = "";
        pane.Buttons[2].Press();
        await Settle();
        await shotOf("l53-fits");
        Expect((media.Left.Location as TitlesLocation)?.Fit is not null && media.Left.Rows.Any(), "the media library lists what the drive takes");
        Expect(!media.Left.Rows.Any(row => row.Name == "Apple DOS"), "and not another machine's titles");

        // The machine is another object once it has stopped, and still the one the lists are for.
        await Again();
        media.Left.InsertForDrive();
        await Until(() => MediaOf(session, id) is not null);
        Expect(MediaOf(session, id) is not null, "Insert there puts the title's disk in the drive");
        media.Left.Back();
        await Settle();
        await media.Left.Settled;
        session.Device(id, "eject", []);
        await Until(() => pane.Buttons[3].Blocked is not null && pane.Suggested.Shown.Any());
        await Again();
        pane.Suggested.Activate(pane.Suggested.GetLogicalDescendants().OfType<TreeRow>().First());
        await Until(() => MediaOf(session, id) is not null);
        Expect(MediaOf(session, id) is not null, "a click on a disk suggested before the machine stopped inserts it");
        window.Pane.ShowDrive(session.Host, id);
        await Settle();
        Expect(!window.Drives.Buttons[0].Active, "a second click on the drive's icon closes its pane");
        window.Reveal(PaneView.Machine);

        async Task Again()
        {
            session.Restart();
            await Settle();
            session.Stop();
            await Settle();
            Expect(!ReferenceEquals(session.Host, host), "the machine is another object once it has stopped");
        }
    }

    // A cheat sheet, a manual and a box for a title: on its page, over the window, and beside the machine.
    private static async Task CheatSheets(MainWindow window, MachineSession session, MediaWindow media, string library, Func<string, Task> shotOf, Func<string, Task> shot)
    {
        string from = Path.Join(library, "..", "With it");
        Directory.CreateDirectory(from);
        string sheet = Path.Join(from, "Adventure keys.md");
        File.WriteAllText(sheet, """
            | | |
            |---|---|
            | `N` `S` `E` `W` | Go that way |
            | `U` `D` | Up and down |
            | `L` | Look again |
            | `I` | What you carry |
            | `X thing` | Examine it |
            | `SAVE` | Save your game |
            | `RESTORE` | Load a saved game |

            ## Hints

            - Take the **lamp** before the cave.
            - The bird is afraid of the *rod*.
            """);

        string manual = Path.Join(from, "Adventure manual.pdf");
        File.WriteAllText(manual, "%PDF-1.4\n%%EOF\n");
        string box = Path.Join(from, "Adventure box.png");
        DrawBox(box);
        media.OpenLibrary(library);
        await Settle();
        await media.Left.Settled;
        media.Left.Open(media.Left.Rows.First(row => row.Name == "Sample Adventure"));
        await Settle();
        await media.Left.Settled;
        TitleEntry entry = TitlesLocation.Read([MediaLibrary.Read(library, Path.GetFileName(library), readOnly: false, [])], [], CancellationToken.None)
            .Titles.First(title => title.Name == "Sample Adventure");

        await media.Attach(entry, [sheet, manual, box], "box");
        media.Left.SelectRow("Commodore 64, 1.0");
        await shotOf("l44-with-it");
        TreeRow link = media.GetLogicalDescendants().OfType<TreeRow>().First(row => row.IsEffectivelyVisible && row.Node.Label == "Cheat sheet");
        link.FindLogicalAncestorOfType<ViewTree>()?.Activate(link);
        await shotOf("l45-cheat-sheet");
        ExtraView view = media.GetLogicalDescendants().OfType<ExtraView>().First();
        view.GetLogicalDescendants().OfType<FlatButton>().First(button => AutomationProperties.GetName(button) == "Close (Escape)").Press();
        Expect(!media.GetLogicalDescendants().OfType<ExtraView>().Any(), "a cheat sheet opens over the window and closes");

        await Pictures(media, entry, shotOf);
        media.Left.StartSelected(anew: true);
        for (int wait = 0; !(session.Running && session.Host.ScreenText().Contains("YOU ARE IN A CAVE", StringComparison.Ordinal)) && wait < 300; wait++)
        {
            await Task.Delay(100);
            Switch();
        }

        await shot("l46-beside-the-machine");
        Expect(window.ShowsTitle && window.PlayedTitle is
            {
            Sheets.Count: 1
        }, "the title's cheat sheet opens beside its machine");

        await window.UseAsScreenshot();
        Expect(window.PlayedTitle?.Extras.Count(extra => extra.Kind == "screenshot") == 1, "the machine's picture is kept with the title");
        await shotOf("l47-screenshot");
        TitleExtra picture = window.PlayedTitle?.Extras.First(extra => extra.Kind == "screenshot") ?? throw new TourCheckException("Expected the screenshot.");
        _ = await media.OpenExtras([picture]);
        await shotOf("l48-screen");
        media.Overlay.Children.Clear();
        window.ToggleTitle();
        await Settle();
        Expect(!window.ShowsTitle, "the cheat sheet closes");
        window.ToggleTitle();
        Expect(window.ShowsTitle, "the status bar opens it again");
        session.Stop();

        // A machine running is asked about before another takes its place.
        void Switch() => window.GetLogicalDescendants().OfType<FlatButton>().FirstOrDefault(button => AutomationProperties.GetName(button) == "Switch")?.Press();
    }

    // The title's pictures over the window, where what the library says of each is changed, and the titles as covers.
    private static async Task Pictures(MediaWindow media, TitleEntry entry, Func<string, Task> shotOf)
    {
        _ = media.OpenPictures(new(entry.Library, Now(), Release: null));
        PictureView view = media.Viewing ?? throw new TourCheckException("Expected the pictures.");
        ComboBox kind = view.GetLogicalDescendants().OfType<ComboBox>().First(choice => AutomationProperties.GetName(choice) == "Kind");
        await shotOf("l45-pictures");
        kind.SelectedIndex = 2;
        await Until(() => Kind() == "label");
        Expect(Kind() == "label" && media.Viewing == view, "a picture can be of another kind");
        TextBox notes = view.GetLogicalDescendants().OfType<TextBox>().First(box => AutomationProperties.GetName(box) == "Notes");
        notes.Text = "Front of the box";
        await Settle();
        Press("Back (Escape)");
        await Until(() => media.Viewing is null);
        Expect(media.Viewing is null && Picture()?["notes"]?.ToString() == "Front of the box", "its notes are kept as the pictures close");

        // Undo does nothing while other work on the files is under way.
        await Settle();
        await media.Undo();
        await media.Undo();
        Expect(Kind() == "box" && Picture()?["notes"] is null, "Undo takes both back");

        media.OpenLibrary(entry.Library.Root);
        await Settle();
        await media.Left.Settled;
        Look("Show titles by their pictures");
        await shotOf("l45-covers");
        Expect(media.GetLogicalDescendants().OfType<TitleCard>().Any(), "the titles show by their pictures");
        media.Left.SelectRow("Sample Adventure");
        Look("Show titles as a list");
        await Settle();
        Expect(!media.GetLogicalDescendants().OfType<TitleCard>().Any() && media.Left.Selected.Single().Name == "Sample Adventure", "and as a list, with the same one selected");
        media.ShowUntitled();
        await Settle();
        await media.Left.Settled;
        await shotOf("l45-untitled");
        Expect(media.Left.Rows.Any() && media.Left.Rows.All(row => row.Untitled is not null), "the images in no title are listed");
        media.OpenLibrary(entry.Library.Root);
        await Settle();
        await media.Left.Settled;
        media.Left.Open(media.Left.Rows.First(row => row.Name == "Sample Adventure"));
        await Settle();
        await media.Left.Settled;
        media.Left.SelectRow("Commodore 64, 1.0");
        await Settle();

        JsonObject Now() => new LibraryEditor(entry.Library).Read().Titles.First(title => LibraryTitles.Text(title, "id") == LibraryTitles.Text(entry.Title, "id"));
        JsonObject? Picture() => TitleExtra.PicturesOf(TitleExtra.Of(entry.Library, Now())).FirstOrDefault()?.Extra;
        string? Kind() => Picture() is { } picture ? LibraryTitles.Text(picture, "kind") : null;
        void Press(string name) => view.GetLogicalDescendants().OfType<FlatButton>().First(button => AutomationProperties.GetName(button) == name).Press();
        void Look(string name) => media.GetLogicalDescendants().OfType<FlatButton>().First(button => AutomationProperties.GetName(button) == name).Press();
    }

    // A box as a scan of one is.
    private static void DrawBox(string path)
    {
        using RenderTargetBitmap box = new(new PixelSize(600, 760));
        using (DrawingContext context = box.CreateDrawingContext())
        {
            context.FillRectangle(new SolidColorBrush(Color.Parse("#1D3557")), new Rect(0, 0, 600, 760));
            context.FillRectangle(new SolidColorBrush(Color.Parse("#E9C46A")), new Rect(40, 40, 520, 8));
            context.DrawGeometry(new SolidColorBrush(Color.Parse("#0B132B")), pen: null, new EllipseGeometry(new Rect(130, 330, 340, 340)));
            int at = 80;
            foreach (string word in (string[])["SAMPLE", "ADVENTURE"])
            {
                context.DrawText(
                    new FormattedText(word, System.Globalization.CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new Typeface(FontFamily.Default, FontStyle.Normal, FontWeight.Bold), 78, Brushes.White),
                    new Point(40, at));

                at += 95;
            }
        }

        box.Save(path, PngBitmapEncoderOptions.Default);
    }

    // A folder of images named as collections name them, and as people do, added to the library.
    private static async Task AddImages(MediaWindow media, string folder, string library, Func<string, Task> shotOf)
    {
        string found = Path.Join(folder, "places", "Found");
        foreach (string name in (string[])
        [
            "Maze Runner, The (1983)(Example Software)(Disk 1 of 2)",
            "Maze Runner, The (1983)(Example Software)(Disk 2 of 2)",
            "Star Trader v1.1 (1981)(Sample Games)",
            "Tower of Numbers (1984)(Example Software)",
            "Sample Quest (1983)(Example Software)[a]",
            "castlea", "castleb", "letters", "letters backup", "disk0047"
        ])
        {
            Image(found, name + ".dsk");
        }

        File.Copy(Path.Join(library, "DOS 3.3", "Sample Master.dsk"), Path.Join(found, "dos33.dsk"));
        File.Copy(Path.Join(found, "letters.dsk"), Path.Join(found, "letters copy.dsk"));
        File.WriteAllText(Path.Join(found, "readme.txt"), "Sample\n");
        media.OpenLibrary(library);
        await Settle();
        Task adding = media.AddImages(library, [found]);
        for (int wait = 0; media.AddingImages is not { IsBusy: false } && wait < 200; wait++) { await Task.Delay(50); }
        AddImagesView view = media.AddingImages is
            {
            IsBusy: false
        } shown ? shown : throw new TourCheckException("Expected the images to be sorted.");

        Expect(view.Titles.Any(title => title.Title is
            {
            Name: "castle", Images.Count: 2
        }), "two sides are one title to look at");

        view.Select("castle");
        await shotOf("l22-needs-a-look");
        view.Select("letters", "letters backup");
        await shotOf("l23-several");
        view.Group();
        Expect(view.Titles.Any(title => title.Title is
            {
            Name: "letters", Images.Count: 2
        }), "two titles are grouped as one");

        await shotOf("l24-grouped");
        view.Select("disk0047");
        view.Toggle();
        view.ShowTab(AddImagesTab.Twice);
        await shotOf("l25-twice");
        view.ShowTab(AddImagesTab.Ready);
        view.Select("The Maze Runner");
        await shotOf("l26-ready");
        view.Close();
        for (int wait = 0; media.Overlay.Children.Count < 2 && wait < 50; wait++) { await Task.Delay(50); }
        Expect(media.Overlay.Children.Count == 2, "closing asks first, as titles were changed");
        media.GetLogicalDescendants().OfType<FlatButton>().Last(button => AutomationProperties.GetName(button) == "Cancel").Press();
        await Settle();
        view.Add(move: true);
        await adding;
        Expect(!File.Exists(Path.Join(found, "castlea.dsk")) && File.Exists(Path.Join(found, "disk0047.dsk")), "the files of the titles added were moved, and no others");
        await shotOf("l27-added");
        Expect(media.Left.Rows.Any(row => row.Name == "The Maze Runner"), "the library lists the titles added");
        await Review(media, library, shotOf);
    }

    // What sorting read from the images' names is accepted, corrected and cleared, and a title is edited.
    private static async Task Review(MediaWindow media, string library, Func<string, Task> shotOf)
    {
        // A title's details are reviewed in its own pane too, from how many wait.
        media.OpenLibrary(library);
        await Settle();
        await media.Left.Settled;
        media.Left.SelectRow("The Maze Runner");
        await Settle();
        TitleDetails details = media.Details ?? throw new TourCheckException("Expected the title's details.");
        await details.Settled;
        details.GetLogicalDescendants().OfType<FlatButton>()
            .First(button => AutomationProperties.GetName(button)?.StartsWith("To review", StringComparison.Ordinal) == true)
            .Press();

        await details.Settled;
        await shotOf("l27-review-here");
        Expect(details.IsReviewing, "a title's details are reviewed beside it");
        CheckBox box = details.Reviewed.GetLogicalDescendants().OfType<CheckBox>().First();
        box.Focus();
        PressAccept(box);
        await media.Review(ReviewAction.Accept, []);
        await media.Left.Settled;
        await Settle();
        await details.Settled;
        Expect(!details.IsReviewing, "the title shows again once nothing of it waits");
        await media.Undo();
        await media.Left.Settled;

        media.ShowReview();
        await shotOf("l28-to-review");
        int waiting = Waiting();
        Expect(waiting > 6, "what was read from names waits to be reviewed");
        Select("The Maze Runner");
        int had = media.Left.Selected[0].Reviews.Count;
        media.Details?.Reviewed.Check(Of("Publisher"), accept: false);
        await shotOf("l28-one-for-later");
        // As the window does each second, here with a machine that has other drives than when a title was shown.
        Func<IReadOnlyList<DriveFit>> drives = media.Drives;
        media.Drives = () => [new("tour", "tour", "Tour", ["d64"], Machine: null)];
        media.Details?.FollowMachine();
        media.Drives = drives;
        IEnumerable<FlatButton> shown = media.GetLogicalDescendants().OfType<FlatButton>().Where(button => button.IsEffectivelyVisible);
        Expect(shown.Any(button => AutomationProperties.GetName(button)?.StartsWith("Accept", StringComparison.Ordinal) == true), "Accept stays while the window follows the machine");

        // With the keyboard on a check, as a click on one leaves it.
        CheckBox check = media.Details?.Reviewed.GetLogicalDescendants().OfType<CheckBox>().First() ?? throw new InvalidOperationException("No checks.");
        check.Focus();
        PressAccept(check);

        // Which waits for the one asked for by the key.
        await media.Review(ReviewAction.Accept, []);
        await Settle();
        Expect(Waiting() == waiting - had + 1, "the details with a check are accepted");
        Expect(media.Left.IsKeyboardFocusWithin, "the list has the keyboard again");
        waiting = Waiting() + 1;
        Select("The Maze Runner");
        Expect(media.Left.Selected[0].Reviews is [{ Heading: "Publisher" }], "the one with no check is left");
        Task correcting = media.Review(ReviewAction.Edit, [Of("Publisher")]);
        await shotOf("l29-correct");
        Pick(media, "Example Software, Inc.");
        await correcting;
        await media.Left.Settled;
        Press(Key.Z);
        await Settle();
        Expect(Waiting() == waiting - 1, "Undo puts back what was corrected");
        Press(Key.Y);
        await Settle();
        Expect(Waiting() == waiting - 2, "Redo corrects it again");

        media.OpenLibrary(library);
        await Settle();
        await media.Left.Settled;
        media.Left.SelectRow("The Maze Runner");
        Task editing = media.EditDetails();
        await Settle();
        TextBox name = media.Overlay.GetLogicalDescendants().OfType<TextBox>().First();
        name.Text = "The Maze Runner II";
        await shotOf("l30-edit-details");
        media.GetLogicalDescendants().OfType<FlatButton>().Last(button => AutomationProperties.GetName(button) == "Save").Press();
        await editing;
        await media.Left.Settled;
        Expect(media.Left.Selected is [
        {
            Name: "The Maze Runner II"
        }], "a title has the name typed, and stays selected");

        media.Left.Open(media.Left.Selected[0]);
        await shotOf("l31-edited");
        await Arrange(media, library, shotOf);

        static void PressAccept(CheckBox at) => at.RaiseEvent(new KeyEventArgs
        {
            RoutedEvent = InputElement.KeyDownEvent, Key = Key.Enter, KeyModifiers = KeyModifiers.Control, Source = at
        });

        void Press(Key key) => media.Left.RaiseEvent(new KeyEventArgs
        {
            RoutedEvent = InputElement.KeyDownEvent, Key = key, KeyModifiers = KeyModifiers.Control, Source = media.Left
        });

        int Waiting() => media.Left.Rows.Sum(row => row.Reviews.Count);

        void Select(string of) => media.Left.SelectItem(media.Left.Rows.First(row => row.Name.StartsWith(of, StringComparison.Ordinal)));

        ReviewItem Of(string heading) => media.Left.Selected[0].Reviews.First(item => item.Heading == heading);
    }

    // One title becomes part of another, and an image a release of its own, and both are taken back.
    private static async Task Arrange(MediaWindow media, string library, Func<string, Task> shotOf)
    {
        media.OpenLibrary(library);
        await Settle();
        await media.Left.Settled;
        int titles = media.Left.Rows.Count();
        media.Left.SelectRow("letters");
        Task moving = media.MoveEntries();
        await shotOf("l32-move-to");
        Pick(media, "castle");
        await moving;
        await media.Left.Settled;
        Expect(media.Left.Rows.Count() == titles - 1 && media.Left.Rows.All(row => row.Name != "letters"), "a title became part of another");

        media.Left.SelectRow("castle");
        media.Left.Open(media.Left.Selected[0]);
        await Settle();
        await media.Left.Settled;
        media.Left.Open(media.Left.Selected[0]);
        await Settle();
        await media.Left.Settled;
        Expect(media.Left.Rows.Count() == 4, "a release has the images of both");
        media.Left.SelectAll();
        moving = media.MoveEntries();
        await Settle();
        Pick(media, "New Release");
        await Settle();
        Pick(media, "Side B");
        await moving;
        await media.Left.Settled;
        await shotOf("l33-moved");
        Expect(media.Left.Location is TitleLocation && media.Left.Rows.Single().Name.Contains("Side B", StringComparison.Ordinal), "a release left with no images goes, and its title shows");
        await media.Undo();
        await media.Undo();
        media.OpenLibrary(library);
        await Settle();
        await media.Left.Settled;
        Expect(media.Left.Rows.Count() == titles && media.Left.Rows.Any(row => row.Name == "letters"), "Undo puts both titles back");
        await Startup(media, library, shotOf);

        // Those selected are compared from beside the list.
        IReadOnlyList<ComparedImage>? compared = null;
        media.CompareAsked += Keep;
        media.Left.SelectAll();
        await Settle();
        await shotOf("l34-compare-several");
        media.Details?.GetLogicalDescendants().OfType<FlatButton>().First(button => AutomationProperties.GetName(button) == "Compare Files").Press();
        media.CompareAsked -= Keep;
        Expect(compared?.Count > 1, "the titles selected are compared");
        media.Left.SelectRow("letters");
        await media.RemoveSelected(delete: false);
        await media.Left.Settled;
        Expect(media.Left.Rows.Count() == titles - 1, "a title is taken out of its library");
        await Settle();
        await media.Undo();
        await media.Left.Settled;
        Expect(media.Left.Rows.Count() == titles, "and Undo puts it back");
        await Convert(media, library, shotOf);
        await Between(media, library, shotOf);

        void Keep(object? sender, IReadOnlyList<ComparedImage> images) => compared = images;
    }

    // A title is stored in another format, and removing one asks about its files.
    private static async Task Convert(MediaWindow media, string library, Func<string, Task> shotOf)
    {
        HashSet<string> before = [.. Directory.EnumerateFiles(library, "*", SearchOption.AllDirectories)];
        media.Left.SelectRow("letters");
        Task converting = media.ConvertSelected();
        await Until(() => media.Overlay.Children.Count != 0);
        await shotOf("l38-convert-to");
        Pick(media, "WOZ");
        await Until(() => Asked("Keep Originals") is not null);
        await shotOf("l39-convert-ask");
        Asked("Keep Originals")?.Press();
        await converting;
        await media.Left.Settled;
        List<string> made = [.. Directory.EnumerateFiles(library, "*", SearchOption.AllDirectories).Where(file => !before.Contains(file))];
        Expect(made.Count != 0 && made.TrueForAll(file => file.Contains(".woz", StringComparison.Ordinal)), "a title is stored as WOZ");
        Expect(before.All(File.Exists), "and its originals are kept");
        await media.Undo();
        await media.Left.Settled;
        foreach (string file in made) { File.Delete(file); }

        media.Left.SelectRow("letters");
        int titles = media.Left.Rows.Count();
        Task removing = media.RemoveSelected();
        await Until(() => Asked("Cancel") is not null);
        await shotOf("l40-remove-ask");
        Asked("Cancel")?.Press();
        await removing;
        Expect(media.Left.Rows.Count() == titles && before.All(File.Exists), "Cancel removes nothing");

        FlatButton? Asked(string name) => media.Overlay.GetLogicalDescendants().OfType<FlatButton>().LastOrDefault(button => AutomationProperties.GetName(button) == name);
    }

    // Waits for something, for a while.
    private static async Task Until(Func<bool> met)
    {
        for (int wait = 0; !met() && wait < 100; wait++) { await Task.Delay(50); }
        await Settle();
    }

    // How a release starts is changed, tried and saved, and closing without saving leaves it.
    private static async Task Startup(MediaWindow media, string library, Func<string, Task> shotOf)
    {
        // The release chosen beside a title stays chosen as its library is read again.
        media.Left.SelectRow("Sample Adventure");
        await Settle();
        TitleDetails chosen = media.Details ?? throw new TourCheckException("Expected the title's details.");
        await chosen.Settled;
        TreeRow other = chosen.GetLogicalDescendants().OfType<TreeRow>().First(row => row.Node.Label == "Apple II, 1.1");
        other.FindLogicalAncestorOfType<ViewTree>()?.Activate(other);
        await media.Left.ReadAgain();
        await media.Left.Settled;
        await Settle();
        await chosen.Settled;
        Expect(chosen.GetLogicalDescendants().OfType<FlatButton>().Any(button => AutomationProperties.GetName(button)?.Contains("Apple II", StringComparison.Ordinal) == true
            && AutomationProperties.GetName(button)?.StartsWith("Start", StringComparison.Ordinal) == true), "the release chosen stays chosen as the list is read again");

        media.Left.Open(media.Left.Rows.First(row => row.Name == "Sample Adventure"));
        await Settle();
        await media.Left.Settled;
        media.Left.SelectRow("Commodore 64, 1.0");
        TitleEntry release = media.Left.Selected[0].Entry as TitleEntry ?? throw new TourCheckException("Expected a release.");
        await Settle();
        TitleDetails details = media.Details ?? throw new TourCheckException("Expected the title's details.");
        details.Preview.Open = true;
        await shotOf("l60-preview");
        details.Preview.Open = false;
        await Settle();
        Expect(!details.Preview.Open, "the preview opens and closes");

        Expect(Starts().Count == 0, "the title has no start of its own");
        Task editing = media.EditStartup(release);
        StartupView view = await Editor();
        await shotOf("l61-startup");
        Press("Add Another");
        await Settle();
        Expect(view.IsChanged, "a start added is a change");
        Box("Name").Text = "Quietly";
        await Settle();
        Press("Type Commands");
        await Settle();
        Box("Commands").Text = "LOAD\"*\",8,1";
        await Settle();
        await shotOf("l62-startup-commands");
        Press("Steps");
        await Settle();
        Expect(view.GetLogicalDescendants().OfType<TextBox>().Any(box => box.Text == "LOAD\"*\",8,1"), "what was typed stays as commands become steps");
        Press("Type Commands");
        await Settle();
        Press("Test");
        await Until(() => view.GetLogicalDescendants().OfType<Image>().Any(image => image.Source is not null));
        await shotOf("l63-startup-tested");
        Expect(view.GetLogicalDescendants().OfType<Image>().Any(image => image.Source is not null), "a test shows the screen");
        FlatButton keep = view.GetLogicalDescendants().OfType<FlatButton>().First(each => AutomationProperties.GetName(each) == "Use as Screenshot");
        Expect(keep.Blocked is null, "its picture can be kept");
        Box("Commands").Text = "LOAD\"$\",8";
        await Settle();
        Expect(keep.Blocked is not null, "but not once the start is another");
        Box("Commands").Text = "LOAD\"*\",8,1";
        await Settle();
        media.Close();
        await Until(() => media.Overlay.Children.Count > 1);
        Expect(media.IsVisible && media.Overlay.Children.Count > 1, "closing the window asks about what is not saved");
        media.GetLogicalDescendants().OfType<FlatButton>().Last(button => AutomationProperties.GetName(button) == "Cancel").Press();
        await Settle();
        Expect(media.EditingStartup == view, "and leaves the page open");
        Press("Save");
        await editing;
        await media.Left.Settled;
        Expect(media.IsVisible && Starts() is [_, "Quietly"], "both ways to start are saved");

        editing = media.EditStartup(release);
        view = await Editor();
        Press("Remove");
        await Settle();
        Press("Cancel");
        await Until(() => media.Overlay.Children.Count > 1);
        media.GetLogicalDescendants().OfType<FlatButton>().Last(button => AutomationProperties.GetName(button) == "Don't Save").Press();
        await editing;
        Expect(Starts().Count == 2, "closing without saving leaves them");
        await media.Undo();
        await media.Left.Settled;
        Expect(Starts().Count == 0, "Undo takes the starts back");
        media.OpenLibrary(library);
        await Settle();
        await media.Left.Settled;

        List<string?> Starts() => [.. LibraryTitles.Starts(StartupRelease.Read(release.Library, release.Startable ?? "").Release).Select(start => LibraryTitles.Text(start, "name"))];

        async Task<StartupView> Editor()
        {
            await Until(() => media.EditingStartup is not null);
            return media.EditingStartup ?? throw new TourCheckException("Expected the page that edits how a title starts.");
        }

        void Press(string button) => view.GetLogicalDescendants().OfType<FlatButton>().First(each => AutomationProperties.GetName(each) == button).Press();

        TextBox Box(string name) => view.GetLogicalDescendants().OfType<TextBox>().First(each => AutomationProperties.GetName(each) == name);
    }

    // Titles are copied to a second library, which has two of them, one with another year, and then taken back.
    private static async Task Between(MediaWindow media, string library, Func<string, Task> shotOf)
    {
        string folder = Path.Join(Path.GetDirectoryName(library), "My Library");
        Directory.CreateDirectory(folder);
        LibraryFolders.Add(RetrocorePlaces.Current, folder, archive: false);
        MediaLibraries.LookAgain();
        LibraryEditor editor = new(MediaLibrary.Read(folder, "My Library", readOnly: false, []));
        foreach ((string title, string file, int year) in ((string, string, int)[])
        [
            ("Sample Adventure", "adventure.d64", 1984), ("Sample Quest", "quest.dsk", 1983)
        ])
        {
            editor.Add([Path.Join(Path.GetDirectoryName(library), file)], new ImageOf
            {
                Title = title, Release = "1.0", Platform = title == "Sample Quest" ? "Apple II" : "Commodore 64", Publisher = "Example Software", Year = year, IsExact = true
            }, RetrocorePlaces.Current.LocalData);
        }

        media.FindPlaces();
        for (int wait = 0; !media.LibraryNames.Contains("My Library") && wait < 20; wait++) { await Settle(); }
        int titles = media.Left.Rows.Count();
        media.Left.SelectAll();
        Task copying = media.CopyTitles();
        await Settle();
        Pick(media, "My Library");
        for (int wait = 0; media.CopyingTitles is null && wait < 200; wait++) { await Task.Delay(50); }
        CopyTitlesView view = media.CopyingTitles ?? throw new TourCheckException("Expected the titles to copy.");
        await shotOf("l34-copy-titles");
        Expect(view.Titles.Count(title => title.Same is not null) == 2 && view.Titles.Sum(title => title.Differences.Count) == 1, "two titles are in both libraries");
        view.ChooseForEach();
        await shotOf("l35-choose-for-each");
        view.Copy();
        await copying;
        media.OpenLibrary(folder);
        await Settle();
        await media.Left.Settled;
        await shotOf("l36-copied");
        Expect(media.Left.Rows.Count() == titles, "the other library has the titles");
        await media.Undo();
        await media.Left.Settled;
        await shotOf("l37-copy-undone");
        Expect(media.Left.Rows.Count() == 2, "Undo takes the titles back");
        await Pack(media, Path.GetDirectoryName(library) ?? "", shotOf);
    }

    // A pack that someone made is a library from its .zip file, and then from a folder.
    private static async Task Pack(MediaWindow media, string places, Func<string, Task> shotOf)
    {
        string made = Path.Join(places, "made");
        Directory.CreateDirectory(made);
        new LibraryFile("Sample Pack") { Archive = true }.Save(Path.Join(made, MediaLibrary.FileName));
        LibraryEditor editor = new(MediaLibrary.Read(made, "Sample Pack", readOnly: false, []));
        foreach (string title in (string[])["Sample Maze", "Sample Trivia"])
        {
            editor.Add([Image(places, $"{title}.dsk")], new ImageOf
            {
                Title = title, Release = "1.0", Platform = "Apple II", Publisher = "Example Software", Year = 1984, IsExact = true
            }, RetrocorePlaces.Current.LocalData);
        }

        string zip = Path.Join(places, "sample-pack.zip");
        Task making = media.MakePack(MediaLibrary.Read(made, "Sample Pack", readOnly: false, []), zip);
        for (int wait = 0; media.MakingPack is null && wait < 200; wait++) { await Task.Delay(50); }
        MakePackView view = media.MakingPack ?? throw new TourCheckException("Expected the page that makes a pack.");
        view.Choose(new(DetailsOnly: false, "Sample Pack", "1.0"));
        await shotOf("l40-make-pack");
        view.Save();
        await making;
        Expect(File.Exists(zip) && LibraryTitles.Text(LibraryFile.Load(Path.Join(made, MediaLibrary.FileName))?.Details ?? [], "version") == "1.0", "the pack is made, and the library keeps its version");
        MediaLibrary pack = LibraryFolders.Add(RetrocorePlaces.Current, zip, archive: true);
        media.FindPlaces();
        for (int wait = 0; !media.LibraryNames.Contains("Sample Pack") && wait < 20; wait++) { await Settle(); }
        media.OpenLibrary(pack.Root);
        await Settle();
        await media.Left.Settled;
        await shotOf("l38-pack");
        string newer = await NewerPack(made, places);
        Task replacing = media.ReplacePack(pack, newer);
        for (int wait = 0; media.Overlay.Children.Count == 0 && wait < 100; wait++) { await Task.Delay(50); }
        await Settle();
        await shotOf("l41-replace-pack");
        media.GetLogicalDescendants().OfType<FlatButton>().Last(button => AutomationProperties.GetName(button) == "Replace").Press();
        await replacing;
        pack = MediaLibrary.Find(RetrocorePlaces.Current, []).First(library => library.Name == "Sample Pack");
        await media.Left.Settled;
        Expect(pack.Zip == newer && media.Left.Rows.Count() == 2, "the newer pack took the place of the first");
        Expect(media.Left.Rows.Count() == 2 && MediaLibraries.IsReadOnly(pack.Root), "a .zip file is a library that nothing is written into");
        await media.Extract(pack, Path.Join(places, "mine"));
        await Settle();
        await media.Left.Settled;
        await shotOf("l39-extracted");
        Expect(media.Left.Rows.Count() == 2
            && media.Left.Location is TitlesLocation { Root: { } root }
            && root == Path.Join(places, "mine", "sample-pack-1.1"), "the library is now in a folder");

        string mine = Path.Join(places, "mine", "sample-pack-1.1");
        LibraryFile file = LibraryFile.Load(Path.Join(mine, MediaLibrary.FileName)) ?? throw new TourCheckException("Expected a library in the folder.");
        string taken = Path.Join(mine, LibraryTitles.Text(LibraryTitles.All(file.Titles).First().Image, "path"));
        string kept = Path.Join(places, "old disks", "DISK7.DSK");
        Directory.CreateDirectory(Path.GetDirectoryName(kept) ?? places);
        File.Move(taken, kept);
        await media.Left.TitlesChanged();
        await media.Left.Settled;
        await shotOf("l42-missing");
        await media.FindMissing(MediaLibrary.Read(mine, "Sample Pack", readOnly: false, []), [Path.GetDirectoryName(kept) ?? places]);
        await media.Left.Settled;
        await shotOf("l43-found");
        Expect(File.Exists(taken) && File.Exists(kept), "the missing image is copied back from another folder, by another name");
    }

    // A newer version of the pack that was made, with one detail corrected.
    private static async Task<string> NewerPack(string made, string places)
    {
        MediaLibrary library = MediaLibrary.Read(made, "Sample Pack", readOnly: false, []);
        string newer = Path.Join(places, "sample-pack-1.1.zip");
        await Task.Run(() =>
        {
            LibraryEditor editor = new(library);
            editor.Set("Sample Maze", new Dictionary<string, JsonNode?>
            {
                ["year"] = "1985"
            }, from: null);

            editor.Pack(newer, detailsOnly: false, overwrite: false, RetrocorePlaces.Current.LocalData, name: null, version: "1.1");
        });

        return newer;
    }

    // Titles for the system disks, and two games, one on a disk that a Commodore 64 loads.
    private static void AddTitles(string library, string folder)
    {
        LibraryEditor editor = new(MediaLibrary.Read(library, Path.GetFileName(library), readOnly: false, []));
        string localData = RetrocorePlaces.Current.LocalData;
        foreach (string release in (string[])["3.2", "3.3"])
        {
            string path = Path.Join(library, $"DOS {release}", "Sample Master.dsk");
            Add([path], new ImageOf { Title = "Apple DOS", Release = release, Platform = "Apple II", Kind = "system" });
        }

        Set("Apple DOS", "Apple Computer", "1980");
        byte[] text = System.Text.Encoding.ASCII.GetBytes("\"YOU ARE IN A CAVE\"");
        int next = 0x0801 + 5 + text.Length + 1;
        CbmDosDisk disk = CbmDosDisk.Format("ADVENTURE", "SA");
        disk.AddProgram("ADVENTURE", [0x01, 0x08, (byte)next, (byte)(next >> 8), 10, 0, 0x99, .. text, 0, 0, 0]);
        string game = Path.Join(folder, "places", "adventure.d64");
        File.WriteAllBytes(game, disk.ToD64());
        Add([game], new ImageOf
        {
            Title = "Sample Adventure", Release = "1.0", Platform = "Commodore 64", Kind = "game"
        });

        Add([Image(folder, "places/adventure.dsk")], new ImageOf
        {
            Title = "Sample Adventure", Release = "1.1", Platform = "Apple II", Kind = "game"
        });

        Set("Sample Adventure", "Example Software", "1982");
        Add([Image(folder, "places/quest.dsk")], new ImageOf
        {
            Title = "Sample Quest", Release = "1.0", Platform = "Apple II", Kind = "game"
        });

        Set("Sample Quest", "Example Software", "1983");

        void Add(IReadOnlyList<string> files, ImageOf to) => editor.Add(files, to, localData);

        void Set(string title, string publisher, string year) =>
            editor.Set(title, new Dictionary<string, JsonNode?>
            {
                ["publisher"] = publisher, ["year"] = year
            }, from: null);
    }

    // An image of a few sample files, in a library.
    private static string Image(string library, string inside)
    {
        string path = Path.GetFullPath(Path.Join(library, inside));
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? library);
        File.WriteAllBytes(path, DosDisk.Create(new byte[3 * 16 * DosDisk.SectorSize], [DosFile.Text("README", inside + "\n")], 16));
        return path;
    }

    // Changes the disk in a drive, as the machine writing on it does.
    private static void Change(MachineSession session, string drive)
    {
        MediaImage image = session.Host.DiskImage(
            drive,
            () => session.Host,
            () => throw new InvalidDataException("The disk was read again."));

        if (image.Drive is not { } disk) { throw new TourCheckException("Expected a disk in the drive."); }
        byte[] changed = [.. image.Bytes];
        changed[^1] ^= 0xFF;
        disk.Write(changed, disk.Stamp);
    }

    private static string? MediaOf(MachineSession session, string drive) =>
        session.Host.DeviceStates().First(state => state.Id == drive).Media?.Label;

    // Types in the list that is open and takes what it then selects.
    private static void Pick(TopLevel window, string typed, KeyModifiers keys = KeyModifiers.None)
    {
        TextBox filter = window.GetLogicalDescendants().OfType<TextBox>().Last();
        filter.Text = typed;
        Dispatcher.UIThread.RunJobs();
        filter.RaiseEvent(new KeyEventArgs
        {
            RoutedEvent = InputElement.KeyDownEvent,
            Key = Key.Enter,
            KeyModifiers = keys,
            Source = filter,
        });
    }

    // Presses a question's button.
    private static void Answer(TopLevel window, string button) =>
        window.GetLogicalDescendants().OfType<FlatButton>().Last(each => AutomationProperties.GetName(each) == button).Press();

    private static async Task Settle()
    {
        for (int turn = 0; turn < 4; turn++)
        {
            await Task.Delay(250);
            await Dispatcher.UIThread.InvokeAsync(() => { }, DispatcherPriority.Background);
        }
    }

    private static void Expect(bool passed, string what)
    {
        if (!passed) { throw new TourCheckException($"Expected that {what}."); }
        Console.Out.WriteLine($"checked: {what}");
    }

    private static void Save(TopLevel window, string path)
    {
        PixelSize size = new((int)window.ClientSize.Width, (int)window.ClientSize.Height);
        using RenderTargetBitmap bitmap = new(size);
        bitmap.Render(window);
        bitmap.Save(path, PngBitmapEncoderOptions.Default);
        Console.Out.WriteLine(path);
    }
}
