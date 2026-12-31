// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

// The panes under the image explorer's files: the preview, and under it the map of the disk or tape. Each is only its
// header while it is collapsed.
internal sealed partial class MediaWindow
{
    // The two panes, whose row under the files is as high as its headers while both are collapsed.
    private readonly Grid _bottom = new();
    private readonly GridSplitter _mapSplit = new()
    {
        ResizeDirection = GridResizeDirection.Rows, Background = Brushes.Transparent, Height = 5
    };

    private readonly Border _mapPart = new() { BorderThickness = new Thickness(0, 1, 0, 0) };
    private readonly Panel _mapped = new();
    private readonly Panel _mapChevron = Chevron();
    private readonly TextBlock _mapTitle = HeaderText();
    private readonly TextBlock _mapName = HeaderText();

    // What there is to say in place of a map.
    private readonly TextBlock _mapNote = new()
    {
        FontSize = 13, Margin = new Thickness(12, 4), TextWrapping = TextWrapping.Wrap, IsVisible = false
    };

    private bool _isMapCollapsed = true;
    private int _maps;

    // How high the two panes are to the files, with one of them open and with both, and the preview to the map.
    private double _oneShare = 0.7;
    private double _bothShare = 1.4;
    private double _previewShare = 1;

    /// <summary>
    ///  Makes the room for a pane's arrow, which says whether it is open.
    /// </summary>
    /// <returns>The room.</returns>
    internal static Panel Chevron() => new() { Width = 16, Height = 16, Margin = new Thickness(0, 0, 4, 0) };

    private static TextBlock HeaderText() => new()
    {
        FontSize = 12, VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis
    };

    /// <summary>
    ///  Makes a pane's header, which collapses it and opens it again.
    /// </summary>
    /// <param name="name">The pane's name.</param>
    /// <param name="tip">What a click does.</param>
    /// <param name="chevron">The arrow at its start.</param>
    /// <param name="title">What it says of what the pane shows.</param>
    /// <param name="tools">What is at its end, or null.</param>
    /// <param name="fold">Collapses the pane, or opens it.</param>
    /// <param name="label">What has the name, for a pane whose name changes, or null.</param>
    /// <returns>The header.</returns>
    internal static Border Heading(string name, string tip, Panel chevron, TextBlock title, Control? tools, Action fold, TextBlock? label = null)
    {
        label ??= HeaderText();
        label.Text = name.ToUpperInvariant();
        label.FontSize = 11;
        label.FontWeight = FontWeight.Bold;
        label.Themed(TextBlock.ForegroundProperty, Palette.Text);
        title.Themed(TextBlock.ForegroundProperty, Palette.Text);
        DockPanel titled = new() { Margin = new Thickness(8, 0, 12, 0) };
        if (tools is not null)
        {
            DockPanel.SetDock(tools, Dock.Right);
            titled.Children.Add(tools);
        }

        // What it says is under its name, and takes no room while there is nothing to say.
        title.IsVisible = !string.IsNullOrEmpty(title.Text);
        title.PropertyChanged += (_, e) =>
        {
            if (e.Property == TextBlock.TextProperty) { title.IsVisible = !string.IsNullOrEmpty(title.Text); }
        };

        StackPanel lines = new()
        {
            Spacing = 2,
            VerticalAlignment = VerticalAlignment.Center,
            Children = { label, title }
        };

        DockPanel.SetDock(chevron, Dock.Left);
        chevron.VerticalAlignment = VerticalAlignment.Center;
        chevron.Margin = new Thickness(0, 0, 4, 0);
        titled.Children.AddRange([chevron, lines]);
        Border heading = new()
        {
            MinHeight = LeastHeader, Padding = new Thickness(0, 6), Background = Brushes.Transparent, Child = titled, Cursor = new Cursor(StandardCursorType.Hand)
        };

        ToolTip.SetTip(chevron, tip);
        AutomationProperties.SetName(heading, name);
        heading.PointerPressed += (_, e) =>
        {
            if (e.GetCurrentPoint(heading).Properties.IsLeftButtonPressed) { fold(); }
        };

        return heading;
    }

    // Puts the preview and the map under the files.
    private void LayBottom(Border previewHeading)
    {
        DockPanel.SetDock(_finder, Dock.Top);
        DockPanel found = new() { Children = { _finder, _preview } };
        _previewed.Children.Add(found);
        DockPanel preview = new();
        DockPanel.SetDock(previewHeading, Dock.Top);
        preview.Children.AddRange([previewHeading, _previewed]);
        _previewPart.Child = preview;
        _previewPart.Themed(Border.BorderBrushProperty, Palette.Border);

        _mapNote.Themed(TextBlock.ForegroundProperty, Palette.Dim);
        _mapped.Children.AddRange([_map, _tape, _mapNote]);
        Border mapHeading = Heading("Sectors", "Show or Hide the Sectors (Ctrl+F3)", _mapChevron, _mapTitle, tools: null, FoldMap, _mapName);
        DockPanel map = new();
        DockPanel.SetDock(mapHeading, Dock.Top);
        map.Children.AddRange([mapHeading, _mapped]);
        _mapPart.Child = map;
        _mapPart.Themed(Border.BorderBrushProperty, Palette.Border);

        _bottom.RowDefinitions = RowDefinitions.Parse("*,Auto,*");
        _bottom.RowDefinitions[0].MinHeight = _bottom.RowDefinitions[2].MinHeight = LeastHeader + 1;
        Grid.SetRow(_mapSplit, 1);
        Grid.SetRow(_mapPart, 2);
        _bottom.Children.AddRange([_previewPart, _mapSplit, _mapPart]);

        _body.RowDefinitions = RowDefinitions.Parse("*,Auto,*");
        _body.RowDefinitions[2].MinHeight = 2 * (LeastHeader + 1);
        _split.Height = 5;
        Grid.SetRow(_split, 1);
        Grid.SetRow(_bottom, 2);
        _body.Children.AddRange([_panes, _split, _bottom]);
        LayPreview();

        // Dragged down to its header, a pane is collapsed, and opens again as high as it was.
        _split.DragStarted += (_, _) => KeepShares();
        _split.DragCompleted += (_, _) =>
        {
            if (_bottom.Bounds.Height >= 3 * PreviewHeader)
            {
                KeepShares();
                return;
            }

            LayPreview();
            if (!_isCollapsed) { FoldPreview(); }
            if (!_isMapCollapsed) { FoldMap(); }
        };

        _mapSplit.DragStarted += (_, _) => KeepShares();
        _mapSplit.DragCompleted += (_, _) =>
        {
            bool isPreview = _previewPart.Bounds.Height < 2 * PreviewHeader;
            if (!isPreview && _mapPart.Bounds.Height >= 2 * PreviewHeader)
            {
                KeepShares();
                return;
            }

            LayPreview();
            if (isPreview) { FoldPreview(); }
            else { FoldMap(); }
        };
    }

    // Remembers how high the panes were dragged, before what is open changes.
    private void KeepShares()
    {
        if (_details is not null || !_panes.IsVisible || (_isCollapsed && _isMapCollapsed)) { return; }
        double share = _body.RowDefinitions[2].Height.Value / _body.RowDefinitions[0].Height.Value;
        if (_isCollapsed || _isMapCollapsed)
        {
            _oneShare = share;
            return;
        }

        _bothShare = share;
        _previewShare = _bottom.RowDefinitions[0].Height.Value / _bottom.RowDefinitions[2].Height.Value;
    }

    private void LayPreview()
    {
        if (_details is { } details)
        {
            details.Preview.Open = !_isCollapsed;
            return;
        }

        bool isBoth = !_isCollapsed && !_isMapCollapsed;
        bool isAny = !_isCollapsed || !_isMapCollapsed;
        _previewed.IsVisible = _formsPart.IsVisible = !_isCollapsed;
        _mapped.IsVisible = !_isMapCollapsed;
        _split.IsVisible = isAny && _panes.IsVisible;
        _mapSplit.IsVisible = isBoth;
        _body.RowDefinitions[0].MinHeight = _panes.IsVisible ? LeastPanes : 0;
        _body.RowDefinitions[0].Height = _panes.IsVisible ? GridLength.Star : new GridLength(0);
        _body.RowDefinitions[2].Height = isAny ? Star(isBoth ? _bothShare : _oneShare) : GridLength.Auto;
        _bottom.RowDefinitions[0].Height = _isCollapsed ? GridLength.Auto : Star(isBoth ? _previewShare : 1);
        _bottom.RowDefinitions[2].Height = _isMapCollapsed ? GridLength.Auto : GridLength.Star;
        Turn(_chevron, _isCollapsed);
        Turn(_mapChevron, _isMapCollapsed);

        static GridLength Star(double share) => new(share, GridUnitType.Star);

        static void Turn(Panel chevron, bool isCollapsed)
        {
            chevron.Children.Clear();
            chevron.Children.Add(Codicon.Create(isCollapsed ? "chevron-right" : "chevron-down"));
        }
    }

    // Has the next image explorer open with the same panes.
    private void KeepOpenPanes()
    {
        if (!IsExplorer) { return; }
        _settings.ExplorerPreview = !_isCollapsed;
        _settings.ExplorerMap = !_isMapCollapsed;
        _settings.ExplorerBytes = _map.ShowsBytes;
        _settings.Save();
    }

    /// <summary>
    ///  Collapses the map to its header, or opens it again.
    /// </summary>
    internal void FoldMap()
    {
        if (!IsExplorer) { return; }
        KeepShares();
        bool focused = _mapPart.IsKeyboardFocusWithin;
        _isMapCollapsed = !_isMapCollapsed;
        LayPreview();
        RefreshMap();
        KeepOpenPanes();
        if (!focused || !_isMapCollapsed) { return; }
        if (_panes.IsVisible) { _active.FocusList(); }
        else { FocusPreview(); }
    }

    // Shows the map of the active pane's volume, with the first selected file's sectors, or says why there is none. A
    // disk with no volume that reads has its own sectors shown. Of several asked for in turn, only the last shows.
    private async void RefreshMap()
    {
        int asked = ++_maps;
        if (!IsExplorer) { return; }
        if (_isMapCollapsed)
        {
            _mapTitle.Text = "";
            return;
        }

        // While the volume is read again after a change, its map stays as it was.
        if ((_map.IsVisible || _tape.IsVisible) && _active.Tab?.Listing is null) { return; }
        if (_active.Location is not ImageLocation on)
        {
            Tell("Open an image to see its sectors.");
            return;
        }

        IReadOnlyList<MediaItem> selected = _active.Selected;
        ITapeVolume? tape = on.Volume as ITapeVolume;
        if (tape is not null || (on.Volume is null && on.Image.IsRecording))
        {
            // The tape shows at once, as what asked for it can give it the keyboard, and its sound once it is read. The
            // sound stays the same while only the selection changes.
            byte[] image = on.Image.Bytes;
            string[] files = [.. selected.Select(item => item.File?.Path).OfType<string>()];
            bool isRead = ReferenceEquals(_signalOf, image);
            bool focused = _map.IsKeyboardFocusWithin;
            _mapTitle.Text = on.Title;
            _mapName.Text = "TAPE";
            _tape.Show(tape, files, isRead ? _signal : null);
            _mapNote.IsVisible = false;
            _tape.IsVisible = true;
            if (focused) { _tape.FocusTimes(); }
            _map.IsVisible = false;
            if (isRead) { return; }
            const int Parts = 4000;
            WaveSignal? signal = await Task.Run(() => WaveSignal.Read(image, Parts));
            if (asked != _maps) { return; }
            (_signalOf, _signal) = (image, signal);
            if (signal is not null) { _tape.Show(tape, files, signal); }
            return;
        }

        bool isRaw = on.Volume is not ISectorVolume;
        try
        {
            // The pane still has the volume from before a change after which the image has none.
            ImageLocation? now = null;
            ISectorVolume? volume = null;
            bool canEdit = false;
            IReadOnlySet<int> empty = new HashSet<int>();
            SectorMap? map = await Task.Run(() =>
            {
                now = on.Current() as ImageLocation;
                volume = isRaw ? now?.Image.Sectors(now.Number) : now?.Volume as ISectorVolume;
                SectorMap? made = volume?.Map();
                canEdit = now is not null && ImageEdits.CanChange(now.Image);
                if (made is not null && volume is not null) { empty = EmptySectors(volume, made); }
                return made;
            });

            if (asked != _maps) { return; }
            if (map is null || now is null || volume is null)
            {
                throw new InvalidDataException($"{on.Title} no longer has the volume that this map was of. Undo brings it back.");
            }

            _tape.IsVisible = _mapNote.IsVisible = false;
            _map.IsVisible = true;
            _mapName.Text = "SECTORS";
            _map.Show(now, volume, map, empty, selected is [{ File: { } file }, ..] ? file.Path : null, canEdit);
            PaintMapTitle();
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            if (asked == _maps) { Tell(exception.Message); }
        }

        void Tell(string text)
        {
            bool focused = _mapPart.IsKeyboardFocusWithin;
            _map.IsVisible = _tape.IsVisible = false;
            _mapNote.IsVisible = true;
            _mapNote.Text = text;
            _mapTitle.Text = "";
            if (focused && _panes.IsVisible) { _active.FocusList(); }
        }
    }

    // The sectors in use but by no file, as the directory's and the system's are, that have one byte throughout, but
    // for a directory's link to the next.
    private static HashSet<int> EmptySectors(ISectorVolume volume, SectorMap map)
    {
        HashSet<int> empty = [];
        for (int index = 0; index < map.Sectors.Count; index++)
        {
            SectorUse use = map.Sectors[index];
            bool isKept = use.Kind is SectorKind.Used or SectorKind.Directory or SectorKind.System;
            if (!isKept || use.Files.Count != 0) { continue; }
            try
            {
                ReadOnlySpan<byte> bytes = volume.ReadSector(index);
                if (use.Kind == SectorKind.Directory) { bytes = bytes[Math.Min(map.DirectoryLink, bytes.Length)..]; }
                if (!bytes.IsEmpty && !bytes.ContainsAnyExcept(bytes[0])) { empty.Add(index); }
            }
            catch (InvalidDataException)
            {
                // Its bytes say why when it is selected.
            }
        }

        return empty;
    }

    // Names the selected sector and what has it, and with two images shown the one that the map is of.
    private void PaintMapTitle()
    {
        if (Map is not { On: { } on } map) { return; }
        _mapTitle.Text = TwoPanes ? $"{on.Title}  ·  {map.Said}" : map.Said;
    }

    // Selects the file that has the sector picked in the map, going to its directory. One that no file has leaves the
    // selection.
    private void SelectSectorFile()
    {
        // A search stays as it is.
        if (_active.Location is SearchLocation) { return; }
        if (_map.Files is not [string first, ..] files || _map.On is not { } on) { return; }
        if (_active.Selected.Any(item => item.File is { } file && files.Contains(file.Path))) { return; }
        if (_active.Rows.Any(item => item.File?.Path == first))
        {
            _map.Expect(first);
            _active.SelectFile(first);
            return;
        }

        if (on.Volume is not IDirectoryVolume || on.Number is not { } number) { return; }
        _map.Expect(first);
        int slash = first.LastIndexOf('/');
        _active.Go(new ImageLocation(on.Image, number, slash < 0 ? "" : first[..slash]), first[(slash + 1)..]);
    }
}
