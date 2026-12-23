// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Avalonia.Layout;
using Retrocore.Machines.Devices;

namespace Retrocore.Desktop;

/// <summary>
///  The machine's floppy and tape drives in the activity bar, under a divider: a click inserts, a file dropped on one
///  goes in it, and a right-click opens its menu.
/// </summary>
internal sealed class DriveBar : StackPanel
{
    // As many as fit in a small window with the views' icons.
    private const int Most = 4;

    private readonly MachinePane _pane;
    private readonly List<DriveButton> _buttons = [];
    private MachineHost? _host;

    /// <summary>
    ///  Creates the bar, with no drives.
    /// </summary>
    /// <param name="pane">The machine's pane, which acts on the drives.</param>
    internal DriveBar(MachinePane pane)
    {
        _pane = pane;
        ClipToBounds = true;
        IsVisible = false;
        Border divider = new()
        {
            Width = 24,
            Height = 1,
            Margin = new(0, 4),
            HorizontalAlignment = HorizontalAlignment.Center,
        };

        Children.Add(divider.Themed(Border.BackgroundProperty, Palette.ActivityEmpty));
    }

    /// <summary>
    ///  Gets the drives' icons, for the tour.
    /// </summary>
    internal IReadOnlyList<DriveButton> Buttons => _buttons;

    /// <summary>
    ///  Gets a drive's icon: the disk or tape it takes.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <returns>
    ///  The icon's name, or null for a device that takes neither. An 8-inch disk looks as a 5¼-inch one does.
    /// </returns>
    internal static string? IconOf(DeviceState device) => device.Kind == DeviceKind.TapeDrive
        ? "cassette"
        : device.Info.FloppySize switch
        {
            FloppySize.Inch35 => "floppy-35",
            FloppySize.Inch525 or FloppySize.Inch8 => "floppy-525",
            _ => null,
        };

    /// <summary>
    ///  Gets the drives the bar shows: the floppy drives, and the tape drives when there are none or a tape is in one.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <returns>At most four; a tape drive shown is always one of them.</returns>
    internal static IReadOnlyList<DeviceState> Shown(IReadOnlyList<DeviceState> devices)
    {
        DeviceState[] drives = [.. devices.Where(device => IconOf(device) is not null && device.Can(MediaOperations.Insert))];
        DeviceState[] disks = [.. drives.Where(drive => drive.Kind != DeviceKind.TapeDrive)];
        DeviceState[] tapes =
        [
            .. drives.Where(drive => drive.Kind == DeviceKind.TapeDrive && (disks.Length == 0 || drive.Media is not null)).Take(Most)
        ];

        return [.. disks.Take(Most - tapes.Length), .. tapes];
    }

    /// <summary>
    ///  Shows a machine's drives.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="devices">Its devices now.</param>
    internal void Refresh(MachineHost host, IReadOnlyList<DeviceState> devices)
    {
        IReadOnlyList<DeviceState> shown = Shown(devices);
        IsVisible = shown.Count != 0;

        // The icons stay while the drives do, so a refresh doesn't end a drag over one or close its menu.
        if (!ReferenceEquals(host, _host) || !shown.Select(drive => drive.Id).SequenceEqual(_buttons.Select(button => button.Drive.Id)))
        {
            _host = host;
            Children.RemoveAll(_buttons);
            _buttons.Clear();
            _buttons.AddRange(shown.Select(drive => new DriveButton(_pane, host, drive)));
            Children.AddRange(_buttons);
        }

        for (int i = 0; i < shown.Count; i++) { _buttons[i].Show(shown[i]); }
    }
}
