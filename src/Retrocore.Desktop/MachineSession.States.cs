// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.States;
using System.Globalization;

namespace Retrocore.Desktop;

// The machine's saved states, and the place it is kept in as it is closed.
internal sealed partial class MachineSession
{
    // Where the machine just started carried on from, until the window says so.
    private SavedState? _carriedOn;

    // Whether a state has what the printers and serial ports of the machine about to be replaced hold for no file.
    private bool _isOutputKept;

    /// <summary>
    ///  Gets or sets what gives the picture on the machine's screen, as a PNG.
    /// </summary>
    internal Func<byte[]> Picture { get; set; } = () => [];

    // The states are beside the machine file, so they go where it goes.
    private string StatesFolder => Path.Join(
        Path.GetDirectoryName(MachineFile ?? throw new InvalidOperationException("This machine is kept nowhere, so its states aren't either.")),
        "States");

    // Another machine's file can be beside this one's, so it has the machine's id.
    private string BeforeLoadFile => Path.Join(StatesFolder, $"Before load {Id}{SavedState.Extension}");

    // A kept place is only good with this PC's recovery journal, so it is beside that.
    private string PlaceFile => Path.Join(Places.LocalData, "Places", Id + SavedState.Extension);

    /// <summary>
    ///  Gets the machine's states, the newest first.
    /// </summary>
    internal IReadOnlyList<(string Path, SavedState State)> States => MachineFile is null ? [] : SavedState.In(StatesFolder, Id);

    /// <summary>
    ///  Saves the running machine's state as a new one.
    /// </summary>
    /// <returns>The state's file, and the state.</returns>
    /// <exception cref="SaveStateException">The machine's state cannot be saved yet.</exception>
    /// <exception cref="InvalidOperationException">The machine is off.</exception>
    /// <exception cref="IOException">It cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal (string Path, SavedState State) SaveState()
    {
        if (!Host.Running) { throw new InvalidOperationException($"{Name} is off, so there is no state to save."); }
        SavedState state = Host.TakeState(Id, Picture());
        string name = state.When.ToString("yyyy-MM-dd HH.mm.ss", CultureInfo.InvariantCulture);
        string path = Path.Join(StatesFolder, name + SavedState.Extension);
        for (int number = 2; File.Exists(path); number++)
        {
            path = Path.Join(StatesFolder, $"{name} ({number}){SavedState.Extension}");
        }

        state.Write(path);
        return (path, state);
    }

    // What a deleted state's file is called until it is gone for good.
    private const string Deleted = ".deleted";

    // Those deleted here, whose notice still offers to bring them back.
    private readonly HashSet<string> _deleted = [];

    /// <summary>
    ///  Deletes a state, which <see cref="RestoreState"/> brings back while this machine is shown.
    /// </summary>
    /// <param name="path">Its file.</param>
    /// <exception cref="IOException">It cannot be deleted.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal void DeleteState(string path)
    {
        File.Move(path, path + Deleted, overwrite: true);
        _deleted.Add(path + Deleted);
    }

    /// <summary>
    ///  Brings a deleted state back.
    /// </summary>
    /// <param name="path">The file it was.</param>
    /// <exception cref="InvalidOperationException">It is gone for good.</exception>
    /// <exception cref="IOException">It cannot be brought back.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal void RestoreState(string path)
    {
        if (!_deleted.Contains(path + Deleted) || !File.Exists(path + Deleted))
        {
            throw new InvalidOperationException("That state is gone for good.");
        }

        File.Move(path + Deleted, path);
        _deleted.Remove(path + Deleted);
    }

    // Lets go of the deleted states for good: those of this session as the machine is closed or left, and any that an
    // app that ended too soon left.
    private void EmptyDeleted(string? folder, string? id)
    {
        _deleted.Clear();
        if (!Directory.Exists(folder)) { return; }
        foreach (string path in Directory.EnumerateFiles(folder, $"*{SavedState.Extension}{Deleted}"))
        {
            try
            {
                if (SavedState.Read(path, whole: false).Machine == id) { SavedState.Delete(path); }
            }
            catch (Exception exception) when (exception is SaveStateException or IOException or UnauthorizedAccessException)
            {
                // It is tried again the next time.
            }
        }
    }

    /// <summary>
    ///  Goes back to a state. The machine as it was, off or running, is kept as a state too, which
    ///  <see cref="UndoLoad"/> goes back to.
    /// </summary>
    /// <param name="path">The state's file.</param>
    /// <returns>The state.</returns>
    /// <exception cref="SaveStateException">It cannot be loaded; the machine is as it was.</exception>
    /// <exception cref="InvalidOperationException">
    ///  The last run's unsaved disks wait to be recovered or discarded.
    /// </exception>
    /// <exception cref="IOException">It cannot be read, or the machine as it was cannot be kept.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal SavedState LoadState(string path)
    {
        if (Crashed is not null)
        {
            throw new InvalidOperationException($"Recover or discard what {Name} kept from its last run first.");
        }

        SavedState state = SavedState.Read(path);
        MachineHost shown = Host;

        // The ROMs can have changed since the machine shown was built, which then could not be built again as it is.
        using (MachineHost next = new(shown.Configuration, state.Saved, romPlaces: RomPlaces, romSets: RomSetsPath))
        {
            next.CheckRoms(state);
        }

        shown.Pause();
        SavedState before;

        // In place of the last load's only once this one is done, so one that is refused leaves the way back there was.
        string kept = BeforeLoadFile + ".new";
        try
        {
            // One that an app that ended too soon left.
            if (File.Exists(kept)) { SavedState.Delete(kept); }
            before = shown.TakeState(Id, Picture(), beforeLoad: true);
            before.Write(kept);
            if (shown.Running) { shown.SaveRecordings(); }
        }
        catch
        {
            if (File.Exists(kept)) { SavedState.Delete(kept); }
            shown.Resume();
            throw;
        }

        try
        {
            StartFrom(state);
            SavedState.Replace(kept, BeforeLoadFile);
        }
        catch (Exception exception) when (IsRefusal(exception))
        {
            if (File.Exists(kept)) { SavedState.Delete(kept); }

            // One that was not replaced is as it was; one that was is of no use now.
            if (ReferenceEquals(Host, shown)) { shown.Resume(); }
            else { StartFrom(before); }
            throw;
        }

        return state;
    }

    /// <summary>
    ///  Goes back to the machine as it was before the last load.
    /// </summary>
    /// <returns>That state.</returns>
    /// <inheritdoc cref="LoadState" path="/exception"/>
    internal SavedState UndoLoad() => LoadState(BeforeLoadFile);

    // Builds the machine again with a state's cards and media, and starts it from there, unless it was off.
    private void StartFrom(SavedState state)
    {
        // An image that is gone, or was never on this PC, isn't missed: the state puts its own disks in the drives.
        JsonObject saved = (JsonObject)state.Saved.DeepClone();
        if (saved["media"] is JsonObject media)
        {
            foreach ((string drive, JsonNode? medium) in media.ToList())
            {
                if (medium is JsonObject given && given.String("path") is { } path && !Path.Exists(path))
                {
                    media[drive] = null;
                }
            }
        }

        _isOutputKept = true;
        try { Replace(MachineFile, Configuration, saved); }
        finally { _isOutputKept = false; }
        if (state.IsOff) { Host.LoadState(state); }
        else { Start(state); }
        Keep();
    }

    /// <summary>
    ///  Gets whether the machine shown has a kept place, which starting it carries on from.
    /// </summary>
    internal bool HasPlace => KeepsPlaces && !Host.Running && Crashed is null && File.Exists(PlaceFile);

    // A launcher's game starts afresh each time, as what loads it is typed.
    private bool KeepsPlaces => _settings.KeepPlace && _machines is { IsForLauncher: false } && Id is not null;

    /// <summary>
    ///  Takes where the machine just started carried on from, to say so once.
    /// </summary>
    /// <returns>The place, or null.</returns>
    internal SavedState? TakeCarriedOn()
    {
        SavedState? place = _carriedOn;
        _carriedOn = null;
        return place;
    }

    /// <summary>
    ///  Gets whether the machine is running and carries on from there when it is next shown, if another is now.
    /// </summary>
    internal bool KeepsPlace => Host.Running && KeepsPlaces && Host.StateRefusal is null;

    // Keeps the running machine's place, as it is closed or another is shown. One that cannot be kept starts afresh the
    // next time, as it always did.
    private bool KeepPlace()
    {
        if (!KeepsPlace) { return false; }
        try
        {
            Host.TakeState(Id, Picture(), place: true).Write(PlaceFile);
            return true;
        }
        catch (Exception exception) when (exception is SaveStateException or IOException or UnauthorizedAccessException)
        {
            _outputNotes.Add($"{Name}'s place could not be kept, so it starts fresh next time: {exception.Message}");
            return false;
        }
    }

    // Lets go of a kept place that the machine has gone on past.
    private void DropPlace()
    {
        if (Id is null || !File.Exists(PlaceFile)) { return; }
        try
        {
            File.Delete(PlaceFile);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            _outputNotes.Add($"{Name}'s old place could not be deleted: {exception.Message}");
        }
    }

    // Takes the machine's kept place, which is used once: a machine that stops or crashes later has no place.
    private SavedState? TakePlace()
    {
        if (!HasPlace) { return null; }
        try
        {
            SavedState place = SavedState.Read(PlaceFile);
            File.Delete(PlaceFile);
            return place;
        }
        catch (Exception exception) when (exception is SaveStateException or IOException or UnauthorizedAccessException)
        {
            _outputNotes.Add($"{Name} could not carry on from where it was, so it started fresh: {exception.Message}");
            return null;
        }
    }

    // Puts a kept place in the machine about to start; one that no longer fits leaves it as it was, to start afresh.
    private bool CarryOn(SavedState place)
    {
        try
        {
            Host.LoadState(place);
            _carriedOn = place;
            return true;
        }
        catch (SaveStateException exception)
        {
            _outputNotes.Add($"{Name} could not carry on from where it was, so it started fresh: {exception.Message}");
            Replace(MachineFile, Configuration, saved: null);
            return false;
        }
    }
}
