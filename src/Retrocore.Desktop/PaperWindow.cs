// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Media;
using Avalonia.Threading;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Desktop;

/// <summary>
///  The paper in the machine's printer, in a window beside the machine's, which follows the head while it is at the end.
/// </summary>
internal sealed class PaperWindow : Window
{
    // How much of the paper below the head's place is kept in sight.
    private const double HeadMargin = 36;

    private readonly DispatcherTimer _refresh = new() { Interval = TimeSpan.FromMilliseconds(100) };
    private readonly ScrollViewer _scroll = new();

    // Whether the window goes along with the head: until somebody scrolls away from it.
    private bool _isFollowing = true;
    private double _followedTo;

    /// <summary>
    ///  Creates the window.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="watch">Its printer's paper.</param>
    /// <param name="printer">The printer.</param>
    internal PaperWindow(MachineHost host, PaperWatch watch, OutputDevice printer)
    {
        Width = 720;
        Height = 760;
        MinWidth = 320;
        MinHeight = 240;
        Background = Brush.Parse("#55565a");
        Show(host, watch, printer);
        Content = _scroll;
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
    ///  Shows another printer's paper, as when the window's machine is started again.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="watch">Its printer's paper.</param>
    /// <param name="printer">The printer.</param>
    [MemberNotNull(nameof(View), nameof(Printer))]
    internal void Show(MachineHost host, PaperWatch watch, OutputDevice printer)
    {
        View?.Close();
        Title = $"{printer.Info.Name} Paper";
        Printer = printer;
        View = new(host, watch, printer.Info.Name);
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
    }

    private bool IsHeadInSight =>
        View.HeadAt >= _scroll.Offset.Y && View.HeadAt + HeadMargin <= _scroll.Offset.Y + _scroll.Viewport.Height;
}
