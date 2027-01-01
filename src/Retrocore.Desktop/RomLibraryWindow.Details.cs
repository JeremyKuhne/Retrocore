// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Retrocore.Hosting.Roms;

namespace Retrocore.Desktop;

// What the ROM library shows of the set or ROM selected.
internal sealed partial class RomLibraryWindow
{
    // What the details were last drawn from. Drawn again, they would take the keyboard from a button in them.
    private (string? Selected, RomCatalog Catalog, RomSurvey? Survey)? _detailed;

    private void ShowDetails(RomCatalog catalog)
    {
        if (_detailed == (_selected, catalog, _survey)) { return; }
        _detailed = (_selected, catalog, _survey);
        _details.Children.Clear();
        if (_selected is not { } line) { return; }
        string id = line[(line.IndexOf('/') + 1)..];
        bool isSet = line.StartsWith(SetPrefix, StringComparison.Ordinal);
        bool isRom = line.StartsWith(RomPrefix, StringComparison.Ordinal);
        if (isSet && catalog.TryGetSet(id, out RomSet? set)) { ShowSet(catalog, set); }
        else if (isRom && catalog.TryGetRom(id, out RomEntry? rom)) { ShowRom(catalog, rom); }
        else if (_survey?.LiveRom(id) is { } target) { ShowLive(catalog, target); }
    }

    private void ShowSet(RomCatalog catalog, RomSet set)
    {
        string? basis = set.BasedOn is { } based ? catalog.TryGetSet(based, out RomSet? found) ? found.Name : $"{based}, which is gone" : null;
        List<string> about = [set.IsOwn ? "Your set" : "Retrocore's set"];
        if (basis is not null) { about.Add($"based on {basis}"); }
        bool isDefault = IsDefault(catalog, set);
        if (isDefault) { about.Add("default"); }

        List<TreeAction> own = [];
        if (set.IsOwn)
        {
            own.Add(new(Icon: null, "Rename...", () => _ = Rename(set)));
            own.Add(new(Icon: null, "Delete...", () => _ = Delete(set)));
        }

        Head(set.Name, string.Join(" · ", about), set.Description, own);
        if (!isDefault && _session.RomSetsPath is not null)
        {
            string tip = $"Every {Named(catalog, set)} set to Default has these ROMs from its next start. Those with a set of their own keep it.";
            FlatButton standard = FlatButton.Text("Make Default", primary: true, tip);
            standard.Click += (_, _) => Try(() => _session.MakeDefaultRomSet(set));
            Buttons(standard);
        }

        List<TreeNode> roms = [];
        foreach (RomSocket socket in Models(catalog)[0].Sockets.OrderBy(socket => socket.IsLogic))
        {
            RomChoice? choice = Choice(catalog, set, socket);
            bool isMissing = _survey is { } survey && !survey.Has(choice);
            string name = choice switch
            {
                null => "empty",
                { IsLive: true } => _survey?.LiveRom(choice.Id)?.DisplayName ?? choice.Id,
                _ => choice.Id,
            };

            string from = choice switch
            {
                null => "no ROM in this set",
                _ when isMissing => "missing",
                { IsLive: true } => "live",
                _ => Source(catalog, choice.Id),
            };

            roms.Add(new()
            {
                Id = socket.Id,
                Label = $"{socket.Name}: {name}",
                Detail = basis is not null && set.Roms.ContainsKey(socket.Id) ? $"{from} · changed from {basis}" : from,
                Icon = isMissing ? "error" : "rom",
                IconColour = isMissing ? Palette.Error : Palette.Icon,
                Tooltip = socket.Description,
                Command = choice is null ? null : () => Select((choice.IsLive ? LivePrefix : RomPrefix) + choice.Id),
            });
        }

        Section("ROMs", Box(roms));
        StackPanel uses = new() { Margin = new Thickness(20, 2, 12, 4), Spacing = 3 };
        foreach ((string name, string file) in _session.MachinesUsing(set))
        {
            uses.Children.Add(Link(name, "Show this machine", () => MachineAsked?.Invoke(this, file)));
        }

        if (isDefault) { uses.Children.Add(Text($"Every {Named(catalog, set)} set to Default", 13, Palette.Text)); }
        if (uses.Children.Count == 0) { uses.Children.Add(Text("No machine yet", 13, Palette.Dim)); }
        Section("Used By", uses);
    }

    private void ShowRom(RomCatalog catalog, RomEntry rom)
    {
        Head(rom.Id, rom.Title, rom.Description, []);
        IReadOnlyList<RomFound> found = _survey?.FoundIn(rom) ?? [];
        if (found.Select(place => place.File).OfType<string>().FirstOrDefault() is string first)
        {
            FlatButton open = FlatButton.Text("Open Folder", primary: false, Tip.Escape(first));
            open.Click += (_, _) => _ = OpenFolder(Path.GetDirectoryName(first) ?? first);
            Buttons(open);
        }

        List<InfoRow> info = [new("Socket", Sockets(catalog, rom.Fits), File: null)];
        if (rom.Names.Count != 0) { info.Add(new("Usual names", string.Join("\n", rom.Names), File: null)); }
        info.Add(new("Size", $"{rom.Key.Size:N0} bytes", File: null));
        info.Add(new("SHA-256", Lines(rom.Key.Sha256), File: null));
        Section("Info", Info(info));

        if (_survey is not null)
        {
            TextBlock none = Text("None of the places that are on has it.", 13, Palette.Error);
            none.Margin = new Thickness(20, 2, 12, 4);
            Section("Found In", found.Count == 0 ? none : Box([.. found.Select(Place)]));
        }

        SetLinks(catalog, choice => !choice.IsLive && choice.Id == rom.Id);

        TreeNode Place(RomFound place, int index)
        {
            string where = place.Location is { } location
                ? location.StartsWith(place.Source, StringComparison.Ordinal) ? location[place.Source.Length..].TrimStart('/', '\\') : location
                : place.Source == RomSdkSource.DisplayName ? "Built from the SDK's sources" : "Built from its sources";

            if (place.Note is { } note) { where = note; }

            // A place that is the file itself.
            if (where.Length == 0) { where = place.Source; }
            return new()
            {
                Id = place.Source,
                Label = RomPlacesList.NameOf(place.Source),
                Detail = index == 0 ? $"{where} · used" : where,
                IconControl = () => Text($"{index + 1}", 12, Palette.Dim),
                Tooltip = Tip.Escape(place.Location ?? place.Source),
            };
        }
    }

    private void ShowLive(RomCatalog catalog, RomTarget target)
    {
        Head(target.DisplayName, $"{target.Title} · live", target.Description, []);
        FlatButton publish = FlatButton.Text("Publish...", primary: true, "Make a file of it for others to use");
        publish.Click += (_, _) => _ = Publish(target);
        FlatButton open = FlatButton.Text("Open Folder", primary: false, Tip.Escape(target.Folder));
        open.Click += (_, _) => _ = OpenFolder(target.Folder);
        Buttons(publish, open);
        Section("Info", Info(
        [
            new("Socket", Sockets(catalog, target.Fits), File: null),
            new("Built from", string.Join("\n", target.Sources.Select(source => source.Path)), File: null),
            new("Size", $"{target.Size:N0} bytes", File: null),
            new("Hash", "Its own at each start, as it is built from its sources then", File: null),
            new("Published", target.Version is { } version ? $"Version {version}" : "Not yet", File: null),
        ]));

        SetLinks(catalog, choice => choice.IsLive && choice.Id == target.Id);
    }

    // Whether a ROM is being built for the form.
    private bool _isPreparing;

    /// <summary>
    ///  Gets whether the form to publish a ROM shows, for the tour.
    /// </summary>
    internal bool IsPublishing => _overlay.Children.Count != 0;

    /// <summary>
    ///  Asks how to publish a live ROM, and writes its file.
    /// </summary>
    /// <param name="target">What builds it.</param>
    /// <returns>A task that ends when it is published or cancelled.</returns>
    internal async Task Publish(RomTarget target)
    {
        if (_survey is not { } survey || _isPreparing || IsPublishing) { return; }
        _isPreparing = true;
        try
        {
            // Its sources as they are now, which is some work.
            RomPublication publication = await Task.Run(() => RomPublication.Prepare(target, survey));
            _isPreparing = false;
            if (await PublishRomForm.Show(_overlay, publication, AskFile) is not { } file) { return; }
            Notification.Show(
                _notifications,
                $"Published {Path.GetFileName(file)}.",
                "info",
                [("Open Folder", () => _ = OpenFolder(Path.GetDirectoryName(file) ?? file))]);
        }
        catch (Exception exception) when (MachineSession.IsRefusal(exception))
        {
            Notify(exception.Message);
        }
        finally
        {
            _isPreparing = false;
        }

        Refresh();
    }

    private async Task<string?> AskFile(string shown)
    {
        IStorageFile? file = await StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
        {
            Title = "Publish the ROM",
            SuggestedFileName = Path.GetFileName(shown),
            FileTypeChoices = [new("Published ROM") { Patterns = ["*.zip"] }],
            ShowOverwritePrompt = false,
        });

        return file?.TryGetLocalPath();
    }

    private void SetLinks(RomCatalog catalog, Func<RomChoice, bool> isIt)
    {
        RomSocket[] sockets = [.. Models(catalog)[0].Sockets];
        StackPanel links = new() { Margin = new Thickness(20, 2, 12, 4), Spacing = 3 };
        foreach (RomSet set in SetsOf(catalog))
        {
            if (sockets.Any(socket => Choice(catalog, set, socket) is { } choice && isIt(choice)))
            {
                links.Children.Add(Link(set.Name, "Show this set", () => Select(SetPrefix + set.Id)));
            }
        }

        if (links.Children.Count == 0) { links.Children.Add(Text("None yet", 13, Palette.Dim)); }
        Section("In Sets", links);
    }

    private string Source(RomCatalog catalog, string id) => _survey is { } survey
        && catalog.TryGetRom(id, out RomEntry? rom)
        && survey.FoundIn(rom) is [RomFound first, ..]
            ? RomPlacesList.NameOf(first.Source)
            : "";

    private static string Sockets(RomCatalog catalog, IReadOnlyList<string> fits) => string.Join("\n", fits.Select(fit =>
    {
        RomHardware? board = catalog.Hardware.FirstOrDefault(hardware => fit.StartsWith($"{hardware.Board}/", StringComparison.Ordinal));
        return $"{board?.Name}, {catalog.SocketOf(fit)?.Name}";
    }));

    // In lines of a length that fits, so that none is broken elsewhere.
    private static string Lines(string hash) => string.Join("\n", hash.Chunk(16).Select(part => new string(part)));

    private void Head(string title, string about, string? description, List<TreeAction> menu)
    {
        TextBlock name = Text(title, 19, Palette.Text);
        DockPanel top = new() { Margin = new Thickness(14, 0, 10, 2) };
        if (menu.Count != 0)
        {
            FlatButton more = FlatButton.Icon("ellipsis", "More Actions...");
            more.Focusable = true;
            more.VerticalAlignment = VerticalAlignment.Top;
            more.Click += (_, _) => ViewTree.Menu([menu]).Open(more);
            DockPanel.SetDock(more, Dock.Right);
            top.Children.Add(more);
        }

        top.Children.Add(name);
        _details.Children.Add(top);
        TextBlock line = Text(about, 12, Palette.Dim);
        line.Margin = new Thickness(14, 0, 12, 0);
        _details.Children.Add(line);
        if (description is null) { return; }
        TextBlock said = Text(description, 13, Palette.Text);
        said.Margin = new Thickness(14, 10, 12, 0);
        _details.Children.Add(said);
    }

    private void Buttons(params FlatButton[] buttons)
    {
        StackPanel row = new()
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            Margin = new Thickness(14, 12, 12, 4),
        };

        row.Children.AddRange(buttons);
        _details.Children.Add(row);
    }

    private void Section(string title, Control content)
    {
        ViewSection section = new(title, content);
        section.Margin = new Thickness(0, 6, 0, 0);
        _details.Children.Add(section);
    }

    private static InfoRows Info(IReadOnlyList<InfoRow> rows)
    {
        InfoRows info = new(84) { Margin = new Thickness(20, 2, 12, 4) };
        info.Show(rows);
        return info;
    }

    private static Border Box(IReadOnlyList<TreeNode> rows)
    {
        ViewTree tree = new() { Flat = true, InBox = true };
        tree.Show(rows);
        return RowBox.Around(tree);
    }

    private static FlatButton Link(string text, string tip, Action act)
    {
        TextBlock label = Text(text, 13, Palette.Text);
        label.TextDecorations = TextDecorations.Underline;
        FlatButton link = new(label, text, rest: null, Palette.ToolbarHover)
        {
            Focusable = true,
            HorizontalAlignment = HorizontalAlignment.Left,
            Tip = tip,
        };

        link.Click += (_, _) => act();
        return link;
    }

    private async Task Rename(RomSet set)
    {
        string? name = await RomSetDialogs.Rename(
            set,
            Catalog,
            (title, prompt, value, validate) => InputBox.Show(_overlay, title, prompt, value, validate));

        if (name is not null) { Try(() => _session.RenameRomSet(set, name)); }
    }

    private async Task Delete(RomSet set)
    {
        if (await RomSetDialogs.Delete(set, _session, (message, buttons) => Dialog.Ask(_overlay, message, buttons)))
        {
            Try(() => _session.DeleteRomSet(set));
        }
    }

    private void Try(Action act)
    {
        try
        {
            act();
        }
        catch (Exception exception) when (MachineSession.IsRefusal(exception))
        {
            Notify(exception.Message);
        }

        Refresh();
    }
}
