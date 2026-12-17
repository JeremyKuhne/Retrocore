// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Collections.Concurrent;
using System.Runtime.CompilerServices;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  Takes a running machine's media versions into the media history (<see cref="MediaHistory"/>): each disk or tape as
///  it goes in, at each checkpoint that changed it, as the session stops, before a revert, a restore or a discard
///  drops it, as the machine ejects it, and after each save. Only a machine that keeps a recovery journal for its
///  session has one, so the off machine, which only looks at its journal, never adds to the history.
/// </summary>
/// <remarks>
///  <para>
///   Snapshots are taken under the machine's lock, as the checkpoints' are, and written to the store on a thread of
///   the keeper's own, one at a time and in order, so the machine waits only for the snapshot and, the first time it
///   sees a medium, a look in the store for its image's history; the session's end waits for the writes.
///  </para>
/// </remarks>
internal sealed class HistoryKeeper : DisposableBase
{
    // How often the history is thinned while a machine runs.
    private static readonly TimeSpan s_thinEvery = TimeSpan.FromMinutes(10);

    private readonly BlockingCollection<Action> _work = [];
    private readonly Thread _thread;
    private readonly object _state = new();
    private readonly List<HistorySnapshotWork> _snapshots = [];

    // The version each medium was last kept as in the history, so a medium unchanged since is not kept again; only
    // versions the history took are here, and a clear forgets them all.
    private readonly ConditionalWeakTable<IMedium, StrongBox<long>> _kept = [];

    // Each medium the keeper has seen, which a clear does not forget, so a disk is kept as it went in only once.
    private readonly ConditionalWeakTable<IMedium, object> _seen = [];

    // Each disk the launch built afresh, as a dos launch's or a project target's booted image, whose drive's last run
    // is kept as rebuilt when it changed; any other disk or tape with no image, as one inserted later, is not.
    private readonly ConditionalWeakTable<IMedium, object> _launchBuilt = [];

    // Each history's own choice, as last read or set, so the store is not read for every look.
    private readonly ConcurrentDictionary<Guid, bool?> _own = [];
    private long _thinnedAt = Environment.TickCount64;
    private int _pending;
    private volatile bool _disposed;
    private string? _lookFailure;
    private string? _otherFailure;
    private volatile string? _failure;

    /// <summary>
    ///  Starts keeping a machine's history.
    /// </summary>
    /// <param name="recoveryId">The machine's recovery id, which names the history of a disk its launch builds.</param>
    /// <param name="machine">The machine's name, which each version records.</param>
    /// <param name="store">The store to write to, or null for the host's.</param>
    internal HistoryKeeper(string? recoveryId, string? machine, MediaHistory? store = null)
    {
        RecoveryId = recoveryId;
        Machine = machine;
        Store = store ?? new();
        _thread = new(Write) { IsBackground = true, Name = "Media history" };
        _thread.Start();
    }

    /// <summary>
    ///  Gets the machine's recovery id.
    /// </summary>
    internal string? RecoveryId { get; }

    /// <summary>
    ///  Gets the machine's name.
    /// </summary>
    internal string? Machine { get; }

    /// <summary>
    ///  Gets the store the versions go to.
    /// </summary>
    internal MediaHistory Store { get; }

    /// <summary>
    ///  Gets or sets what is told, on the keeper's thread, when a launch rebuilt a built disk the last run changed: its
    ///  drive, the label of the fresh build, and the last run's disk as the history now keeps it, as <c>rebuilt</c>.
    /// </summary>
    internal Action<IDevice, string, HistoryVersion>? Rebuilt { get; set; }

    /// <summary>
    ///  Gets or initializes a test barrier after a snapshot is added and before the keeper records it.
    /// </summary>
    internal Action<HistoryVersion?>? Added { get; init; }

    /// <summary>
    ///  Records a disk the launch built afresh, before the keeper first looks at it, so that as it is kept as
    ///  <c>built</c> its drive's last run's disk, if that run changed it, is kept as <c>rebuilt</c>.
    /// </summary>
    /// <param name="medium">The disk.</param>
    internal void LaunchBuilt(IMedium medium) => _launchBuilt.AddOrUpdate(medium, medium);

    /// <summary>
    ///  Gets why a history operation could not be written, until that operation succeeds; a different operation's
    ///  success does not clear it.
    /// </summary>
    internal string? Failure => _failure;

    /// <summary>
    ///  Gets why a history's snapshots could not be written, or a failure that applies to every history.
    /// </summary>
    /// <param name="history">The history's id.</param>
    /// <returns>The failure, or null.</returns>
    internal string? FailureOf(Guid history)
    {
        lock (_state)
        {
            return _snapshots.FirstOrDefault(work => work.History == history && work.Failure is not null)?.Failure
                ?? _lookFailure
                ?? _otherFailure;
        }
    }

    /// <summary>
    ///  Gets whether a history is kept: the disk's own choice, or the setting.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <returns>True when it is.</returns>
    internal bool IsOn(Guid medium) => Own(medium) ?? MediaHistory.Enabled;

    /// <summary>
    ///  Gets a history's own choice of whether it is kept, or null to follow the setting.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <returns>The choice.</returns>
    internal bool? Own(Guid medium) => _own.GetOrAdd(medium, Store.OwnChoice);

    /// <summary>
    ///  Records a history's own choice, as the drive's <c>history</c> action sets it.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="own">The choice, or null to follow the setting.</param>
    internal void Chose(Guid medium, bool? own) => _own[medium] = own;

    /// <summary>
    ///  Looks at the machine's media, under the machine's lock: a disk or tape seen for the first time is kept as it
    ///  went in, and at a checkpoint or as the session stops, each one changed since it was last kept.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <param name="journaled">
    ///  What the checkpoint just took for the journal, whose snapshots are kept rather than taken again; or null.
    /// </param>
    /// <param name="why">
    ///  <c>look</c>, after the person or the launch changed the media, which keeps only media seen for the first time;
    ///  <c>checkpoint</c>; or <c>stopped</c>.
    /// </param>
    internal void Look(IReadOnlyList<IDevice> devices, IReadOnlyList<JournalDisk>? journaled = null, string why = "look")
    {
        if (_disposed) { return; }
        Retry();
        try
        {
            LookNow(devices, journaled, why);
            lock (_state)
            {
                _lookFailure = null;
                UpdateFailure();
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            // The history is never why the journal or the machine fails: the next look tries again.
            lock (_state)
            {
                _lookFailure = exception.Message;
                UpdateFailure();
            }
        }
    }

    // Look's work, which may fail on the history's store.
    private void LookNow(IReadOnlyList<IDevice> devices, IReadOnlyList<JournalDisk>? journaled, string why)
    {
        Dictionary<IMedium, JournalDisk> taken = [with(ReferenceEqualityComparer.Instance)];
        foreach (JournalDisk disk in journaled ?? [])
        {
            if (disk.Disk is { } medium) { taken[medium] = disk; }
        }

        foreach (IDevice device in devices)
        {
            MediaActions.KeepHistory(device, this);
            if (device is IMediumSlot { Medium: { } medium } && device.Media is { } media)
            {
                Consider(device, medium, media.Label, ejected: false);
            }

            foreach (KeptDisk kept in MediaActions.Ejected(device))
            {
                Consider(device, kept.Medium, kept.Label, ejected: true);
            }
        }

        void Consider(IDevice device, IMedium medium, string label, bool ejected)
        {
            // A disk whose history is off is not kept: turned on, it is kept at the next checkpoint as it is then.
            bool first = !_seen.TryGetValue(medium, out _);
            if (!IsOn(MediaActions.HistoryId(medium, device, RecoveryId)))
            {
                _seen.AddOrUpdate(medium, medium);
                return;
            }

            _kept.TryGetValue(medium, out StrongBox<long>? last);
            if (last is not null && last.Value == medium.Version) { return; }
            if (!first && why == "look") { return; }

            taken.TryGetValue(medium, out JournalDisk? disk);
            if (disk is { Waiting: true }) { return; }
            string reason = !first ? (ejected ? "ejected" : why)
                : medium.IsDirty ? (MediaActions.IsKept(medium) ? "recovered" : ejected ? "ejected" : why == "look" ? "checkpoint" : why)
                    : MediaActions.Source(medium) is null ? "built" : "inserted";

            MediumSnapshot snapshot = disk?.Snapshot is { } journal && journal.Version == medium.Version ? journal : medium.Snapshot();
            _seen.AddOrUpdate(medium, medium);

            // A disk the launch built afresh is kept after its drive's last run's, if that run changed it.
            if (reason == "built" && _launchBuilt.TryGetValue(medium, out _))
            {
                LastRun(device, label, MediaActions.HistoryId(medium, device, RecoveryId));
            }

            Take(device, medium, label, snapshot, reason);
        }
    }

    // Keeps the last run's disk of a drive whose launch just built its disk afresh, on the keeper's thread before the
    // build is kept: when the drive's history's newest version is one the last run changed (a checkpoint, or as it
    // stopped), it is taken again as rebuilt, so the history lists it beside the fresh build, and Rebuilt is told.
    private void LastRun(IDevice device, string label, Guid history) => Enqueue(() =>
    {
        if (Store.Versions(history).FirstOrDefault() is not { Why: "checkpoint" or "stopped" } changed) { return; }
        if (Store.AddAgain(changed, "rebuilt") is { } rebuilt) { Rebuilt?.Invoke(device, label, rebuilt); }
    });

    /// <summary>
    ///  Keeps a disk about to be dropped by a revert, a restore or a discard, under the machine's lock, so Undo and the
    ///  history both have it; one unchanged since it was last kept is in the history already.
    /// </summary>
    /// <param name="device">Its drive.</param>
    /// <param name="medium">The disk.</param>
    /// <param name="label">Its label.</param>
    /// <param name="why"><c>reverted</c>, <c>restored</c> or <c>discarded</c>.</param>
    internal void Dropping(IDevice device, IMedium medium, string label, string why)
    {
        if (_disposed) { return; }
        if (_kept.TryGetValue(medium, out StrongBox<long>? last) && last.Value == medium.Version) { return; }
        Retry();
        Take(device, medium, label, medium.Snapshot(), why);
    }

    /// <summary>
    ///  Keeps what a save wrote, as the version the image now matches.
    /// </summary>
    /// <param name="device">The disk's drive.</param>
    /// <param name="medium">The disk.</param>
    /// <param name="label">Its label.</param>
    /// <param name="snapshot">The snapshot the save encoded.</param>
    /// <param name="source">
    ///  The image it now comes from, which the version matches; or null for a lossy save, whose file is not the disk.
    /// </param>
    internal void Saved(IDevice device, IMedium medium, string label, MediumSnapshot snapshot, DiskSource? source)
    {
        if (_disposed) { return; }
        Retry();
        Take(device, medium, label, snapshot, "saved", source is null ? null : (source.Path, source.Baseline.Sha256));
    }

    /// <summary>
    ///  Records a medium as kept as it is, as a disk a restore made a version the history has.
    /// </summary>
    /// <param name="medium">The medium.</param>
    internal void Seen(IMedium medium)
    {
        _seen.AddOrUpdate(medium, medium);
        lock (_state) { _kept.AddOrUpdate(medium, new StrongBox<long>(medium.Version)); }
    }

    /// <summary>
    ///  Keeps a version written over a disk's image (Restore to Image) as the one the image now matches.
    /// </summary>
    /// <param name="device">The disk's drive.</param>
    /// <param name="medium">The disk, which is not that version.</param>
    /// <param name="label">Its label.</param>
    /// <param name="version">The version's snapshot.</param>
    /// <param name="source">The image as written, or null for a lossy write, whose file is not the version.</param>
    internal void Restored(IDevice device, IMedium medium, string label, MediumSnapshot version, DiskSource? source)
    {
        if (_disposed) { return; }
        Retry();
        Take(device, medium, label, version, "saved", source is null ? null : (source.Path, source.Baseline.Sha256), isMedium: false);
    }

    /// <summary>
    ///  Forgets which versions each medium was kept as, as a history is cleared or turned on, so the next checkpoint
    ///  or drop keeps each again, as a checkpoint or a drop rather than as it went in.
    /// </summary>
    /// <param name="history">The history to forget, or null for all of them.</param>
    /// <param name="cancelPending">Whether queued or failed snapshots of a cleared history must not be written.</param>
    internal void Forget(Guid? history = null, bool cancelPending = false)
    {
        lock (_state)
        {
            _kept.Clear();
            if (cancelPending)
            {
                Cancel(history);
            }

            UpdateFailure();
        }
    }

    /// <summary>
    ///  Clears a history while the keeper's writer is ordered with it, so a snapshot publishing at the same time
    ///  cannot repopulate the cleared history.
    /// </summary>
    /// <param name="history">The history to clear, or null for all of them.</param>
    /// <param name="clear">Clears the store while the keeper is held.</param>
    /// <returns>How many versions went.</returns>
    internal int Clear(Guid? history, Func<int> clear)
    {
        lock (_state)
        {
            int cleared = clear();
            _kept.Clear();
            Cancel(history);
            UpdateFailure();
            return cleared;
        }
    }

    private void Cancel(Guid? history)
    {
        foreach (HistorySnapshotWork work in _snapshots.Where(work => history is null || work.History == history))
        {
            work.Cancelled = true;
        }

        _snapshots.RemoveAll(work => work.Cancelled);
    }

    /// <summary>
    ///  Queues each failed snapshot again, in its original order; a failure stays visible until its retry succeeds.
    /// </summary>
    /// <param name="history">The history to retry, or null for all of them.</param>
    /// <returns>The number queued.</returns>
    internal int Retry(Guid? history = null)
    {
        lock (_state)
        {
            if (_disposed) { return 0; }
            int queued = 0;
            foreach (HistorySnapshotWork work in _snapshots.Where(work => work.Failure is not null
                && !work.Queued
                && (history is null || work.History == history)))
            {
                Queue(work);
                queued++;
            }

            return queued;
        }
    }

    /// <summary>
    ///  Waits for the versions taken so far to be written, and thins the history, as the session ends.
    /// </summary>
    /// <param name="timeout">How long to wait.</param>
    /// <returns>True when every version was written in time and the history had no failure.</returns>
    internal bool Finish(TimeSpan timeout)
    {
        if (_disposed) { return Volatile.Read(ref _pending) == 0 && Failure is null; }
        Retry();
        Enqueue(Thin);
        long deadline = Environment.TickCount64 + (long)timeout.TotalMilliseconds;
        bool done;
        lock (_state)
        {
            while (_pending != 0 && Environment.TickCount64 < deadline)
            {
                Monitor.Wait(_state, TimeSpan.FromMilliseconds(Math.Max(1, deadline - Environment.TickCount64)));
            }

            done = _pending == 0;
        }

        Dispose();
        return done && Failure is null;
    }

    /// <summary>
    ///  Waits for the versions taken so far to be written, as the tests do.
    /// </summary>
    internal void Flush()
    {
        lock (_state)
        {
            while (_pending != 0) { Monitor.Wait(_state); }
        }
    }

    /// <summary>
    ///  Stops the keeper's thread once its work is done.
    /// </summary>
    /// <param name="disposing">Whether called from <see cref="IDisposable.Dispose"/>.</param>
    protected override void Dispose(bool disposing)
    {
        lock (_state)
        {
            _disposed = true;
            if (disposing) { _work.CompleteAdding(); }
        }
    }

    // Queues the immutable snapshot and records the medium as kept only when the store has accepted it.
    private void Take(
        IDevice device,
        IMedium medium,
        string label,
        MediumSnapshot snapshot,
        string why,
        (string, string)? image = null,
        bool isMedium = true)
    {
        Guid history = MediaActions.HistoryId(medium, device, RecoveryId);
        if (!IsOn(history)) { return; }

        DiskSource? source = MediaActions.Source(medium);

        // A disk as it went in is the image as read, which thinning keeps while it is the image's baseline.
        image ??= why == "inserted" && source is not null ? (source.Path, source.Baseline.Sha256) : null;
        HistoryVersion facts = new("", history, When: default, why, "", "", WriteProtected: false, 0, [])
        {
            Machine = Machine,
            Drive = device.Id,
            Disk = label,
            Image = image,
        };

        string type = medium.GetType().Name;
        lock (_state)
        {
            if (_disposed) { return; }
            if (isMedium
                && _snapshots.FirstOrDefault(work => !work.Cancelled
                    && work.History == history
                    && ReferenceEquals(work.Medium, medium)
                    && work.IsMedium
                    && work.Snapshot.Version == snapshot.Version
                    && work.Why == why
                    && work.Facts.Image == image) is { } pending)
            {
                if (pending.Failure is not null && !pending.Queued) { Queue(pending); }
                return;
            }

            HistorySnapshotWork work = new(history, medium, type, snapshot, why, facts, isMedium);
            _snapshots.Add(work);
            Queue(work);
        }
    }

    private void Queue(HistorySnapshotWork work)
    {
        work.Queued = true;
        Enqueue(() => Write(work));
    }

    private void Write(HistorySnapshotWork work)
    {
        HistoryVersion? version = null;
        string? published = null;
        try
        {
            lock (_state)
            {
                if (work.Cancelled) { return; }
                foreach (HistorySnapshotWork earlier in _snapshots)
                {
                    if (ReferenceEquals(earlier, work)) { break; }
                    if (earlier.History == work.History)
                    {
                        work.Deferred = true;
                        return;
                    }
                }

                work.Deferred = false;
            }

            version = Store.Add(work.History, work.Type, work.Snapshot, work.Why, work.Facts, added => published = added.Id);
            Added?.Invoke(version);
            lock (_state)
            {
                if (work.Cancelled) { return; }
                if (work.IsMedium && (!_kept.TryGetValue(work.Medium, out StrongBox<long>? last) || last.Value < work.Snapshot.Version))
                {
                    _kept.AddOrUpdate(work.Medium, new StrongBox<long>(work.Snapshot.Version));
                }

                _snapshots.Remove(work);
                UpdateFailure();
                if (_snapshots.FirstOrDefault(next => next.Deferred && next.History == work.History) is { } deferred)
                {
                    Queue(deferred);
                }
            }

            if (Environment.TickCount64 - _thinnedAt > s_thinEvery.TotalMilliseconds)
            {
                try
                {
                    Thin();
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
                {
                    lock (_state)
                    {
                        _otherFailure = exception.Message;
                        UpdateFailure();
                    }
                }
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            lock (_state)
            {
                if (work.Cancelled) { return; }
                work.Failure = exception.Message;
                UpdateFailure();
            }
        }
        finally
        {
            lock (_state) { work.Queued = false; }
            if (work.Cancelled && published is not null) { Store.DeleteIfPresent(work.History, published); }
        }
    }

    private void Thin()
    {
        Store.Thin(MediaHistory.TargetBytes);
        _thinnedAt = Environment.TickCount64;
        lock (_state)
        {
            _otherFailure = null;
            UpdateFailure();
        }
    }

    private void Enqueue(Action work)
    {
        lock (_state)
        {
            if (_disposed) { return; }
            _pending++;
            try
            {
                _work.Add(work);
            }
            catch (InvalidOperationException)
            {
                // The keeper has finished: the session's end has written what it will.
                Complete();
            }
        }
    }

    private void Complete()
    {
        lock (_state)
        {
            _pending--;
            if (_pending == 0) { Monitor.PulseAll(_state); }
        }
    }

    private void UpdateFailure() =>
        _failure = _snapshots.FirstOrDefault(work => work.Failure is not null)?.Failure ?? _lookFailure ?? _otherFailure;

    // The keeper's thread: each piece of work in turn, a failure said in Failure and the next tried.
    private void Write()
    {
        foreach (Action work in _work.GetConsumingEnumerable())
        {
            try
            {
                work();
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                lock (_state)
                {
                    _otherFailure = exception.Message;
                    UpdateFailure();
                }
            }
            finally
            {
                Complete();
            }
        }
    }

}
