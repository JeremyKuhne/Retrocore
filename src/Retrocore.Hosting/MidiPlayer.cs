// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.ComponentModel;
using System.Diagnostics;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  Plays what a machine's MIDI OUT sends on a device of the host's, in the machine's time.
/// </summary>
/// <remarks>
///  <para>
///   A machine runs in slices, each faster than the time that it stands for, so its messages come in bunches. Each is
///   held until as long after the last as it was in the machine. A machine that gets far ahead, as one that runs
///   faster than its clock does, or falls behind, has its time counted again from there.
///  </para>
///  <para>
///   <see cref="Send"/> and <see cref="Silence"/> are for the thread that runs the machine. A thread of the player's
///   own waits and sends, as a device can take its time over a message. It also ends the notes of a machine whose time
///   stands still, as one that is stopped in the debugger.
///  </para>
///  <para>
///   The thread and the device are left until <see cref="Prepare"/> or the first message that isn't a clock, as many a
///   device serves one program at a time: a machine that is off, or whose card no program uses, doesn't hold it, nor does
///   the next machine miss it while the last one still has it. A device that can't be opened is tried again now and
///   then, and what it would have played is lost.
///  </para>
/// </remarks>
internal sealed class MidiPlayer : DisposableBase
{
    /// <summary>
    ///  The seconds that the first message waits, which takes up the bunches after it.
    /// </summary>
    internal const double Delay = 0.03;

    private const double LongestWait = 0.1;
    private const double StandstillSeconds = 0.25;
    private const int PollMilliseconds = 50;

    private const double RetrySeconds = 2;

    private readonly Func<IMidiPort> _open;
    private readonly Func<double> _machineSeconds;
    private readonly MidiMessageParser _parser;
    private readonly Queue<(double Due, byte[]? Message)> _queue = [];
    private readonly Lock _gate = new();
    private readonly AutoResetEvent _wake = new(initialState: false);
    private Thread? _thread;
    private IMidiPort? _port;
    private double _retryAt;
    private readonly bool[,] _notes = new bool[16, 128];
    private int _usedChannels;
    private double _offset;
    private volatile bool _isStopping;
    private volatile string? _error;

    /// <summary>
    ///  Creates the player.
    /// </summary>
    /// <param name="open">
    ///  Opens the device, which the player disposes, or throws a <see cref="Win32Exception"/>.
    /// </param>
    /// <param name="machineSeconds">Gets the machine's time, from any thread.</param>
    internal MidiPlayer(Func<IMidiPort> open, Func<double> machineSeconds)
    {
        _open = open;
        _machineSeconds = machineSeconds;
        _parser = new(message =>
        {
            // The unit sends its clock with no program asking for it, which is no reason to take the device.
            if (_thread is not null || message is not [0xF8]) { Enqueue(message); }
        });
    }

    /// <summary>
    ///  Gets why the device couldn't be opened, or null.
    /// </summary>
    internal string? Error => _error;

    /// <summary>
    ///  Opens the device ahead of the first message, as that can take a third of a second.
    /// </summary>
    internal void Prepare()
    {
        if (_thread is null) { Enqueue([]); }
    }

    /// <summary>
    ///  Takes a byte that MIDI OUT has sent.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void Send(byte value) => _parser.Add(value);

    /// <summary>
    ///  Ends every note that plays, after what was sent before.
    /// </summary>
    internal void Silence()
    {
        _parser.Clear();
        if (_thread is not null) { Enqueue(message: null); }
    }

    private static double Now => (double)Stopwatch.GetTimestamp() / Stopwatch.Frequency;

    private void Enqueue(byte[]? message)
    {
        double now = Now;
        double machine = _machineSeconds();
        double due = machine + _offset;
        if (due < now || due > now + LongestWait)
        {
            due = now + Delay;
            _offset = due - machine;
        }

        lock (_gate) { _queue.Enqueue((due, message)); }
        if (_thread is null)
        {
            _thread = new(Run) { IsBackground = true, Name = "MIDI out", Priority = ThreadPriority.AboveNormal };
            _thread.Start();
        }

        _wake.Set();
    }

    private void Run()
    {
        using FineTimer timer = new();
        double machine = _machineSeconds();
        double movedAt = Now;
        while (!_isStopping)
        {
            (double Due, byte[]? Message) next;
            bool hasNext;
            lock (_gate) { hasNext = _queue.TryPeek(out next); }
            double now = Now;
            if (hasNext && next.Due <= now)
            {
                lock (_gate) { _queue.Dequeue(); }
                if (next.Message is { } message) { Play(message); }
                else { EndNotes(); }
                continue;
            }

            double time = _machineSeconds();
            if (time != machine)
            {
                machine = time;
                movedAt = now;
            }
            else if (!hasNext && now - movedAt > StandstillSeconds)
            {
                EndNotes();
            }

            // Short waits need the finer timer only while there is something to play.
            timer.SetRunning(hasNext);
            _wake.WaitOne(hasNext ? Math.Clamp((int)((next.Due - now) * 1000), 1, PollMilliseconds) : PollMilliseconds);
        }

        EndNotes();
        _port?.Dispose();
    }

    private bool IsOpen()
    {
        if (_port is not null) { return true; }
        double now = Now;
        if (now < _retryAt) { return false; }
        try
        {
            _port = _open();
            _error = null;
            return true;
        }
        catch (Win32Exception exception)
        {
            _error = exception.Message;
            _retryAt = now + RetrySeconds;
            return false;
        }
    }

    private void Play(byte[] message)
    {
        if (!IsOpen() || message.Length == 0) { return; }
        if (message[0] < 0xF0)
        {
            int channel = message[0] & 0x0F;
            _usedChannels |= 1 << channel;
            if ((message[0] & 0xE0) == 0x80)
            {
                _notes[channel, message[1]] = (message[0] & 0x10) != 0 && message[2] != 0;
            }
        }

        _port?.Send(message);
    }

    // Lets the sustain pedals go too, which would hold the notes.
    private void EndNotes()
    {
        if (_port is not { } port) { return; }
        for (int channel = 0; channel < 16; channel++)
        {
            if ((_usedChannels & (1 << channel)) == 0) { continue; }
            port.Send([(byte)(0xB0 | channel), 0x40, 0]);
            for (int note = 0; note < 128; note++)
            {
                if (!_notes[channel, note]) { continue; }
                _notes[channel, note] = false;
                port.Send([(byte)(0x80 | channel), (byte)note, 0x40]);
            }

            port.Send([(byte)(0xB0 | channel), 0x7B, 0]);
        }

        _usedChannels = 0;
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _isStopping = true;
        _wake.Set();
        _thread?.Join();
        _wake.Dispose();
    }
}
