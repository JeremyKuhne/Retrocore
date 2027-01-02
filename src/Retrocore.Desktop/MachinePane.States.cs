// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Retrocore.Hosting;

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
            SavedState state = _session.SaveState();
            string names = string.Join(" and ", state.HardDisks);
            string hardDisk = names.Length == 0
                ? ""
                : $" It can be loaded on this PC only, as {names} {(state.HardDisks.Count == 1 ? "is" : "are")} in this PC's media history.";

            _window.Notify($"State saved.{hardDisk}", "info", brief: true);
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

        IReadOnlyList<(string Path, SavedState State)> states = _session.States;
        if (states.Count == 0)
        {
            _window.Notify($"{_session.Name} has no saved states yet. Save State makes one.", "info", brief: true);
            return;
        }

        List<QuickPickItem<string>> items = [.. states.Select(entry => new QuickPickItem<string>
        {
            Label = entry.State.IsBeforeLoad ? $"Before the last load, {TimeOf(entry.State)}" : TimeOf(entry.State),
            Detail = string.Join(", ", entry.State.Media) is { Length: > 0 } media ? media : "No disks",
            Picture = entry.State.Screen,
            Value = entry.Path,
        })];

        if ((await QuickPick.Show(_window.Overlay, items, "Load State", "Select a state"))?.Value is not { } path)
        {
            _window.Screen.Focus();
            return;
        }

        await LoadState(() => _session.LoadState(path));
    }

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
                state.IsBeforeLoad ? $"Back to where you were at {TimeOf(state)}.{disks}" : $"Loaded the state from {TimeOf(state)}.{disks}",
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
