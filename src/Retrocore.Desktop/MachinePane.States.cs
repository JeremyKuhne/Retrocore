// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Avalonia.Platform.Storage;
using Retrocore.Hosting;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

// Save State and Load State.
internal sealed partial class MachinePane
{
    /// <summary>
    ///  Gets Save State and Load State, as the machine's menus have them.
    /// </summary>
    /// <returns>The menu's items.</returns>
    internal IReadOnlyList<TreeAction> StateMenu() =>
    [
        new(Icon: null, "Save State", SaveState, new(Key.S, (AppKeys.IsMac ? KeyModifiers.Meta : KeyModifiers.Control) | KeyModifiers.Shift)),
        new(Icon: null, "Load State...", () => _ = LoadState(), new(Key.L, (AppKeys.IsMac ? KeyModifiers.Meta : KeyModifiers.Control) | KeyModifiers.Shift)),
    ];

    /// <summary>
    ///  Saves the running machine's state, and says so.
    /// </summary>
    internal void SaveState()
    {
        if (Busy || !_session.Running) { return; }
        Try(() =>
        {
            (string path, SavedState state) = _session.SaveState();
            string names = string.Join(" and ", state.HardDisks);
            string hardDisk = names.Length == 0
                ? ""
                : $" Export it in Load State to load it on another PC, as {names} {(state.HardDisks.Count == 1 ? "is" : "are")} in this PC's media history.";

            _window.Notify($"State saved.{hardDisk}", "info", [("Name...", () => _ = NameState(path, state))], brief: true);
        });
    }

    /// <summary>
    ///  Lists the machine's states, and goes back to the one picked.
    /// </summary>
    /// <returns>A task that completes once it is loaded or none was picked.</returns>
    internal async Task LoadState()
    {
        if (Busy || _window.Overlay.Children.Count != 0) { return; }
        if (_session.Crashed is not null)
        {
            OfferRecovery();
            return;
        }

        while (true)
        {
            IReadOnlyList<(string Path, SavedState State)> states = _session.States;
            List<QuickPickItem<(string Path, SavedState State)?>> items = [.. states.Select(ItemOf)];
            if (items.Count != 0) { items.Add(new() { Label = "", Separator = true }); }
            items.Add(new() { Label = "Load State from File...", Icon = "folder-opened", Last = true });

            QuickPickAnswer answer = new();
            string placeholder = states.Count == 0 ? "No saved states yet" : "Select a state";
            if (await QuickPick.Show(_window.Overlay, items, "Load State", placeholder, answer: answer) is not { } picked)
            {
                _window.Screen.Focus();
                return;
            }

            if (picked.Value is not { } entry)
            {
                await LoadStateFile();
                return;
            }

            switch (answer.Action)
            {
                case RenameAction:
                    await NameState(entry.Path, entry.State);
                    break;
                case ExportAction:
                    await ExportState(entry.Path, entry.State);
                    return;
                case DeleteAction:
                    DeleteState(entry.Path, entry.State);
                    break;
                default:
                    await LoadState(() => _session.LoadState(entry.Path));
                    return;
            }
        }
    }

    private const string RenameAction = "Rename...";
    private const string ExportAction = "Export...";
    private const string DeleteAction = "Delete";

    private static QuickPickItem<(string Path, SavedState State)?> ItemOf((string Path, SavedState State) entry)
    {
        SavedState state = entry.State;
        string media = string.Join(", ", state.Media) is { Length: > 0 } names ? names : "No disks";
        return new()
        {
            Label = state.IsBeforeLoad ? $"Before the last load, {TimeOf(state)}" : state.Name ?? TimeOf(state),
            Detail = state.Name is null ? media : $"{TimeOf(state)}, {media}",
            Picture = state.Screen,
            Value = entry,
            Actions = state.IsBeforeLoad ? [] : [("edit", RenameAction), ("save-as", ExportAction), ("trash", DeleteAction)],
        };
    }

    private async Task NameState(string path, SavedState state)
    {
        string? name = await _window.Input("Name State", "A name for this state, or nothing to show its time.", state.Name ?? "", _ => null);
        if (name is not null) { Try(() => SavedState.Rename(path, name.Trim())); }
    }

    private void DeleteState(string path, SavedState state) => Try(() =>
    {
        _session.DeleteState(path);
        _window.Notify(
            $"Deleted the state {NameOf(state)}.",
            "info",
            [("Undo", () => Try(() => _session.RestoreState(path)))],
            brief: true);
    });

    private async Task ExportState(string path, SavedState state)
    {
        IStorageFile? file = await _window.StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
        {
            Title = "Export State",
            SuggestedFileName = HostFile.SafeName($"{_session.Name} {state.Name ?? $"{state.When:yyyy-MM-dd HH.mm}"}") + SavedState.Extension,
            FileTypeChoices = [StateFiles],
            ShowOverwritePrompt = true
        });

        if (file?.TryGetLocalPath() is not { } to) { return; }
        try
        {
            await Task.Run(() => SavedState.Export(path, to));
            _window.Notify($"Exported {Path.GetFileName(to)}. It has its disks in it, so another PC can load it.", "info", brief: true);
        }
        catch (Exception exception) when (MachineSession.IsRefusal(exception))
        {
            _window.Notify(exception.Message);
        }
    }

    private async Task LoadStateFile()
    {
        IReadOnlyList<IStorageFile> files = await _window.StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Load State from File",
            AllowMultiple = false,
            FileTypeFilter = [StateFiles]
        });

        if (files.Count != 0 && files[0].TryGetLocalPath() is { } path)
        {
            await LoadState(() => _session.LoadState(path));
        }
    }

    private static FilePickerFileType StateFiles => new("Saved states") { Patterns = ["*" + SavedState.Extension] };

    private static string NameOf(SavedState state) => state.Name ?? $"from {TimeOf(state)}";

    // Asks first, as Stop does, about a changed disk that the machine's journal can't keep.
    private async Task LoadState(Func<SavedState> load)
    {
        StopTyping();
        await Release("loading the state", () =>
        {
            SavedState state = load();
            string disks = state.Media.Count == 0
                ? ""
                : " Its disks are back as they were then. Your image files have not changed.";

            _window.Notify(
                state.IsBeforeLoad ? $"Back to where you were at {TimeOf(state)}.{disks}" : $"Loaded the state {NameOf(state)}.{disks}",
                "info",
                [("Undo", () => _ = LoadState(_session.UndoLoad))],
                brief: true);
        }, keeping: true);

        _window.Screen.Focus();
    }

    private static string TimeOf(SavedState state) => state.When.Date == DateTime.Now.Date
        ? state.When.ToShortTimeString()
        : $"{state.When:d} {state.When:t}";

    // Starts a machine just shown that has a kept place, as it was when it was closed.
    private void CarryOn()
    {
        if (_session.HasPlace) { PowerOn(); }
    }

    // Says that the machine carried on from its kept place, with the other way beside it.
    private void SayCarriedOn()
    {
        if (_session.TakeCarriedOn() is not { } place) { return; }
        _window.Notify(
            $"{_session.Name} carried on from {TimeOf(place)}.",
            "info",
            [("Start Fresh", () => _ = Restart())],
            brief: true);
    }
}
