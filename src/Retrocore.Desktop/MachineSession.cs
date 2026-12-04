// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Touki;

using Retrocore.Debug;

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
///   own (the Model 100's RAM image) and builds it again, off, with them.
///  </para>
///  <para>
///   The machine kept in the settings has a recovery journal (<see cref="RecoveryJournal"/>), named by the settings'
///   recovery id until machine files give machines ids of their own. Its changed disks and tapes are kept in it as
///   it runs and as it stops or the app closes, and go back in its drives, still changed, the next time it is set up,
///   so Stop, Restart and closing need not ask about them. One host has the journal at a time: the machine being
///   replaced lets it go before the next is built. Switching to another machine and Reset Saved Machine, which ask
///   about every changed disk first, empty it.
///  </para>
///  <para>
///   A machine another is put in place of, by a <c>--machine</c> start or by a set-aside machine put back, is set
///   aside with its own journal (<see cref="DesktopSettings.SetAside"/>), which nothing empties unasked: what it keeps
///   is offered (<see cref="SetAside"/>) until the person shows that machine again (<see cref="ShowSetAside"/>), which
///   sets the one shown aside in turn, or discards it (<see cref="DiscardSetAside"/>).
///  </para>
/// </remarks>
internal sealed class MachineSession : DisposableBase
{
    private readonly DesktopSettings _settings;
    private readonly bool _keep;
    private readonly List<string> _outputNotes = [];

    // The recovery journal's id, or null for a machine not kept in the settings, which keeps none. Showing a machine
    // set aside takes its id.
    private string? _recoveryId;

    /// <summary>
    ///  Sets up a machine, off, with the cards and media kept for it, and the disks and tapes its recovery journal kept
    ///  from its last run.
    /// </summary>
    /// <param name="configuration">The machine's launch configuration.</param>
    /// <param name="saved">Its saved cards and media, or null.</param>
    /// <param name="settings">
    ///  The settings it is kept in, with its recovery id, which is made here if it has none.
    /// </param>
    /// <param name="keep">
    ///  Whether the machine and its cards and media are kept in the settings as they change, and its changed disks and
    ///  tapes in its recovery journal.
    /// </param>
    internal MachineSession(JsonObject configuration, JsonObject? saved, DesktopSettings settings, bool keep)
    {
        _settings = settings;
        _keep = keep;
        bool made = keep && settings.RecoveryId is null;
        if (keep)
        {
            _recoveryId = settings.RecoveryId ??= DesktopSettings.NewRecoveryId();

            // Looked for before the machine is built, which holds the journal from then on.
            Crashed = RecoveryJournal.Crashed(_recoveryId);

            // A machine set aside whose journal is known to keep nothing has nothing left to offer.
            if (settings.SetAside.RemoveAll(entry => !RecoveryJournal.Keeps(entry.RecoveryId)) > 0 && !made)
            {
                settings.Save();
            }
        }

        Host = Build(configuration, saved);

        // A new id is kept at once, so the next start finds the journal of a run that ends before anything else is kept.
        if (made) { Keep(); }
    }

    /// <summary>
    ///  Gets the machine's last session, when it did not end cleanly, as the app found it starting:
    ///  <see cref="RecoveryJournal.Unclean"/>'s <c>{ id, name, started, kept, disks, tapes, revision }</c>. Null once the
    ///  person decided (<see cref="ResolveCrash"/>) or the machine started, taking the journal for its own session.
    /// </summary>
    internal JsonObject? Crashed { get; private set; }

    /// <summary>
    ///  Gets what the journals of the machines set aside keep, as the app offers them as it starts: for each,
    ///  <see cref="RecoveryJournal.Unclean"/>'s <c>{ id, name, started, kept, disks, tapes, revision }</c> for its
    ///  journal, cleanly ended or not. A journal another process has, or that cannot be read now, is offered when it
    ///  can.
    /// </summary>
    internal IReadOnlyList<JsonObject> SetAside =>
        [.. _settings.SetAside.SelectMany(entry => RecoveryJournal.Unclean(Id(entry.RecoveryId)).OfType<JsonObject>())];

    // A journal named by its id, as the journal's own requests take it.
    private static JsonObject Id(string id) => new() { ["id"] = id };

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
    internal void ShowSetAside(string id)
    {
        if (_recoveryId is not { } shownId)
        {
            throw new InvalidOperationException("This machine is not kept, so none is set aside.");
        }

        SetAsideMachine entry = _settings.SetAside.Find(machine => machine.RecoveryId == id)
            ?? throw new InvalidOperationException("That machine is no longer set aside.");

        if (Host.Running) { Host.SaveRecordings(); }

        // Set aside before the settings are kept with the machine put back, so they never name neither machine's id.
        SetAsideMachine shown = new(shownId, (JsonObject)Configuration.DeepClone(), Host.Capture());
        int index = _settings.SetAside.IndexOf(entry);
        _settings.SetAside[index] = shown;
        try
        {
            Replace(entry.Machine, entry.MachineState, recoveryId: id);
        }
        catch
        {
            // The machine shown is left in place, so it is not set aside.
            _settings.SetAside[_settings.SetAside.IndexOf(shown)] = entry;
            throw;
        }

        if (!RecoveryJournal.Keeps(shownId))
        {
            _settings.SetAside.Remove(shown);
            _settings.Save();
        }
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
        SetAsideMachine entry = _settings.SetAside.Find(machine => machine.RecoveryId == id)
            ?? throw new InvalidOperationException("That machine is no longer set aside.");

        if (revision is null) { return false; }
        JsonObject answer = RecoveryJournal.Resolve(new JsonObject
        {
            ["id"] = id,
            ["action"] = "discard",
            ["revision"] = revision,
        });

        if (answer["outcome"] is not null) { return false; }
        _settings.SetAside.Remove(entry);
        _settings.Save();
        OnChanged();
        return true;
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
    internal List<string> TakeOutputNotes()
    {
        List<string> notes = [.. _outputNotes, .. Host.TakeJournalNotes()];
        _outputNotes.Clear();
        return notes;
    }

    /// <summary>
    ///  Starts the machine, if it is off.
    /// </summary>
    internal void Start()
    {
        if (Host.Running) { return; }
        Host.Start();

        // The machine's session has the journal now; what the last one kept is its own unsaved state.
        Crashed = null;
        OnChanged();
    }

    /// <summary>
    ///  Stops the machine: what it keeps in a file of its own, the Model 100's RAM image, is written, and it is built
    ///  again, off, with the cards and media it had. Its changed disks and tapes are kept in its recovery journal, and
    ///  are in its drives again, still changed; without a journal, they are asked about before.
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
            Replace(Configuration, running.Capture());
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
    ///  Puts another machine in its place, off, as Switch Machine does.
    /// </summary>
    /// <param name="configuration">The machine's launch configuration.</param>
    /// <param name="saved">Its cards and media, or null for those its configuration gives.</param>
    /// <remarks>
    ///  <para>
    ///   Its changed disks and tapes were asked about first; the recovery journal is emptied for the new machine, as
    ///   what the old one kept would go back in another machine's drives.
    ///  </para>
    /// </remarks>
    internal void Switch(JsonObject configuration, JsonObject? saved)
    {
        if (Host.Running) { Host.SaveRecordings(); }
        Replace(configuration, saved, forget: true);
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
            throw new InvalidOperationException($"{Name} started since; the disks and tapes it kept are in its drives.");
        }

        if (Crashed is not { } crashed || _recoveryId is null)
        {
            throw new InvalidOperationException($"Nothing {Name} kept from a run that did not stop cleanly is waiting for a decision.");
        }

        if (id is not null && id != _recoveryId)
        {
            throw new InvalidOperationException($"{Name} is shown now, not the machine you were asked about, so nothing was decided.");
        }

        if (!Host.HasJournal)
        {
            throw new InvalidOperationException("Another Retrocore session has this machine's recovery journal now.");
        }

        JsonObject args = new() { ["id"] = _recoveryId, ["action"] = recover ? "recover" : "discard" };
        if (!recover) { args["revision"] = crashed["revision"]?.DeepClone(); }
        JsonObject answer = [];
        // Decided once the journal says so, whether or not the next machine is built.
        Replace(Configuration, Host.Capture(), between: () =>
        {
            answer = RecoveryJournal.Resolve(args);
            Crashed = null;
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
            throw new InvalidOperationException($"{Name} started since; stop it to discard what it kept.");
        }

        // The host holds the journal, so nothing else can commit it between this look and the discard.
        if (revision is null || Host.JournalRevision != revision)
        {
            throw new InvalidOperationException("The kept disks and tapes changed since you were asked, so nothing was discarded.");
        }

        Replace(Configuration, Host.Capture(), forget: true);
    }

    /// <summary>
    ///  Changes a setting while the machine is off. The cards and media changed since it was set up stay on top of the
    ///  new setting, where the whole saved machine would put back what the setting replaced.
    /// </summary>
    /// <param name="choice">The setting.</param>
    /// <param name="value">Its new value.</param>
    /// <exception cref="InvalidOperationException">The machine runs, or cannot drop what its disks need.</exception>
    internal void SetSetting(MachineChoice choice, object value)
    {
        if (Host.Running) { throw new InvalidOperationException("Stop the machine to change its settings."); }
        if (choice.Option is "diskController" or "expansionInterface" or "diskInterface" && Equals(value, objB: false) && MachineCatalog.StartsWithDisks(Configuration))
        {
            throw new InvalidOperationException($"{Name} starts with disks in its drives, so it keeps its {choice.Label.ToLowerInvariant()}.");
        }

        JsonObject saved = Host.Capture();
        JsonObject next = MachineCatalog.WithSetting(Configuration, choice, value);
        JsonObject changes;
        using (MachineHost plain = new(Configuration))
        {
            changes = ChangesFrom(saved, plain.Capture());
        }

        Replace(next, changes, choice.Option);
    }

    /// <summary>
    ///  Changes the installed hardware, running or off.
    /// </summary>
    /// <param name="id">The hardware row's id.</param>
    /// <param name="args">The arguments, with the action.</param>
    /// <returns>
    ///  Media's answer, such as <c>changed</c> for a card with a changed disk; null when the machine acted.
    /// </returns>
    internal JsonObject? Hardware(string id, JsonObject args)
    {
        JsonObject? answer = Host.HardwareAction(id, args["action"]?.GetValue<string>() ?? throw new ArgumentException("action is required."), args);
        Keep();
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
        JsonObject? answer = Host.DeviceAction(id, action, args ?? []);
        Keep();
        OnChanged();
        return answer;
    }

    /// <summary>
    ///  Forgets the cards and media kept for the machine, and sets it up again as its configuration gives it, off.
    /// </summary>
    internal void ResetSaved()
    {
        if (Host.Running) { Host.SaveRecordings(); }
        Replace(Configuration, saved: null, forget: true);
    }

    /// <summary>
    ///  Keeps the machine and its cards and media in the settings, for the next time the app starts.
    /// </summary>
    internal void Keep()
    {
        if (!_keep) { return; }
        _settings.Machine = (JsonObject)Configuration.DeepClone();
        _settings.MachineState = Host.Capture();
        _settings.Save();
    }

    /// <summary>
    ///  Gets what of a saved machine differs from the machine its configuration gives by itself: the cards, their
    ///  switches and the media someone changed, as the extension's <c>changesFrom</c> finds them.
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
                if (!JsonNode.DeepEquals(value, theirs[key])) { kept[key] = value?.DeepClone(); }
            }

            changes[section] = kept;
        }

        return changes;
    }

    private MachineHost Build(JsonObject configuration, JsonObject? saved)
    {
        MediaSpeed tape = MediaSpeedPolicy.LaunchMode(configuration, tape: true) ?? _settings.TapeSpeed;
        MediaSpeed disk = MediaSpeedPolicy.LaunchMode(configuration, tape: false) ?? _settings.DiskSpeed;
        MachineHost host = new(configuration, saved, _recoveryId, NameOf(configuration));
        List<string> problems = [.. host.JournalProblems];

        // The disks the last run kept go back in their drives, over what the launch and saved machine put there.
        if (saved is not null) { problems.AddRange(host.Restore(saved)); }
        problems.AddRange(host.Recover());
        Problems = problems;
        host.SetMediaSpeed(tape: true, tape);
        host.SetMediaSpeed(tape: false, disk);
        return host;
    }

    // A configuration's name, as its launch configuration or the catalog calls it, or null for neither.
    private static string? NameOf(JsonObject configuration) =>
        configuration["name"] is JsonValue name && name.TryGetValue(out string? text) ? text : MachineCatalog.Find(configuration)?.Label;

    // Builds the machine again. It keeps the old one's display and sound, as the panel keeps them across sessions:
    // its monitor and sound mode where it offers them, unless the setting just changed is that one.
    //
    // The old machine lets go of the recovery journal first, keeping its changed disks and tapes in it, for the new one
    // to open: emptied, when forget says the new machine is another, or as between leaves it, which decides for it
    // while no host has it. A new machine that cannot be built leaves the old one in place, without the journal.
    //
    // A recovery id is another machine's, set aside, whose journal the new machine opens in place of this one's.
    private void Replace(JsonObject configuration, JsonObject? saved, string? changed = null, bool forget = false, Action? between = null, string? recoveryId = null)
    {
        MachineHost before = Host;
        KeptAll = true;

        // A journal another process has had all along is left to it: nothing here empties it or decides for it. One this
        // host let go of, as when it could not take it for the machine's session or a machine that replaced it could
        // not be built, is emptied as the new machine is another.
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

            // A journal emptied for another machine keeps nothing, so its failed last commit says nothing.
            if (before.CloseJournal() is { } note && !forget)
            {
                _outputNotes.Add(note);
                KeptAll = false;
            }

            try
            {
                if (forget) { Forget(); }
                between?.Invoke();
            }
            catch
            {
                if (kept) { _outputNotes.Add(LetGo); }
                throw;
            }

            MachineHost after;
            try
            {
                after = BuildWith(configuration, saved, recoveryId);
            }
            catch
            {
                if (kept) { _outputNotes.Add(LetGo); }
                throw;
            }

            Swap(before, after, changed);
            return;
        }

        Swap(before, BuildWith(configuration, saved, recoveryId), changed);
    }

    // Builds the machine with the journal of another recovery id, when one is given, looking first for a last run of
    // its that did not end cleanly; a machine that cannot be built leaves the id and the offer as they were.
    private MachineHost BuildWith(JsonObject configuration, JsonObject? saved, string? recoveryId)
    {
        if (recoveryId is null) { return Build(configuration, saved); }
        string? previous = _recoveryId;
        JsonObject? crashed = Crashed;
        _recoveryId = _settings.RecoveryId = recoveryId;
        Crashed = RecoveryJournal.Crashed(recoveryId);
        try
        {
            return Build(configuration, saved);
        }
        catch
        {
            _recoveryId = _settings.RecoveryId = previous;
            Crashed = crashed;
            throw;
        }
    }

    // Empties the journal for another machine; what the last run kept is offered no more.
    private void Forget()
    {
        RecoveryJournal.Resolve(new JsonObject { ["id"] = _recoveryId, ["action"] = "discard" });
        Crashed = null;
    }

    // What the window says when the machine left in place has let go of its journal.
    private const string LetGo = "The machine kept in place no longer keeps a recovery journal, so its changed disks and "
        + "tapes are asked about before anything would lose them.";

    // Puts the new machine in the old one's place, with its display and sound.
    private void Swap(MachineHost before, MachineHost after, string? changed)
    {
        after.Speed = before.Speed;
        after.Volume = before.Volume;
        if (changed != "monitor" && after.Screens.Contains(before.Screen)) { after.Screen = before.Screen; }
        if (changed != "sound")
        {
            string mode = before.SoundMode;
            after.SoundMode = after.SoundModes.Contains(mode) ? mode : "speaker";
        }

        Host = after;
        before.Dispose();
        _outputNotes.AddRange(before.OutputNotes);
        Keep();
        OnChanged();
    }

    private void OnChanged() => Changed?.Invoke(this, EventArgs.Empty);

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        try
        {
            if (Host.Running) { Host.SaveRecordings(); }
            Keep();
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // The app is closing; a RAM image that cannot be written now is lost, as a debug session's is.
        }

        Host.Dispose();
    }
}