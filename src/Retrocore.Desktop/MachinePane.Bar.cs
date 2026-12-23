// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Retrocore.Machines.Devices;

namespace Retrocore.Desktop;

// What the activity bar's drive icons do, as the Drives section's rows do it.
internal sealed partial class MachinePane
{
    // The machine as the panes last showed it, for a drive's menu.
    private MachineHostSnapshot? _snapshot;

    /// <summary>
    ///  Gets whether a drive takes a file, by its extension.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <param name="path">The file.</param>
    /// <returns>True when Insert offers it.</returns>
    internal static bool Takes(DeviceState drive, string path) => drive.Can(MediaOperations.Insert)
        && InsertFormats(drive).Contains(Path.GetExtension(path).TrimStart('.'), StringComparer.OrdinalIgnoreCase);

    /// <summary>
    ///  Asks for a disk or tape, and puts it in a drive.
    /// </summary>
    /// <param name="host">The machine the drive was shown for.</param>
    /// <param name="id">The drive's id.</param>
    /// <returns>A task that completes once it is in, refused or canceled.</returns>
    internal async Task InsertInDrive(MachineHost host, string id)
    {
        if (Drive(host, id) is not { } drive) { return; }
        await Insert(drive);
        BackToScreen();
    }

    /// <summary>
    ///  Puts a file dropped on a drive in it, in place of what it holds.
    /// </summary>
    /// <param name="host">The machine the drive was shown for.</param>
    /// <param name="id">The drive's id.</param>
    /// <param name="path">The file.</param>
    /// <returns>A task that completes once it is in or refused.</returns>
    internal async Task DropOnDrive(MachineHost host, string id, string path)
    {
        if (Drive(host, id) is not { } drive) { return; }
        _window.Activate();
        if (!Takes(drive, path))
        {
            string formats = string.Join(", ", InsertFormats(drive).Select(format => $".{format}"));
            _window.Notify($"{drive.Info.Name} doesn't take {Path.GetFileName(path)}. It takes {formats}.");
            return;
        }

        await InsertFile(host, drive, path);
        BackToScreen();
    }

    /// <summary>
    ///  Gets a drive's menu: its row's buttons, then its row's menu.
    /// </summary>
    /// <param name="host">The machine the drive was shown for.</param>
    /// <param name="id">The drive's id.</param>
    /// <returns>The menu, or null when the drive is no longer there.</returns>
    internal ContextMenu? DriveMenu(MachineHost host, string id)
    {
        if (_snapshot is not { } snapshot || Drive(host, id) is not { } drive) { return null; }
        TreeNode row = DriveRow(drive, snapshot);
        HashSet<string> shown = [.. row.Inline.Select(action => action.Title)];
        return ViewTree.Menu([row.Inline, .. row.Menu.Select(group => group.Where(action => !shown.Contains(action.Title)).ToArray())]);
    }

    // The keyboard goes back to a running machine: left on the icon, Space or Return typed to it would click the icon again.
    private void BackToScreen()
    {
        if (_session.Running) { _window.Screen.Focus(); }
    }

    // The drive now, or null when another machine took its place or its card was taken out.
    private DeviceState? Drive(MachineHost host, string id) => ReferenceEquals(host, _session.Host)
        ? host.DeviceStates().FirstOrDefault(state => state.Id == id)
        : null;
}
