// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

// MIDI OUT: running status, and exclusive messages, which nothing but real-time bytes may come into.
public sealed partial class Mpu401
{
    // Where an exclusive message comes from.
    private const int FromHost = 0;
    private const int FromMidiIn = 1;
    private const int NoExclusive = -1;

    // The messages that may go without their status before it is sent again.
    private const int LongestStatusRun = 7;

    private readonly Queue<byte> _transmit = [];
    private readonly Queue<byte> _transmitRealTime = [];

    // What waits for the exclusive message on MIDI OUT to end: other messages, and the other source's exclusive ones.
    private readonly Queue<List<byte>> _waitingMessages = [];
    private readonly Queue<byte>[] _waitingExclusives = [new(), new()];
    private readonly bool[] _openExclusives = new bool[2];
    private int _exclusiveSource = NoExclusive;

    private byte _outputStatus;
    private int _statusRun;

    private void ResetTransmitter()
    {
        _transmit.Clear();
        ResetExclusives();
    }

    // Leaves only what is ready to go to MIDI OUT.
    private void ResetExclusives()
    {
        _transmitRealTime.Clear();
        _waitingMessages.Clear();
        foreach (Queue<byte> waiting in _waitingExclusives) { waiting.Clear(); }
        Array.Clear(_openExclusives);
        _exclusiveSource = NoExclusive;
        _outputStatus = 0;
        _statusRun = 0;
    }

    private bool IsExclusiveOpen(int source) => _openExclusives[source];

    // Sends a message that isn't exclusive. MIDI OUT leaves out a voice message's status that is the same as the last.
    private void Transmit(List<byte> message)
    {
        if (_exclusiveSource != NoExclusive)
        {
            _waitingMessages.Enqueue(message);
            return;
        }

        bool isVoice = message[0] < 0xF0;
        bool isRunning = isVoice && message[0] == _outputStatus && _statusRun < LongestStatusRun;
        _statusRun = isRunning ? _statusRun + 1 : 0;
        for (int index = isRunning ? 1 : 0; index < message.Count; index++) { _transmit.Enqueue(message[index]); }
        _outputStatus = isVoice ? message[0] : (byte)0;
    }

    // Sends a byte of an exclusive message.
    private void TransmitExclusive(int source, byte value, bool isLast)
    {
        _openExclusives[source] = !isLast;
        if (_exclusiveSource == NoExclusive) { _exclusiveSource = source; }
        if (_exclusiveSource != source)
        {
            _waitingExclusives[source].Enqueue(value);
            return;
        }

        _transmit.Enqueue(value);
        _outputStatus = 0;
        if (!isLast) { return; }

        // The other source's come next, and if its last isn't whole yet, the rest goes on waiting.
        int other = 1 - source;
        while (_waitingExclusives[other].TryDequeue(out byte waiting)) { _transmit.Enqueue(waiting); }
        _exclusiveSource = _openExclusives[other] ? other : NoExclusive;
        while (_exclusiveSource == NoExclusive && _waitingMessages.TryDequeue(out List<byte>? message))
        {
            Transmit(message);
        }
    }

    private void SendRealTime(byte value)
    {
        if (_sendsRealTime) { _transmitRealTime.Enqueue(value); }
    }
}
