// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using Avalonia.Controls;
using Avalonia.Media;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The front panel of a machine that has one, the Altair 8800 or the IMSAI 8080, in a window beside its terminal's.
/// </summary>
internal sealed class FrontPanelWindow : Window
{
    // How long the lights are averaged over.
    private static readonly TimeSpan s_lights = TimeSpan.FromMilliseconds(33);

    private readonly Action<TimeSpan> _onFrame;
    private TimeSpan _lit;
    private bool _open;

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
        _onFrame = OnFrame;
        Opened += (_, _) =>
        {
            _open = true;
            RequestAnimationFrame(_onFrame);
        };

        Closed += (_, _) => _open = false;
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

    // Draws at each of the display's frames, as the machine's picture is, though the lights change less often. A display with
    // a variable refresh rate follows the window in front, and flickers where that draws at a slow and uneven pace.
    private void OnFrame(TimeSpan time)
    {
        if (!_open) { return; }
        if (time - _lit >= s_lights || time < _lit)
        {
            _lit = time;
            View.Refresh();
        }
        else
        {
            View.Redraw();
        }

        RequestAnimationFrame(_onFrame);
    }
}
