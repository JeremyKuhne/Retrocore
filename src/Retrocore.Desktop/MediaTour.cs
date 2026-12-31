// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Input;
using Avalonia.Media.Imaging;
using Avalonia.Styling;
using Avalonia.Threading;
using Avalonia.VisualTree;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Partitions;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  Walks the image explorer through what it does, and saves a picture of it at each step: a folder and an image side by
///  side, the previews, files copied out and in, changes undone and saved, a search, the machine's disk, one pane, the large preview and the dark theme.
///  It presses the window's keys for what has one, checks what comes of each step, and ends
///  the app with exit code 1 when a check fails: <c>--media-tour folder</c>.
/// </summary>
internal static class MediaTour
{
    /// <summary>
    ///  Starts the tour once the main window has opened.
    /// </summary>
    /// <param name="window">The main window.</param>
    /// <param name="session">The machine, whose first drive takes the tour's disk.</param>
    /// <param name="folder">Where the pictures, the disk and the copies go.</param>
    /// <param name="path">An image to show too, or null.</param>
    /// <param name="desktop">The application, to shut down at the end.</param>
    internal static void Start(MainWindow window, MachineSession session, string folder, string? path, IClassicDesktopStyleApplicationLifetime desktop) =>
        window.Opened += async (_, _) =>
        {
            int code = 1;
            try
            {
                await Walk(window, session, Path.GetFullPath(folder), path);
                code = 0;
            }
            catch (Exception exception) when (exception is TourCheckException or IOException or InvalidDataException)
            {
                Console.Error.WriteLine(exception.Message);
            }

            desktop.Shutdown(code);
        };

    private static async Task Walk(MainWindow main, MachineSession session, string folder, string? path)
    {
        string disks = Directory.CreateDirectory(Path.Join(folder, "disks")).FullName;
        string copies = Path.Join(folder, "copies");
        if (Directory.Exists(copies)) { Directory.Delete(copies, recursive: true); }
        Directory.CreateDirectory(copies);
        string disk = Path.Join(disks, "tour.dsk");
        BasicProgram program = BasicProgram.Parse("10 HOME\n20 PRINT \"HELLO\"\n", BasicDialect.AppleSoft).Program
            ?? throw new InvalidDataException("The tour's program does not parse.");

        byte[] maze = [.. Enumerable.Range(0, 300).Select(index => (byte)index)];
        File.WriteAllBytes(disk, DosDisk.Create(
            new byte[3 * 16 * DosDisk.SectorSize],
            [
                DosFile.AppleSoft("HELLO", program.ToImage()),
                DosFile.Binary("MAZE", 0x2000, maze),
                DosFile.Text("README", "ONE\nTWO\n")
            ],
            16));

        MediaWindow window = main.ShowExplorer();
        async Task Shot(string name)
        {
            await Settle(window);
            Save(window, Path.Join(folder, name + ".png"));
        }

        window.OpenPath(disk);
        await Shot("m00-one-view");
        Expect(window.Left.Rows.Select(item => item.Name).SequenceEqual(["HELLO", "MAZE", "README"]), "an image opens with its files");
        Expect(!window.Right.IsVisible && !window.ShowsPreview, "it opens with nothing beside them, and the preview collapsed");
        window.Left.SelectRow("MAZE");
        await Shot("m00a-picked");
        Expect(!window.ShowsPreview && window.PreviewTitle == "MAZE", "a file picked is named in the preview's header");
        Press(window, Key.F3, KeyModifiers.Shift);
        await Settle(window);
        Expect(window.ShowsPreview && window.PreviewText.StartsWith("2000  00 01 02", StringComparison.Ordinal), "Shift+F3 opens its preview");
        Press(window, Key.F3, KeyModifiers.Shift);
        window.Left.SelectRow("README");
        await Shot("m00b-collapsed");
        Expect(!window.ShowsPreview && window.PreviewTitle == "README", "a preview collapsed again stays so, with its header naming the file");
        Press(window, Key.F3, KeyModifiers.Shift);
        window.Left.SelectRow("MAZE");
        await Settle(window);
        Expect(window.ShowsPreview && window.PreviewText.StartsWith("2000  00 01 02", StringComparison.Ordinal), "and opens again");

        // The keyboard goes both ways out of text in the preview.
        window.Left.SelectRow("HELLO");
        await Settle(window);
        SourceView view = window.GetVisualDescendants().OfType<SourceView>().Single();
        foreach (KeyModifiers modifiers in new[] { KeyModifiers.None, KeyModifiers.Shift })
        {
            view.TextArea.Focus();
            Expect(view.IsKeyboardFocusWithin, "the preview takes the keyboard");
            Press(window, Key.Tab, modifiers);
            Expect(!view.IsKeyboardFocusWithin, $"Tab leaves the preview ({modifiers})");
        }

        window.Left.SelectRow("MAZE");
        window.Left.FocusList();
        await Settle(window);
        Press(window, Key.F9);
        await Settle(window);
        Expect(window.Right.IsVisible && window.Right.Location is ImagesLocation, "F9 expands the right pane, with no image, listing the images at hand");

        // The image is opened from its folder from here on, which only the tour puts in a pane here.
        window.Left.OpenTab(new LocalLocation(folder));
        window.Left.OpenTab(new LocalLocation(disks));
        window.Left.NextTab(1);
        window.Left.CloseTab();
        window.Left.NextTab(1);
        window.Right.OpenTab(new LocalLocation(copies));
        await Settle(window);
        window.Left.SelectRow("tour.dsk");
        await Shot("m01-folder");
        Expect(window.PreviewText.Contains("DOS 3.3", StringComparison.Ordinal), "an image's preview names its file system");

        window.Left.FocusList();
        Press(window, Key.Enter);
        await Settle(window);
        Expect(window.Left.Rows.Select(item => item.Name).SequenceEqual(["HELLO", "MAZE", "README"]), "the image lists its files");
        window.Left.SelectRow("HELLO");
        await Shot("m02-basic");
        Expect(window.PreviewText.Contains("PRINT \"HELLO\"", StringComparison.Ordinal), "a BASIC program lists");
        window.Left.SelectRow("MAZE");
        await Shot("m03-hex");
        Expect(window.PreviewText.StartsWith("2000  00 01 02", StringComparison.Ordinal), "a binary file shows its bytes at its address");
        window.ShowAs(FilePreviewKind.Code);
        await Shot("m03a-code");
        Expect(window.PreviewText.StartsWith("2000  00 ", StringComparison.Ordinal) && window.PreviewText.Contains("BRK"), "or as instructions");
        window.ShowAs(kind: null);

        window.Left.SortBy(MediaSort.Size);
        window.Left.SortBy(MediaSort.Size);
        Expect(window.Left.Rows.First().Name == "MAZE", "sorting down by size puts the largest first");
        window.Left.SelectRow("README");
        window.Left.SortBy(MediaSort.Size);
        Expect(window.Left.Selected.Single().Name == "README", "sorting keeps the selection");
        window.Left.FocusList();
        Press(window, Key.Enter);
        Expect(!window.Left.IsEffectivelyVisible, "Enter on a file gives the preview the panes' room");
        Press(window, Key.Escape);
        window.Left.FocusList();
        window.FocusManager?.GetFocusedElement()?.RaiseEvent(new ContextRequestedEventArgs
        {
            RoutedEvent = Control.ContextRequestedEvent
        });

        await Settle(window);
        Expect(window.Left.RowMenu is { IsOpen: true, ItemCount: > 3 }, "the keyboard opens the menu");
        window.Left.RowMenu?.Close();
        await Settle(window);
        window.Left.SelectAll();
        await window.Left.ReadAgain();
        Expect(window.Left.Selected.Count == 3, "reading again keeps the rows selected");
        Press(window, Key.F5);
        await Shot("m04-copied");
        Expect(File.ReadAllBytes(Path.Join(copies, "MAZE#062000")).SequenceEqual(maze), "the copy keeps the type and address in its name");
        Expect(window.Right.Rows.Count() == 3, "the other pane shows the copies");

        Press(window, Key.Tab);
        Expect(window.Right.IsKeyboardFocusWithin, "Tab goes to the other pane");
        Press(window, Key.Tab);
        Expect(window.Left.IsKeyboardFocusWithin, "Tab comes back");
        await Change(main, window, folder, disk, disks, Shot);
        await Edit(window, disk, Shot);
        Press(window, Key.Back);
        await Settle(window);
        Expect(window.Left.Location?.Path == disk && window.Left.Rows.Count() == 3, "Backspace stays in the image, as there are no folders to go up to");

        await ChangeTape(window, Path.Join(copies, "tour.cas"), Shot);
        MediaLocation? place = window.Left.Location;
        window.OpenPath(copies);
        await Settle(window);
        Expect(
            window.Left.Location == place && window.Notifications.Any(text => text?.Contains("is a folder", StringComparison.Ordinal) == true),
            "a folder is said to be no image");


        window.Search("two", contents: true);
        await Shot("m05-search");
        Expect(window.Left.Rows.SingleOrDefault()?.File?.Name == "README", "a search finds a file by what it holds");

        if (session.Host.DeviceStates().Count == 0)
        {
            session.Hardware("slot6", new JsonObject { ["action"] = "addDiskII", ["sectors"] = 16 });
        }

        await Settle(window);
        if (session.Host.DeviceStates().FirstOrDefault()?.Id is { } drive)
        {
            session.Device(drive, "insert", new JsonObject { ["path"] = disk });
            await Settle(window);
            window.OpenDrive(drive);
            await Shot("m06-drive");
            Expect(window.Left.Location?.Title.StartsWith(session.Host.Name, StringComparison.Ordinal) == true, "the machine's drive opens");
            Expect(window.Left.Rows.Count() == 3, "the machine's disk lists its files");
            MediaWindow.Find(window.Left, "HELLO");
            await Settle(window);
            Expect(window.Left.Rows.SingleOrDefault()?.File?.Name == "HELLO", "a file on the machine's disk is found by its name");
            window.Left.FocusList();
            Press(window, Key.Back);
            await Settle(window);
            Expect(window.Left.Rows.Count() == 3, "Backspace goes back to the disk");
            File.WriteAllBytes(disk, DosDisk.Create(new byte[3 * 16 * DosDisk.SectorSize], [DosFile.Text("OTHER", "X\n")], 16));
            session.Device(drive, "insert", new JsonObject { ["path"] = disk });
            window.OpenDrive(drive);
            await Settle(window);
            Expect(window.Left.Rows.Single().Name == "OTHER", "opening the drive again shows the disk in it now");
            await ChangeDrive(window, session, drive, disk, Shot);
        }

        Press(window, Key.F9);
        await Shot("m07-one-pane");
        Expect(!window.Right.IsVisible, "F9 leaves one pane");
        Press(window, Key.F9);
        Press(window, Key.F3);
        await Shot("m08-preview");
        Press(window, Key.Escape);
        if (path is not null)
        {
            window.OpenPath(path);
            await Shot("m09-given");
        }

        window.OpenPath(disk);
        await Settle(window);
        Press(window, Key.Delete);
        await Settle(window);
        window.Close();
        await Shot("m09a-closing");
        Expect(window.IsVisible && window.Left.Location?.IsUnsaved == true, "closing asks about unsaved changes first");
        Press(window, Key.Escape);
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);

        // As a window leaves it that stops without closing.
        byte[] saved = File.ReadAllBytes(disk);
        byte[] changed = [.. saved];
        changed[^1] ^= 0xFF;
        using (UnsavedImages stopped = new()) { stopped.Keep([new(disk, FileRevision.Of(disk, saved), changed)]); }
        Task recover = window.Recover();
        await Shot("m09b-recover");
        Press(window, Key.Enter);
        await recover;
        await Settle(window);
        Expect(window.Left.Location?.IsUnsaved == true, "changes from a window that stopped come back");
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Expect(window.Left.Location?.IsUnsaved == false && File.ReadAllBytes(disk).SequenceEqual(saved), "they can be undone");
        Application.Current?.RequestedThemeVariant = ThemeVariant.Dark;
        await Shot("m10-dark");
        await ChangeRecorder(window, session, Path.Join(copies, "list.wav"), Shot);
    }

    // Edits a program and a text file, undoes that, and saves; the image is then as it was again.
    private static async Task Edit(MediaWindow window, string disk, Func<string, Task> shot)
    {
        byte[] before = File.ReadAllBytes(disk);
        window.Left.SelectRow("HELLO");
        await Settle(window);
        TextFileEditor editor = await Open();
        Expect(editor.IsKeyboardFocusWithin && editor.Text.StartsWith("10 HOME\n", StringComparison.Ordinal), "F4 edits a program's listing");
        editor.Text = "10 HOME\n20 END\n30 PRINT \"£\"\n";
        editor.Read();
        await shot("m11-edit-problem");
        Expect(editor.Problem?.StartsWith("Line 3", StringComparison.Ordinal) == true, "what a BASIC does not take is said, with its line");
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        Expect(File.ReadAllBytes(disk).SequenceEqual(before), "it is not saved");
        Press(window, Key.Escape);
        await shot("m11a-edit-ask");
        Press(window, Key.Enter);
        await Settle(window);
        Expect(window.Editor == editor, "it can be edited on");

        // Stored twice, the second time with the keyboard in the list.
        editor.Text = "10 HOME\n20 PRINT \"ONCE\"\n";
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        editor.Text = "10 HOME\n20 PRINT \"CHANGED\"\n";
        window.Left.FocusList();
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        IMediaVolume saved = MediaImage.Open(disk).Volumes[0];
        MediaFile hello = saved.List().First(file => file.Name == "HELLO");
        Expect(
            hello.Type == "A" && FilePreview.Of(saved.FileSystem, hello, saved.Read("HELLO")).Text.Contains("CHANGED", StringComparison.Ordinal),
            "Ctrl+S stores the text as a program, and saves the image");

        // The editor does not go on with a text that the image no longer has.
        window.Left.FocusList();
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Expect(window.Editor is null && window.PreviewText.Contains("ONCE", StringComparison.Ordinal), "undoing the edit shows the file as it is again");
        Press(window, Key.Y, KeyModifiers.Control);
        await Settle(window);
        editor = await Open();

        // Another file edited is after the first is put in the image.
        editor.Text += "30 END\n";
        window.Left.SelectRow("README");
        editor = await Open();
        await shot("m11b-edit-text");
        Expect(editor.Text == "ONE\nTWO\n" && window.Left.Location?.IsUnsaved == true, "F4 on another file edits that one, and keeps the change to the first");
        editor.Text = "ONE\nTHREE\n";
        Press(window, Key.Escape);
        await Settle(window);
        Expect(window.Editor is null && window.PreviewText == "ONE\nTHREE\n", "Escape keeps the text, and shows the file's preview again");
        for (int step = 0; step < 4; step++)
        {
            Press(window, Key.Z, KeyModifiers.Control);
            await Settle(window);
        }

        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        Expect(File.ReadAllBytes(disk).SequenceEqual(before), "each file's edit is undone as one change");
        await EditBytes(window, disk, shot);
        await EditSectors(window, disk, shot);

        async Task<TextFileEditor> Open()
        {
            Press(window, Key.F4);
            await Settle(window);
            return window.Editor as TextFileEditor ?? throw new TourCheckException("Expected the editor.");
        }
    }

    // Edits a binary file in hex, undoes that, and saves; the image is then as it was again.
    private static async Task EditBytes(MediaWindow window, string disk, Func<string, Task> shot)
    {
        byte[] before = File.ReadAllBytes(disk);
        window.Left.SelectRow("MAZE");
        Press(window, Key.F4);
        await Settle(window);
        HexFileEditor editor = window.Editor as HexFileEditor ?? throw new TourCheckException("Expected the hex editor.");
        byte[] maze = editor.Contents;
        Expect(editor.View.IsFocused && maze.Length == 300, "F4 edits a binary file in hex");
        editor.View.Type("4C");
        Press(window, Key.Tab);
        editor.View.Type("HI");
        Expect(editor.Read().AsSpan().StartsWith((ReadOnlySpan<byte>)[0x4C, (byte)'H', (byte)'I', maze[3]]), "digits and characters go over the bytes");
        await shot("m11c-edit-hex");
        for (int step = 0; step < 3; step++) { Press(window, Key.Z, KeyModifiers.Control); }
        Expect(!editor.IsChanged && editor.Read().SequenceEqual(maze), "each is undone in the editor");
        await EditCode(window, editor, shot);
        Press(window, Key.End, KeyModifiers.Control);
        editor.View.Type("!");
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        IMediaVolume saved = MediaImage.Open(disk).Volumes[0];
        MediaFile file = saved.List().First(file => file.Name == "MAZE");
        Expect(file.Address == 0x2000 && saved.Read("MAZE").Length == 301, "typing past the end makes the file longer, at its address");
        Press(window, Key.Escape);
        await Settle(window);
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        Expect(window.Editor is null && File.ReadAllBytes(disk).SequenceEqual(before), "the edit is undone as one change");
    }

    // Types a program over the first bytes and looks at its instructions, which follow the bytes, and undoes it.
    private static async Task EditCode(MediaWindow window, HexFileEditor editor, Func<string, Task> shot)
    {
        Press(window, Key.Tab);
        Press(window, Key.Home, KeyModifiers.Control);
        if (!editor.Code.IsEffectivelyVisible) { Press(window, Key.I, KeyModifiers.Control); }
        editor.View.Type("A900 200820 EA 20EDFD 4C0220");
        await Settle(window);
        Expect(!editor.IsListing && IsListed(at: 2, "JSR $2008", first: 2), "the instructions are those of the bytes typed");
        Press(window, Key.Home, KeyModifiers.Control);
        editor.View.Select(2, length: 0);
        Press(window, Key.Enter);
        Expect(editor.View.Caret == 8, "Enter goes where the instruction at the caret does");
        Press(window, Key.D, KeyModifiers.Control);
        await Settle(window);
        Expect(IsListed(at: 7, ".byte $ED", first: 7) && editor.Code.Lines.Any(line => line.Offset == 8), "Ctrl+D starts an instruction at the caret");
        Press(window, Key.D, KeyModifiers.Control);
        await Settle(window);
        Expect(IsListed(at: 8, "JSR $FDED", first: 6), "and once more takes that back");
        Press(window, Key.Left, KeyModifiers.Alt);
        Expect(editor.View.Caret == 2, "Alt+Left comes back");
        Expect(editor.Place("2008").Offset == 8 && editor.Place("+$10").Offset == 16, "a place is found by address and by offset");
        Expect(editor.Place("9000").Offset is null, "and an address outside the file is none");
        await shot("m11d-edit-code");
        double width = window.Width;
        window.Width = 800;
        await shot("m11e-edit-code-narrow");
        Expect(editor.Code.Bounds.Width >= editor.View.Bounds.Width, "they are under the bytes where there is no room beside them");
        window.Width = width;
        await Settle(window);
        Press(window, Key.G, KeyModifiers.Control);
        await shot("m11f-go-to");
        Press(window, Key.Escape);
        await Settle(window);
        editor.View.Select(6, length: 3);
        editor.View.Fill([0xEA], isText: false);
        await Settle(window);
        Expect(IsListed(at: 7, "NOP", first: 7), "the selected bytes are filled");
        while (editor.IsChanged) { Press(window, Key.Z, KeyModifiers.Control); }
        Press(window, Key.Tab);

        bool IsListed(int at, string text, int first)
        {
            CodeLine line = editor.Code.Lines[CodeListing.LineAt(editor.Code.Lines, at)];
            return line.Text == text && line.Offset == first && line.Address == 0x2000 + first;
        }
    }

    private static void ShowMap(MediaWindow window)
    {
        if (window.Map is null && window.Tape is null) { window.FoldMap(); }
    }

    // Gives the selected sector's bytes the keyboard.
    private static async Task<SectorEditor> OpenSector(MediaWindow window, DiskMapPanel map)
    {
        Press(window, Key.Enter);
        await Settle(window);
        SectorEditor editor = map.Bytes ?? throw new TourCheckException("Expected the sector's bytes.");
        Expect(editor.View.IsFocused, "Enter goes to the selected sector's bytes");
        return editor;
    }

    // Shows the disk's map, edits a sector of a file and one that the disk cannot do without, and undoes both.
    private static async Task EditSectors(MediaWindow window, string disk, Func<string, Task> shot)
    {
        byte[] before = File.ReadAllBytes(disk);
        window.Left.SelectRow("MAZE");
        ShowMap(window);
        await Settle(window);
        DiskMapPanel map = window.Map ?? throw new TourCheckException("Expected the map.");
        Expect(map.Said.Contains("MAZE", StringComparison.Ordinal), "the map goes to the selected file's first sector");
        await shot("m12-map");
        map.View.Focus();
        map.View.Select(map.Selected.Index + 1);
        SectorEditor editor = await OpenSector(window, map);
        Expect(window.Editor is null, "a sector is not being edited until it is typed over");
        Expect(editor.Contents.Length == DosDisk.SectorSize, "Enter edits the selected sector");
        Press(window, Key.End, KeyModifiers.Control);
        editor.View.Type("00");
        Expect(!editor.IsChanged, "typing past a sector's end does nothing");
        Press(window, Key.Home, KeyModifiers.Control);
        editor.View.Type("FF");
        await shot("m12a-edit-sector");
        Press(window, Key.Escape);
        await Settle(window);
        Expect(window.Editor is null && map.View.IsFocused, "Escape puts the sector in the image and goes back to the map");
        byte[] changed = MediaImage.Open(disk).Bytes;
        Expect(changed.Zip(before).Count(pair => pair.First != pair.Second) == 1, "only its byte changed");

        // Without DOS's table of contents the disk is none that reads.
        map.View.Select(17 * 16);
        editor = await OpenSector(window, map);
        Press(window, Key.A, KeyModifiers.Control);
        Press(window, Key.Home, KeyModifiers.Control);
        editor.View.Type(string.Concat(Enumerable.Repeat("FF", DosDisk.SectorSize)));
        Press(window, Key.Escape);
        await Settle(window);
        await shot("m12b-unreadable");
        Expect(window.Map is { IsRaw: true }, "the disk's sectors show once its volume is gone");
        Expect(window.Left.Location is ImageLocation { Volume: null }, "and the pane says that it has none");

        map.View.Focus();
        map.View.Select(0);
        _ = await OpenSector(window, map);
        Expect(map.IsRaw, "a sector of a disk with no volume opens");
        Press(window, Key.Escape);
        await Settle(window);
        Expect(window.Editor is null && map.IsRaw && map.View.IsFocused, "and Escape goes back to the disk's sectors");
        await window.Undo();
        await Settle(window);
        Expect(window.Map is { IsRaw: false }, "the volume's map is back");
        map.View.Focus();
        await window.Undo(redo: true);
        await Settle(window);
        Expect(map.IsRaw && map.View.IsFocused, "and goes, and the keyboard stays on it");
        await window.Undo();
        await Settle(window);
        map.View.Focus();
        await window.Undo();
        await Settle(window);
        Expect(window.Map is not null && map.View.IsFocused, "a map that is read again keeps the keyboard");
        Expect(window.Left.Rows.Any(item => item.Name == "MAZE"), "Undo brings back a disk that no longer read");
        Expect(MediaImage.Open(disk).Bytes.SequenceEqual(before), "and every byte of it");

        // A sector picked selects the file that has it.
        window.Left.SelectRow("HELLO");
        await Settle(window);
        int hello = map.Selected.Index;
        window.Left.SelectRow("MAZE");
        await Settle(window);
        map.View.Focus();
        map.View.Select(hello - 1);
        Press(window, Key.Down);
        await Settle(window);
        Expect(window.Left.Selected.Single().Name == "HELLO" && map.Selected.Index == hello, "a sector picked selects its file, and stays picked");
        Expect(map.View.IsFocused, "and the keyboard stays on the map");
        await shot("m12c-sector-file");
        window.Left.SelectRow("MAZE");
        await Settle(window);

        // Another program writes the file, which the window has no changes to now.
        byte[] written = [.. before];
        written[^1] ^= 0xFF;
        File.WriteAllBytes(disk, written);
        await window.Left.ReadAgain();
        await Settle(window);
        map.View.Select(map.Selected.Index + 1);
        editor = await OpenSector(window, map);
        Expect(!editor.View.IsReadOnly, "a sector of an image that another program wrote is edited as it is now");
        byte[] first = [.. map.Bytes?.Contents ?? []];
        editor.View.Type((first[0] ^ 0xFF).ToString("X2", CultureInfo.InvariantCulture));

        // The next is typed over while that goes in the image.
        map.View.Select(map.Selected.Index + 1);
        SectorEditor beside = map.Bytes ?? throw new TourCheckException("Expected the next sector's bytes.");
        Expect(beside.View.IsFocused, "the keyboard goes on to another sector's bytes");
        beside.View.Type((beside.Contents[0] ^ 0xFF).ToString("X2", CultureInfo.InvariantCulture));
        await Settle(window);
        Press(window, Key.Escape);
        await Settle(window);
        Expect(window.Editor is null && map.Unstored is null, "two sectors typed over one after the other are both stored");
        Expect(MediaImage.Open(disk).Bytes.Zip(written).Count(pair => pair.First != pair.Second) == 2, "with a byte of each in the image that the other program wrote");
        await window.Undo();
        await window.Undo();
        await Settle(window);
        Expect(MediaImage.Open(disk).Bytes.SequenceEqual(written), "and each is undone");
        File.WriteAllBytes(disk, before);
        await window.Left.ReadAgain();
        await Settle(window);
        window.ShowAs(kind: null);
        await Settle(window);
        Expect(window.Map is not null, "the map stays beside the file's preview");

        // On the disk's row in its folder, the preview follows what is undone.
        ShowMap(window);
        await Settle(window);
        map.View.Focus();
        map.View.Select(17 * 16);
        editor = await OpenSector(window, map);
        Press(window, Key.Home, KeyModifiers.Control);
        editor.View.Type(string.Concat(Enumerable.Repeat("FF", DosDisk.SectorSize)));
        Press(window, Key.Escape);
        await Settle(window);
        window.ShowAs(kind: null);
        MediaLocation place = window.Left.Location ?? throw new TourCheckException("Expected a place in the left pane.");
        window.Left.Go(MediaLocation.Of(Path.GetDirectoryName(disk) ?? ""));
        await Settle(window);
        window.Left.SelectRow(Path.GetFileName(disk));
        await Settle(window);
        Expect(!window.PreviewText.Contains("DOS 3.3", StringComparison.Ordinal), "a disk's row says that no file system reads");
        await window.Undo();
        await Settle(window);
        Expect(window.PreviewText.Contains("DOS 3.3", StringComparison.Ordinal), "and that it reads again once that is undone");

        // Past what the window shows of so long a text.
        MediaItem row = window.Left.Selected[0];
        string? whole = row.Preview(FilePreviewKind.Bytes)?.Text;
        await window.Undo(redo: true);
        Expect(row.Preview(FilePreviewKind.Bytes)?.Text != whole, "its bytes follow what is made again too");
        await window.Undo();
        Expect(row.Preview(FilePreviewKind.Bytes)?.Text == whole, "and what is undone");
        await Settle(window);
        window.Left.Go(place);
        await Settle(window);
        window.Left.SelectRow("MAZE");
        window.Left.FocusList();
    }

    // Shows a tape's files along it, reorders and edits them, copies a file there, and closes its tab.
    private static async Task ChangeTape(MediaWindow window, string tape, Func<string, Task> shot)
    {
        byte[] listing = "10 PRINT 1\r"u8.ToArray();
        byte[] before =
        [
            .. CocoTape.Write("FIRST", 0x3000, new byte[2000], 0x3000),
            .. CocoTape.Write("SECOND", 0x3000, [1, 2, 3], 0x3000)
        ];

        File.WriteAllBytes(tape, before);
        window.OpenPath(tape);
        await Settle(window);
        window.Left.FocusList();
        window.Left.SelectRow("SECOND");
        ShowMap(window);
        await shot("m13-tape");
        TapePanel strip = window.Tape ?? throw new TourCheckException("Expected the tape.");
        Expect(strip.Marked.SequenceEqual(["SECOND"]), "the tape marks the selected file");
        Expect(strip.Times.Contains("0:00", StringComparison.Ordinal), "and says when each plays");
        Press(window, Key.Up, KeyModifiers.Alt | KeyModifiers.Shift);
        await Settle(window);
        Expect(MediaImage.Open(tape).Volumes[0].List().Select(file => file.Name).SequenceEqual(["SECOND", "FIRST"]), "Alt+Shift+Up moves it earlier");
        Expect(window.Tape is not null && window.Left.Selected.Single().Name == "SECOND", "and keeps it selected");
        Press(window, Key.Up, KeyModifiers.Alt | KeyModifiers.Shift);
        await Settle(window);
        Expect(window.Left.Rows.Count() == 2, "the first file has nowhere earlier to go");
        Press(window, Key.F4);
        await Settle(window);
        Expect(window.Editor is HexFileEditor && window.Tape is not null, "F4 edits a tape's file, under which the tape stays");
        Press(window, Key.Escape);
        await Settle(window);
        Expect(window.Editor is null && window.Tape is not null, "Escape goes back to the file's preview");
        string text = Path.Join(Path.GetDirectoryName(tape), "LIST.BAS");
        File.WriteAllBytes(text, listing);
        await window.Right.ReadAgain();
        window.Right.SelectRow("LIST.BAS");
        Press(window, Key.Tab);
        Press(window, Key.F5);
        await shot("m13a-tape-copied");
        Expect(MediaImage.Open(tape).Volumes[0].List().Count == 3, "a file copied to the tape goes on it");
        Press(window, Key.Tab);
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Expect(MediaImage.Open(tape).Bytes.SequenceEqual(before), "Undo has the tape as it was");
        window.FoldMap();
        await Settle(window);
        Expect(window.Tape is null, "the tape collapses");
        Press(window, Key.W, KeyModifiers.Control);
        await Settle(window);
        File.Delete(text);
        File.Delete(tape);
        await OpenRecording(window, Path.ChangeExtension(tape, ".wav"), shot);
    }

    // Changes the tape in a Model 100's recorder beside it, and puts it back in the recorder.
    private static async Task ChangeRecorder(MediaWindow window, MachineSession session, string file, Func<string, Task> shot)
    {
        File.WriteAllBytes(file, Trs80Model100TapeFiles.ToTape(
            [new("LIST", "DO", "Milk\r\n"u8.ToArray()), new("NOTE", "DO", "Call\r\n"u8.ToArray())]).ToWave());

        session.Switch(new JsonObject { ["machine"] = "trs80-model100" });
        await Settle(window);
        string drive = session.Host.DeviceStates().First(device => device.Kind == DeviceKind.TapeDrive).Id;
        session.Device(drive, "insert", new JsonObject { ["path"] = file });
        await Settle(window);
        window.OpenDrive(drive);
        await Settle(window);
        window.Left.FocusList();
        window.Left.SelectRow("LIST.DO");
        ShowMap(window);
        await shot("m14-recorder");
        Expect(window.Tape is not null && window.Left.Rows.Count() == 2, "the tape in a machine's recorder opens");
        Press(window, Key.Delete);
        await Settle(window);
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        await shot("m14a-recorder-saved");
        Expect(window.Left.Location?.IsUnsaved == false && window.Left.Rows.Single().Name == "NOTE.DO", "Save puts the changed tape in the recorder");
        Expect(window.Notifications.Any(note => note?.Contains("at its start", StringComparison.Ordinal) == true), "and says that it is at its start");
        DeviceState state = session.Host.DeviceStates().First(each => each.Id == drive);
        Expect(state.Media is { Changed: true } media && media.Label == file, "still its file's, changed");
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        Expect(window.Left.Rows.Count() == 2 && window.Left.Location?.IsUnsaved == false, "Undo and Save put it back");
        window.ShowAs(kind: null);
        Press(window, Key.W, KeyModifiers.Control);
        await Settle(window);
        session.Device(drive, "eject", new JsonObject { ["discard"] = true });
        File.Delete(file);
    }

    // A Model 100's tape is a recording of its sound.
    private static async Task OpenRecording(MediaWindow window, string tape, Func<string, Task> shot)
    {
        // 10 PRINT 6*7
        byte[] program = [0x12, 0x80, 0x0A, 0x00, 0xA3, 0x20, (byte)'6', 0xD2, (byte)'7', 0x00, 0x00, 0x00];
        Trs80Model100Tape sound = Trs80Model100TapeFiles.ToTape([new("PROG", "BA", program), new("LIST", "DO", "Milk\r\n"u8.ToArray())]);
        File.WriteAllBytes(tape, sound.ToWave());
        window.OpenPath(tape);
        await Settle(window);
        window.Left.FocusList();
        window.Left.SelectRow("PROG.BA");
        ShowMap(window);
        await shot("m13b-recording");
        Expect(window.Tape?.Signal?.Parts.Count > 1000 && window.Left.Rows.Count() == 2, "a recording of a Model 100's tape lists its files and shows its sound");
        Press(window, Key.F4);
        await Settle(window);
        Expect(window.Editor is TextFileEditor, "F4 edits its BASIC program");
        Press(window, Key.Escape);
        await Settle(window);
        window.ShowAs(kind: null);
        await Settle(window);
        Press(window, Key.W, KeyModifiers.Control);
        await Settle(window);
        File.Delete(tape);

        // A recording of nothing that reads, a tone that comes and goes.
        const int Rate = 8000;
        byte[] tone = WaveFile.Create(Rate * 4, Rate);
        for (int sample = 0; sample < Rate * 4; sample++)
        {
            WaveFile.Put(tone, sample, (short)(Math.Sin(sample * 0.7) * Math.Sin(sample * Math.PI / Rate) * 9000));
        }

        File.WriteAllBytes(tape, tone);
        window.OpenPath(tape);
        await shot("m13c-sound");
        Expect(window.Tape?.Signal is not null && window.Tape.Times.StartsWith("0:00:04 of sound", StringComparison.Ordinal), "a recording that no files read from shows its sound");
        window.ShowAs(kind: null);
        await Settle(window);
        Press(window, Key.W, KeyModifiers.Control);
        await Settle(window);
        File.Delete(tape);
    }

    // Changes the disk in a drive beside the machine, puts it in the drive, and is asked when the machine has another.
    private static async Task ChangeDrive(MediaWindow window, MachineSession session, string drive, string disk, Func<string, Task> shot)
    {
        DiskStamp? before = session.Host.StampOf(drive);
        window.Left.SelectRow("OTHER");
        Press(window, Key.Delete);
        await Settle(window);
        Expect(!window.Left.Rows.Any() && window.Left.Location?.IsUnsaved == true, "a file on the machine's disk is deleted, not in the drive yet");
        Expect(session.Host.StampOf(drive) == before, "the disk in the drive is as it was");
        await shot("m06a-drive-changed");
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        await shot("m06b-drive-saved");
        Expect(Files() == 0 && window.Left.Location?.IsUnsaved == false, "Save puts the changed disk in the drive");
        DeviceState state = session.Host.DeviceStates().First(each => each.Id == drive);
        Expect(state.Media is { Changed: true } media && media.Label == disk, "where it is still its image's, changed");
        Expect(MediaImage.Open(disk).Volumes[0].List().Count == 1, "and the image is not written");
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Expect(window.Left.Rows.Any(), "Undo has the file back");

        // Another image's disk goes in the drive meanwhile, and then the first again.
        string another = Path.Join(Path.GetDirectoryName(disk), "another.dsk");
        File.Copy(disk, another, overwrite: true);
        session.Device(drive, "eject", new JsonObject { ["discard"] = true });
        session.Device(drive, "insert", new JsonObject { ["path"] = another });
        DiskStamp? swapped = session.Host.StampOf(drive);
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        await shot("m06d-drive-other");
        Expect(window.Left.Location?.IsUnsaved == true && session.Host.StampOf(drive) == swapped, "Save leaves another image's disk alone");
        session.Device(drive, "eject", new JsonObject { ["discard"] = true });
        session.Device(drive, "insert", new JsonObject { ["path"] = disk });
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        await shot("m06c-drive-asks");
        Expect(window.Left.Location?.IsUnsaved == true, "Save asks before it replaces a disk that is another now");
        Press(window, Key.Escape);
        await Settle(window);
        Press(window, Key.Y, KeyModifiers.Control);
        await Settle(window);
        Expect(window.Left.Location?.IsUnsaved == false, "Redo leaves nothing to save");
        for (int wait = 0; !window.Left.Rows.Any() && wait < 20; wait++) { await Settle(window); }
        Expect(window.Left.Rows.Any(), "and the pane follows the drive to the disk in it now");

        // The machine writes to the disk before a change is saved.
        MediaImage now = Read();
        byte[] machines = [.. now.Bytes];
        machines[^1] ^= 0xFF;
        window.Left.SelectRow("OTHER");
        Press(window, Key.Delete);
        await Settle(window);
        now.Drive?.Write(machines, now.Drive.Stamp);
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        Press(window, Key.Enter);
        await Settle(window);
        await shot("m06e-drive-replaced");
        Expect(Files() == 0 && window.Left.Location?.IsUnsaved == false, "Replace puts the changed disk in the drive");
        FlatButton back = window.GetVisualDescendants().OfType<FlatButton>().First(button => AutomationProperties.GetName(button) == "Put the Machine's Back");
        back.Press();
        await Settle(window);
        Expect(Read().Bytes.SequenceEqual(machines), "and the machine's can be put back");
        for (int wait = 0; !window.Left.Rows.Any() && wait < 20; wait++) { await Settle(window); }
        Expect(window.Left.Rows.Any(), "which the pane then shows");

        MediaImage Read() => session.Host.DiskImage(drive, () => session.Host, () => throw new InvalidOperationException());
        int Files() => Read().Volumes[0].List().Count;
    }

    // Finds the damage planted on a disk, and repairs it.
    private static async Task CheckDisk(MainWindow main, MediaWindow window, string folder, string disks, Func<string, Task> shot)
    {
        NewImageKind kind = NewImage.Kinds.First(kind => kind.Id == "dos33");
        IEditableVolume whole = Read(NewImage.Create(kind, ".dsk"));
        byte[] image = Read(whole.Write("LETTER", new byte[600])).Write("NOTES", new byte[600]);
        byte[] damaged = [.. image];
        const int Table = (17 * 16 * 256) + 0x38;
        damaged.AsSpan(Table + (18 * 4), 2).Fill(0xFF);
        damaged[Table + (30 * 4)] = 0;
        string disk = Path.Join(disks, "damaged.dsk");
        File.WriteAllBytes(disk, damaged);
        window.OpenPath(disk);
        await Settle(window);
        MediaPane pane = window.Right.Location?.Title == "damaged.dsk" ? window.Right : window.Left;
        Task check = window.CheckVolume();
        await shot("m04f-check");
        Press(window, Key.Enter);
        await shot("m04g-check-again");
        Press(window, Key.Enter);
        await check;
        await shot("m04h-checked");
        Expect(window.Notifications.Any(text => text?.Contains("has no damage", StringComparison.Ordinal) == true), "each repair is made, and then nothing is wrong");
        Expect(ImageEdits.Find(disk)?.Bytes.SequenceEqual(image) == true, "the repaired disk is as it was");
        Expect(File.ReadAllBytes(disk).SequenceEqual(damaged), "a repair is not saved until it is");
        Expect(pane.IsKeyboardFocusWithin, "the keyboard goes back to the files after a check");
        await window.Undo();
        await window.Undo();
        Press(window, Key.W, KeyModifiers.Control);
        await Settle(window);

        // Deletes a file of the whole disk, and recovers it.
        string other = Path.Join(disks, "deleted.dsk");
        File.WriteAllBytes(other, Read(image).Delete("NOTES"));
        window.OpenPath(other);
        await Settle(window);
        pane = window.Right.Location?.Title == "deleted.dsk" ? window.Right : window.Left;
        Expect(pane.Rows.All(item => item.Name != "NOTES"), "a deleted file does not show");
        Task recover = window.RecoverFiles();
        await shot("m04i-deleted");
        Press(window, Key.Enter);
        await recover;
        await shot("m04j-recovered");
        Expect(pane.Rows.Any(item => item.Name == "NOTES"), "a recovered file shows again");
        Expect(ImageEdits.Find(other)?.Bytes.SequenceEqual(image) == true, "the disk is as it was before the file was deleted");
        Expect(pane.IsKeyboardFocusWithin, "the keyboard goes back to the files after a recovery");
        await window.Undo();

        // Compares it with the disk before, in the other pane, and shows what differs.
        MediaPane beside = pane == window.Left ? window.Right : window.Left;
        MediaLocation before = beside.Location ?? throw new TourCheckException("Expected a place in the other pane.");
        string old = Path.Join(disks, "before.dsk");
        File.WriteAllBytes(old, Read(image).Write("LETTER", new byte[601], overwrite: true));
        beside.Go(MediaLocation.Of(old));
        await Settle(window);
        window.ComparePanes();
        await Settle(window);
        CompareWindow compare = main.Comparison ?? throw new TourCheckException("Expected the window that compares.");
        await ShotOf("m04k-compare");
        CompareRow? differs = compare.View.Selected;
        bool isLetter = differs is { Differs: true, First.Name: "LETTER", Second.Name: "LETTER" };
        Expect(isLetter, "the file that differs is selected");
        DiffView shown = compare.View.Differences;
        Expect(shown.Current == 0 && shown.Layout == DiffLayout.Both, "and its first difference is gone to, side by side");
        shown.Layout = DiffLayout.Inline;
        await ShotOf("m04l-compare-inline");
        Expect(shown.Lines.Any(line => line.Kind == DiffLineKind.Removed), "or inline");
        shown.Layout = DiffLayout.Right;
        await ShotOf("m04l-compare-right");
        Expect(shown.Lines.All(line => line.Kind != DiffLineKind.Removed), "or only the right side");
        compare.Close();
        await Settle(window);
        Expect(main.Comparison is null, "a comparison closes");
        window.Activate();
        beside.Go(before);
        await Settle(window);
        Press(window, Key.W, KeyModifiers.Control);
        await Settle(window);

        async Task ShotOf(string name)
        {
            await Settle(window);
            Save(compare, Path.Join(folder, name + ".png"));
        }

        static IEditableVolume Read(byte[] image) => (IEditableVolume)MediaRecognizer.Read(image, ".dsk")[0].Volumes[0];
    }

    // Opens a disk with nothing on it, formats it, writes one of its sectors, and formats it again for another system.
    private static async Task FormatDisk(MediaWindow window, string disks, Func<string, Task> shot)
    {
        string disk = Path.Join(disks, "blank.woz");
        await window.MakeImage(disk, NewImage.Unformatted.First(kind => kind.Id == "blank-apple2"), name: null, kilobytes: null, system: null);
        await Settle(window);
        MediaPane pane = window.Right.Location?.Title == "blank.woz" ? window.Right : window.Left;
        Expect(pane.Location is ImageLocation { Volume: null }, "a disk with nothing on it opens");
        window.FoldPreview();
        await Settle(window);
        Expect(!window.ShowsPreview, "its preview, open as it was left, collapses too");
        window.FoldPreview();
        await Settle(window);
        await shot("m04m-unformatted");
        Task format = window.FormatDisk();
        await shot("m04n-format");
        Press(window, Key.Enter);
        await format;
        await Settle(window);
        Expect(pane.Location is ImageLocation { Volume.FileSystem: "DOS 3.3" }, "it is formatted as what was picked");
        ShowMap(window);
        await Settle(window);
        DiskMapPanel map = window.Map ?? throw new TourCheckException("Expected the sectors.");
        map.View.Focus();
        map.View.Select(20);
        SectorEditor editor = await OpenSector(window, map);
        editor.View.Type("A5");
        Press(window, Key.Escape);
        await Settle(window);
        await shot("m04o-sector");
        Expect(!map.IsRaw && map.Said.Contains("system", StringComparison.Ordinal), "a sector of the system can be edited");
        Expect(MediaImage.Open(disk).Volumes[0] is ISectorVolume written && written.ReadSector(20)[0] == 0xA5, "and what was typed reads back from it");
        await window.Undo();
        await window.Undo();
        await Settle(window);
        Expect(pane.Location is ImageLocation { Volume: null }, "Undo takes the format back");
        window.ShowAs(kind: null);
        Press(window, Key.W, KeyModifiers.Control);
        await Settle(window);
    }

    // Makes a hard disk with two partitions, and resizes one, deletes the other, adds one in its place, and undoes it all;
    // then gives a blank disk a table.
    private static async Task PartitionDisk(MediaWindow window, string disks, Func<string, Task> shot)
    {
        const int Megabyte = 2048;
        string disk = Path.Join(disks, "work.hda");
        NewImageKind kind = NewImage.Kinds.First(kind => kind.Id == "mac-hd");
        await window.MakeImage(disk, kind, "Work", kilobytes: 20480, system: null, partitions: "8M,4M");
        await Settle(window);
        byte[] made = File.ReadAllBytes(disk);
        Task open = window.ShowPartitions();
        await Settle(window);
        PartitionsView view = window.Partitions ?? throw new TourCheckException("Expected the partitions.");
        await shot("m04p-partitions");
        Expect(view.Parts.Count == 5 && view.Selected.Partition?.Volume?.Name == "Work", "a new hard disk has the partitions asked for, and its driver");
        view.Ask(PartitionAction.Delete);
        await Settle(window);
        Expect(view.Selected.Partition is null, "a deleted partition's space is free");

        // The second comes while the first is being done.
        Press(window, Key.Z, KeyModifiers.Control);
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Expect(window.Partitions == view && view.Parts.Count == 5, "Undo pressed twice leaves the partitions open");
        view.Select(3);
        view.Ask(PartitionAction.Resize);
        await Settle(window);
        await shot("m04q-resize");
        Type("6M");
        await Settle(window);
        Expect(view.Selected.Partition?.Volume is not null && view.Selected.Blocks.Length == 6 * Megabyte, "a partition is resized with its volume");
        double end = view.Bar.End() ?? throw new TourCheckException("Expected the end of a partition.");
        Expect(view.Bar.Press(end), "a partition's end is taken in the bar");
        view.Bar.Drag(end + 5000);
        Expect(view.Said.Contains("Let go", StringComparison.Ordinal), "the size is shown as the end is dragged");
        view.Bar.Drop();
        await Settle(window);
        Expect(view.Selected.Blocks.Length > 6 * Megabyte && view.Parts.Count == 4, "a dragged end stops where the free space does");
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        view.Select(4);
        Press(window, Key.Insert);
        await Settle(window);
        Press(window, Key.Enter);
        await Settle(window);
        Press(window, Key.Enter);
        await Settle(window);
        Type("Third");
        await Settle(window);
        await shot("m04r-added");
        Expect(view.Parts.Count == 5 && view.Selected.Partition?.Volume?.Name == "Third", "a partition is added in the free space");
        view.Ask(PartitionAction.More);
        await shot("m04s-more");
        Press(window, Key.Escape);
        await Settle(window);
        view.Select(3);
        view.Ask(PartitionAction.Move);
        await Settle(window);
        Press(window, Key.Escape);
        await Settle(window);
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        Expect(File.ReadAllBytes(disk).AsSpan().SequenceEqual(made), "Undo takes each change back");
        Press(window, Key.Escape);
        await open;
        await Settle(window);
        Expect(window.Partitions is null, "Escape closes the partitions");
        Press(window, Key.W, KeyModifiers.Control);
        await Settle(window);

        string blank = Path.Join(disks, "blank.img");
        File.WriteAllBytes(blank, new byte[4 * Megabyte * PartitionedDisk.BlockSize]);
        window.OpenPath(blank);
        await Settle(window);
        open = window.ShowPartitions();
        await Settle(window);
        await shot("m04t-table");
        Press(window, Key.Enter);
        await Settle(window);
        view = window.Partitions ?? throw new TourCheckException("Expected the partitions of a disk with a new table.");
        Expect(view.Parts.Any(part => part.Partition?.Role == PartitionRole.Driver), "a blank disk gets a table and the driver");
        Press(window, Key.Z, KeyModifiers.Control);
        await open;
        await Settle(window);
        Expect(window.Partitions is null, "undoing the table closes the partitions");
        Press(window, Key.W, KeyModifiers.Control);
        await Settle(window);

        void Type(string text)
        {
            TextBox box = window.FocusManager?.GetFocusedElement() as TextBox ?? throw new TourCheckException("Expected a box to type in.");
            box.Text = text;
            Press(window, Key.Enter);
        }
    }

    // Edits text on a Commodore disk, and goes over its map.
    private static async Task CommodoreDisk(MediaWindow window, string disks, Func<string, Task> shot)
    {
        string disk = Path.Join(disks, "work.d64");
        byte[] image = NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "commodore"), ".d64", "WORK");
        image = Read(image).Write("NOTES", "ONE\r"u8);
        File.WriteAllBytes(disk, Read(image).Write("GAME", new byte[6000]));
        window.OpenPath(disk);
        await Settle(window);
        MediaPane pane = window.Right.Location?.Title == "work.d64" ? window.Right : window.Left;
        pane.SelectRow("NOTES");
        Press(window, Key.F4);
        await Settle(window);
        TextFileEditor editor = window.Editor as TextFileEditor ?? throw new TourCheckException("Expected the editor.");
        editor.Text = "Two £\n";
        Press(window, Key.Escape);
        await Settle(window);
        Expect(window.PreviewText == "Two £\n", "text on a Commodore disk has its own letters");
        pane.SelectRow("GAME");
        ShowMap(window);
        await Settle(window);
        DiskMapPanel map = window.Map ?? throw new TourCheckException("Expected the map.");
        await shot("m04m-commodore-map");
        map.View.Focus();

        // Its columns are as many as fill the room, whatever a track has.
        map.View.Select(0);
        Press(window, Key.Right);
        int rows = map.Selected.Index;
        Expect(rows > 1, "Right goes to the sector beside");
        Press(window, Key.Down);
        Expect(map.Selected.Index == rows + 1, "Down to the next");
        Press(window, Key.Home);
        Expect(map.Selected.Index == rows, "Home to the column's first");
        Press(window, Key.Left);
        Expect(map.Selected.Index == 0, "and Left to the column before");
        Press(window, Key.End, KeyModifiers.Control);
        Press(window, Key.Right);
        Expect(map.Selected.Index == 682, "the disk's last sector has none after it");
        window.ShowAs(kind: null);
        await Settle(window);
        pane.FocusList();
        await window.Undo();
        await Settle(window);
        Press(window, Key.W, KeyModifiers.Control);
        await Settle(window);

        static IEditableVolume Read(byte[] image) => (IEditableVolume)MediaRecognizer.Read(image, ".d64")[0].Volumes[0];
    }

    // Copies a file into the image and moves one off it, undoes that, and saves; the image is then as it was again.
    private static async Task Change(MainWindow main, MediaWindow window, string folder, string disk, string disks, Func<string, Task> shot)
    {
        byte[] before = File.ReadAllBytes(disk);
        MediaLocation copies = window.Right.Location ?? throw new TourCheckException("Expected a place in the right pane.");
        File.WriteAllText(Path.Join(copies.Path, "new, file.txt"), "NEW");
        await window.Right.ReadAgain();
        Press(window, Key.Tab);
        window.Right.SelectRow("new, file.txt");
        Press(window, Key.F5);
        await shot("m04a-copied-in");
        Expect(window.Left.Rows.Any(item => item.Name == "NEW. FILE.TXT"), "a local file is copied to the image, under a name it takes");
        Expect(window.Left.Location?.IsUnsaved == true && File.ReadAllBytes(disk).SequenceEqual(before), "the image is not saved yet");

        string other = Path.Join(disks, "other.dsk");
        File.WriteAllBytes(other, DosDisk.Create(new byte[3 * 16 * DosDisk.SectorSize], [DosFile.Text("OTHER", "X\n")], 16));
        window.Right.Go(MediaLocation.Of(other));
        await Settle(window);
        Press(window, Key.Tab);
        window.Left.SelectRow("MAZE");
        Press(window, Key.F6);
        await shot("m04b-moved");
        Expect(window.Left.Rows.All(item => item.Name != "MAZE"), "a file moved leaves its image");
        Expect(window.Right.Rows.Any(item => item.Name == "MAZE" && item.Detail == "$2000"), "it is on the other, with its address");
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Expect(window.Left.Rows.Any(item => item.Name == "MAZE") && window.Right.Rows.Count() == 1, "Undo takes a move back on both images");

        window.Right.Go(MediaLocation.Of(disk));
        await Settle(window);
        int count = window.Left.Rows.Count();
        window.Left.SelectRow("MAZE");
        Press(window, Key.F6);
        await Settle(window);
        Expect(window.Left.Rows.Count() == count && window.Right.Rows.Count() == count, "files moved to where they are stay there");
        window.Right.Back();
        await Settle(window);
        Press(window, Key.Delete);
        await Settle(window);
        window.Right.Forward();
        await Settle(window);
        Expect(window.Right.Rows.Count() == count - 1, "going forward shows the image as it was changed since");
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        window.Right.Back();
        await Settle(window);

        window.Right.Go(new SearchLocation("MAZE", disk, contents: false));
        await Settle(window);
        window.Left.SelectRow("MAZE");
        Press(window, Key.Delete);
        await Settle(window);
        Expect(!window.Right.Rows.Any(), "a search's results lose a file as it is deleted");
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);

        string same = Path.Join(disks, "same.dsk");
        DosFile[] files = [.. Enumerable.Range(1, 3).Select(_ => DosFile.Text("SAME", "X\n"))];
        File.WriteAllBytes(same, DosDisk.Create(new byte[3 * 16 * DosDisk.SectorSize], files, 16));
        window.Right.Go(MediaLocation.Of(same));
        await Settle(window);
        Press(window, Key.Tab);
        window.Right.SelectRow("SAME");
        Press(window, Key.Delete);
        await Settle(window);
        Expect(window.Right.Rows.Count() == 2 && window.Right.Selected.Count == 1, "of files with one name, one is selected as one was");
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Press(window, Key.Tab);
        window.Right.Back();
        window.Right.Back();
        await Settle(window);

        window.Left.SelectRow("NEW. FILE.TXT");
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        Expect(window.Left.Location?.IsUnsaved == false && !File.ReadAllBytes(disk).SequenceEqual(before), "Ctrl+S saves the image");
        Press(window, Key.Delete);
        await Settle(window);
        Expect(window.Left.Rows.Count() == 3, "Delete deletes the file");
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        Expect(File.ReadAllBytes(disk).SequenceEqual(before), "undoing past a save and saving again gives the image back");

        await CheckDisk(main, window, folder, disks, shot);
        await FormatDisk(window, disks, shot);
        await PartitionDisk(window, disks, shot);
        await CommodoreDisk(window, disks, shot);
        NewImageKind proDos = NewImage.Kinds.First(kind => kind.Id == "prodos");
        await window.MakeImage(Path.Join(disks, "new.po"), proDos, "FRESH", kilobytes: 800, system: null, window.Right);
        await shot("m04c-new");
        Expect(window.Right.Location?.IsUnsaved == false && !window.Right.Rows.Any(), "a new image is made empty, and shown");
        window.Left.SelectRow("MAZE");
        Press(window, Key.F5);
        await Settle(window);
        Expect(window.Right.Rows.Any(item => item.Name == "MAZE"), "a file is copied to a new image");
        window.Left.SelectRow("README");
        Press(window, Key.F5);
        await shot("m04e-convert");
        Expect(window.Right.Rows.All(item => item.Name != "README"), "text for another system asks whether to convert it");
        Press(window, Key.Enter);
        await Settle(window);
        IMediaVolume? fresh = (window.Right.Location as ImageLocation)?.Volume;
        Expect(fresh?.Read("README").All(value => value < 0x80) == true, "DOS text has no high bits on ProDOS");
        await window.MakeImage(Path.Join(disks, "new.po"), proDos, "OTHER", kilobytes: null, system: null, window.Right);
        Expect(window.Notifications.Any(text => text?.Contains("not saved", StringComparison.Ordinal) == true), "an image with changes is not made anew");
        Press(window, Key.Tab);
        Press(window, Key.S, KeyModifiers.Control);
        await Settle(window);
        await window.MakeImage(Path.Join(disks, "new.po"), proDos, "OTHER", kilobytes: null, system: null, window.Left);
        await Settle(window);
        Expect(!window.Left.Rows.Any() && !window.Right.Rows.Any(), "an image made anew shows so in every pane");

        (_, IReadOnlyList<ConvertedImage> formats) = MediaWindow.Conversions(MediaImage.Open(Path.Join(disks, "new.po")), volume: 1);
        ConvertedImage woz = formats.First(converted => converted.Format == "WOZ");
        Expect(woz.Image.IsLossless, "a ProDOS disk is a WOZ with nothing lost");
        await window.SaveConverted(Path.Join(disks, "new.woz"), woz, window.Right);
        await Settle(window);
        ImageLocation? saved = window.Right.Location as ImageLocation;
        Expect(saved?.Title == "new.woz" && saved.Volume?.Name == "OTHER", "a converted image is saved and shown");
        IReadOnlyList<string> losses = [.. Enumerable.Range(1, 20).Select(track => $"Track {track} is not formatted.")];
        EncodedImage less = new(woz.Image.Bytes, losses);
        Task lossy = window.SaveConverted(Path.Join(disks, "lossy.woz"), new("WOZ", "woz", less), window.Right);
        await shot("m04d-losses");
        Press(window, Key.D0, KeyModifiers.Control);
        Press(window, Key.OemPlus, KeyModifiers.Control);
        Press(window, Key.OemPlus, KeyModifiers.Control);
        await shot("m04d2-losses-zoomed");
        Expect(Math.Abs(window.DialogScale - 1.5) < 0.001, "Ctrl+= zooms the image explorer with its dialog");
        Press(window, Key.D0, KeyModifiers.Control);
        Expect(window.DialogScale == 1, "Ctrl+0 puts it back to 100%");
        Press(window, Key.Escape);
        await lossy;
        Expect(!File.Exists(Path.Join(disks, "lossy.woz")), "a conversion that loses something asks first");
        window.Right.CloseTab();
        window.Left.Go(MediaLocation.Of(disks));
        await Settle(window);
        await window.MakeImage(Path.Join(disks, "another.po"), proDos, name: null, kilobytes: null, system: null, window.Right);
        await Settle(window);
        Expect(window.Left.Rows.Any(item => item.Name == "another.po"), "a folder shows the image made in it");
        window.Right.CloseTab();
        window.Left.Back();
        await Settle(window);
        Press(window, Key.Z, KeyModifiers.Control);
        await Settle(window);
        Expect(!window.Left.Rows.Any() && window.Left.Location?.IsUnsaved == false, "Undo does not bring back the disk before it");
        Press(window, Key.Tab);
        window.Left.CloseTab();
        window.Left.FocusList();
        window.Right.CloseTab();
        window.Right.Back();
        await Settle(window);
    }

    // Waits until the window has read what it was asked for and drawn it.
    private static async Task Settle(MediaWindow window)
    {
        // Not without end, as a question in the window can be what the work waits for.
        for (int wait = 0; window.IsBusy && wait < 60; wait++) { await Task.Delay(50); }
        for (int turn = 0; turn < 4; turn++)
        {
            await Task.Delay(250);
            await Task.WhenAll(window.Left.Settled, window.Right.Settled);
            await Dispatcher.UIThread.InvokeAsync(() => { }, DispatcherPriority.Background);
        }
    }

    // A key as the keyboard sends it, to what has the focus.
    private static void Press(MediaWindow window, Key key, KeyModifiers modifiers = KeyModifiers.None) =>
        (window.FocusManager?.GetFocusedElement() ?? window).RaiseEvent(new KeyEventArgs
        {
            RoutedEvent = InputElement.KeyDownEvent,
            Key = key,
            KeyModifiers = modifiers
        });

    private static void Expect(bool passed, string what)
    {
        if (!passed) { throw new TourCheckException($"Expected that {what}."); }
        Console.Out.WriteLine($"checked: {what}");
    }

    /// <summary>
    ///  Saves a picture of a window.
    /// </summary>
    /// <param name="window">The window.</param>
    /// <param name="path">The picture's file.</param>
    internal static void Save(Window window, string path)
    {
        double scale = window.RenderScaling;
        PixelSize size = new((int)(window.ClientSize.Width * scale), (int)(window.ClientSize.Height * scale));
        using RenderTargetBitmap bitmap = new(size, new Vector(96 * scale, 96 * scale));
        bitmap.Render(window);
        bitmap.Save(path, PngBitmapEncoderOptions.Default);
        Console.Out.WriteLine(path);
    }
}
