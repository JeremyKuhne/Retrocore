// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
/// </remarks>
internal sealed class MidiPlayer : DisposableBase
{
    /// <summary>
    ///  The seconds that a message waits, which takes up the bunches.
    /// </summary>
    internal const double Delay = 0.03;

    private const double LongestWait = 0.1;
    private const double StandstillSeconds = 0.25;
    private const int PollMilliseconds = 50;

    private readonly IMidiPort _port;
    private readonly Func<double> _machineSeconds;
    private readonly MidiMessageParser _parser;
    private readonly Queue<(double Due, byte[]? Message)> _queue = [];
    private readonly Lock _gate = new();
    private readonly AutoResetEvent _wake = new(initialState: false);
    private readonly Thread _thread;
    private readonly bool[,] _notes = new bool[16, 128];
    private int _usedChannels;
    private double _offset;
    private volatile bool _isStopping;

    /// <summary>
    ///  Creates the player and starts its thread.
    /// </summary>
    /// <param name="port">The device, which the player disposes.</param>
    /// <param name="machineSeconds">Gets the machine's time, from any thread.</param>
    internal MidiPlayer(IMidiPort port, Func<double> machineSeconds)
    {
        _port = port;
        _machineSeconds = machineSeconds;
        _parser = new(message => Enqueue(message));
        _thread = new(Run) { IsBackground = true, Name = "MIDI out", Priority = ThreadPriority.AboveNormal };
        _thread.Start();
    }

    /// <summary>
    ///  Gets the device's name.
    /// </summary>
    internal string Name => _port.Name;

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
        Enqueue(message: null);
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
    }

    private void Play(byte[] message)
    {
        if (message[0] < 0xF0)
        {
            int channel = message[0] & 0x0F;
            _usedChannels |= 1 << channel;
            if ((message[0] & 0xE0) == 0x80)
            {
                _notes[channel, message[1]] = (message[0] & 0x10) != 0 && message[2] != 0;
            }
        }

        _port.Send(message);
    }

    // Lets the sustain pedals go too, which would hold the notes.
    private void EndNotes()
    {
        for (int channel = 0; channel < 16; channel++)
        {
            if ((_usedChannels & (1 << channel)) == 0) { continue; }
            _port.Send([(byte)(0xB0 | channel), 0x40, 0]);
            for (int note = 0; note < 128; note++)
            {
                if (!_notes[channel, note]) { continue; }
                _notes[channel, note] = false;
                _port.Send([(byte)(0x80 | channel), (byte)note, 0x40]);
            }

            _port.Send([(byte)(0xB0 | channel), 0x7B, 0]);
        }

        _usedChannels = 0;
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _isStopping = true;
        _wake.Set();
        _thread.Join();
        _port.Dispose();
        _wake.Dispose();
    }
}
