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
    private static readonly long s_retryTargetBytes = Math.Min(MediaHistory.TargetBytes, 256 * 1024 * 1024L);
    private const int RetryTargetCount = 64;

    private readonly BlockingCollection<Action?> _work = [];
    private readonly Thread _thread;

    // The version each medium was last kept as in each history, so a medium unchanged since is not kept again; only
    // versions the history took are here, and a clear forgets them all.
    private ConditionalWeakTable<IMedium, ConcurrentDictionary<(Guid History, long Version, long Cleared), byte>> _kept = [];
    private readonly ConcurrentDictionary<Guid, long> _clearedKept = [];

    // Versions taken for the history but not yet finished on the keeper's thread. A checkpoint can look again while a
    // large snapshot is being written; it must not enqueue the same full snapshot again.
    private readonly ConditionalWeakTable<IMedium, ConcurrentDictionary<(Guid History, long Version), int>> _inFlight = [];
    private readonly ConditionalWeakTable<IMedium, ConcurrentDictionary<(Guid History, long Version, string Why), int>> _inFlightWhy = [];

    // Failed writes retain their own facts independently of whether the medium is still mounted, or still has this
    // history. In particular, a later Save As cannot make an earlier saved baseline unreachable.
    private readonly ConcurrentDictionary<long, FailedWrite> _retry = [];
    private readonly ConcurrentDictionary<Guid, LastRunWrite> _lastRuns = [];
    private readonly ConcurrentDictionary<
        Guid,
        (long Token, WeakReference<IMedium>? Medium, long? Version, (string Path, string Sha256)? Image)> _unretainedFailures = [];
    private long _retryBytes;

    // Each medium the keeper has seen, which a clear does not forget, so a disk is kept as it went in only once.
    private readonly ConditionalWeakTable<IMedium, object> _seen = [];

    // Each disk the launch built afresh, as a dos launch's or a project target's booted image, whose drive's last run
    // is kept as rebuilt when it changed; any other disk or tape with no image, as one inserted later, is not.
    private readonly ConditionalWeakTable<IMedium, object> _launchBuilt = [];

    // Each history's own choice, as last read or set, so the store is not read for every look.
    private readonly ConcurrentDictionary<Guid, bool?> _own = [];
    private long _thinnedAt = Environment.TickCount64 - (long)s_thinEvery.TotalMilliseconds - 1;
    private int _pending;
    private volatile bool _disposed;
    private readonly object _failureLock = new();
    private readonly object _decisionLock = new();
    private string? _maintenanceFailure;
    private readonly Dictionary<long, string> _writeFailures = [];
    private string? _lookupFailure;
    private string? _writeFailure;
    private long _nextFailure;
    private long _finishFailure;
    private volatile bool _finishTimedOut;
    private readonly Dictionary<Guid, DateTime> _lastCaptured = [];
    private readonly Dictionary<Guid, DateTime> _captureBase = [];
    private readonly Dictionary<Guid, TimeSpan> _captureOffset = [];
    private int _maintenanceQueued;

    /// <summary>
    ///  Gets the immutable outcome captured when <see cref="Finish"/> completed.
    /// </summary>
    internal HistoryFinishOutcome? FinishOutcome { get; private set; }

    /// <summary>
    ///  Starts keeping a machine's history.
    /// </summary>
    /// <param name="recoveryId">The machine's recovery id, which names the history of a disk its launch builds.</param>
    /// <param name="machine">The machine's name, which each version records.</param>
    /// <param name="store">The history store; or null to use the local store.</param>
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
    ///  Gets or sets what is told when a history write fails or succeeds again.
    /// </summary>
    internal Action<string?>? StatusChanged { get; set; }

    /// <summary>
    ///  Gets or sets what is told after a failed write is selected for retry and before it is queued.
    /// </summary>
    internal Action? RetryStaged { get; init; }

    /// <summary>
    ///  Gets or sets what is told after a history write is captured and before it is queued.
    /// </summary>
    internal Action? WriteStaged { get; init; }

    /// <summary>
    ///  Gets or initializes what is called after a retry is stored and before it is marked kept, for tests.
    /// </summary>
    internal Action? RetryCompleting { get; init; }

    /// <summary>
    ///  Gets or initializes what is called immediately before retry handoff takes the decision lock, for tests.
    /// </summary>
    internal Action? RetryHandoffStaged { get; init; }

    /// <summary>
    ///  Gets or initializes what is called before history maintenance, for tests.
    /// </summary>
    internal Action? ThinStaged { get; init; }

    /// <summary>
    ///  Gets or initializes what is called while a checkpoint decision is synchronized, for tests.
    /// </summary>
    internal Action? DecisionStaged { get; init; }

    /// <summary>
    ///  Gets or initializes the maximum retained retry bytes, for tests.
    /// </summary>
    internal long RetryByteLimit { get; init; } = s_retryTargetBytes;

    /// <summary>
    ///  Gets or initializes the maximum retained retry count, for tests.
    /// </summary>
    internal int RetryCountLimit { get; init; } = RetryTargetCount;

    /// <summary>
    ///  Gets or initializes the history size used for maintenance, for tests.
    /// </summary>
    internal long ThinTarget { get; init; } = MediaHistory.TargetBytes;

    /// <summary>
    ///  Records a disk the launch built afresh, before the keeper first looks at it, so that as it is kept as
    ///  <c>built</c> its drive's last run's disk, if that run changed it, is kept as <c>rebuilt</c>.
    /// </summary>
    /// <param name="medium">The disk.</param>
    internal void LaunchBuilt(IMedium medium) => _launchBuilt.AddOrUpdate(medium, medium);

    /// <summary>
    ///  Gets why the last version could not be written, or null when it was.
    /// </summary>
    internal string? Failure
    {
        get
        {
            lock (_failureLock) { return _writeFailure ?? _maintenanceFailure ?? _lookupFailure; }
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
        try
        {
            LookNow(devices, journaled, why);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            // The history is never why the journal or the machine fails: the next look tries again.
            SetLookupFailure(exception.Message);
            return;
        }

        SetLookupFailure(failure: null);
    }

    // Look's work, which may fail on the history's store.
    private void LookNow(IReadOnlyList<IDevice> devices, IReadOnlyList<JournalDisk>? journaled, string why)
    {
        RetryFailed();
        if (_maintenanceFailure is not null) { QueueMaintenance(); }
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
            if (!IsOn(MediaActions.HistoryId(medium, device, RecoveryId))) { return; }

            Guid history = MediaActions.HistoryId(medium, device, RecoveryId);
            lock (_decisionLock)
            {
                bool first = !_seen.TryGetValue(medium, out _);
                if (IsKept(medium, history, medium.Version)) { return; }
                DecisionStaged?.Invoke();
                if (HasRetry(medium, history, medium.Version)) { return; }
                if (why == "checkpoint" && IsInFlight(medium, history, medium.Version)) { return; }
                if (why == "stopped"
                    && _launchBuilt.TryGetValue(medium, out _)
                    && IsInFlight(medium, history, medium.Version, "built"))
                {
                    return;
                }

                if (!first && why == "look") { return; }

                taken.TryGetValue(medium, out JournalDisk? disk);
                if (disk is { Waiting: true }) { return; }
                string reason = !first ? (ejected ? "ejected" : why)
                    : medium.IsDirty ? (MediaActions.IsKept(medium) ? "recovered" : ejected ? "ejected" : why == "look" ? "checkpoint" : why)
                        : MediaActions.Source(medium) is null ? "built" : "inserted";

                MediumSnapshot snapshot = disk?.Snapshot is { } journal && journal.Version == medium.Version ? journal : medium.Snapshot();
                if (first) { _seen.AddOrUpdate(medium, medium); }

                // A disk the launch built afresh is kept after its drive's last run's, if that run changed it.
                if (reason == "built" && _launchBuilt.TryGetValue(medium, out _))
                {
                    LastRun(device, label, history);
                }

                Take(device, medium, label, snapshot, reason, history: history, deduplicate: why == "checkpoint");
            }
        }
    }

    // Keeps the last run's disk of a drive whose launch just built its disk afresh, on the keeper's thread before the
    // build is kept: when the drive's history's newest version is one the last run changed (a checkpoint, or as it
    // stopped), it is taken again as rebuilt, so the history lists it beside the fresh build, and Rebuilt is told.
    private void LastRun(IDevice device, string label, Guid history)
    {
        if (_lastRuns.ContainsKey(history)) { return; }
        long token = Interlocked.Increment(ref _nextFailure);
        LastRunWrite lastRun = new(token, history, device, label, NextCaptured(history));
        Enqueue(RunLastRun, token);

        void RunLastRun()
        {
            try
            {
                PerformLastRun(lastRun);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                RetainLastRun(lastRun, exception.Message);
                throw;
            }
        }
    }

    /// <summary>
    ///  Keeps a disk about to be dropped by a revert, a restore or a discard, under the machine's lock, so Undo and the
    ///  history both have it; one unchanged since it was last kept is in the history already.
    /// </summary>
    /// <param name="device">Its drive.</param>
    /// <param name="medium">The disk.</param>
    /// <param name="label">Its label.</param>
    /// <param name="why"><c>reverted</c>, <c>restored</c>, <c>discarded</c> or <c>rewritten</c>.</param>
    internal void Dropping(IDevice device, IMedium medium, string label, string why)
    {
        if (_disposed) { return; }
        Guid history = MediaActions.HistoryId(medium, device, RecoveryId);
        if (IsKept(medium, history, medium.Version)) { return; }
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
        Take(device, medium, label, snapshot, "saved", source is null ? null : (source.Path, source.Baseline.Sha256));
    }

    /// <summary>
    ///  Records a medium as kept as it is, as a disk a restore made a version the history has.
    /// </summary>
    /// <param name="medium">The medium.</param>
    /// <param name="history">The history the restored version came from.</param>
    internal void Seen(IMedium medium, Guid history)
    {
        _seen.AddOrUpdate(medium, medium);
        Kept(medium, (history, medium.Version, KeptClear(history)));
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
        Take(device, medium, label, version, "saved", source is null ? null : (source.Path, source.Baseline.Sha256), isMedium: false);
    }

    /// <summary>
    ///  Forgets which versions each medium was kept as, as a history is cleared or turned on, so the next checkpoint
    ///  or drop keeps each again, as a checkpoint or a drop rather than as it went in.
    /// </summary>
    /// <param name="history">The history to invalidate, or null to invalidate all histories.</param>
    /// <param name="clearFailed">Whether failed work for the invalidated histories is explicitly cleared.</param>
    internal void Forget(Guid? history = null, bool clearFailed = false)
    {
        if (history is { } id)
        {
            _clearedKept.AddOrUpdate(id, 1, (_, cleared) => cleared + 1);
            if (!clearFailed) { return; }

            foreach (FailedWrite retry in _retry.Values.Where(retry => retry.History == id))
            {
                if (RemoveRetry(retry.Token)) { ClearWriteFailure(retry.Token); }
            }

            if (_lastRuns.TryRemove(id, out LastRunWrite? lastRun))
            {
                ClearWriteFailure(lastRun.Token);
            }

            if (_unretainedFailures.TryRemove(
                id,
                out (long Token, WeakReference<IMedium>? Medium, long? Version, (string Path, string Sha256)? Image) lost))
            {
                ClearWriteFailure(lost.Token);
            }

            return;
        }

        _kept = [];
        _clearedKept.Clear();
        if (clearFailed)
        {
            foreach (long token in _retry.Keys) { RemoveRetry(token); }
            _lastRuns.Clear();
            _unretainedFailures.Clear();
            ClearWriteFailures();
        }
    }

    /// <summary>
    ///  Invalidates deduplication bookkeeping without cancelling accepted history writes.
    /// </summary>
    /// <param name="history">The history whose kept-version state is invalidated.</param>
    internal void ForgetKept(Guid history) => Forget(history);

    /// <summary>
    ///  Deletes a version after work already accepted by the keeper, then cancels only a failed write of that version.
    /// </summary>
    /// <param name="history">The history the version belongs to.</param>
    /// <param name="id">The version id.</param>
    internal void Delete(Guid history, string? id)
    {
        TaskCompletionSource<bool> deleted = new(TaskCreationOptions.RunContinuationsAsynchronously);
        if (!Enqueue(() =>
        {
            try
            {
                Store.Delete(history, id);
                CancelRetry(history, id);
                deleted.SetResult(result: true);
            }
            catch (Exception exception)
            {
                deleted.SetException(exception);
            }
        }))
        {
            Store.Delete(history, id);
            CancelRetry(history, id);
            return;
        }

        deleted.Task.GetAwaiter().GetResult();
    }

    /// <summary>
    ///  Clears this keeper's store after every write queued before the clear, then forgets their bookkeeping. A write
    ///  queued by a later look runs after the clear and can keep a new checkpoint.
    /// </summary>
    /// <param name="history">The history to clear, or null for all histories.</param>
    /// <returns>How many versions the clear removed.</returns>
    internal int Clear(Guid? history)
    {
        TaskCompletionSource<int> cleared = new(TaskCreationOptions.RunContinuationsAsynchronously);
        HashSet<Guid> changed = [];
        if (!Enqueue(() =>
        {
            try
            {
                int count = Store.Clear(history, id => changed.Add(id));
                Forget(history, clearFailed: true);
                cleared.SetResult(count);
            }
            catch (Exception exception)
            {
                foreach (Guid id in changed) { ForgetKept(id); }
                cleared.SetException(exception);
            }
        }))
        {
            HashSet<Guid> directChanged = [];
            int count;
            try
            {
                count = Store.Clear(history, id => directChanged.Add(id));
            }
            catch
            {
                foreach (Guid id in directChanged) { ForgetKept(id); }
                throw;
            }

            Forget(history, clearFailed: true);
            return count;
        }

        return cleared.Task.GetAwaiter().GetResult();
    }

    /// <summary>
    ///  Waits for the versions taken so far to be written as the session ends, without waiting for maintenance.
    /// </summary>
    /// <param name="timeout">How long to wait.</param>
    /// <returns>True when every version was written in time.</returns>
    internal bool Finish(TimeSpan timeout)
    {
        if (_disposed) { return true; }
        QueueMaintenance();
        long deadline = Environment.TickCount64 + (long)timeout.TotalMilliseconds;
        while (Volatile.Read(ref _pending) > 0 && Environment.TickCount64 < deadline) { Thread.Sleep(10); }
        bool done = Volatile.Read(ref _pending) == 0;
        string? finishFailure = null;
        if (!done)
        {
            string failure = $"history writes did not finish within {timeout.TotalSeconds:0.###} seconds as the machine stopped";
            finishFailure = failure;
            lock (_failureLock)
            {
                _finishTimedOut = true;
                _finishFailure = Interlocked.Increment(ref _nextFailure);
            }

            SetWriteFailure(_finishFailure, failure);
        }

        lock (_failureLock)
        {
            FinishOutcome = new(done, done ? _writeFailure ?? _lookupFailure : finishFailure);
        }

        if (!done && Volatile.Read(ref _pending) == 0)
        {
            ClearWriteFailure(_finishFailure);
        }

        Dispose();
        return done;
    }

    /// <summary>
    ///  Waits for the accepted writes and any queued maintenance, as the tests do.
    /// </summary>
    internal void Flush()
    {
        while (Volatile.Read(ref _pending) > 0 || Volatile.Read(ref _maintenanceQueued) != 0) { Thread.Sleep(5); }
    }

    /// <summary>
    ///  Stops the keeper's thread once its work is done.
    /// </summary>
    /// <param name="disposing">Whether called from <see cref="IDisposable.Dispose"/>.</param>
    protected override void Dispose(bool disposing)
    {
        _disposed = true;
        if (disposing) { _work.CompleteAdding(); }
    }

    // Writes the version on the keeper's thread when its history is on, and only then records it as kept.
    private void Take(
        IDevice device,
        IMedium medium,
        string label,
        MediumSnapshot snapshot,
        string why,
        (string, string)? image = null,
        bool isMedium = true,
        bool deduplicate = false,
        Guid? history = null)
    {
        Guid id = history ?? MediaActions.HistoryId(medium, device, RecoveryId);
        if (!IsOn(id)) { return; }

        DiskSource? source = MediaActions.Source(medium);

        // A disk as it went in is the image as read, which thinning keeps while it is the image's baseline.
        image ??= why == "inserted" && source is not null ? (source.Path, source.Baseline.Sha256) : null;
        HistoryVersion facts = new("", id, When: default, why, "", "", WriteProtected: false, 0, [])
        {
            Machine = Machine,
            Drive = device.Id,
            Disk = label,
            Image = image,
        };

        string type = medium.GetType().Name;
        (Guid History, long Version, long Cleared) key = (id, snapshot.Version, KeptClear(id));
        (Guid History, long Version) retryKey = (id, snapshot.Version);
        DateTime captured = NextCaptured(id);
        ConcurrentDictionary<(Guid History, long Version), int> inFlight = _inFlight.GetValue(medium, _ => []);
        (Guid History, long Version, string Why) inFlightWhyKey = (id, snapshot.Version, why);
        ConcurrentDictionary<(Guid History, long Version, string Why), int> inFlightWhy = _inFlightWhy.GetValue(medium, _ => []);
        if (deduplicate)
        {
            if (!inFlight.TryAdd(retryKey, 1)) { return; }
            AddInFlight(inFlightWhy, inFlightWhyKey);
        }
        else
        {
            AddInFlight(inFlight, retryKey);
            AddInFlight(inFlightWhy, inFlightWhyKey);
        }

        long token = Interlocked.Increment(ref _nextFailure);
        FailedWrite write = new(token, id, type, medium, snapshot, why, facts, retryKey, isMedium, captured);
        WriteStaged?.Invoke();
        bool queued;
        if (facts.Image is { } imageFacts)
        {
            queued = Store.ReserveAssociation(
                id,
                imageFacts.Path,
                order =>
                {
                    write.AssociationOrder = order;
                    return Enqueue(Write, token);
                }) != 0;
        }
        else
        {
            queued = Enqueue(Write, token);
        }

        if (!queued)
        {
            Volatile.Write(ref write.Pending, 0);
            RemoveInFlight(inFlight, retryKey);
            RemoveInFlight(inFlightWhy, inFlightWhyKey);
        }

        void Write()
        {
            try
            {
                if (write.AssociationOrder != 0) { Store.AssociationReserved(); }

                ResolveCaptured(write);
                bool allowPredecessorDedup = !HasPendingEarlier(id, write.Captured);
                Store.Add(
                    id,
                    type,
                    snapshot,
                    why,
                    facts,
                    write.Captured,
                    allowPredecessorDedup,
                    associationOrder: write.AssociationOrder
                );

                // A version written over the image, not taken of the disk, says nothing of what the disk is.
                lock (_decisionLock)
                {
                    if (isMedium) { Kept(medium, key); }
                    RemoveRetry(token);
                    ClearUnretainedVersion(id, medium, snapshot.Version, facts.Image);
                    RemoveInFlight(inFlight, retryKey);
                    RemoveInFlight(inFlightWhy, inFlightWhyKey);
                }

                ClearWriteFailure(token);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                lock (_decisionLock)
                {
                    RetainRetry(write, exception.Message);
                    RemoveInFlight(inFlight, retryKey);
                    RemoveInFlight(inFlightWhy, inFlightWhyKey);
                }

                throw;
            }
            finally
            {
                if (!_retry.ContainsKey(token)) { ReleaseAssociation(write); }
                Volatile.Write(ref write.Pending, 0);
            }

            if (ThinStaged is not null
                || _maintenanceFailure is not null
                || Environment.TickCount64 - _thinnedAt > s_thinEvery.TotalMilliseconds)
            {
                QueueMaintenance();
            }
        }
    }

    private void Thin()
    {
        try
        {
            _thinnedAt = Environment.TickCount64;
            bool force = ThinStaged is not null;
            if (!force && !Store.ThinDue(s_thinEvery))
            {
                SetMaintenanceFailure(failure: null);
                return;
            }

            ThinStaged?.Invoke();
            HashSet<(Guid Medium, string Id)> protectedVersions = [];
            foreach (LastRunWrite lastRun in _lastRuns.Values)
            {
                List<HistoryVersion> versions = Store.Versions(lastRun.History, strict: true);
                if (lastRun.SourceId is { } sourceId)
                {
                    HistoryVersion? source = versions.FirstOrDefault(version => version.Id == sourceId);
                    if (source is not null) { protectedVersions.Add((source.Medium, source.Id)); }
                }
                else if (!lastRun.CaptureResolved)
                {
                    foreach (HistoryVersion version in versions)
                    {
                        protectedVersions.Add((version.Medium, version.Id));
                    }
                }
                else if (versions.FirstOrDefault(version => version.When <= lastRun.Captured) is { } eligible)
                {
                    protectedVersions.Add((eligible.Medium, eligible.Id));
                }
            }

            if (force) { Store.Thin(ThinTarget, protectedVersions); }
            else { Store.ThinIfDue(ThinTarget, protectedVersions, s_thinEvery); }
            SetMaintenanceFailure(failure: null);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            SetMaintenanceFailure(exception.Message);
        }
    }

    private void QueueMaintenance()
    {
        if (Interlocked.CompareExchange(ref _maintenanceQueued, 1, 0) != 0) { return; }
        try
        {
            // Wake the writer for a due check without adding to the writes that Stop waits for.
            _work.Add(item: null);
        }
        catch (InvalidOperationException)
        {
            Volatile.Write(ref _maintenanceQueued, 0);
        }
    }

    private bool HasPendingEarlier(Guid history, DateTime captured) =>
        _retry.Values.Any(retry => retry.History == history && retry.Captured < captured);

    private bool IsKept(IMedium medium, Guid history, long version)
    {
        if (!_kept.TryGetValue(medium, out ConcurrentDictionary<(Guid History, long Version, long Cleared), byte>? kept))
        {
            return false;
        }

        return kept.ContainsKey((history, version, KeptClear(history)));
    }

    private long KeptClear(Guid history) => _clearedKept.TryGetValue(history, out long cleared) ? cleared : 0;

    private void Kept(IMedium medium, (Guid History, long Version, long Cleared) key) =>
        _kept.GetValue(medium, _ => []).TryAdd(key, 0);

    private bool HasRetry(IMedium medium, Guid history, long version) =>
        _retry.Values.Any(retry =>
        {
            return retry.IsMedium
                && retry.History == history
                && retry.Snapshot.Version == version
                && retry.Medium.TryGetTarget(out IMedium? retained)
                && ReferenceEquals(retained, medium);
        });

    private void RetryFailed()
    {
        List<(DateTime Captured, FailedWrite? Write, LastRunWrite? LastRun)> operations = [];
        foreach (FailedWrite retry in _retry.Values)
        {
            if (Interlocked.CompareExchange(ref retry.Pending, 1, 0) != 0) { continue; }
            operations.Add((retry.Captured, retry, null));
        }

        foreach (LastRunWrite lastRun in _lastRuns.Values)
        {
            if (Interlocked.CompareExchange(ref lastRun.Pending, 1, 0) != 0) { continue; }
            operations.Add((lastRun.Captured, null, lastRun));
        }

        foreach ((DateTime _, FailedWrite? write, LastRunWrite? lastRun) in operations.OrderBy(operation => operation.Captured))
        {
            RetryStaged?.Invoke();
            if (write is not null)
            {
                if (!Enqueue(() => Retry(write), write.Token))
                {
                    Volatile.Write(ref write.Pending, 0);
                }
            }
            else if (lastRun is not null && !Enqueue(() => RetryLastRun(lastRun), lastRun.Token))
            {
                Volatile.Write(ref lastRun.Pending, 0);
            }
        }
    }

    private bool IsInFlight(IMedium medium, Guid history, long version)
    {
        if (!_inFlight.TryGetValue(medium, out ConcurrentDictionary<(Guid History, long Version), int>? pending))
        {
            return false;
        }

        return pending.ContainsKey((history, version));
    }

    private bool IsInFlight(IMedium medium, Guid history, long version, string why)
    {
        return _inFlightWhy.TryGetValue(
            medium,
            out ConcurrentDictionary<(Guid History, long Version, string Why), int>? pending)
            && pending.ContainsKey((history, version, why));
    }

    private void Retry(FailedWrite retry)
    {
        Interlocked.Exchange(ref retry.Pending, 1);
        try
        {
            if (!_retry.TryGetValue(retry.Token, out FailedWrite? current)
                || !ReferenceEquals(current, retry))
            {
                return;
            }

            DateTime captured = retry.Captured;
            ResolveCaptured(retry);
            captured = retry.Captured;
            bool allowPredecessorDedup = !HasPendingEarlier(retry.History, captured);
            Store.Add(
                retry.History,
                retry.Type,
                retry.Snapshot,
                retry.Why,
                retry.Facts,
                captured,
                allowPredecessorDedup,
                associationOrder: retry.AssociationOrder
            );

            RetryCompleting?.Invoke();
            RetryHandoffStaged?.Invoke();
            lock (_decisionLock)
            {
                if (retry.IsMedium
                    && retry.Medium.TryGetTarget(out IMedium? medium))
                {
                    Kept(medium, (retry.Key.History, retry.Key.Version, KeptClear(retry.History)));
                }

                RemoveRetry(retry.Token);
            }

            ClearWriteFailure(retry.Token);
        }
        finally
        {
            Volatile.Write(ref retry.Pending, 0);
        }
    }

    private void RetryLastRun(LastRunWrite lastRun)
    {
        try
        {
            if (!_lastRuns.TryGetValue(lastRun.History, out LastRunWrite? current)
                || !ReferenceEquals(current, lastRun))
            {
                return;
            }

            PerformLastRun(lastRun);
            ClearLastRun(lastRun);
        }
        finally
        {
            Volatile.Write(ref lastRun.Pending, 0);
        }
    }

    private void PerformLastRun(LastRunWrite lastRun)
    {
        ResolveCaptured(lastRun);
        List<HistoryVersion> versions = Store.Versions(lastRun.History, strict: true);
        HistoryVersion? newest;
        if (lastRun.SourceId is { } source)
        {
            newest = versions.FirstOrDefault(version => version.Id == source);
        }
        else
        {
            newest = versions.FirstOrDefault(version => version.When <= lastRun.Captured);
        }

        HistoryVersion? changed = newest;
        if (changed?.Why is not ("checkpoint" or "stopped")) { changed = null; }

        DateTime? at = lastRun.Captured;
        if (changed is null)
        {
            return;
        }

        lastRun.SourceId = changed.Id;
        HistoryVersion? rebuilt = Store.AddAgain(changed, "rebuilt", at);
        if (rebuilt is null)
        {
            throw new InvalidDataException(
                "The last run's history snapshot is missing a part, so it could not be rebuilt.");
        }

        if (lastRun.Device.TryGetTarget(out IDevice? device))
        {
            Rebuilt?.Invoke(device, lastRun.Label, rebuilt);
        }
    }

    private void ClearLastRun(LastRunWrite lastRun)
    {
        if (_lastRuns.TryGetValue(lastRun.History, out LastRunWrite? current)
            && ReferenceEquals(current, lastRun)
            && _lastRuns.TryRemove(lastRun.History, out _))
        {
            ClearWriteFailure(lastRun.Token);
        }
    }

    private static void AddInFlight<TKey>(
        ConcurrentDictionary<TKey, int> pending,
        TKey key) where TKey : notnull
    {
        pending.AddOrUpdate(key, 1, (_, count) => count + 1);
    }

    private static void RemoveInFlight<TKey>(
        ConcurrentDictionary<TKey, int> pending,
        TKey key) where TKey : notnull
    {
        while (pending.TryGetValue(key, out int count))
        {
            if (count == 1 && pending.TryRemove(key, out _)) { return; }
            if (pending.TryUpdate(key, count - 1, count)) { return; }
        }
    }

    private bool Enqueue(Action work, long failureToken = 0)
    {
        Interlocked.Increment(ref _pending);
        try
        {
            _work.Add(Queued);
            return true;

            void Queued()
            {
                if (failureToken == 0)
                {
                    work();
                    return;
                }

                try
                {
                    work();
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
                {
                    if (!IsUnretained(failureToken) && !HasWriteFailure(failureToken))
                    {
                        SetWriteFailure(failureToken, exception.Message);
                    }
                }
            }
        }
        catch (InvalidOperationException)
        {
            // The keeper has finished: the session's end has written what it will.
            Interlocked.Decrement(ref _pending);
            return false;
        }
    }

    // The keeper's thread: each piece of work in turn, a failure said in Failure and the next tried.
    private void Write()
    {
        foreach (Action? work in _work.GetConsumingEnumerable())
        {
            try
            {
                work?.Invoke();
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                SetFailure(exception.Message);
            }
            finally
            {
                if (work is not null && Interlocked.Decrement(ref _pending) == 0 && _finishTimedOut)
                {
                    ClearWriteFailure(_finishFailure);
                }
            }

            // Service maintenance only after the accepted writes have drained.
            if (Volatile.Read(ref _pending) == 0 && Volatile.Read(ref _maintenanceQueued) != 0)
            {
                try
                {
                    Thin();
                }
                finally
                {
                    Volatile.Write(ref _maintenanceQueued, 0);
                }
            }
        }

        foreach (long token in _retry.Keys) { RemoveRetry(token); }
    }

    private void SetFailure(string failure) => SetWriteFailure(Interlocked.Increment(ref _nextFailure), failure);

    private void SetWriteFailure(long token, string failure)
    {
        NotifyFailure(() =>
        {
            _writeFailures[token] = failure;
            _writeFailure = string.Join("; ", _writeFailures.Values);
        });
    }

    private void ClearWriteFailure(long token)
    {
        NotifyFailure(() =>
        {
            _writeFailures.Remove(token);
            _writeFailure = _writeFailures.Count == 0 ? null : string.Join("; ", _writeFailures.Values);
        });
    }

    private void ClearWriteFailures()
    {
        NotifyFailure(() =>
        {
            _writeFailures.Clear();
            _writeFailure = null;
        });
    }

    private void SetLookupFailure(string? failure) => NotifyFailure(() => _lookupFailure = failure);

    private void SetMaintenanceFailure(string? failure) =>
        NotifyFailure(() => _maintenanceFailure = failure);

    private DateTime NextCaptured(Guid history)
    {
        lock (_failureLock)
        {
            DateTime now = Store.Now;
            DateTime last = _lastCaptured.GetValueOrDefault(history);
            long milliseconds = now.Ticks - (now.Ticks % TimeSpan.TicksPerMillisecond);
            DateTime captured = new(milliseconds, now.Kind);
            if (last >= captured) { captured = last.AddMilliseconds(1); }
            _captureBase.TryAdd(history, captured);
            _lastCaptured[history] = captured;
            return captured;
        }
    }

    private void ResolveCaptured(FailedWrite write)
    {
        if (write.CaptureResolved) { return; }
        TimeSpan offset = CaptureOffset(write.History);
        write.Captured = OffsetCaptured(write.Captured, offset);
        write.CaptureResolved = true;
    }

    private void ResolveCaptured(LastRunWrite write)
    {
        if (write.CaptureResolved) { return; }
        TimeSpan offset = CaptureOffset(write.History);
        write.Captured = OffsetCaptured(write.Captured, offset);
        write.CaptureResolved = true;
    }

    private TimeSpan CaptureOffset(Guid history)
    {
        lock (_failureLock)
        {
            if (_captureOffset.TryGetValue(history, out TimeSpan existing)) { return existing; }
        }

        DateTime baseCapture;
        lock (_failureLock) { baseCapture = _captureBase[history]; }
        DateTime? persisted = Store.NewestCaptured(history);
        TimeSpan offset = persisted is { } captured
            && captured >= baseCapture
            && captured < HistoryVersion.Latest.AddMilliseconds(-1)
                ? captured.AddMilliseconds(1) - baseCapture
                : TimeSpan.Zero;

        lock (_failureLock)
        {
            if (_captureOffset.TryGetValue(history, out TimeSpan existing)) { return existing; }
            _captureOffset[history] = offset;
            return offset;
        }
    }

    private static DateTime OffsetCaptured(DateTime captured, TimeSpan offset) =>
        offset > DateTime.MaxValue - captured ? captured : captured.Add(offset);

    private void RetainRetry(FailedWrite retry, string failure)
    {
        List<long> supersededFailures = [];
        if (retry.Why is "checkpoint")
        {
            foreach (FailedWrite superseded in _retry.Values.Where(candidate => Superseded(candidate, retry)))
            {
                if (RemoveRetry(superseded.Token)) { supersededFailures.Add(superseded.Token); }
            }
        }

        NotifyFailure(() =>
        {
            foreach (long superseded in supersededFailures) { _writeFailures.Remove(superseded); }
            _retry[retry.Token] = retry;
            Interlocked.Add(ref _retryBytes, retry.Snapshot.Image.Length);
            _writeFailures[retry.Token] = failure;
            _writeFailure = string.Join("; ", _writeFailures.Values);
        });

        while (!WithinRetryLimit)
        {
            FailedWrite? checkpoint = OldestCheckpoint();
            if (checkpoint is not null)
            {
                RemoveRetry(checkpoint.Token);
                LoseRetry(checkpoint);
                continue;
            }

            LastRunWrite? lastRun = _lastRuns.Values.OrderBy(candidate => candidate.Captured).FirstOrDefault();
            if (lastRun is not null)
            {
                _lastRuns.TryRemove(lastRun.History, out _);
                LoseRetry(lastRun.Token, lastRun.History, "rebuilt", medium: null, version: null);
                continue;
            }

            FailedWrite? explicitWrite = _retry.Values.OrderBy(candidate => candidate.Captured).FirstOrDefault();
            if (explicitWrite is null) { break; }
            RemoveRetry(explicitWrite.Token);
            LoseRetry(explicitWrite);
        }
    }

    private void RetainLastRun(LastRunWrite lastRun, string failure)
    {
        _lastRuns[lastRun.History] = lastRun;
        SetWriteFailure(lastRun.Token, failure);
        FailedWrite? checkpoint = OldestCheckpoint();
        while (!WithinRetryLimit && checkpoint is not null)
        {
            RemoveRetry(checkpoint.Token);
            LoseRetry(checkpoint);
            checkpoint = OldestCheckpoint();
        }

        while (!WithinRetryLimit)
        {
            LastRunWrite? old = _lastRuns.Values.OrderBy(candidate => candidate.Captured).FirstOrDefault();
            if (old is null) { break; }
            _lastRuns.TryRemove(old.History, out _);
            LoseRetry(old.Token, old.History, "rebuilt", medium: null, version: null);
        }
    }

    private FailedWrite? OldestCheckpoint()
    {
        FailedWrite? oldest = null;
        foreach (FailedWrite candidate in _retry.Values)
        {
            if (candidate.Why is "checkpoint"
                && (oldest is null || candidate.Captured < oldest.Captured))
            {
                oldest = candidate;
            }
        }

        return oldest;
    }

    private bool WithinRetryLimit
    {
        get
        {
            return Volatile.Read(ref _retryBytes) <= RetryByteLimit
                && _retry.Count + _lastRuns.Count <= RetryCountLimit;
        }
    }

    private void LoseRetry(FailedWrite retry) =>
        LoseRetry(
            retry.Token,
            retry.History,
            retry.Why,
            retry.Medium.TryGetTarget(out IMedium? medium) ? new WeakReference<IMedium>(medium) : null,
            retry.Snapshot.Version,
            retry.Facts.Image);

    private void LoseRetry(
        long token,
        Guid history,
        string why,
        WeakReference<IMedium>? medium,
        long? version,
        (string Path, string Sha256)? image = null)
    {
        if (_unretainedFailures.TryGetValue(
            history,
            out (long Token, WeakReference<IMedium>? Medium, long? Version, (string Path, string Sha256)? Image) previous))
        {
            ClearWriteFailure(previous.Token);
        }

        _unretainedFailures[history] = (token, medium, version, image);
        SetWriteFailure(token,
            $"a failed {why} history snapshot exceeded the retry retention limit and will not be retried");
    }

    private void ClearUnretainedVersion(
        Guid history,
        IMedium medium,
        long version,
        (string Path, string Sha256)? image)
    {
        if (_unretainedFailures.TryGetValue(
                history,
                out (long Token, WeakReference<IMedium>? Medium, long? Version, (string Path, string Sha256)? Image) failure)
            && failure.Version == version
            && failure.Image == image
            && failure.Medium?.TryGetTarget(out IMedium? failed) == true
            && ReferenceEquals(failed, medium)
            && _unretainedFailures.TryRemove(
                history,
                out (long Token, WeakReference<IMedium>? Medium, long? Version, (string Path, string Sha256)? Image) _))
        {
            ClearWriteFailure(failure.Token);
        }
    }

    private bool IsUnretained(long token) => _unretainedFailures.Values.Any(failure => failure.Token == token);

    private bool HasWriteFailure(long token)
    {
        lock (_failureLock) { return _writeFailures.ContainsKey(token); }
    }

    private static bool Superseded(FailedWrite candidate, FailedWrite retry)
    {
        if (candidate.Why is not "checkpoint"
            || candidate.History != retry.History
            || !candidate.IsMedium
            || !candidate.Medium.TryGetTarget(out IMedium? medium)
            || !retry.Medium.TryGetTarget(out IMedium? same))
        {
            return false;
        }

        return ReferenceEquals(medium, same);
    }

    private bool RemoveRetry(long token)
    {
        if (!_retry.TryRemove(token, out FailedWrite? retry)) { return false; }
        Interlocked.Add(ref _retryBytes, -retry.Snapshot.Image.Length);
        ReleaseAssociation(retry);
        return true;
    }

    private void ReleaseAssociation(FailedWrite write)
    {
        if (write.AssociationOrder != 0 && write.Facts.Image is { } image)
        {
            Store.ReleaseAssociation(write.History, image.Path, write.AssociationOrder);
        }
    }

    private void CancelRetry(Guid history, string? id)
    {
        DateTime? captured = HistoryVersion.TimeOf(id);
        if (captured is null) { return; }

        List<long> cancelled = [];
        lock (_decisionLock)
        {
            foreach (FailedWrite retry in _retry.Values.Where(retry =>
                retry.History == history && retry.CaptureResolved && retry.Captured == captured))
            {
                if (!RemoveRetry(retry.Token)) { continue; }
                if (retry.IsMedium && retry.Medium.TryGetTarget(out IMedium? medium))
                {
                    Kept(medium, (retry.Key.History, retry.Key.Version, KeptClear(retry.History)));
                }

                cancelled.Add(retry.Token);
            }
        }

        foreach (long token in cancelled) { ClearWriteFailure(token); }
    }

    private void NotifyFailure(Action change)
    {
        lock (_failureLock)
        {
            string? before = _writeFailure ?? _maintenanceFailure ?? _lookupFailure;
            change();
            string? after = _writeFailure ?? _maintenanceFailure ?? _lookupFailure;
            if (after != before) { StatusChanged?.Invoke(after); }
        }
    }

}