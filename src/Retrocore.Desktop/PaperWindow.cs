// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Desktop;

/// <summary>
///  The paper in the machine's printer, in a window beside the machine's, which follows the head while it is at the end.
///  Its toolbar has the printer's actions and how the paper looks, and its status bar where the head is and the file.
/// </summary>
internal sealed class PaperWindow : Window
{
    // How much of the paper below the head's place is kept in sight.
    private const double HeadMargin = 36;

    private readonly DispatcherTimer _refresh = new() { Interval = TimeSpan.FromMilliseconds(100) };
    private readonly ScrollViewer _scroll = new();
    private readonly MachinePane _pane;
    private readonly DesktopSettings _settings;
    private readonly LayoutTransformControl _toolZoom = new();
    private readonly LayoutTransformControl _statusZoom = new();
    private readonly FlatButton _next = FlatButton.Icon("new-file", "Form Feed");
    private readonly FlatButton _record = FlatButton.Icon("save", "Save Pages As...");
    private readonly FlatButton _eject = FlatButton.Icon("eject", "Close the File");
    private readonly FlatButton _follow = FlatButton.Icon("arrow-down", "Scroll with Printing");
    private readonly FlatButton _tractor = FlatButton.Icon("printer-paper", "Tractor Feed Edges");
    private readonly TextBlock _place = StatusText();
    private readonly TextBlock _file = StatusText();
    private MachineHost _host;

    /// <summary>
    ///  What closing a printer's file does, which its name doesn't say all of.
    /// </summary>
    internal const string CloseTip =
        "Close the file: also takes the paper out. To have these pages in another kind of file too, save them first";

    // Whether the window goes along with the head: until somebody scrolls away from it.
    private bool _isFollowing = true;
    private double _followedTo;

    /// <summary>
    ///  Creates the window.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="watch">Its printer's paper.</param>
    /// <param name="printer">The printer.</param>
    /// <param name="pane">The machine's pane, which acts on the printer.</param>
    /// <param name="settings">The settings, for the zoom and how the paper looks.</param>
    internal PaperWindow(MachineHost host, PaperWatch watch, OutputDevice printer, MachinePane pane, DesktopSettings settings)
    {
        _pane = pane;
        _settings = settings;
        Width = 720;
        Height = 760;
        MinWidth = 320;
        MinHeight = 240;
        Background = Brush.Parse("#55565a");
        Show(host, watch, printer);
        _next.Tip = "Form feed: moves the paper to the top of the next blank page";
        _record.Tip = "Save pages as: saves what is printed, and what prints next, to a file such as a PDF";
        _eject.Tip = CloseTip;
        _follow.Tip = "Scroll with printing: keeps the page being printed in view";
        _next.Click += (_, _) => _pane.PrinterAction(_host, Printer.Id, "nextPage");
        _record.Click += (_, _) => _ = _pane.RecordPrinter(_host, Printer.Id);
        _eject.Click += (_, _) => _pane.PrinterAction(_host, Printer.Id, "eject");
        _follow.Click += (_, _) => Follow();
        _tractor.Click += (_, _) => ShowTractorEdges(!_settings.TractorEdges);
        Border tools = Toolbar();
        Border status = StatusBar();
        DockPanel.SetDock(tools, Dock.Top);
        DockPanel.SetDock(status, Dock.Bottom);
        Content = new DockPanel { Children = { tools, status, _scroll } };
        ApplyZoom();
        _refresh.Tick += (_, _) => Refresh();
        Opened += (_, _) => _refresh.Start();
        Closed += (_, _) =>
        {
            _refresh.Stop();
            View.Close();
        };
    }

    /// <summary>
    ///  Gets the printer.
    /// </summary>
    internal OutputDevice Printer { get; private set; }

    /// <summary>
    ///  Gets the paper.
    /// </summary>
    internal PaperView View { get; private set; }

    /// <summary>
    ///  Shows another printer's paper, or that of a machine that is started again.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="watch">Its printer's paper.</param>
    /// <param name="printer">The printer.</param>
    [MemberNotNull(nameof(View), nameof(Printer), nameof(_host))]
    internal void Show(MachineHost host, PaperWatch watch, OutputDevice printer)
    {
        View?.Close();
        Title = $"{printer.Info.Name} Paper";
        Printer = printer;
        _host = host;
        View = new(host, watch, printer.Info.Name) { HasTractorEdges = _settings.TractorEdges };
        _tractor.Down = _settings.TractorEdges;
        _scroll.Content = new Border { Child = View, Margin = new Thickness(12) };
        _scroll.Offset = default;
        _followedTo = 0;
        _isFollowing = true;
    }

    /// <summary>
    ///  Shows what was printed since the last time.
    /// </summary>
    internal void Refresh()
    {
        View.Refresh();
        if (Math.Abs(_scroll.Offset.Y - _followedTo) > 1) { _isFollowing = IsHeadInSight; }
        if (_isFollowing && !IsHeadInSight)
        {
            _scroll.Offset = new Vector(0, Math.Max(0, View.HeadAt + HeadMargin - _scroll.Viewport.Height));
        }

        _followedTo = _scroll.Offset.Y;
        ShowState();
    }

    /// <summary>
    ///  Gets what the status bar says: where the head is, then the printer's file.
    /// </summary>
    internal string Status => $"{_place.Text} · {_file.Text}";

    /// <summary>
    ///  Goes back to the head, and along with it from there.
    /// </summary>
    internal void Follow()
    {
        _scroll.Offset = new Vector(0, Math.Max(0, View.HeadAt + HeadMargin - _scroll.Viewport.Height));
        _followedTo = _scroll.Offset.Y;
        _isFollowing = true;
        ShowState();
    }

    /// <summary>
    ///  Shows the paper with or without the edges that a tractor feeds it by, from now on.
    /// </summary>
    /// <param name="show">Whether to show them.</param>
    internal void ShowTractorEdges(bool show)
    {
        // The page gets narrower or wider, so the same place on the paper is at another height. A sheet may just have been
        // added, which the height doesn't have before a layout.
        UpdateLayout();
        double height = View.Bounds.Height;
        double place = _scroll.Offset.Y;
        _settings.TractorEdges = show;
        _settings.Save();
        _tractor.Down = show;
        View.HasTractorEdges = show;
        UpdateLayout();
        if (height > 0) { _scroll.Offset = new Vector(0, place * View.Bounds.Height / height); }
        _followedTo = _scroll.Offset.Y;
        Refresh();
    }

    /// <summary>
    ///  Draws the bars at the size of the settings' zoom.
    /// </summary>
    internal void ApplyZoom()
    {
        ScaleTransform transform = new(_settings.Scale, _settings.Scale);
        _toolZoom.LayoutTransform = transform;
        _statusZoom.LayoutTransform = transform;
    }

    // What the bars say of the printer now.
    private void ShowState()
    {
        _place.Text = string.Create(
            CultureInfo.CurrentCulture,
            $"Page {View.HeadSheet} of {Math.Max(View.HeadSheet, View.SheetCount)} · {View.HeadInches:0.00} inches down");

        DeviceState? state = _host.DeviceStates().FirstOrDefault(device => device.Id == Printer.Id);
        string? off = _host.Running ? null : "Turn the machine on first";
        _file.Text = state?.Summary ?? "";
        _next.Blocked = off;
        _record.Blocked = off;
        _eject.Blocked = off ?? (state?.Media is null ? "No file is open" : null);
        _follow.Down = _isFollowing;
    }

    private Border Toolbar()
    {
        Border divider = new Border { Width = 1, Height = 16, Margin = new Thickness(4, 0) }
            .Themed(Border.BackgroundProperty, Palette.Border);

        _toolZoom.Child = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Height = 38,
            Margin = new Thickness(10, 0),
            Spacing = 4,
            Children = { _next, _record, _eject, divider, _follow, _tractor }
        };

        return new Border { Child = _toolZoom, BorderThickness = new Thickness(0, 0, 0, 1) }
            .Themed(Border.BackgroundProperty, Palette.SideBar)
            .Themed(Border.BorderBrushProperty, Palette.Border);
    }

    private Border StatusBar()
    {
        DockPanel.SetDock(_file, Dock.Right);
        _statusZoom.Child = new DockPanel { Height = 22, Margin = new Thickness(10, 0), Children = { _file, _place } };
        return new Border { Child = _statusZoom, BorderThickness = new Thickness(0, 1, 0, 0) }
            .Themed(Border.BackgroundProperty, Palette.StatusBar)
            .Themed(Border.BorderBrushProperty, Palette.Border);
    }

    private static TextBlock StatusText() => new TextBlock
    {
        FontSize = 12,
        VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis,
    }.Themed(TextBlock.ForegroundProperty, Palette.StatusText);

    private bool IsHeadInSight =>
        View.HeadAt >= _scroll.Offset.Y && View.HeadAt + HeadMargin <= _scroll.Offset.Y + _scroll.Viewport.Height;
}
