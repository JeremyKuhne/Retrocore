// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  Keeps a running machine's changed disks and tapes in its recovery journal: a checkpoint every 30 seconds, and one
///  as soon as the machine ejects a disk, each taking its snapshots under the machine's lock and committing them off
///  the machine's thread, one checkpoint at a time. The debug host and Retrocore Desktop both keep their machines'
///  journals with it.
/// </summary>
/// <remarks>
///  <para>
///   A checkpoint waits for a drive that is writing, for up to five seconds while the machine runs, looking every 50
///   milliseconds and letting the machine run between looks; then, or at once when the machine is stopped, it takes the
///   disk as it is, marked as caught mid-write. The disks that can be kept meanwhile are committed without waiting, so
///   a disk the machine ejected waits for no other drive.
///  </para>
/// </remarks>
internal sealed class JournalCheckpoints : DisposableBase
{
    // How long a checkpoint waits for a drive that is writing to stop, and how often it looks meanwhile.
    private const int IdleWaitMilliseconds = 5000;
    private const int IdleLookMilliseconds = 50;

    private readonly Timer _timer;
    private readonly CheckpointLook _underMachine;
    private readonly Action<RecoveryJournal> _kept;
    private readonly Lock _checkpointing = new();

    // Whether a checkpoint is asked for, as the timer or the machine's own eject asks, until one starts after it.
    private int _wanted;
    private volatile bool _disposed;
    private bool _historyFinished;

    /// <summary>
    ///  Starts checkpointing a machine into its journal.
    /// </summary>
    /// <param name="journal">The machine's journal, taken for its session.</param>
    /// <param name="underMachine">Runs a look at the machine under its lock.</param>
    /// <param name="kept">
    ///  Called after each commit, whether or not it went through, off the machine's thread: the host tells its client
    ///  how its drives are kept, and says when the journal cannot be written (<see cref="RecoveryJournal.Failure"/>).
    /// </param>
    /// <param name="history">The history keeper, or null for the journal's own.</param>
    internal JournalCheckpoints(RecoveryJournal journal, CheckpointLook underMachine, Action<RecoveryJournal> kept, HistoryKeeper? history = null)
    {
        Journal = journal;
        History = history ?? new(journal.Id, journal.Name);
        _underMachine = underMachine;
        _kept = kept;
        _timer = new(_ => Checkpoint(), state: null, IntervalMilliseconds, IntervalMilliseconds);
    }

    /// <summary>
    ///  Gets how often a machine's changed disks are kept: every 30 seconds, or as <c>RETROCORE_CHECKPOINT_SECONDS</c>
    ///  says, as the tests that end a host without stopping it do.
    /// </summary>
    internal static int IntervalMilliseconds { get; } =
        int.TryParse(Environment.GetEnvironmentVariable("RETROCORE_CHECKPOINT_SECONDS"), out int seconds) && seconds > 0
            ? seconds * 1000
            : 30_000;

    /// <summary>
    ///  Gets how often a machine's changed disks are kept, as <see cref="MediaActions.Recovery"/> takes it.
    /// </summary>
    internal static TimeSpan Interval => TimeSpan.FromMilliseconds(IntervalMilliseconds);

    /// <summary>
    ///  Gets the journal the machine is kept in.
    /// </summary>
    internal RecoveryJournal Journal { get; }

    /// <summary>
    ///  Gets what keeps the machine's media history, from the same looks at the machine as its checkpoints.
    /// </summary>
    internal HistoryKeeper History { get; }

    /// <summary>
    ///  Gets why the history could not finish as the machine stopped, separately from the journal's failure.
    /// </summary>
    internal string? HistoryFailure { get; private set; }

    /// <summary>
    ///  Takes the last checkpoint's disks, under the machine's lock, as the machine stops: every changed disk whole, as
    ///  a checkpoint still being written may drop a snapshot this one would reuse; and keeps each changed one in the
    ///  history as the session left it.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <returns>The disks for the journal's last commit.</returns>
    internal List<JournalDisk> Last(IReadOnlyList<IDevice> devices)
    {
        List<JournalDisk> disks = MediaActions.Journal(devices, Journal, whole: true);
        History.Look(devices, disks, "stopped");
        return disks;
    }

    /// <summary>
    ///  Gets whether the machine ejected a disk the host has not kept yet, which a checkpoint keeps at once
    ///  (<see cref="Soon"/>).
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <returns>True when one did.</returns>
    internal static bool HasEjected(IReadOnlyList<IDevice> devices)
    {
        for (int index = 0; index < devices.Count; index++)
        {
            if (devices[index] is IEjectingSlot { HasEjected: true }) { return true; }
        }

        return false;
    }

    /// <summary>
    ///  Keeps the machine's changed disks in its journal now, on this thread. One checkpoint runs at a time, from taking
    ///  its snapshots to committing them, so an older one never commits after a newer; one asked for while another runs
    ///  follows it, on the thread running that one.
    /// </summary>
    internal void Checkpoint()
    {
        Volatile.Write(ref _wanted, 1);
        do
        {
            if (!_checkpointing.TryEnter()) { return; }
            try
            {
                while (Interlocked.Exchange(ref _wanted, 0) == 1) { Once(); }
            }
            finally
            {
                _checkpointing.Exit();
            }
        }
        while (Volatile.Read(ref _wanted) == 1);
    }

    /// <summary>
    ///  Keeps the machine's changed disks now, and returns once they are committed: a checkpoint already running on
    ///  another thread is waited for, and this one follows it.
    /// </summary>
    internal void CheckpointAndWait()
    {
        _checkpointing.Enter();
        try
        {
            // Any checkpoint asked for until now is this one.
            Volatile.Write(ref _wanted, 0);
            Once();
        }
        finally
        {
            _checkpointing.Exit();
        }

        if (Volatile.Read(ref _wanted) == 1) { Checkpoint(); }
    }

    /// <summary>
    ///  Keeps the machine's changed disks soon, off the machine's thread, as the machine ejects a disk.
    /// </summary>
    internal void Soon() => ThreadPool.QueueUserWorkItem(_ => Checkpoint());

    /// <summary>
    ///  Keeps the machine's changed disks one last time and closes the journal as cleanly ended, as the machine stops:
    ///  every changed disk whole, as a checkpoint still being written may drop a snapshot this one would reuse.
    /// </summary>
    /// <param name="devices">The machine's devices, or null when it has none left to keep.</param>
    /// <exception cref="IOException">
    ///  The journal could not be written; it keeps the disks as of its last commit.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal void Close(IReadOnlyList<IDevice>? devices)
    {
        Dispose();
        try
        {
            Journal.Commit(devices is null ? [] : Last(devices), close: true);
        }
        finally
        {
            FinishHistory();
        }
    }

    /// <summary>
    ///  Waits for the history's last writes and remembers any failure or timeout for the host to tell separately.
    /// </summary>
    /// <param name="timeout">How long to wait, or null for the normal stop timeout.</param>
    /// <returns>The history failure, or null when it finished.</returns>
    internal string? FinishHistory(TimeSpan? timeout = null)
    {
        if (_historyFinished) { return HistoryFailure; }
        _historyFinished = true;
        if (History.Finish(timeout ?? FinishTimeout)) { return null; }
        HistoryFailure = History.Failure is { } failure
            ? $"The media history could not be written as the machine stopped: {failure}"
            : "The media history did not finish writing before the machine stopped.";

        return HistoryFailure;
    }

    /// <summary>
    ///  Gets how long a stop waits for the history's last versions to be written.
    /// </summary>
    internal static TimeSpan FinishTimeout { get; } = TimeSpan.FromSeconds(10);

    /// <summary>
    ///  Stops taking checkpoints; one already running finishes, and the journal stays open.
    /// </summary>
    /// <param name="disposing">Whether called from <see cref="IDisposable.Dispose"/>.</param>
    protected override void Dispose(bool disposing)
    {
        _disposed = true;
        if (disposing) { _timer.Dispose(); }
    }

    // One checkpoint. A disk whose drive is writing waits for it to stop, while the machine runs, for up to five
    // seconds; then, or at once when the machine is stopped, it is taken as it is, marked as caught mid-write.
    private void Once()
    {
        long deadline = Environment.TickCount64 + IdleWaitMilliseconds;
        for (bool first = true; ; first = false)
        {
            if (_disposed) { return; }
            try
            {
                List<JournalDisk>? disks = _underMachine((devices, running) =>
                {
                    List<JournalDisk> taken = MediaActions.Journal(devices, Journal, idle: running && Environment.TickCount64 < deadline);
                    History.Look(devices, taken, "checkpoint");
                    return taken;
                });

                if (disks is null) { return; }
                bool waiting = disks.Any(disk => disk.Waiting);
                if (first || disks.Any(disk => disk.Snapshot is not null))
                {
                    try
                    {
                        Journal.Commit(disks);
                    }
                    finally
                    {
                        _kept(Journal);
                    }
                }

                if (!waiting) { return; }
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // The previous commit stands; the next checkpoint tries again, and the drives say they are behind.
                return;
            }
            catch (Exception exception) when (exception is ObjectDisposedException or InvalidOperationException)
            {
                // The session is ending or between machines, which keeps the journal itself.
                return;
            }

            Thread.Sleep(IdleLookMilliseconds);
        }
    }
}
