// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Retrocore.Machines.Devices;

namespace Retrocore.Desktop;

// What the activity bar's drive and printer icons do, as the machine tab's rows do it.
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
        return ViewTree.Menu(DriveRow(drive, snapshot).AllActions);
    }

    /// <summary>
    ///  Opens the window of the paper in a printer.
    /// </summary>
    /// <param name="host">The machine the printer was shown for.</param>
    /// <param name="id">The printer's id.</param>
    internal void ShowPaper(MachineHost host, string id)
    {
        if (Drive(host, id) is not null) { _window.ShowPaper(id); }
    }

    /// <summary>
    ///  Does something with a printer, as its row does.
    /// </summary>
    /// <param name="host">The machine the printer was shown for.</param>
    /// <param name="id">The printer's id.</param>
    /// <param name="action">The device action, such as <c>nextPage</c>.</param>
    internal void PrinterAction(MachineHost host, string id, string action)
    {
        if (Drive(host, id) is { } printer) { Act(printer, action); }
    }

    /// <summary>
    ///  Asks for a file, and sends what a printer prints to it.
    /// </summary>
    /// <param name="host">The machine the printer was shown for.</param>
    /// <param name="id">The printer's id.</param>
    /// <returns>A task that completes once the file is chosen or canceled.</returns>
    internal async Task RecordPrinter(MachineHost host, string id)
    {
        if (Drive(host, id) is { } printer) { await Record(printer); }
    }

    /// <summary>
    ///  Gets a printer's menu: its row's buttons.
    /// </summary>
    /// <param name="host">The machine the printer was shown for.</param>
    /// <param name="id">The printer's id.</param>
    /// <returns>The menu, or null when the printer is no longer there or the machine is off.</returns>
    internal ContextMenu? PrinterMenu(MachineHost host, string id)
    {
        if (!_session.Running || Drive(host, id) is not { } printer) { return null; }
        return ViewTree.Menu(OutputRow(printer).AllActions);
    }

    /// <summary>
    ///  Gives the keyboard back to a running machine: left on a drive's icon, Space or Return typed to it would click the
    ///  icon again.
    /// </summary>
    internal void BackToScreen()
    {
        if (_session.Running) { _window.Screen.Focus(); }
    }

    // The drive or printer now, or null when another machine took its place or its card was taken out.
    private DeviceState? Drive(MachineHost host, string id) => ReferenceEquals(host, _session.Host)
        ? host.DeviceStates().FirstOrDefault(state => state.Id == id)
        : null;
}
