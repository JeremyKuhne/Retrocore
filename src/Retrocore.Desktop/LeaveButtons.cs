// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Threading;
using Retrocore.Input;
using Retrocore.Machines.Devices;
using Touki;

namespace Retrocore.Desktop;

/// <summary>
///  The buttons that leave a launcher's game: Back and Start of one controller, held together for a second. Pressed for
///  less they are only the game's.
/// </summary>
internal sealed class LeaveButtons : DisposableBase
{
    private static readonly TimeSpan s_hold = TimeSpan.FromSeconds(1);

    private readonly DispatcherTimer _timer;
    private readonly ControllerMonitor _monitor;
    private bool _held;
    private bool _over;

    /// <summary>
    ///  Starts watching for them.
    /// </summary>
    /// <param name="leave">Called on the window's thread once they were held for a second.</param>
    internal LeaveButtons(Action leave)
    {
        _timer = new() { Interval = s_hold };
        _timer.Tick += (_, _) =>
        {
            _timer.Stop();
            leave();
        };

        _monitor = new(states =>
        {
            // On the controllers' thread, which reads again soon, so only a change goes to the window.
            bool held = Held(states);
            if (held == _held) { return; }
            _held = held;
            Dispatcher.UIThread.Post(() => _timer.IsEnabled = held && !_over);
        });
    }

    /// <summary>
    ///  Gets whether both are down on one controller.
    /// </summary>
    /// <param name="states">Every controller's state.</param>
    /// <returns>True when they are.</returns>
    internal static bool Held(IReadOnlyList<ControllerState> states) =>
        states.Any(state => state.Buttons.HasFlag(ControllerButtons.Back | ControllerButtons.Start));

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _over = true;
        _monitor.Dispose();
        _timer.Stop();
    }
}
