// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using Avalonia.Controls;
using Avalonia.Media;
using Avalonia.Threading;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The front panel of a machine that has one, the Altair 8800 or the IMSAI 8080, in a window beside its terminal's.
/// </summary>
internal sealed class FrontPanelWindow : Window
{
    private readonly DispatcherTimer _refresh = new() { Interval = TimeSpan.FromMilliseconds(33) };

    /// <summary>
    ///  Creates the window.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="layout">Its front panel's layout.</param>
    internal FrontPanelWindow(MachineHost host, PanelLayout layout)
    {
        Width = 1000;
        Height = Math.Ceiling(1000 * layout.Height / layout.Width);
        MinWidth = 480;
        MinHeight = 160;
        Background = Brushes.Black;
        Show(host, layout);
        _refresh.Tick += (_, _) => View.Refresh();
        Opened += (_, _) => _refresh.Start();
        Closed += (_, _) => _refresh.Stop();
    }

    /// <summary>
    ///  Gets the panel.
    /// </summary>
    internal FrontPanelView View { get; private set; }

    /// <summary>
    ///  Shows another machine's front panel, as when the window's machine is started again.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="layout">Its front panel's layout.</param>
    [MemberNotNull(nameof(View), nameof(Host))]
    internal void Show(MachineHost host, PanelLayout layout)
    {
        Title = $"{layout.Name} Front Panel";
        Host = host;
        View = new(host, layout);
        Content = new Viewbox { Child = View, Stretch = Stretch.Uniform };
    }

    /// <summary>
    ///  Gets the machine whose panel this is.
    /// </summary>
    internal MachineHost Host { get; private set; }
}
