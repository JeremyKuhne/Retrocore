// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using System.Text.Json;
using System.Text.Json.Nodes;
using Touki;

namespace Retrocore.Desktop;

/// <summary>
///  The machine the window shows, running or off, as the extension's views show the active session's machine or,
///  with none, the off machine: started, stopped, switched for another and set up while off, with its cards and
///  media kept for the next time it starts.
/// </summary>
/// <remarks>
///  <para>
///   An off machine is built and never run, as the extension's off machine is, so its hardware and drives can be
///   shown and changed. Stopping a running machine captures its cards and media, writes what it keeps in a file of its
///   own (such as the Model 100's RAM image) and builds it again, off, with them.
///  </para>
///  <para>
///   The app's machine is a machine file (<see cref="MachineFile"/>), opened through <see cref="MachineFileStart"/> as
///   the debug host opens one, which takes in another PC's copy of its unsaved media: one opened, as from the file
///   association, or a recent quick start, which Start Machine, New Machine and a <c>--machine</c> start make
///   (<see cref="DesktopMachines"/>). Its cards, media and settings are written into the file as they change, and its
///   id is its recovery id, so its changed disks and tapes are kept in its recovery journal
///   (<see cref="RecoveryJournal"/>) as it runs and as it stops or the app closes, and go back in its drives, still
///   changed, the next time it is set up, wherever it is opened, VS Code among them. So Stop, Restart, closing and
///   switching to another machine need not ask about them. One host has the journal at a time: the machine being
///   replaced lets it go before the next is built. Unsaved media stay in local data; saving a disk is what puts its
///   changes where a backup or another PC sees them. Reset Saved Machine, which asks about every changed disk first,
///   empties the journal.
///  </para>
///  <para>
///   A machine another is put in place of keeps its journal, which nothing empties unasked, and is set aside while it
///   keeps anything (<see cref="DesktopMachines.SetAside"/>): what it keeps is offered (<see cref="SetAside"/>) until
///   the person shows that machine again (<see cref="ShowSetAside"/>), which sets the one shown aside in turn, or
///   discards it (<see cref="DiscardSetAside"/>).
///  </para>
///  <para>
///   A smoke run or a tour shows a launch configuration instead, kept nowhere, with no journal, as it writes none of
///   the user's files.
///  </para>
/// </remarks>
internal sealed partial class MachineSession : DisposableBase
{
    private readonly DesktopSettings _settings;
    private readonly DesktopMachines? _machines;

    // What the drives of a machine kept nowhere held last, which lasts as long as the app runs.
    private readonly LastMedia _unkeptMedia = new();
    private readonly List<string> _outputNotes = [];

    // The machine file shown, as it was launched; null for a configuration kept nowhere.
    private MachineFileStart? _start;

    // The recovery journal's id, the machine file's own; null for a configuration kept nowhere, which keeps none.
    private string? _recoveryId;

    // The ROM folders of an app that keeps no machines.
    private readonly List<RomPlace> _romPlaces = RomPlace.Read(list: null);

    /// <summary>
    ///  Sets up a launch configuration, off, kept nowhere and with no recovery journal, as a smoke run and a tour show
    ///  one.
    /// </summary>
    /// <param name="configuration">The machine's launch configuration.</param>
    /// <param name="settings">The settings, for the media speeds.</param>
    internal MachineSession(JsonObject configuration, DesktopSettings settings)
    {
        _settings = settings;
        Launched = new(Places);
        Host = BuildConfiguration(configuration, saved: null);
    }

    /// <summary>
    ///  Sets up the app's machine, off, from its machine file, with the disks and tapes its recovery journal kept from
    ///  its last run: the file given, else a quick start of the configuration named, else the machine shown last, else
    ///  a new quick start of the Apple IIe. One that cannot be opened is said, and the next is tried. A machine shown
    ///  last that another window has is not tried; when no file or configuration is given, the free quick starts are,
    ///  the last used first. The machine shown before, when another is shown now, is set aside while its journal keeps
    ///  anything.
    /// </summary>
    /// <param name="settings">The settings, for the media speeds.</param>
    /// <param name="machines">The machines kept on this PC, with the one shown last.</param>
    /// <param name="open">A machine file to show, as the file association gives one; or null.</param>
    /// <param name="named">
    ///  A launch configuration to show as a new quick start, as <c>--machine</c> gives one; or null.
    /// </param>
    /// <remarks>
    ///  <para>
    ///   For a launcher (<see cref="DesktopMachines.ForLauncher"/>) it is a machine kept nowhere, until the game's own is
    ///   shown in its place, so no quick start is made and the machine shown last stays the one shown last.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentException">No machine could be set up, not even a new Apple IIe.</exception>
    /// <exception cref="IOException">Likewise.</exception>
    internal MachineSession(DesktopSettings settings, DesktopMachines machines, string? open = null, JsonObject? named = null)
    {
        _settings = settings;
        _machines = machines;
        Launched = new(Places);
        if (machines.IsForLauncher)
        {
            Host = BuildConfiguration(MachineCatalog.Configuration(MachineCatalog.Machines[0]), saved: null);
            return;
        }

        string? previous = machines.MachineFile;
        List<Func<string>> candidates = [];
        if (open is not null) { candidates.Add(() => OpenedFile(open)); }
        if (named is not null) { candidates.Add(() => NewQuickStart(named)); }

        // A machine another window has stays there: the last one used that is free is shown in its place.
        // It is set aside here, so that what it may keep once that window is closed is still offered.
        if (previous is not null && ElsewhereId(previous) is not null)
        {
            if (open is null && named is null)
            {
                candidates.AddRange(FreeQuickStarts(machines).Select(path => (Func<string>)(() => path)));
            }
        }
        else if (previous is not null)
        {
            candidates.Add(() => File.Exists(previous)
                ? previous
                : throw new FileNotFoundException($"Last opened machine not found: {previous}"));
        }

        candidates.Add(() => NewQuickStart(MachineCatalog.Configuration(MachineCatalog.Machines[0])));
        MachineHost? host = null;
        string shown = "";
        for (int index = 0; host is null; index++)
        {
            try
            {
                shown = candidates[index]();
                host = BuildFile(shown, saved: null);
            }
            catch (Exception exception) when (index < candidates.Count - 1
                && exception is ArgumentException or InvalidDataException or IOException or UnauthorizedAccessException)
            {
                _outputNotes.Add(OperatingSystem.IsMacOS() ? MacApp.WithPrivacyHint(exception) : exception.Message);
            }
        }

        Host = host;
        Shown(shown, previous);
    }

    // The recent quick starts that no window has, the last used first.
    private static List<string> FreeQuickStarts(DesktopMachines machines)
    {
        try
        {
            return [.. (machines.Library.List([])["recent"] as JsonArray ?? [])
                .OfType<JsonObject>()
                .Select(entry => entry["path"]?.GetValue<string>())
                .OfType<string>()
                .Where(path => IdOf(path) is not null && ElsewhereId(path) is null)];
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            // As when a data folder's drive goes offline: a new quick start is made instead.
            return [];
        }
    }

    /// <summary>
    ///  Gets the id of a machine that another window or VS Code has.
    /// </summary>
    /// <param name="machineFile">Its machine file, not the one this window shows.</param>
    /// <returns>Its id, or null when it is free or its file cannot be read.</returns>
    internal static string? ElsewhereId(string machineFile)
    {
        try
        {
            return IdOf(machineFile) is { } id && RecoveryJournal.InUse(id) ? id : null;
        }
        catch (UnauthorizedAccessException)
        {
            // Nothing says that it is open, so opening it says what is wrong.
            return null;
        }
    }

    /// <summary>
    ///  Gets which machine files have a journal that may keep disks or tapes, or is in use.
    /// </summary>
    /// <param name="machineFiles">The machine files.</param>
    /// <returns>Those files.</returns>
    internal static HashSet<string> Keeping(IEnumerable<string> machineFiles) =>
        [with(DesktopMachines.PathComparer), .. machineFiles.Where(file => IdOf(file) is { } id && RecoveryJournal.Keeps(id))];

    /// <summary>
    ///  Gets which machines of a list other windows or VS Code have.
    /// </summary>
    /// <param name="list">The list, as <see cref="ListMachines"/> gives it.</param>
    /// <returns>Their ids, without this window's own machine.</returns>
    internal HashSet<string> ElsewhereIn(JsonObject list)
    {
        IEnumerable<JsonObject> entries = (list["dataFolders"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .SelectMany(folder => folder["machines"] as JsonArray ?? [])
            .Concat(list["recent"] as JsonArray ?? [])
            .Concat(list["opened"] as JsonArray ?? [])
            .Concat(list["launched"] as JsonArray ?? [])
            .OfType<JsonObject>();

        string? own = Id;
        HashSet<string> elsewhere = [];
        foreach (string id in entries.Select(entry => RecoveryJournal.Text(entry, "id")).OfType<string>().Distinct())
        {
            try
            {
                if (id != own && RecoveryJournal.IsId(id) && RecoveryJournal.InUse(id)) { elsewhere.Add(id); }
            }
            catch (UnauthorizedAccessException)
            {
                // Not known to be open.
            }
        }

        return elsewhere;
    }

    /// <summary>
    ///  Gets the id that another copy of the app calls this window by, or null while it does not have the machine.
    /// </summary>
    internal string? ListensAs => Host.HasJournal ? Id : null;

    // A failure a machine's setup or move gives, as opposed to a bug.
    private static bool Expected(Exception exception) =>
        exception is ArgumentException or InvalidDataException or InvalidOperationException or IOException or UnauthorizedAccessException;

    // Writes desktop.json, keeping the machines another instance of the app shows or set aside since this one read it, while
    // their journals keep anything or are in use; says when it cannot be written.
    private void SaveMachines()
    {
        if (_machines is null) { return; }
        DesktopMachines current = DesktopMachines.Load(Places);
        string[] shownThere = !_machines.IsForLauncher && current.MachineFile is { } there ? [there] : [];
        foreach (string aside in current.SetAside.Concat(shownThere))
        {
            if (!_machines.SetAside.Contains(aside, DesktopMachines.PathComparer)
                && !DesktopMachines.PathComparer.Equals(aside, _machines.MachineFile)
                && File.Exists(aside)
                && IdOf(aside) is { } id
                && id != _recoveryId
                && RecoveryJournal.Keeps(id))
            {
                _machines.SetAside.Add(aside);
            }
        }

        if (!_machines.Save(current))
        {
            _outputNotes.Add($"Could not save session state in {Places.LocalData}.");
        }
    }

    // A file the app is given to open, which the file association gives for any .retrocore file, a library's
    // library.retrocore among them.
    private static string OpenedFile(string open)
    {
        string extension = Hosting.MachineFile.Extension;
        if (!open.EndsWith(extension, StringComparison.OrdinalIgnoreCase))
        {
            throw new ArgumentException($"{Path.GetFileName(open)} is not a machine file ({extension}).");
        }

        return Path.GetFullPath(open);
    }

    /// <summary>
    ///  Gets the machine's last session, when it did not end cleanly, as the app found it starting:
    ///  <see cref="RecoveryJournal.Unclean"/>'s <c>{ id, name, machineFile, started, kept, disks, tapes, revision }</c>.
    ///  Null once the person decided (<see cref="ResolveCrash"/>) or the machine started, taking the journal for its own session.
    /// </summary>
    internal JsonObject? Crashed { get; private set; }

    /// <summary>
    ///  Gets the machine file shown, or null for a configuration kept nowhere.
    /// </summary>
    internal string? MachineFile => _start?.Path;

    /// <summary>
    ///  Gets whether the app keeps its machines in machine files, as it does but for a smoke run or a tour.
    /// </summary>
    internal bool KeepsMachines => _machines is not null;

    /// <summary>
    ///  Gets what the journals of the machines set aside keep, as the app offers them as it starts: for each,
    ///  <see cref="RecoveryJournal.Unclean"/>'s <c>{ id, name, machineFile, started, kept, disks, tapes, revision }</c>
    ///  for its journal, cleanly ended or not. A journal another process has, or that cannot be read now, is offered
    ///  when it can.
    /// </summary>
    internal IReadOnlyList<JsonObject> SetAside =>
        [.. (_machines?.SetAside ?? []).Select(IdOf).OfType<string>().SelectMany(id => RecoveryJournal.Unclean(Named(id)).OfType<JsonObject>())];

    // A journal named by its id, as the journal's own requests take it.
    private static JsonObject Named(string id) => new() { ["id"] = id };

    /// <summary>
    ///  Puts a machine set aside back in place of the one shown, off, with the disks and tapes its journal keeps in its
    ///  drives, still changed; the one shown is set aside in turn, with its own journal, while that keeps anything.
    /// </summary>
    /// <param name="id">The set-aside machine's recovery id, as <see cref="SetAside"/> gives it.</param>
    /// <remarks>
    ///  <para>
    ///   As Stop does, the machine shown keeps its changed disks and tapes in its journal as it goes; those the journal
    ///   cannot keep were asked about first. A machine set aside whose last run did not end cleanly is offered as one
    ///   found starting is (<see cref="Crashed"/>).
    ///  </para>
    /// </remarks>
    /// <exception cref="InvalidOperationException">
    ///  No machine set aside has the id, or the app keeps no machine.
    /// </exception>
    /// <exception cref="ArgumentException">Its machine file cannot be opened.</exception>
    internal void ShowSetAside(string id)
    {
        if (_machines is null)
        {
            throw new InvalidOperationException("This machine is not kept, so none is set aside.");
        }

        string file = _machines.SetAside.Find(path => IdOf(path) == id)
            ?? throw new InvalidOperationException("That machine is no longer set aside.");

        Show(file);
    }

    /// <summary>
    ///  Shows a machine file in place of the machine shown, off, with the disks and tapes its journal keeps in its
    ///  drives, still changed; the one shown keeps its own in its journal, and is set aside while that keeps anything.
    /// </summary>
    /// <param name="machineFile">The machine file.</param>
    /// <remarks>
    ///  <para>
    ///   As Stop does, the machine shown keeps its changed disks and tapes in its journal as it goes; those the journal
    ///   cannot keep were asked about first. A machine whose last run did not end cleanly is offered as one found
    ///   starting is (<see cref="Crashed"/>).
    ///  </para>
    /// </remarks>
    /// <exception cref="InvalidOperationException">The app keeps no machine.</exception>
    /// <exception cref="ArgumentException">The file cannot be opened; the machine shown stays.</exception>
    internal void Show(string machineFile)
    {
        if (_machines is null)
        {
            throw new InvalidOperationException("This machine is kept nowhere, so no machine file can be shown in its place.");
        }

        string file = Path.GetFullPath(machineFile);
        string? shown = MachineFile;
        if (shown is not null && DesktopMachines.PathComparer.Equals(shown, file)) { return; }

        // The machine left is kept in its file as it is now, held still, as Stop keeps it.
        bool isPlaceKept = false;
        if (Host.Running)
        {
            Host.Pause();
            Host.SaveRecordings();
            isPlaceKept = KeepPlace();
        }

        Keep();
        string? states = shown is null ? null : StatesFolder;
        string? id = Id;
        try
        {
            _isOutputKept = isPlaceKept;
            Replace(file, configuration: null, saved: null, another: true);
        }
        catch
        {
            // The machine shown runs on, past its place.
            _isOutputKept = false;
            DropPlace();
            throw;
        }

        EmptyDeleted(states, id);
        Shown(file, shown);
    }

    /// <summary>
    ///  Lets go of the disks and tapes a machine set aside keeps: its journal is emptied and the machine is no longer
    ///  set aside.
    /// </summary>
    /// <param name="id">The set-aside machine's recovery id.</param>
    /// <param name="revision">
    ///  The journal's revision the person was asked about, as <see cref="SetAside"/> gave it: a journal that changed
    ///  since lets nothing go.
    /// </param>
    /// <returns>False when nothing was let go, as the journal changed since the person was asked.</returns>
    /// <exception cref="InvalidOperationException">
    ///  No machine set aside has the id, or a running session has its journal.
    /// </exception>
    /// <exception cref="IOException">The journal cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal bool DiscardSetAside(string id, string? revision)
    {
        string file = _machines?.SetAside.Find(path => IdOf(path) == id)
            ?? throw new InvalidOperationException("That machine is no longer set aside.");

        if (revision is null) { return false; }
        JsonObject answer = RecoveryJournal.Resolve(new JsonObject
        {
            ["id"] = id,
            ["action"] = "discard",
            ["revision"] = revision,
        });

        if (answer["outcome"] is not null) { return false; }
        _machines.SetAside.Remove(file);
        SaveMachines();
        OnChanged();
        return true;
    }

    /// <summary>
    ///  Lists the machines, as the Machines view shows them (<see cref="MachineLibrary.List"/>): each data folder's, and
    ///  the recent quick starts, newest first, with their stars.
    /// </summary>
    /// <returns>The list, or an empty one when the app keeps no machines.</returns>
    internal JsonObject ListMachines() => _machines?.Library.List([]) ?? [];

    /// <summary>
    ///  Gets the disk images the image explorer opened last, the latest first.
    /// </summary>
    internal IReadOnlyList<string> RecentImages => _machines?.RecentImages ?? [];

    /// <summary>
    ///  Keeps an image as the one the image explorer opened last.
    /// </summary>
    /// <param name="path">Its full path.</param>
    internal void AddRecentImage(string path)
    {
        _machines?.AddRecentImage(path);
        SaveMachines();
    }

    /// <summary>
    ///  Keeps what the machine's drives hold, so what is ejected can go in again.
    /// </summary>
    /// <param name="devices">The machine's devices now.</param>
    internal void RememberMedia(IReadOnlyList<DeviceState> devices)
    {
        bool news = false;
        foreach (DeviceState device in devices)
        {
            if (device.Media is { } media && device.Can(MediaOperations.Insert)) { Remember(device.Id, media.Label); }
        }

        // A cartridge the configuration gives is in no drive.
        if (Configuration["cartridge"] is JsonValue value
            && value.TryGetValue(out string? cartridge)
            && !devices.Any(device => device.Id == "cartridge" && device.Can(MediaOperations.Insert)))
        {
            Remember("cartridge", cartridge);
        }

        if (news) { SaveMachines(); }

        void Remember(string device, string path)
        {
            if (Path.IsPathFullyQualified(path)) { news |= DrivesHeld.Remember(MediaKey, device, path); }
        }
    }

    /// <summary>
    ///  Gets the file one of the machine's drives held last.
    /// </summary>
    /// <param name="device">The drive's id, or <c>cartridge</c> for a cartridge the configuration gives.</param>
    /// <returns>Its full path, or null when none is known.</returns>
    internal string? LastIn(string device) => DrivesHeld.Find(MediaKey, device);

    /// <summary>
    ///  Gets the files the machine's drives held last, the latest first.
    /// </summary>
    internal IReadOnlyList<string> OwnMedia => DrivesHeld.Paths(MediaKey);

    /// <summary>
    ///  Gets the files any machine's drives held last, and then the images opened lately, each the latest first.
    /// </summary>
    internal IReadOnlyList<string> RecentMedia => [.. DrivesHeld.Paths(), .. RecentImages];

    private LastMedia DrivesHeld => _machines?.LastMedia ?? _unkeptMedia;

    /// <summary>
    ///  Gets what the machine is known by, whether it runs or not.
    /// </summary>
    internal string MediaKey => Id ?? Host.KeyMapName;

    /// <summary>
    ///  Gets the machine files set aside, which keep changes in their journals.
    /// </summary>
    internal IReadOnlyList<string> SetAsideFiles => [.. (_machines?.SetAside ?? []).Select(Path.GetFullPath)];

    /// <summary>
    ///  Gets whether a machine file is a recent quick start, in local data, which <see cref="SaveAsMachine"/> keeps.
    /// </summary>
    /// <param name="path">The machine file.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsQuickStart(string path) => _machines is not null
        && DesktopMachines.PathComparer.Equals(
            Path.GetDirectoryName(Path.GetDirectoryName(Path.GetFullPath(path))) ?? "",
            Path.GetFullPath(_machines.Library.RecentFolder));

    /// <summary>
    ///  Gets the shown machine's id, its recovery id, or null for a configuration kept nowhere.
    /// </summary>
    internal string? Id => _start is null ? null : _recoveryId;

    /// <summary>
    ///  Stars a machine, or takes its star away, by its id, in the roaming settings, as the extension's Machines view
    ///  does.
    /// </summary>
    /// <param name="id">The machine's id.</param>
    /// <param name="starred">Whether it is starred.</param>
    /// <exception cref="InvalidOperationException">The app keeps no machines.</exception>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    /// <exception cref="InvalidDataException">The settings file is not JSON, so it is left alone.</exception>
    /// <exception cref="IOException">The settings file cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal void Star(string id, bool starred) =>
        (_machines ?? throw new InvalidOperationException("No machines are kept.")).Library.Star(new JsonObject
        {
            ["id"] = id, ["starred"] = starred
        });

    /// <summary>
    ///  Saves a recent quick start as a machine, as Save as Machine... does: moves its folder, with all it holds, into
    ///  a data folder's <c>Machines</c>, named for it, keeping its id and so its journal. The machine shown,
    ///  off, lets go of its journal while it moves and is set up again from where it is now.
    /// </summary>
    /// <param name="path">The quick start's machine file.</param>
    /// <param name="name">Its name.</param>
    /// <param name="folder">The data folder it goes in, or null for the default one.</param>
    /// <returns>Its machine file where it is now.</returns>
    /// <exception cref="InvalidOperationException">
    ///  The app keeps no machines, or the machine is the one shown and it runs.
    /// </exception>
    /// <exception cref="ArgumentException">It is not a recent quick start, or the name is empty.</exception>
    /// <exception cref="IOException">
    ///  It cannot be moved, one of its disks has changes to save, another process runs it, or, moved or not, it cannot be
    ///  set up again.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be moved.</exception>
    /// <exception cref="InvalidDataException">It cannot be set up again, as its file cannot be read.</exception>
    internal string SaveAsMachine(string path, string name, string? folder = null)
    {
        JsonObject args = new()
        {
            ["path"] = Path.GetFullPath(path), ["name"] = name
        };

        if (folder is not null) { args["folder"] = Path.Join(folder, "Machines"); }

        // A quick start's folder always moves.
        RefuseUnsaved(path);
        return Relocate(path, name, "save", library => library.Keep(args));
    }

    /// <summary>
    ///  Renames a saved machine, and its folder with it, as <see cref="SaveAsMachine"/> moves one.
    /// </summary>
    /// <param name="path">Its machine file.</param>
    /// <param name="name">Its new name.</param>
    /// <returns>Its machine file where it is now.</returns>
    internal string RenameMachine(string path, string name)
    {
        JsonObject args = new()
        {
            ["path"] = Path.GetFullPath(path), ["name"] = name
        };

        return Relocate(path, name, "rename", library => library.Update(args));
    }

    /// <summary>
    ///  Moves a saved machine, with its folder, to another data folder, as <see cref="SaveAsMachine"/> moves one.
    /// </summary>
    /// <param name="path">Its machine file.</param>
    /// <param name="name">Its name, for what is said when it can't be.</param>
    /// <param name="folder">The data folder.</param>
    /// <returns>Its machine file where it is now.</returns>
    internal string MoveMachine(string path, string name, string folder)
    {
        JsonObject args = new()
        {
            ["path"] = Path.GetFullPath(path), ["folder"] = Path.Join(folder, "Machines")
        };

        return Relocate(path, name, "move", library => library.MoveTo(args));
    }

    /// <summary>
    ///  Puts a saved machine that is not the one shown in the trash, with its folder.
    /// </summary>
    /// <param name="path">Its machine file.</param>
    /// <exception cref="IOException">
    ///  It cannot be put there, it runs, or one of its disks has changes to save.
    /// </exception>
    internal void DeleteMachine(string path)
    {
        DesktopMachines machines = _machines ?? throw new InvalidOperationException("No machines are kept.");
        if (MachineLibrary.HasOwnFolder(path)) { RefuseUnsaved(path); }
        machines.Library.Remove(path, Trash.Put);
        if (machines.SetAside.RemoveAll(aside => DesktopMachines.PathComparer.Equals(aside, Path.GetFullPath(path))) != 0)
        {
            SaveMachines();
        }

        OnChanged();
    }

    /// <summary>
    ///  Refuses while an image in a machine's folder has changes in the image explorer that are not saved. The explorer
    ///  keeps them by the image's path, so they could not be saved once the folder is elsewhere.
    /// </summary>
    /// <param name="path">The machine file, in a folder that has only this machine.</param>
    /// <exception cref="IOException">An image has changes to save.</exception>
    internal static void RefuseUnsaved(string path)
    {
        string folder = Path.GetDirectoryName(Path.GetFullPath(path)) ?? "";
        if (ImageEdits.Unsaved.FirstOrDefault(edit => MediaLibrary.Inside(folder, edit.Path) is not null) is { } changed)
        {
            throw new IOException($"{changed.Name} has changes in the image explorer. Save or undo them first.");
        }
    }

    // Has a machine's file go elsewhere. The one shown, off, lets go of its journal meanwhile and is set up again from
    // where it is then.
    private string Relocate(string path, string name, string verb, Func<MachineLibrary, JsonObject> relocate)
    {
        DesktopMachines machines = _machines ?? throw new InvalidOperationException("No machines are kept.");
        string file = Path.GetFullPath(path);
        if (MachineLibrary.HasOwnFolder(file)) { RefuseUnsaved(file); }
        string Move()
        {
            string kept = relocate(machines.Library)["path"]?.GetValue<string>() ?? throw new IOException($"Could not {verb} {name}.");
            kept = Path.GetFullPath(kept);
            machines.NoteMoved(file, kept);
            if (Path.GetDirectoryName(file) is { } from
                && Path.GetDirectoryName(kept) is { } to
                && !string.Equals(from, to, StringComparison.Ordinal))
            {
                machines.MoveImages(from, to);
            }

            return kept;
        }

        string moved;
        if (MachineFile is { } shown && DesktopMachines.PathComparer.Equals(shown, file))
        {
            if (Host.Running)
            {
                throw new InvalidOperationException($"Stop {Name} first.");
            }

            // Its journal moves with it, so this host must have it to let it go; another process that has it runs it.
            if (!Host.HasJournal)
            {
                throw new IOException($"Could not {verb} {Name}: another process is using its recovery journal.");
            }

            JsonObject saved = Host.Capture();
            string? kept = null;
            try
            {
                Replace(file, Configuration, saved, between: () =>
                {
                    kept = Move();

                    // Its own disks are where its folder is now.
                    RecoveryJournal.MovePaths(saved, Path.GetDirectoryName(file) ?? "", Path.GetDirectoryName(kept) ?? "");
                    return kept;
                });
            }
            catch (Exception exception) when (Expected(exception))
            {
                // Not moved: the machine is set up again where it is, with its journal, so the note that it was let go is
                // untrue; when that fails too, as when a move that could not be put back left the folder elsewhere, both
                // are said, the first saying where the folder is.
                if (kept is null)
                {
                    try
                    {
                        Replace(file, Configuration, saved);
                        if (Host.HasJournal) { _outputNotes.RemoveAll(note => note == LetGo); }
                    }
                    catch (Exception again) when (Expected(again))
                    {
                        throw new IOException($"{exception.Message} Could not restore the previous machine state: {again.Message}", exception);
                    }

                    throw;
                }

                // Moved, but not set up: set up again in its new folder, which, holding its journal again, makes the note
                // that it was let go untrue. When that fails too, the app shows it from its new folder the next time it
                // starts, and says to start it again: until then the machine shown still names the file it moved from.
                try
                {
                    Replace(kept, Configuration, saved);
                    if (Host.HasJournal) { _outputNotes.RemoveAll(note => note == LetGo); }
                }
                catch (Exception again)
                {
                    // Recorded as shown from its new folder, whatever failed; an unexpected failure is thrown as it is.
                    Shown(kept, before: null);
                    if (!Expected(again)) { throw; }
                    throw new IOException(
                        $"Moved {name} to {Path.GetDirectoryName(kept)}, but could not reopen it: {again.Message} "
                            + "Restart Retrocore Desktop to open it.",
                        again);
                }
            }
            catch when (kept is not null)
            {
                // An unexpected failure after the move: the app still shows the machine from its new folder next time.
                Shown(kept, before: null);
                throw;
            }

            moved = kept ?? throw new IOException($"Could not {verb} {name}.");
            Shown(moved, before: null);
        }
        else
        {
            moved = Move();
            int index = machines.SetAside.FindIndex(aside => DesktopMachines.PathComparer.Equals(aside, file));
            if (index >= 0)
            {
                machines.SetAside[index] = moved;
            }
            else if (IdOf(moved) is { } movedId && RecoveryJournal.Keeps(movedId))
            {
                // Another window showed it or set it aside since, which the file says by its old path.
                machines.SetAside.Add(moved);
            }

            SaveMachines();
        }

        OnChanged();
        return moved;
    }

    /// <summary>
    ///  Gets the image files the machine uses that are outside its own folder: in its drives, and those it starts with.
    ///  None while it runs, or when its file is not written.
    /// </summary>
    /// <returns>Their full paths.</returns>
    internal IReadOnlyList<string> OutsideMedia()
    {
        if (Host.Running || _start is not { Writes: true } start || Path.GetDirectoryName(start.Path) is not { } folder)
        {
            return [];
        }

        List<string> files = [.. Host.DeviceStates().Select(device => device.Media?.Label).OfType<string>()];
        LaunchMedia.ChangePaths((JsonObject)Configuration.DeepClone(), Add);
        return
        [
            .. files.Where(path => Path.IsPathFullyQualified(path) && File.Exists(path) && MediaLibrary.Inside(folder, path) is null)
                .Select(Path.GetFullPath)
                .Distinct(DesktopMachines.PathComparer)
        ];

        string? Add(string path)
        {
            files.Add(ArchivedImages.InDrive(path));
            return null;
        }
    }

    /// <summary>
    ///  Copies the images the machine uses into its own folder and uses the copies from then on, so the folder holds
    ///  all of the machine and can be moved or copied. The images themselves are left as they are: a disk with changes
    ///  that are not saved is saved to its copy.
    /// </summary>
    /// <returns>The images left where they are, as their changes could not be saved whole to a copy.</returns>
    /// <exception cref="InvalidOperationException">
    ///  The machine runs or keeps no file it writes, or another process has its recovery journal; or its file cannot be
    ///  written.
    /// </exception>
    /// <exception cref="IOException">
    ///  An image cannot be copied. The machine uses its images where they were, but for a changed disk already saved to
    ///  its copy.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal IReadOnlyList<string> BringMedia()
    {
        if (Host.Running) { throw new InvalidOperationException($"Stop {Name} before checking out its disks."); }
        if (_start is not { Writes: true } start || Path.GetDirectoryName(start.Path) is not { } folder)
        {
            throw new InvalidOperationException($"{Name} has no machine file to keep copies with.");
        }

        if (start.Home is null)
        {
            throw new InvalidOperationException($"{Name} is in an archive or a read-only library, into which machines write nothing. Save it somewhere else first.");
        }

        if (!Host.HasJournal)
        {
            throw new InvalidOperationException($"Another Retrocore session is using {Name}.");
        }

        List<string> left = [];
        Dictionary<string, string> copies = [with(DesktopMachines.PathComparer)];
        Dictionary<string, ImageCopy> plain = [with(DesktopMachines.PathComparer)];

        // The changed disks go last, as a save cannot be taken back when another image then fails.
        foreach (string path in OutsideMedia().OrderBy(path => Holding(path).Any(HasChanges)))
        {
            DeviceState[] drives = Holding(path);
            DeviceState? drive = drives.FirstOrDefault();
            bool changed = drives.Any(HasChanges);

            // One copy cannot hold what two drives have made of the same image, and a drive reads some formats that it
            // does not write.
            if (changed && (drives.Length > 1 || drive?.Info.SaveFormats.Contains(PackedImage.KindOf(path).TrimStart('.'), StringComparer.OrdinalIgnoreCase) != true))
            {
                left.Add(path);
                continue;
            }

            try
            {
                string own = Path.Join(folder, OwnMediaFolder(drive, path));
                Directory.CreateDirectory(own);
                string copy;
                if (changed && drive is not null)
                {
                    copy = MachineHome.FreePath(own, Path.GetFileName(path));
                    JsonObject save = new() { ["path"] = copy };
                    if (drive.Generation is { } generation) { save["generation"] = generation; }
                    if (Host.DeviceAction(drive.Id, "save", save)?["outcome"]?.GetValue<string>() != "saved")
                    {
                        left.Add(path);
                        continue;
                    }
                }
                else
                {
                    plain[path] = ImageCopy.To(own, path);
                    copy = plain[path].Path;
                }

                copies[path] = copy;
            }
            catch (Exception exception) when (Expected(exception))
            {
                // The copies made are not used, so they go; a disk saved to its copy is in the drive from there now.
                foreach ((string original, ImageCopy unused) in plain)
                {
                    copies.Remove(original);
                    unused.Delete();
                }

                if (copies.Count != 0)
                {
                    Keep();
                    Refer(start, copies);
                }

                throw;
            }
        }

        if (copies.Count == 0) { return left; }
        Keep();
        Refer(start, copies);

        // Set up again from its file, which has the copies in its drives now.
        Replace(start.Path, configuration: null, saved: null);
        return left;

        DeviceState[] Holding(string path) => [.. Host.DeviceStates().Where(device => SameFile(device.Media?.Label, path))];
        static bool HasChanges(DeviceState device) => device is { Kind: not DeviceKind.Cartridge, Media.Changed: true };
    }

    /// <summary>
    ///  Gets whether the machine has a folder of its own that copies can be checked out to.
    /// </summary>
    internal bool CanCheckOut => _start is { Writes: true, Home: not null } && Host.HasJournal;

    /// <summary>
    ///  Copies images into the machine's folder, whether it runs or not, without inserting them. The machine keeps which
    ///  are of an archive's images, so that one of those inserted later is its copy.
    /// </summary>
    /// <param name="files">The images.</param>
    /// <param name="drive">The drive they are for, or null for the first that takes each.</param>
    /// <returns>
    ///  The copy of each, which is the one the machine has already of an archive's image it saved before.
    /// </returns>
    /// <exception cref="InvalidOperationException">The machine has no folder for them.</exception>
    /// <exception cref="IOException">An image cannot be copied.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal IReadOnlyList<string> CheckOut(IReadOnlyList<string> files, DeviceState? drive = null)
    {
        if (!CanCheckOut || _start?.Home is not { } home)
        {
            throw new InvalidOperationException($"{Name} has no folder to check images out to.");
        }

        List<string> copies = [];
        try
        {
            foreach (string file in files)
            {
                if (home.CopyOf(file) is { } own)
                {
                    copies.Add(own);
                    continue;
                }

                string copy = ImageCopy.To(Path.Join(home.Folder, OwnMediaFolder(drive ?? DriveFor(file), file)), file).Path;
                copies.Add(copy);
                if (ImageHashes.Of(file) is { } sha256) { home.Add(copy, file, sha256); }
            }
        }
        finally
        {
            if (copies.Count != 0) { Keep(); }
        }

        return copies;

        // The kind of drive that takes the image, whose folder it goes in.
        DeviceState? DriveFor(string file) => Host.DeviceStates().FirstOrDefault(device =>
            device.Info.Formats.Contains(PackedImage.KindOf(file).TrimStart('.'), StringComparer.OrdinalIgnoreCase));
    }

    // Whether a drive's label, or a file's path with its variables put in, is a full path to a file.
    private static bool SameFile(string? given, string path) => given is not null
        && Path.IsPathFullyQualified(given)
        && DesktopMachines.PathComparer.Equals(Path.GetFullPath(given), path);

    // Writes where a machine's images are now into its file, wherever it names them: in its drives, its run and its
    // settings.
    private void Refer(MachineFileStart start, Dictionary<string, string> moved)
    {
        MediaReferences references = start.References;
        PlaceFolders folders = Places.Folders;
        JsonObject? state = null;
        ChangeFile(start.Path, file =>
        {
            foreach ((string _, JsonNode? node) in file.State?["media"] as JsonObject ?? [])
            {
                if (node is not JsonObject entry
                    || references.Resolve((JsonObject)Hosting.MachineFile.WithVariables(entry, folders, start.WorkspaceFolder), search: false).Path is not { } path
                    || Now(path) is not { } now)
                {
                    continue;
                }

                foreach (string key in (string[])["path", "library", "sha256"]) { entry.Remove(key); }
                foreach ((string key, JsonNode? value) in references.Refer(now)) { entry[key] = value?.DeepClone(); }
            }

            if (file.Run is { } run)
            {
                file.Run = run with
                {
                    Path = Named(run.Path) ?? run.Path,
                    BasicDisk = Named(run.BasicDisk) ?? run.BasicDisk,
                    BasicTape = Named(run.BasicTape) ?? run.BasicTape,
                    BasicModule = Named(run.BasicModule) ?? run.BasicModule,
                    BasicImage = Named(run.BasicImage) ?? run.BasicImage,
                };
            }

            if (file.Options is { } options) { LaunchMedia.ChangePaths(options, Named); }

            // Each copy of an archive's image is known as one, so the image put in again is the copy.
            foreach ((string original, string copy) in moved)
            {
                if (ImageHashes.Of(original) is { } sha256) { start.Home?.Add(copy, original, sha256); }
            }

            if (start.Home?.Copies is { } known) { (file.State ??= [])[MachineHome.Key] = known; }
            state = (JsonObject?)file.State?.DeepClone();
        });

        start.Expect(state);

        string? Now(string path) => Path.IsPathFullyQualified(path) ? moved.GetValueOrDefault(Path.GetFullPath(ArchivedImages.InDrive(path))) : null;

        // A run and a setting name a file by its path alone: relative in the machine's folder, else in full.
        string? Named(string? given)
        {
            if (string.IsNullOrEmpty(given)) { return null; }
            string path = Hosting.MachineFile.WithVariables(JsonValue.Create(given), folders, start.WorkspaceFolder).GetValue<string>();
            if (MediaReferences.IsRelative(path))
            {
                path = Path.Join(references.MachineFolder, MediaReferences.Separated(path));
            }

            return Now(path) is { } now ? MediaLibrary.Inside(references.MachineFolder, now) ?? now : null;
        }
    }

    // The folder in a machine's own that an image goes in, by what holds it.
    private string OwnMediaFolder(DeviceState? drive, string path) => drive?.Kind switch
    {
        DeviceKind.TapeDrive => "Tapes",
        DeviceKind.Cartridge => "Cartridges",
        null when IsCartridge("cartridge", path) || IsCartridge("cartridge2", path) => "Cartridges",
        _ => "Disks",
    };

    // Whether an option of the configuration names a file.
    private bool IsCartridge(string option, string path) => Configuration[option] is JsonValue cartridge
        && cartridge.TryGetValue(out string? given)
        && DesktopMachines.PathComparer.Equals(given, path);

    // What the machine file had in drives that was not there as it was set up, until its drive has had another disk.
    private List<MissingMedium> _missing = [];

    /// <summary>
    ///  Gets the images the machine's file has in drives that are not where it says, until something is put in the drive.
    /// </summary>
    /// <param name="devices">The drives as they are now, when the caller has them.</param>
    /// <returns>The images.</returns>
    internal IReadOnlyList<MissingMedium> Missing(IReadOnlyList<DeviceState>? devices = null)
    {
        if (_missing.Count == 0) { return []; }
        devices ??= Host.DeviceStates();
        _missing.RemoveAll(medium => devices.Any(device => device.Id == medium.Device && device.Media is not null));
        return [.. _missing.Where(medium => devices.Any(device => device.Id == medium.Device))];
    }

    /// <summary>
    ///  Puts a missing image back in its drive from where it is now, and any others missing from the same folder that are
    ///  beside it.
    /// </summary>
    /// <param name="medium">The missing image.</param>
    /// <param name="path">Where it is.</param>
    /// <returns>The images put back.</returns>
    /// <exception cref="ArgumentException">The drive does not take the image.</exception>
    /// <exception cref="InvalidOperationException">
    ///  Another disk is in the drive by now, or the machine file cannot be written.
    /// </exception>
    /// <exception cref="IOException">The image cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <exception cref="InvalidDataException">The file is not such an image.</exception>
    internal IReadOnlyList<MissingMedium> Locate(MissingMedium medium, string path)
    {
        if (!Missing().Contains(medium))
        {
            throw new InvalidOperationException($"{medium.Name} is not missing {Path.GetFileName(medium.Path)} now, so nothing was put in it.");
        }

        string full = Path.GetFullPath(path);
        List<(MissingMedium Medium, string Path)> found = [];
        Host.DeviceAction(medium.Device, "insert", new JsonObject { ["path"] = full });
        found.Add((medium, full));
        foreach (MissingMedium other in Missing().Where(other => other != medium
            && DesktopMachines.PathComparer.Equals(Path.GetDirectoryName(other.Path), Path.GetDirectoryName(medium.Path))))
        {
            string beside = DesktopMachines.PathComparer.Equals(other.Path, medium.Path)
                ? full
                : Path.Join(Path.GetDirectoryName(full), Path.GetFileName(other.Path));

            if (!File.Exists(beside)) { continue; }
            try
            {
                Host.DeviceAction(other.Device, "insert", new JsonObject { ["path"] = beside });
                found.Add((other, beside));
            }
            catch (Exception exception) when (Expected(exception) || exception is NotSupportedException)
            {
                // Another image of the same name; its own Locate says what is wrong with it.
            }
        }

        _missing.RemoveAll(each => found.Any(put => put.Medium == each));
        Keep();
        Problems = [.. Problems.Where(problem => !found.Any(each => problem.Contains(each.Medium.Path, LaunchMedia.PathComparison)))];
        if (_start is { Writes: true } start)
        {
            Dictionary<string, string> moved = [with(DesktopMachines.PathComparer)];
            foreach ((MissingMedium each, string now) in found) { moved[Path.GetFullPath(each.Path)] = now; }
            Refer(start, moved);
        }

        NoteDisk();
        OnChanged();
        return [.. found.Select(each => each.Medium)];
    }

    // The images a machine file has in drives that are not there, by the drives the machine has.
    private List<MissingMedium> MissingFrom(MachineFileStart start, MachineHost host)
    {
        List<MissingMedium> missing = [];
        IReadOnlyList<DeviceState> devices = host.DeviceStates();
        foreach ((string drive, JsonNode? node) in start.File.State?["media"] as JsonObject ?? [])
        {
            if (node is not JsonObject entry
                || entry["path"] is not JsonValue value
                || !value.TryGetValue(out string? named)
                || devices.FirstOrDefault(device => device.Id == drive) is not { Media: null } device
                || !device.Can(MediaOperations.Insert))
            {
                continue;
            }

            JsonObject placed = (JsonObject)Hosting.MachineFile.WithVariables(entry, Places.Folders, start.WorkspaceFolder);
            string path = start.References.Resolve(placed, search: false).Path ?? named;
            if (!File.Exists(path) && !Directory.Exists(path)) { missing.Add(new(drive, device.Info.Name, path)); }
        }

        return missing;
    }

    /// <summary>
    ///  Gets whether the machine keeps its changed disks and tapes past stopping and closing, in its recovery journal.
    /// </summary>
    internal bool KeepsChanges => Host.KeepsChanges;

    /// <summary>
    ///  Raised when the machine starts, stops, is switched for another, or its hardware or media change.
    /// </summary>
    internal event EventHandler? Changed;

    /// <summary>
    ///  Raised when another machine takes the place of the one shown, before <see cref="Changed"/>.
    /// </summary>
    internal event EventHandler? Switched;

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal MachineHost Host { get; private set; }

    /// <summary>
    ///  Gets the machine's launch configuration.
    /// </summary>
    internal JsonObject Configuration => Host.Configuration;

    /// <summary>
    ///  Gets the configuration's name, such as <c>Apple IIe (enhanced)</c>.
    /// </summary>
    internal string Name => NameOf(Configuration) ?? Host.Name;

    /// <summary>
    ///  Gets the catalog's machine it is, whose settings it has, or null.
    /// </summary>
    internal CatalogMachine? CatalogMachine => MachineCatalog.Find(Configuration);

    /// <summary>
    ///  Gets whether the machine runs.
    /// </summary>
    internal bool Running => Host.Running;

    /// <summary>
    ///  Gets what of the saved cards and media could not be put back, the last time any were.
    /// </summary>
    internal IReadOnlyList<string> Problems { get; private set; } = [];

    /// <summary>
    ///  Takes what the printers and serial ports of the machines put away since the last call could not send to a
    ///  file: bytes held for none, and files that could not be written.
    /// </summary>
    /// <returns>The notes, each to tell the person once.</returns>
    internal List<string> TakeOutputNotes() => TakeOutputNotes(Host.TakeOutputNotices());

    /// <summary>
    ///  Combines session notes with output notices already taken from the host under a shared snapshot.
    /// </summary>
    /// <param name="hostOutputNotices">Output notices already taken from <see cref="Host"/>.</param>
    /// <returns>The notes, each to tell the person once.</returns>
    internal List<string> TakeOutputNotes(List<string> hostOutputNotices)
    {
        List<string> notes = [.. _outputNotes, .. hostOutputNotices, .. Host.TakeJournalNotes()];
        _outputNotes.Clear();
        return notes;
    }

    /// <summary>
    ///  Closes the journal before the window stops refreshing and takes its final failure notes for display.
    /// </summary>
    /// <param name="preflightAcknowledged">
    ///  Whether the person acknowledged output or recording failures from preflight.
    /// </param>
    /// <returns>The final journal and history failure notes.</returns>
    internal List<string> CloseJournalForExit(bool preflightAcknowledged = false)
    {
        List<string> notes = Host.PrepareClose();

        // The machine's place is to keep what its printers hold.
        List<string> held = KeepsPlace ? notes.FindAll(IsOutputHeld) : [];
        notes.RemoveAll(held.Contains);
        if (notes.Count != 0 && !preflightAcknowledged) { return FinalCloseNotes(notes, historyFailure: null); }
        if (preflightAcknowledged) { notes.Clear(); }

        // Held still, so that its place and its journal have the same disks.
        bool isGoing = Host.Running && !Host.Paused;
        if (Host.Running) { Host.Pause(); }
        bool isPlaceKept = KeepPlace();
        if (!isPlaceKept && held.Count != 0 && !preflightAcknowledged)
        {
            if (isGoing) { Host.Resume(); }
            return FinalCloseNotes(held, historyFailure: null);
        }

        EmptyDeleted(MachineFile is null ? null : StatesFolder, Id);
        string? closeFailure = Host.CloseJournal();
        if (closeFailure is not null) { notes.Add(closeFailure); }
        notes.AddRange(Host.CommitCloseOutput().Where(note => !isPlaceKept || !IsOutputHeld(note)));
        notes.AddRange(TakeOutputNotes());
        return FinalCloseNotes(notes, Host.FinalHistoryFailure);
    }

    /// <summary>
    ///  Combines queued close notes with the immutable final history outcome, replacing stale live-status notes.
    /// </summary>
    /// <param name="notes">Queued close notes.</param>
    /// <param name="historyFailure">The immutable final history failure, or null.</param>
    /// <returns>The deduplicated notes to show.</returns>
    internal static List<string> FinalCloseNotes(IEnumerable<string> notes, string? historyFailure)
    {
        List<string> final = notes.Distinct().ToList();
        final.RemoveAll(IsHistoryStatus);
        if (historyFailure is not null)
        {
            string warning = $"The media history could not be written as the machine stopped: {historyFailure}";
            if (!final.Contains(warning)) { final.Add(warning); }
        }

        return final;
    }

    /// <summary>
    ///  Combines a replaced host's output with its immutable final history outcome.
    /// </summary>
    /// <param name="notes">The replaced host's output notes.</param>
    /// <param name="historyFailure">The immutable final history failure, or null.</param>
    /// <returns>The deduplicated notes to show.</returns>
    internal static List<string> ReplacementNotes(IEnumerable<string> notes, string? historyFailure)
    {
        List<string> final = notes.Distinct().ToList();
        if (historyFailure is null) { return final; }
        final.RemoveAll(IsHistoryStatus);
        string warning = $"The media history could not be written as the machine stopped: {historyFailure}";
        if (!final.Contains(warning)) { final.Add(warning); }
        return final;
    }

    private static bool IsHistoryStatus(string note)
    {
        if (note == "The media history can be written again.") { return true; }
        return note.StartsWith("The media history could not be written: ", StringComparison.Ordinal);
    }

    // The startup script of the machine just started, until the window takes it.
    private StartupRun? _startup;

    /// <summary>
    ///  Takes the startup script of the machine just started.
    /// </summary>
    /// <returns>The script, or null when it has none or it was taken.</returns>
    internal StartupRun? TakeStartup()
    {
        StartupRun? startup = _startup;
        _startup = null;
        return startup;
    }

    /// <summary>
    ///  Starts the machine, if it is off, with its startup script to be run.
    /// </summary>
    /// <exception cref="ArgumentException">Its startup script cannot be understood.</exception>
    /// <remarks>
    ///  <para>
    ///   One with a kept place carries on from there instead, and types nothing.
    ///  </para>
    /// </remarks>
    internal void Start() => Start(state: null);

    private void Start(SavedState? state)
    {
        if (Host.Running) { return; }
        _machines?.ReadRomPlaces();

        // The places its ROMs come from may have changed since it was built, and so may what is in them.
        if (!Host.RomPlaces.SequenceEqual(RomPlaces) || Host.MissingRoms is not null || Host.HasLiveRoms || AreRomSetsChanged)
        {
            LookForRoms();
        }

        bool carriesOn = false;
        if (state is not null)
        {
            Host.LoadState(state);
            carriesOn = true;
        }
        else if (Host.MissingRoms is null && TakePlace() is { } place)
        {
            carriesOn = CarryOn(place);
        }

        StartupScript? script = carriesOn ? null : StartupScript.Read(Configuration);
        Host.Start();
        DropPlace();
        _startup = script is null ? null : new StartupRun(script);

        // The machine's session has the journal now; what the last one kept is its own unsaved state.
        Crashed = null;
        MarkUsed();
        OnChanged();
    }

    /// <summary>
    ///  Stops the machine: what it keeps in a file of its own, such as the Model 100's RAM image, is written, and it is
    ///  built again, off, with the cards and media it had. Its changed disks and tapes are kept in its recovery
    ///  journal, and are in its drives again, still changed; without a journal, they are asked about before.
    /// </summary>
    /// <exception cref="IOException">The file could not be written; the machine runs on.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written; likewise.</exception>
    internal void Stop()
    {
        if (!Host.Running) { return; }

        // Held still, so the last checkpoint keeps the machine as it stopped; it runs on if it cannot stop.
        MachineHost running = Host;
        running.Pause();
        try
        {
            running.SaveRecordings();
            DropPlace();
            Replace(MachineFile, Configuration, running.Capture());
        }
        catch
        {
            // Only a machine still in place runs on: one replaced was disposed, though keeping the settings failed.
            if (ReferenceEquals(Host, running)) { running.Resume(); }
            throw;
        }
    }

    /// <summary>
    ///  Gets whether the recovery journal kept every change of the machine last replaced, as it stopped: false when its
    ///  last commit failed, and it keeps the disks and tapes as of its last checkpoint.
    /// </summary>
    internal bool KeptAll { get; private set; } = true;

    /// <summary>
    ///  Stops the machine and starts it again, with the cards and media it had, as the panel's Restart does.
    /// </summary>
    internal void Restart()
    {
        Stop();
        Start();
    }

    /// <summary>
    ///  Puts another machine in its place, off, as New Machine and Start Machine do: a new recent quick start of the
    ///  configuration, shown as <see cref="Show"/> shows a machine file, so the machine shown keeps its changed disks
    ///  and tapes in its journal and is set aside while that keeps anything. A configuration kept nowhere is put in its
    ///  place instead, its changed disks asked about first.
    /// </summary>
    /// <param name="configuration">The machine's launch configuration.</param>
    /// <param name="title">The library's title it is of, for its file to keep, or null.</param>
    /// <exception cref="ArgumentException">The configuration is not a machine the catalog has.</exception>
    /// <exception cref="IOException">The quick start cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal void Switch(JsonObject configuration, MachineTitle? title = null)
    {
        if (_machines is null)
        {
            if (Host.Running) { Host.SaveRecordings(); }
            Replace(file: null, configuration, saved: null, forget: true, another: true);
            return;
        }

        Show(NewQuickStart(configuration, title));
    }

    /// <summary>
    ///  Decides for the last session that did not end cleanly (<see cref="Crashed"/>): recover keeps its disks and tapes
    ///  in the machine's drives, still changed, and stops offering them; discard lets them go, and the machine is set
    ///  up again with its images as they are.
    /// </summary>
    /// <param name="recover">Whether to recover them; otherwise they are discarded.</param>
    /// <param name="id">
    ///  The recovery id of the journal the person was asked about, as <see cref="Crashed"/> gave it, or null to decide
    ///  for the shown machine's: a machine shown since, as one set aside put back, has another id, and nothing is
    ///  decided for it.
    /// </param>
    /// <returns>
    ///  False when a discard let nothing go, as the kept media changed since the person was asked, as when one was
    ///  saved meanwhile; they stay in the drives, and are offered again the next time the app starts.
    /// </returns>
    /// <exception cref="InvalidOperationException">
    ///  The machine started since, or there is nothing to decide, or the machine shown is not the one asked about, or
    ///  another process has the journal.
    /// </exception>
    /// <exception cref="IOException">The journal cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal bool ResolveCrash(bool recover, string? id = null)
    {
        if (Host.Running)
        {
            throw new InvalidOperationException($"{Name} is already running.");
        }

        if (Crashed is not { } crashed || _recoveryId is null)
        {
            throw new InvalidOperationException($"No crash recovery is pending for {Name}.");
        }

        if (id is not null && id != _recoveryId)
        {
            throw new InvalidOperationException("The active machine changed; nothing was decided.");
        }

        if (!Host.HasJournal)
        {
            throw new InvalidOperationException("Another Retrocore session is using this machine's recovery journal.");
        }

        JsonObject args = new() { ["id"] = _recoveryId, ["action"] = recover ? "recover" : "discard" };
        if (!recover) { args["revision"] = crashed["revision"]?.DeepClone(); }
        JsonObject answer = [];
        // Decided once the journal says so, whether or not the next machine is built.
        Replace(MachineFile, Configuration, Host.Capture(), between: () =>
        {
            answer = RecoveryJournal.Resolve(args);
            Crashed = null;
            DropPlace();
            return null;
        });

        return answer["outcome"] is null;
    }

    /// <summary>
    ///  Lets go of the disks and tapes the recovery journal kept from the machine's last run, while it is off: the
    ///  journal is emptied and the machine set up again with its images as they are, as the stop notice's Discard does.
    /// </summary>
    /// <param name="revision">
    ///  The journal's revision the person was asked about (<see cref="MachineHost.JournalRevision"/>): a journal that
    ///  committed since, as when a kept disk was locked meanwhile, lets nothing go.
    /// </param>
    /// <exception cref="InvalidOperationException">
    ///  The machine runs, the journal changed since the person was asked, or another process has the journal.
    /// </exception>
    /// <exception cref="IOException">The journal cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal void DiscardKept(string? revision)
    {
        if (Host.Running)
        {
            throw new InvalidOperationException($"Stop {Name} before discarding unsaved media.");
        }

        // The host holds the journal, so nothing else can commit it between this look and the discard.
        if (revision is null || Host.JournalRevision != revision)
        {
            throw new InvalidOperationException("Saved media changed; nothing was discarded.");
        }

        Replace(MachineFile, Configuration, Host.Capture(), forget: true);
    }

    /// <summary>
    ///  Changes a setting while the machine is off. The cards and media changed since it was set up stay on top of the
    ///  new setting, where the whole saved machine would put back what the setting replaced.
    /// </summary>
    /// <param name="choice">The setting.</param>
    /// <param name="value">Its new value.</param>
    /// <exception cref="InvalidOperationException">
    ///  The machine runs, or cannot drop what its disks need, or would put BASIC in the slot its cartridge has, or would
    ///  put a 1541 under a disk that it cannot read.
    /// </exception>
    internal void SetSetting(MachineChoice choice, object value)
    {
        if (Host.Running)
        {
            throw new InvalidOperationException("Stop the machine before changing hardware settings.");
        }

        if (MachineCatalog.Refusal(Name, Configuration, choice, value, HeldFormats(Host.DeviceStates())) is { } refusal)
        {
            throw new InvalidOperationException(refusal);
        }

        Reconfigure(MachineCatalog.WithSetting(Configuration, choice, value), choice.Option);
    }

    // The formats of the disks in the drives, without those of 1581s, which are cards that stay whatever the disk drives'
    // model is.
    private static IEnumerable<string> HeldFormats(IEnumerable<DeviceState> devices) => devices
        .Where(device => !device.Info.Formats.Contains("d81"))
        .Select(device => device.Media?.Format ?? "");

    /// <summary>
    ///  Gets the drives that a changed setting would take away with something in them, or with a changed disk the
    ///  machine ejected still theirs, as a Macintosh's external drive goes with its setting.
    /// </summary>
    /// <param name="choice">The setting.</param>
    /// <param name="value">Its new value.</param>
    /// <returns>The drives.</returns>
    /// <exception cref="InvalidOperationException">
    ///  The machine cannot change the setting, as when it starts with disks. Setting it up either way can also fail as
    ///  starting it does.
    /// </exception>
    internal IReadOnlyList<DeviceState> DrivesLost(MachineChoice choice, object value)
    {
        IReadOnlyList<DeviceState> devices = Host.DeviceStates();
        if (MachineCatalog.Refusal(Name, Configuration, choice, value, HeldFormats(devices)) is { } refusal)
        {
            throw new InvalidOperationException(refusal);
        }

        HashSet<string> ejected = [.. Host.UnsavedEjected().Select(disk => disk.Drive.Id)];
        List<DeviceState> held = [.. devices.Where(device => device.Media is not null || ejected.Contains(device.Id))];
        if (held.Count == 0) { return []; }
        using MachineHost now = new(Configuration, romPlaces: RomPlaces, romSets: RomSetsPath);
        using MachineHost next = new(MachineCatalog.WithSetting(Configuration, choice, value), romPlaces: RomPlaces, romSets: RomSetsPath);
        HashSet<string> gone = [.. now.DeviceStates().Select(device => device.Id)];
        gone.ExceptWith(next.DeviceStates().Select(device => device.Id));
        return [.. held.Where(device => gone.Contains(device.Id))];
    }

    /// <summary>
    ///  Changes the cartridge the machine starts with, while it is off, on a machine whose cartridge is part of its
    ///  configuration, as the 64's is.
    /// </summary>
    /// <param name="path">The cartridge's file, or null to take it out.</param>
    /// <exception cref="InvalidOperationException">The machine runs, or its file cannot be written.</exception>
    internal void SetCartridge(string? path)
    {
        if (Host.Running)
        {
            throw new InvalidOperationException("Stop the machine before changing its cartridge.");
        }

        JsonObject next = (JsonObject)Configuration.DeepClone();
        if (path is null)
        {
            next.Remove("cartridge");
        }
        else
        {
            next["cartridge"] = path;
        }

        // An Atari's cartridge takes the place of BASIC's, whose slot is empty once it is out; or it covers the BASIC
        // built into an XL or XE, which is back once it is out.
        if (Host.KeyMapName == "atari800")
        {
            if (path is not null)
            {
                next["basicCartridge"] = "none";
            }
            else if (CatalogMachine.HasBuiltInBasic(next["model"]?.GetValue<string>()))
            {
                next.Remove("basicCartridge");
            }
        }

        Reconfigure(next, "cartridge");
    }

    /// <summary>
    ///  Chooses a ROM set, or one ROM, while the machine is off.
    /// </summary>
    /// <param name="kind"><c>sets</c> or <c>chips</c>, the part of the configuration's <c>roms</c> it is in.</param>
    /// <param name="key">The hardware, or the hardware and its socket.</param>
    /// <param name="value">The set or ROM, or null for the usual one.</param>
    /// <exception cref="InvalidOperationException">The machine runs, or its file cannot be written.</exception>
    internal void SetRoms(string kind, string key, JsonNode? value)
    {
        if (Host.Running)
        {
            throw new InvalidOperationException("Stop the machine before changing its ROMs.");
        }

        JsonObject next = (JsonObject)Configuration.DeepClone();
        JsonObject roms = next.Object("roms")?.DeepClone() as JsonObject ?? [];
        JsonObject chosen = Slotted(roms.Object(kind));
        if (value is null) { chosen.Remove(key); }
        else { chosen[key] = value; }

        if (chosen.Count == 0) { roms.Remove(kind); }
        else { roms[kind] = chosen; }

        if (roms.Count == 0) { next.Remove("roms"); }
        else { next["roms"] = roms; }

        Reconfigure(next, "roms");
    }

    // A copy of a configuration's sets or chips, in which a choice for a kind of card in any slot is one for each such card
    // there is, so that one card's can be changed.
    private JsonObject Slotted(JsonObject? chosen)
    {
        JsonObject slotted = chosen?.DeepClone() as JsonObject ?? [];
        foreach ((string key, JsonNode? value) in slotted.ToArray())
        {
            string id = key.Split('/')[0];
            RomSelection[] cards = [.. Host.Roms.Where(roms => roms.Slot is not null && roms.Hardware.Id == id)];
            if (cards.Length == 0) { continue; }
            slotted.Remove(key);
            foreach (RomSelection card in cards)
            {
                string own = $"{card.Key}{key[id.Length..]}";
                slotted.TryAdd(own, value?.DeepClone());
            }
        }

        return slotted;
    }

    /// <summary>
    ///  Gets whether an exception says why something could not be done, rather than that the app is wrong.
    /// </summary>
    /// <param name="exception">The exception.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsRefusal(Exception exception) => exception is ArgumentException
        or Machines.States.SaveStateException
        or InvalidOperationException
        or IOException
        or UnauthorizedAccessException
        or NotSupportedException
        or InvalidDataException;

    /// <summary>
    ///  Gets the file the person's own ROM sets are in, beside their settings, or null for a configuration kept nowhere,
    ///  unless the tour gives it one.
    /// </summary>
    internal string? RomSetsPath
    {
        get => field ?? (_machines is null ? null : RomSetFile.For(Places));
        set;
    }

    /// <summary>
    ///  Saves the ROMs the machine has changed as a set of the person's own, and gives the machine that set.
    /// </summary>
    /// <param name="roms">The hardware's ROMs.</param>
    /// <param name="name">The set's name. One of the person's own with the same name is replaced.</param>
    /// <param name="description">What it is, or null.</param>
    /// <exception cref="InvalidOperationException">The machine runs, or has a ROM that isn't there.</exception>
    internal void SaveRomSet(RomSelection roms, string name, string? description)
    {
        if (Host.Running) { throw new InvalidOperationException("Stop the machine before changing its ROMs."); }
        if (RomSetsPath is not { } path || Host.RomCatalog is not { } catalog) { return; }
        if (roms.IsSetGone) { throw new InvalidOperationException($"Choose a set for the {roms.Name} first."); }

        string id = catalog.SetsFor(roms.Hardware).FirstOrDefault(set => set.IsOwn && set.Name == name)?.Id ?? RomSetFile.NewId(catalog, name);
        string? basis = roms.Set.IsOwn ? roms.Set.BasedOn : roms.Set.Id;
        if (catalog.IsBasedOn(basis, id))
        {
            throw new InvalidOperationException($"{roms.Set.Name} is based on {name}, so it can't replace it.");
        }

        // Based on Retrocore's own set, so that deleting one of the person's leaves the others whole.
        Dictionary<string, RomChoice> chosen = roms.Set.IsOwn ? new(roms.Set.Roms) : [];
        List<RomEntry> added = [];
        foreach (RomChip chip in roms.Chips.Where(chip => chip.IsOverride))
        {
            if (chip.Live is { } live) { chosen[chip.Socket.Id] = new(live.Id, IsLive: true); }
            else if (chip.Rom is { } rom) { chosen[chip.Socket.Id] = new(rom.Id, IsLive: false); }
            else if (chip is { Found: { } found, File: { } file })
            {
                RomEntry entry = KnownOrNew(found.Read(), file, $"{roms.Hardware.Board}/{chip.Socket.Id}");
                chosen[chip.Socket.Id] = new(entry.Id, IsLive: false);
                IEnumerable<string> looked = RomPlaces.Where(place => place.IsOn).Select(place => place.Path).OfType<string>();
                if (looked.All(at => new RomFolderSource(at, RomScanner.BuiltIn).Find(entry) is null))
                {
                    AddRomPlace(file);
                }
            }
            else
            {
                throw new InvalidOperationException($"The {chip.Socket.Name} ROM, {chip.Name}, isn't there, so the set can't be saved.");
            }
        }

        new RomSetFile(path).Save(new(id, name, description, [roms.Hardware.Id], basis, chosen, IsOwn: true), added);

        JsonObject next = (JsonObject)Configuration.DeepClone();
        JsonObject options = next.Object("roms")?.DeepClone() as JsonObject ?? [];
        JsonObject sets = Slotted(options.Object("sets"));
        sets[roms.Key] = id;
        options["sets"] = sets;
        JsonObject chips = Slotted(options.Object("chips"));
        foreach (RomChip chip in roms.Chips) { chips.Remove($"{roms.Key}/{chip.Socket.Id}"); }
        if (chips.Count == 0) { options.Remove("chips"); }
        else { options["chips"] = chips; }

        next["roms"] = options;
        Reconfigure(next, "roms");

        RomEntry KnownOrNew(byte[] bytes, string file, string fit)
        {
            RomKey key = RomKey.Of(bytes);
            if (catalog.Identify(key, out string? order) is { } known && order is null) { return known; }
            int same = added.FindIndex(entry => entry.Key == key);
            if (same >= 0)
            {
                string[] fits = [.. added[same].Fits, fit];
                return added[same] = added[same] with { Fits = fits };
            }

            string plain = Path.GetFileNameWithoutExtension(file);
            bool isTaken = catalog.TryGetRom(plain, out _) || added.Any(entry => entry.Id == plain);
            string id = isTaken ? $"{plain} {key.Sha256[..8]}" : plain;
            RomEntry entry = new(id, key, plain, Description: null, [fit], [Path.GetFileName(file)], Sdk: null, []);
            added.Add(entry);
            return entry;
        }
    }

    /// <summary>
    ///  Names one of the person's ROM sets again.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <param name="name">Its new name.</param>
    internal void RenameRomSet(RomSet set, string name)
    {
        if (RomSetsPath is not { } path) { return; }
        new RomSetFile(path).Rename(set.Id, name);
        LookForRoms();
    }

    /// <summary>
    ///  Deletes one of the person's ROM sets. This machine goes back to its default set if it had it.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <exception cref="InvalidOperationException">The machine runs with it.</exception>
    internal void DeleteRomSet(RomSet set)
    {
        if (RomSetsPath is not { } path) { return; }
        foreach (RomSelection roms in Host.Roms.Where(roms => roms.Set.Id == set.Id).ToArray())
        {
            SetRoms("sets", roms.Key, value: null);
        }

        new RomSetFile(path).Delete(set.Id);
        LookForRoms();
    }

    // Whether the person's sets, their defaults or the published ROMs have changed since the machine was built.
    private bool AreRomSetsChanged => Host.RomCatalog is { } catalog && catalog != RomCatalog.With(RomSetsPath, RomPlaces);

    /// <summary>
    ///  Makes a ROM set the default of the hardware it is for, from each machine's next start.
    /// </summary>
    /// <param name="set">The set.</param>
    internal void MakeDefaultRomSet(RomSet set)
    {
        if (RomSetsPath is not { } path) { return; }
        new RomSetFile(path).MakeDefault(set, RomCatalog.With(path, RomPlaces));
        LookForRoms();
    }

    /// <summary>
    ///  Gets the names of the person's other machines that have a ROM set.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <returns>Their names.</returns>
    internal IReadOnlyList<string> MachinesWith(RomSet set) =>
        [.. MachinesUsing(set).Where(machine => !DesktopMachines.PathComparer.Equals(machine.File, MachineFile)).Select(machine => machine.Name)];

    /// <summary>
    ///  Gets the person's machines that a ROM set was chosen for.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <returns>Their names and files.</returns>
    internal IReadOnlyList<(string Name, string File)> MachinesUsing(RomSet set)
    {
        if (Library is not { } library) { return []; }
        Dictionary<string, string> found = [with(DesktopMachines.PathComparer)];
        Look(library.List([]));
        return [.. found.Select(machine => (machine.Value, machine.Key))];

        void Look(JsonNode? node)
        {
            if (node is JsonArray list)
            {
                foreach (JsonNode? each in list) { Look(each); }
            }
            else if (node is JsonObject entry)
            {
                if (entry.String("path") is { } file && File.Exists(file) && Has(file))
                {
                    found[file] = entry.String("name") ?? Path.GetFileName(file);
                }

                foreach ((string _, JsonNode? each) in entry) { Look(each); }
            }
        }

        bool Has(string file)
        {
            try
            {
                string text = File.ReadAllText(file);
                return text.Contains($"\"{set.Id}\"", StringComparison.Ordinal) && Chosen(JsonNode.Parse(text));
            }
            catch (Exception exception) when (exception is JsonException || IsRefusal(exception))
            {
                return false;
            }
        }

        // The sets chosen are in the configuration's "roms", which is inside the machine's file.
        bool Chosen(JsonNode? node) => node is JsonObject entry
            && ((entry.Object("roms").Object("sets") is { } sets && sets.Any(each => (each.Value as JsonValue)?.ToString() == set.Id))
                || entry.Any(each => Chosen(each.Value)));
    }

    // Sets the off machine up again with a changed configuration, keeping its cards and media.
    private void Reconfigure(JsonObject next, string changed)
    {
        JsonObject saved = Host.Capture();
        JsonObject changes;
        using (MachineHost plain = new(Configuration, romPlaces: Host.RomPlaces, romSets: RomSetsPath))
        {
            changes = ChangesFrom(saved, plain.Capture());
        }

        // The file takes the setting first, keeping its cards and media until the machine set up with it writes its
        // own: a crash between leaves the setting with the old cards and media, which lose nothing. A machine that
        // cannot be set up with it gives the file its options back.
        JsonObject? options = null;
        string? path = _start?.Path;
        if (path is not null)
        {
            ChangeFile(path, file =>
            {
                options = file.Options?.DeepClone() as JsonObject;
                file.Options = LaunchSetup.OptionsOf(file, next, Places.Folders, Path.GetDirectoryName(path) ?? path);
            });
        }

        try
        {
            Replace(MachineFile, next, changes, changed);
        }
        catch when (path is not null)
        {
            try
            {
                ChangeFile(path, file => file.Options = options);
            }
            catch (InvalidOperationException)
            {
                // The file keeps the setting, which the next start sets up.
            }

            throw;
        }
    }

    /// <summary>
    ///  Keeps a launch option the display's controls change, as a media speed the machine's own configuration gives, in
    ///  its machine file's settings as well as the machine running now.
    /// </summary>
    /// <param name="option">The option.</param>
    /// <param name="value">Its value, or null to leave the option out, for the machine's own default.</param>
    /// <exception cref="InvalidOperationException">The machine file cannot be read or written.</exception>
    internal void KeepOption(string option, JsonNode? value)
    {
        Change(Configuration);
        if (_start is { } start)
        {
            ChangeFile(start.Path, file =>
            {
                JsonObject options = file.Options ?? [];
                Change(options);
                file.Options = options.Count == 0 ? null : options;
            });
        }

        void Change(JsonObject options)
        {
            if (value is null) { options.Remove(option); }
            else { options[option] = value.DeepClone(); }
        }
    }

    /// <summary>
    ///  Changes the sound mode, running or off, and keeps it in the machine's <c>sound</c> setting, so the machine
    ///  starts with it next time, wherever it is opened.
    /// </summary>
    /// <param name="mode">One of the machine's <see cref="MachineHost.SoundModes"/>.</param>
    /// <exception cref="InvalidOperationException">
    ///  The machine file cannot be read or written; the sound still changed for now.
    /// </exception>
    internal void SetSound(string mode)
    {
        Host.SoundMode = mode;
        if (Host.HasSoundOption) { KeepOption("sound", mode == "speaker" ? null : mode); }
        else { _soundOn = mode != "off"; }
    }

    // Whether the machines without a sound setting are heard, while the app is open.
    private bool _soundOn = true;

    // Reads the machine file, changes it and writes it, saying why it cannot as the window says a refusal.
    private static void ChangeFile(string path, Action<Hosting.MachineFile> change)
    {
        try
        {
            MachineFile file = Hosting.MachineFile.Read(path);
            change(file);
            file.Save(path);
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            throw new InvalidOperationException($"Could not update {Path.GetFileName(path)}: {exception.Message}", exception);
        }
    }

    /// <summary>
    ///  Changes the installed hardware, running or off. A Mockingboard put in is heard, unless the sound is off, and one
    ///  taken out leaves the speaker.
    /// </summary>
    /// <param name="id">The hardware row's id.</param>
    /// <param name="args">The arguments, with the action.</param>
    /// <returns>
    ///  Media's answer, such as <c>changed</c> for a card with a changed disk; null when the machine acted.
    /// </returns>
    internal JsonObject? Hardware(string id, JsonObject args)
    {
        string sound = Host.SoundMode;
        bool offered = Host.SoundModes.Contains("mockingboard");
        JsonObject? answer = Host.HardwareAction(
            id,
            args["action"]?.GetValue<string>() ?? throw new ArgumentException("action is required."),
            args,
            _outputNotes);

        Keep();
        bool offers = Host.SoundModes.Contains("mockingboard");
        if (offers != offered && sound != "off")
        {
            try
            {
                SetSound(offers ? "mockingboard" : "speaker");
            }
            catch (InvalidOperationException exception)
            {
                // The card is in or out; only the setting could not be kept.
                _outputNotes.Add(exception.Message);
            }
        }

        try
        {
            Host.SaveSlotSettings();
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            _outputNotes.Add($"The battery RAM file could not be written: {exception.Message}");
        }

        OnChanged();
        return answer;
    }

    /// <summary>
    ///  Changes a device's media, running or off.
    /// </summary>
    /// <param name="id">The device's id.</param>
    /// <param name="action">The action.</param>
    /// <param name="args">Its arguments.</param>
    /// <returns>Media's answer, such as <c>saved</c> or <c>changed</c>; null when the machine simply acted.</returns>
    internal JsonObject? Device(string id, string action, JsonObject? args = null)
    {
        JsonObject? answer;
        if (action == "createBlank" && !Host.Running && _start is { } start)
        {
            if (start.NotWritten() is { } why) { throw new IOException(why); }
            answer = Host.DeviceAction(id, action, args ?? [], captured => start.Keep(captured, Places.Folders, requireSameState: true));
        }
        else
        {
            answer = Host.DeviceAction(id, action, args ?? []);
            Keep();
            NoteDisk();
        }

        OnChanged();
        return answer;
    }

    /// <summary>
    ///  Forgets the cards and media kept for the machine, and sets it up again as its configuration gives it, off. The
    ///  copies it has of archives' disks stay its own, for when one is put in again.
    /// </summary>
    internal void ResetSaved()
    {
        if (Host.Running) { Host.SaveRecordings(); }
        DropPlace();
        // A file of a newer format is not written; its machine is reset here and set up from it as it is next time.
        if (_start is { Writes: true } start)
        {
            ChangeFile(start.Path, file =>
            {
                JsonNode? copies = start.Home?.Copies ?? file.State?[MachineHome.Key]?.DeepClone();
                file.State = copies is null ? null : new JsonObject { [MachineHome.Key] = copies };
            });
        }

        Replace(MachineFile, Configuration, saved: null, forget: true);
    }

    /// <summary>
    ///  Keeps the machine's cards and media in its machine file, as they are now, when they changed and the file is one
    ///  it writes (<see cref="MachineFileStart.Keep"/>). What cannot be written is said once, as the window says the
    ///  machine's notes.
    /// </summary>
    internal void Keep()
    {
        if (_start is not { } start) { return; }
        try
        {
            start.Keep(Host.Capture(), Places.Folders, requireSameState: true);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            _outputNotes.Add($"Could not save changes to {Path.GetFileName(start.Path)}: {exception.Message}");
        }
    }

    /// <summary>
    ///  Gets what of a saved machine differs from the machine its configuration gives by itself: the cards, their
    ///  switches and the media someone changed.
    /// </summary>
    /// <param name="saved">The saved machine.</param>
    /// <param name="plain">The machine as its configuration gives it.</param>
    /// <returns>The changes alone.</returns>
    internal static JsonObject ChangesFrom(JsonObject saved, JsonObject plain)
    {
        JsonObject changes = [];
        foreach (string section in (string[])["cards", "settings", "media"])
        {
            if (saved[section] is not JsonObject ours) { continue; }
            JsonObject theirs = plain[section] as JsonObject ?? [];
            JsonObject kept = [];
            foreach ((string key, JsonNode? value) in ours)
            {
                if (JsonNode.DeepEquals(value, theirs[key])) { continue; }
                kept[key] = value?.DeepClone();

                // A row's switches can change each other, so they are kept together, but for those of a Grappler+'s
                // printer that nobody changed: the launch's options give them.
                if (section != "settings" || kept[key] is not JsonObject row || theirs[key] is not JsonObject given)
                {
                    continue;
                }

                foreach (string setting in GrapplerCards.LaunchSettings)
                {
                    if (JsonNode.DeepEquals(row[setting], given[setting])) { row.Remove(setting); }
                }
            }

            changes[section] = kept;
        }

        return changes;
    }

    // The places the machines are in: the user's, or a test's.
    private RetrocorePlaces Places => _machines?.Places ?? RetrocorePlaces.Current;

    /// <summary>
    ///  Gets the folders kept for ROM files to use in place of the SDK's, in the order they are looked in: a machine
    ///  takes its ROMs from the first that has them.
    /// </summary>
    internal IReadOnlyList<string> RomFolders => LaunchRoms.FoldersOf(KeptPlaces);

    /// <summary>
    ///  Gets the places ROMs are looked for in, in order.
    /// </summary>
    internal IReadOnlyList<RomPlace> RomPlaces => [.. KeptPlaces];

    private List<RomPlace> KeptPlaces => _machines?.RomPlaces ?? _romPlaces;

    /// <summary>
    ///  Looks for the ROMs of a machine that is off again. It keeps those it has while a disk's changes would be lost.
    /// </summary>
    internal void LookForRoms()
    {
        if (!Host.Running && !Host.HasUnsavedToLose) { Replace(MachineFile, Configuration, Host.Capture()); }
    }

    /// <summary>
    ///  Gets or sets the folder the person chose for ES-DE, or null to look where its installer puts it.
    /// </summary>
    internal string? EsDeFolder
    {
        get => _machines?.EsDeFolder;
        set
        {
            _machines?.EsDeFolder = value;
            SaveMachines();
        }
    }

    /// <summary>
    ///  Gets the person's machines, and the folders they are in, or null for a configuration kept nowhere.
    /// </summary>
    internal MachineLibrary? Library => _machines?.Library;

    /// <summary>
    ///  Gets whether the folder new machines go in can be chosen, as it can unless <c>RETROCORE_DATA_FOLDER</c> names it.
    /// </summary>
    internal bool PicksDefaultFolder => !Places.DefaultDataFolderIsSet;

    /// <summary>
    ///  Keeps a folder of ROM files to use in place of the SDK's, once it has those of a machine.
    /// </summary>
    /// <param name="folder">The folder.</param>
    /// <returns>The machines whose ROMs it has; it is kept unless there are none.</returns>
    internal IReadOnlyList<CatalogMachine> AddRomFolder(string folder)
    {
        IReadOnlyList<CatalogMachine> found = MachineRoms.In(folder);
        bool builds = RomProject.In(folder) is { Problem: null };
        if (found.Count == 0 && !builds && KnownRoms(folder) == 0) { return found; }
        AddRomPlace(folder);
        return found;
    }

    /// <summary>
    ///  Counts the ROMs in a folder that the ROM library knows.
    /// </summary>
    /// <param name="folder">The folder.</param>
    /// <returns>How many there are.</returns>
    internal static int KnownRoms(string folder)
    {
        // One file can have two of them, as a PC AT's joined BIOS does.
        RomKey[] found = [.. RomScanner.BuiltIn.Scan(folder).Keys];
        return RomCatalog.BuiltIn.Roms.Count(rom => found.Contains(rom.Key) || rom.Readings.Any(reading => found.Contains(reading.Key)));
    }

    /// <summary>
    ///  Adds a place to look for ROMs in, just before the SDK, or switches on one that is there.
    /// </summary>
    /// <param name="path">The folder or file.</param>
    internal void AddRomPlace(string path)
    {
        _machines?.ReadRomPlaces();
        if (KeptPlaces.Find(place => DesktopMachines.PathComparer.Equals(place.Key, path)) is { } known)
        {
            if (!known.IsOn) { SwitchRomPlace(known.Key, on: true); }
            return;
        }

        KeptPlaces.Insert(KeptPlaces.FindIndex(place => place.Path is null), new(path));
        SaveMachines();
    }

    /// <summary>
    ///  Lets go of a folder kept for ROM files. A machine that runs with them keeps them until it next starts.
    /// </summary>
    /// <param name="folder">The folder.</param>
    internal void RemoveRomFolder(string folder)
    {
        _machines?.ReadRomPlaces();
        KeptPlaces.RemoveAll(place => place.Path == folder);
        SaveMachines();
    }

    /// <summary>
    ///  Moves a place ROMs are looked for in up or down their order.
    /// </summary>
    /// <param name="key">The place's key.</param>
    /// <param name="by">How many places, up when negative; it stops at either end.</param>
    internal void MoveRomFolder(string key, int by)
    {
        _machines?.ReadRomPlaces();
        int from = KeptPlaces.FindIndex(place => place.Key == key);
        if (from < 0) { return; }
        RomPlace moved = KeptPlaces[from];
        KeptPlaces.RemoveAt(from);
        KeptPlaces.Insert(Math.Clamp(from + by, 0, KeptPlaces.Count), moved);
        SaveMachines();
    }

    /// <summary>
    ///  Switches a place ROMs are looked for in on or off.
    /// </summary>
    /// <param name="key">The place's key.</param>
    /// <param name="on">Whether to look in it.</param>
    internal void SwitchRomPlace(string key, bool on)
    {
        _machines?.ReadRomPlaces();
        int at = KeptPlaces.FindIndex(place => place.Key == key);
        if (at < 0) { return; }
        KeptPlaces[at] = KeptPlaces[at] with { IsOn = on };
        SaveMachines();
    }

    /// <summary>
    ///  Gets the folder the images opened from .zip files and ShrinkIt archives are copied to, in local data.
    /// </summary>
    internal string UnzippedFolder => ArchivedImages.CopiesIn(Places);

    // Builds a configuration kept nowhere, with no journal.
    private MachineHost BuildConfiguration(JsonObject configuration, JsonObject? saved)
    {
        MachineHost host = new(configuration, saved, recoveryId: null, NameOf(configuration), romPlaces: RomPlaces, romSets: RomSetsPath);
        Finish(host, saved, []);
        _missing = [];
        return host;
    }

    // Builds the machine a machine file is, as the debug host launches one, with its journal: the cards and media
    // given, or the file's. The launch's own options and the file's problems are said; the file and its crash are this
    // session's only once the machine is built, so one that cannot be built leaves them as they were.
    private MachineHost BuildFile(string path, JsonObject? saved)
    {
        MachineFileStart start = MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Places.Folders);
        JsonObject configuration = (JsonObject)start.Arguments.DeepClone();
        JsonObject? kept = configuration["machineState"] as JsonObject;
        foreach (string key in (string[])["machineState", "recoveryId", "machineFile"]) { configuration.Remove(key); }
        saved ??= (JsonObject?)kept?.DeepClone();
        if (saved is not null && RecoveryJournal.BlankReplacements(kept) is { } replacements)
        {
            saved = (JsonObject)saved.DeepClone();
            saved[RecoveryJournal.BlankReplacementsKey] = replacements.DeepClone();
        }

        string id = start.File.Id;
        JsonObject? crashed = id == _recoveryId ? Crashed : RecoveryJournal.Crashed(id);
        MachineHost host = new(configuration, saved, id, NameOf(configuration), start.Path, RomPlaces, start.Home, romSets: RomSetsPath);
        List<string> problems = [.. start.Problems];
        if (start.NotWritten() is { } notWritten) { problems.Add(notWritten); }
        Finish(host, saved, problems);
        _missing = MissingFrom(start, host);
        _start = start;
        _recoveryId = id;
        Crashed = crashed;
        return host;
    }

    // Puts the saved cards and media back, and the disks the last run kept over them, and sets the media speeds.
    private void Finish(MachineHost host, JsonObject? saved, List<string> problems)
    {
        problems.AddRange(host.BuildProblems);
        if (saved is not null) { problems.AddRange(host.Restore(saved)); }
        problems.AddRange(host.Recover());
        host.BootInserted();
        host.Volume = _settings.Volume / 100f;
        host.FastPaste = MediaSpeedPolicy.LaunchPasteSpeed(host.Configuration) ?? _settings.FastPaste;
        host.ReadsControllers = () => _settings.Controllers;
        Problems = problems;
        host.FastPrint = MediaSpeedPolicy.LaunchPrintSpeed(host.Configuration) ?? _settings.FastPrint;
        MediaSpeed tape = MediaSpeedPolicy.LaunchMode(host.Configuration, tape: true) ?? _settings.TapeSpeed;
        MediaSpeed disk = MediaSpeedPolicy.LaunchMode(host.Configuration, tape: false) ?? _settings.DiskSpeed;
        host.SetMediaSpeed(tape: true, tape);
        host.SetMediaSpeed(tape: false, disk);
    }

    // A configuration's name, as its launch configuration or the catalog calls it, or null for neither.
    private static string? NameOf(JsonObject configuration) =>
        configuration["name"] is JsonValue name && name.TryGetValue(out string? text) ? text : MachineCatalog.Find(configuration)?.Label;

    // A new recent quick start of a launch configuration, made in local data's Recent.
    private string NewQuickStart(JsonObject configuration, MachineTitle? title = null)
    {
        JsonObject args = LaunchSetup.Of(configuration);
        args["recent"] = true;
        args[MachineTitle.Key] = title?.ToJson();
        JsonObject made = (_machines ?? throw new InvalidOperationException("No machines are kept.")).Library.Create(args);
        return Path.GetFullPath(made["path"]?.GetValue<string>() ?? throw new IOException("The quick start was not made."));
    }

    // Keeps that a machine file is the one shown, and sets the one shown before aside while its journal keeps
    // anything; marks a quick start used, so it is the last to go; and copies the one before's unsaved media.
    private void Shown(string file, string? before)
    {
        if (_machines is null) { return; }

        // As the system names them, so a path a variable gives with other separators is still the same machine's.
        file = Path.GetFullPath(file);
        before = before is null ? null : Path.GetFullPath(before);
        _machines.SetAside.RemoveAll(path => DesktopMachines.PathComparer.Equals(path, file)
            || !File.Exists(path)
            || IdOf(path) is not { } id
            || !RecoveryJournal.Keeps(id));

        if (before is not null
            && !DesktopMachines.PathComparer.Equals(before, file)
            && File.Exists(before)
            && IdOf(before) is { } beforeId
            && beforeId != _recoveryId
            && RecoveryJournal.Keeps(beforeId)
            && !_machines.SetAside.Contains(before, DesktopMachines.PathComparer))
        {
            _machines.SetAside.Add(before);
        }

        _machines.MachineFile = file;
        SaveMachines();
        MarkUsed();
    }

    private void MarkUsed()
    {
        if (_machines?.MachineFile is not { } file) { return; }
        try
        {
            _machines.Library.Used(new JsonObject { ["path"] = file });
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // Its place among the recent ones is not worth not showing or starting it for.
        }
    }

    // A machine file's id, or null when it cannot be read.
    private static string? IdOf(string path)
    {
        try
        {
            return Hosting.MachineFile.Read(path).Id;
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    // Builds the machine again. It keeps the old one's display, as the panel keeps it across sessions: its monitor
    // where it offers it, and which of its displays it shows, unless the setting just changed is that one, or
    // the adapter that the monitor is for. When another says it is another machine, it starts on its own monitor.
    //
    // The old machine lets go of the recovery journal first, keeping its changed disks and tapes in it, for the new one
    // to open: emptied, when forget says the old machine's changes are to go, or as between leaves it, which decides for
    // it while no host has it, and may move its file, giving where it is now. A new machine that cannot be built leaves
    // the old one in place, without the journal.
    //
    // A machine file, the shown one's or another's, is built from the file, with its own journal; a configuration kept
    // nowhere, from the configuration.
    private void Replace(string? file, JsonObject? configuration, JsonObject? saved, string? changed = null, bool forget = false, Func<string?>? between = null, bool another = false)
    {
        MachineHost before = Host;
        KeptAll = true;

        // The same machine, set up again with what it has now or another setting; not another, or one put back as its
        // configuration gives it.
        bool carriesSwitches = configuration is not null && (saved is not null || changed is not null);

        // A journal another process has had all along is left to it: nothing here empties it or decides for it. One this
        // host let go of, as when it could not take it for the machine's session or a machine that replaced it could
        // not be built, is emptied as asked.
        if (_recoveryId is not null && !before.HasJournal && before.LetGoOfJournal && forget)
        {
            try
            {
                Forget();
            }
            catch (Exception exception) when (exception is InvalidOperationException or IOException or UnauthorizedAccessException)
            {
                // Another process has it, or it cannot be written; the new machine keeps none, or finds it as it is,
                // and what the last run kept is still offered.
            }
        }

        if (_recoveryId is not null && before.HasJournal)
        {
            bool kept = before.KeepsChanges;

            // A journal emptied keeps nothing, so its failed last commit says nothing.
            if (before.CloseJournal() is { } note && !forget)
            {
                _outputNotes.Add(note);
                KeptAll = false;
            }

            try
            {
                if (forget) { Forget(); }
                file = between?.Invoke() ?? file;
            }
            catch
            {
                if (kept) { _outputNotes.Add(LetGo); }
                throw;
            }

            MachineHost after;
            try
            {
                after = BuildNext(file, configuration, saved);
            }
            catch
            {
                if (kept) { _outputNotes.Add(LetGo); }
                throw;
            }

            Swap(before, after, changed, carriesSwitches, another);
            return;
        }

        Swap(before, BuildNext(file, configuration, saved), changed, carriesSwitches, another);
    }

    // The next machine: a machine file's, or a configuration kept nowhere.
    private MachineHost BuildNext(string? file, JsonObject? configuration, JsonObject? saved) => file is not null
        ? BuildFile(file, saved)
        : BuildConfiguration(configuration ?? throw new ArgumentNullException(nameof(configuration)), saved);

    // Empties the journal; what the last run kept is offered no more.
    private void Forget()
    {
        RecoveryJournal.Resolve(new JsonObject { ["id"] = _recoveryId, ["action"] = "discard" });
        Crashed = null;
    }

    // What the window says when the machine left in place has let go of its journal.
    private const string LetGo = "Recovery journal was released; you will be prompted before discarding unsaved media.";

    // Puts the new machine in the old one's place, with its speed and volume, and its display unless it is another. Its sound mode is its own
    // setting's (SetSound), so one machine's is not carried to another; machines without the setting share one.
    private void Swap(MachineHost before, MachineHost after, string? changed, bool carriesSwitches, bool another)
    {
        after.Speed = before.Speed;
        after.Volume = before.Volume;
        if (!after.HasSoundOption) { after.SoundOn = _soundOn; }

        // The other video standard may have another default, which the old one's default gives way to, picked or not.
        bool gives = changed == "video" && before.Screens is [string first, ..] && before.Screen == first;
        if (!another
            && !gives
            && changed is not ("monitor" or "vgaMonitor" or "displayAdapter")
            && after.Screens.Contains(before.Screen))
        {
            after.Screen = before.Screen;
        }

        if (!another) { after.HiresColors = before.HiresColors; }

        // The display shown stays, unless the change was the one the machine starts on.
        if (!another && changed != "display" && after.Displays.SequenceEqual(before.Displays))
        {
            after.ShownDisplay = before.ShownDisplay;
        }

        // The front panel's switches stay as they were put, unless the launch's own were changed.
        if (carriesSwitches && JsonNode.DeepEquals(before.Configuration["switches"], after.Configuration["switches"]))
        {
            after.TakePanelSwitches(before);
        }

        Host = after;
        before.Dispose();

        // Bytes another machine left unsent are said with its name, as they are not the shown one's.
        List<string> notes = ReplacementNotes(before.OutputNotes, before.FinalHistoryFailure);
        if (_isOutputKept) { notes.RemoveAll(IsOutputHeld); }
        _isOutputKept = false;
        _outputNotes.AddRange(notes.Select(note => another && IsOutputHeld(note) ? $"{before.Name}: {note}" : note));

        Keep();
        if (another) { Switched?.Invoke(this, EventArgs.Empty); }
        OnChanged();
    }

    // Whether a note is of bytes that went to no file.
    private static bool IsOutputHeld(string note) => note.EndsWith(MediaActions.WentToNoFile, StringComparison.Ordinal)
        || note.EndsWith(MediaActions.HeldWithNoFile, StringComparison.Ordinal);

    private void OnChanged() => Changed?.Invoke(this, EventArgs.Empty);

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        try
        {
            if (Host.Running && !Host.RecordingsPreparedForClose) { Host.SaveRecordings(); }
            Keep();
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // The app is closing; a RAM image that cannot be written now is lost, as a debug session's is.
        }

        // The journal is let go as the session ends cleanly.
        Host.Dispose();
    }
}
