// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using Avalonia.Controls;
using Avalonia.Media;
using Avalonia.Threading;

namespace Retrocore.Desktop;

/// <summary>
///  The Sol-20 (85-key) or Sol-10 (70-key) capacitive keyboard in a window beside the display.
/// </summary>
internal sealed class SolKeyboardWindow : Window
{
    private readonly DispatcherTimer _refresh = new() { Interval = TimeSpan.FromMilliseconds(33) };

    /// <summary>
    ///  Creates the keyboard window for the given Sol host.
    /// </summary>
    /// <param name="host">The Sol machine host.</param>
    internal SolKeyboardWindow(MachineHost host)
    {
        MinWidth = 640;
        MinHeight = 180;
        Background = Brushes.Black;
        Show(host);
        _refresh.Tick += (_, _) => View.Refresh();
        Opened += (_, _) => _refresh.Start();
        Deactivated += (_, _) => View.ReleaseMomentary();
        Closed += (_, _) =>
        {
            _refresh.Stop();
            View.ReleaseAll();
        };
    }

    /// <summary>
    ///  Gets the rendered keyboard view.
    /// </summary>
    internal SolKeyboardView View { get; private set; }

    /// <summary>
    ///  Gets the host whose keyboard is shown.
    /// </summary>
    internal MachineHost Host { get; private set; }

    /// <summary>
    ///  Shows another Sol host's keyboard, releasing any keys held on the previous host and updating the window's
    ///  aspect ratio when switching between Sol-20 (85 keys) and Sol-10 (70 keys).
    /// </summary>
    /// <param name="host">The Sol machine host.</param>
    [MemberNotNull(nameof(View), nameof(Host))]
    internal void Show(MachineHost host)
    {
        View?.ReleaseAll();

        Title = host.IsSol20Keyboard ? "Sol-20 Keyboard" : "Sol-10 Keyboard";
        Host = host;
        View = new(host);
        Width = Math.Min(1140, View.Width);
        Height = Math.Ceiling(Width * View.Height / View.Width);
        Content = new Viewbox { Child = View, Stretch = Stretch.Uniform };
    }
}
