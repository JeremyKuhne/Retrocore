// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

// Playing the tracks, the conductor, and the clocks: sections 3, 4, 5.4 and 7 of the manual.
public sealed partial class Mpu401
{
    private const int Tracks = 8;
    private const byte TimingOverflow = 0xF8;
    private const byte MeasureEnd = 0xF9;
    private const byte DataEnd = 0xFC;
    private const byte ClockToHost = 0xFD;
    private const byte ConductorRequest = 0xF9;
    private const byte LongestTime = 240;
    private const int ConductorBit = 1 << Tracks;

    private readonly Track[] _tracks = [.. Enumerable.Range(0, Tracks).Select(_ => new Track())];
    private readonly ReferenceTable[] _tables = [new(), new(), new(), new()];

    private long _tempoClockAt = Never;
    private long _tempoRemainder;
    private int _chosenTracks;

    // Those that play, those that have ended, and those that wait to ask, with a bit for the conductor in the last.
    private int _playingTracks;
    private int _endedTracks;
    private int _requests;
    private bool _isPlaying;
    private bool _isMidiRunning;

    private int _conductorCounter;
    private byte? _conductorCommand;
    private byte _conductorValue;

    // A command to send a message, whose bytes the next request asks for.
    private byte? _conductorMessage;
    private bool _hasConductorEnded;

    // The clock's divisions since the last MIDI clock, MIDI clocks since the last beat, and beats since the measure's
    // start.
    private int _divisions;
    private int _midiClocks;
    private int _beats;
    private int _clockToHost;
    private int _stoppedClockToHost;

    private void ResetSequencer()
    {
        ResetSettings();
        foreach (Track track in _tracks)
        {
            track.Clear();
            track.InputStatus = 0;
        }

        for (int index = 0; index < _tables.Length; index++)
        {
            _tables[index].Clear();
            _tables[index].Channel = index;
            _tables[index].IsOn = true;
        }

        _chosenTracks = _playingTracks = _endedTracks = _requests = 0;
        _isPlaying = _isMidiRunning = false;
        ClearConductor();
        ClearMeasure();
        _tempoRemainder = 0;
        SetTempoClock();
    }

    private void ClearConductor()
    {
        _conductorCounter = 0;
        _conductorCommand = _conductorMessage = null;
        _hasConductorEnded = false;
    }

    private void ClearMeasure() => _divisions = _midiClocks = _beats = _clockToHost = _stoppedClockToHost = 0;

    private void ClearPlayCounters()
    {
        foreach (Track track in _tracks) { track.Clear(); }
        ClearConductor();
        ForgetRequests();
        _playingTracks = _chosenTracks;
        _endedTracks = 0;
        ClearStoppedMeasure();
    }

    // A continue goes on from the start of a measure.
    private void ClearStoppedMeasure()
    {
        if (!_isMidiRunning) { _midiClocks = _beats = 0; }
    }

    private void ClearPlayMap()
    {
        TurnNotesOff();
        foreach (Track track in _tracks) { track.Clear(); }
        Array.Clear(_programs);

        // While playing, a track that has lost what it was to play asks for more.
        if (_isPlaying) { FireIdleTracks(); }
    }

    // What was asked for the tracks isn't expected any more.
    private void ForgetRequests()
    {
        _requests = 0;
        LinkedListNode<Expected>? node = _expected.First;
        while (node is not null)
        {
            LinkedListNode<Expected>? next = node.Next;
            if (node.Value.IsRequested) { _expected.Remove(node); }
            node = next;
        }
    }

    private void SetMidiRunning(bool starts, bool continues)
    {
        if (_isMidiRunning && !starts) { _stoppedClockToHost = _clockToHost; }
        if (!_isMidiRunning && continues) { _clockToHost = _stoppedClockToHost; }
        _isMidiRunning = starts;
        SendRealTime((byte)(!starts ? 0xFC : continues ? 0xFB : 0xFA));
        if (!starts) { return; }
        if (!continues) { ClearMeasure(); }
        if (_isStandingBy) { BeginRecording(); }
    }

    private void StartPlaying()
    {
        // Tracks that are chosen while others play wait for the play counters to be cleared.
        if (!_isPlaying) { _playingTracks = _chosenTracks; }
        _isPlaying = true;
        FireIdleTracks();
    }

    // Fires the tracks that count no time and haven't asked for anything yet.
    private void FireIdleTracks()
    {
        for (int index = 0; index < Tracks; index++)
        {
            if ((_playingTracks & ~_endedTracks & (1 << index)) != 0
                && _tracks[index].Counter == 0
                && !IsAsking(index, ExpectedKind.TrackMessage))
            {
                Fire(index);
            }
        }

        if (_hasConductor
            && !_hasConductorEnded
            && _conductorCounter == 0
            && !IsAsking(Tracks, ExpectedKind.ConductorCommand))
        {
            FireConductor();
        }

        SendRequest();
    }

    private bool IsAsking(int index, ExpectedKind kind) =>
        (_requests & (1 << index)) != 0
            || _expected.Any(expected => expected.Kind == kind && expected.Number == index);

    private void StopPlaying()
    {
        _isPlaying = false;

        // A track that was asking has nothing to play, and asks again if playing goes on.
        ForgetRequests();
        TurnNotesOff();
        Array.Clear(_programs);
    }

    // Does what a track's time has come for, and asks for what comes next.
    private void Fire(int index)
    {
        Track track = _tracks[index];
        byte[]? message = track.Message;
        byte mark = track.Mark;
        track.Clear();
        if (message is not null) { SendVoice([.. message]); }
        if (mark == MeasureEnd) { _midiClocks = _beats = 0; }
        if (mark == DataEnd)
        {
            _endedTracks |= 1 << index;
            if ((_playingTracks & ~_endedTracks) == 0) { SendToHost(DataEnd); }
            return;
        }

        _requests |= 1 << index;
    }

    private void FireConductor()
    {
        byte? command = _conductorCommand;
        _conductorCommand = null;
        if (command == DataEnd)
        {
            _hasConductorEnded = true;
            return;
        }

        // It asks before its command runs, which may be one that starts playing.
        _requests |= ConductorBit;

        // A message to send comes with the next request, before the next command.
        if (command is >= 0xD0 and <= 0xDF) { _conductorMessage = command; }
        else if (command == MeasureEnd) { _midiClocks = _beats = 0; }
        else if (command is { } other and < 0xF0) { Execute(other, _conductorValue); }
    }

    // One request goes out at a time, and the next once the host has sent everything that it owes.
    private void SendRequest()
    {
        if (!_isPlaying || _requests == 0) { return; }
        if (_expected.Count != 0) { return; }
        int index = int.TrailingZeroCount(_requests);
        _requests &= _requests - 1;
        bool isConductor = index == Tracks;
        SendToHost(isConductor ? ConductorRequest : (byte)(0xF0 + index));
        if (isConductor && _conductorMessage is { } message && ExpectedFor(message) is { } data)
        {
            data.IsRequested = true;
            _expected.AddLast(data);
        }

        if (isConductor) { _conductorMessage = null; }
        ExpectedKind kind = isConductor ? ExpectedKind.ConductorCommand : ExpectedKind.TrackMessage;
        _expected.AddLast(new Expected(kind, index) { IsRequested = true });
    }

    private void TakeTrackByte(int index, List<byte> bytes)
    {
        Track track = _tracks[index];
        if (bytes[0] >= LongestTime)
        {
            // An overflow counts the longest time, and then asks again.
            track.Clear();
            track.Counter = LongestTime;
        }
        else
        {
            if (bytes.Count == 1) { return; }
            if (bytes[1] >= 0xF0)
            {
                track.Message = null;
                track.Mark = bytes[1];
            }
            else
            {
                if (bytes[1] >= 0x80) { track.InputStatus = bytes[1]; }
                else if (track.InputStatus != 0) { bytes.Insert(1, track.InputStatus); }
                if (track.InputStatus != 0 && bytes.Count <= LengthOf(track.InputStatus)) { return; }
                track.Message = track.InputStatus == 0 ? null : [.. bytes.Skip(1)];
                track.Mark = 0;
            }

            track.Counter = bytes[0];
        }

        _expected.RemoveFirst();
        if (track.Counter == 0) { Fire(index); }
    }

    private void TakeConductorByte(List<byte> bytes)
    {
        _conductorCommand = null;
        if (bytes[0] >= LongestTime)
        {
            _conductorCounter = LongestTime;
        }
        else
        {
            if (bytes.Count == 1 || (bytes.Count == 2 && bytes[1] is >= 0xE0 and <= 0xEF)) { return; }
            _conductorCounter = bytes[0];
            _conductorCommand = bytes[1];
            _conductorValue = bytes[^1];
        }

        _expected.RemoveFirst();
        if (_conductorCounter == 0) { FireConductor(); }
    }

    // Sends a voice message to MIDI OUT, through the channel's table if it has one.
    private void SendVoice(List<byte> message, bool isRetrigger = false)
    {
        int kind = message[0] & 0xF0;
        if (kind is not (0x80 or 0x90) || TableFor(message[0] & 0x0F) is not { } table)
        {
            if (kind == 0xB0 && message[1] == 0x7B)
            {
                TableFor(message[0] & 0x0F)?.Clear();
            }

            Transmit(message);
            return;
        }

        int note = message[1] & 0x7F;
        if (kind == 0x90 && message[2] != 0)
        {
            if (table.TurnOn(note) > 1) { Transmit([message[0], message[1], 0]); }
            Transmit(message);
        }
        else if (table.Notes[note] == 0)
        {
            // A note that the table doesn't have can't be waited for.
            Transmit(message);
        }
        else if (table.TurnOff(note) == 0)
        {
            Transmit(message);
            if (_sendsAllNotesOff && table.IsEmpty && !isRetrigger)
            {
                Transmit([(byte)(0xB0 | table.Channel), 0x7B, 0]);
            }
        }
    }

    private ReferenceTable? TableFor(int channel)
    {
        foreach (ReferenceTable table in _tables)
        {
            if (table.IsOn && table.Channel == channel) { return table; }
        }

        return null;
    }

    private void TurnNotesOff()
    {
        foreach (ReferenceTable table in _tables)
        {
            if (table.IsEmpty) { continue; }
            for (int note = 0; note < table.Notes.Length; note++)
            {
                if (table.Notes[note] != 0) { Transmit([(byte)(0x90 | table.Channel), (byte)note, 0]); }
            }

            table.Clear();
            if (_sendsAllNotesOff) { Transmit([(byte)(0xB0 | table.Channel), 0x7B, 0]); }
        }
    }

    private void SetTempoClock()
    {
        if (_clockSource != ClockSource.Internal)
        {
            _tempoClockAt = Never;
        }
        else if (_tempoClockAt == Never)
        {
            _tempoClockAt = _now + TempoPeriod();
        }
    }

    // The units to the next of the internal clock's divisions, with what is left over kept for the one after.
    private long TempoPeriod()
    {
        // The manual's table of the tempos that each timebase allows.
        (int slowest, int fastest) = _timebase switch
        {
            48 => (32, 240),
            72 or 96 => (16, 240),
            120 => (8, 240),
            144 => (8, 208),
            _ => (8, 179)
        };

        // Beats per minute, in 64ths.
        long tempo = Math.Clamp((long)_tempo * _relativeTempo, slowest * 64, fastest * 64);
        long divisor = tempo * _timebase;
        long units = (_unitsPerSecond * 60 * 64) + _tempoRemainder;
        _tempoRemainder = units % divisor;
        return units / divisor;
    }

    private void RunTempoClock()
    {
        _tempoClockAt += TempoPeriod();
        RunDivision();
    }

    // The tempo, or what the clocks that MIDI IN gets come to.
    private byte CurrentTempo()
    {
        if (_clockSource != ClockSource.Midi || _midiClockPeriod == 0) { return (byte)_tempo; }
        return (byte)Math.Clamp(((_unitsPerSecond * 60 / 24) + (_midiClockPeriod / 2)) / _midiClockPeriod, 1, 255);
    }

    // One division of the timebase.
    private void RunDivision()
    {
        if (_divisions == 0) { RunMidiClock(); }
        if (++_divisions >= _timebase / 24) { _divisions = 0; }

        if (_sendsClockToHost)
        {
            // The period is in quarters of a division.
            _clockToHost += 4;
            if (_clockToHost >= _clockToHostPeriod)
            {
                _clockToHost -= _clockToHostPeriod;
                SendToHost(ClockToHost);
            }
        }

        if (_isRecording) { CountRecording(); }
        if (!_isPlaying) { return; }
        for (int index = 0; index < Tracks; index++)
        {
            if (_tracks[index].Counter != 0
                && (_playingTracks & ~_endedTracks & (1 << index)) != 0
                && --_tracks[index].Counter == 0)
            {
                Fire(index);
            }
        }

        if (_hasConductor && _conductorCounter != 0 && --_conductorCounter == 0) { FireConductor(); }
        SendRequest();
    }

    private void RunMidiClock()
    {
        SendRealTime(0xF8);
        if (_relativeTempo != _targetTempo)
        {
            // The manual says only that 1 is the slowest and FFh the fastest.
            int step = _graduation == 0 ? 255 : Math.Max(1, _graduation / 8);
            _relativeTempo += Math.Clamp(_targetTempo - _relativeTempo, -step, step);
        }

        if (!_isMidiRunning) { return; }
        if (_midiClocks == 0 && _beats == 0 && _hasMeasure) { SendMeasureEnd(); }
        _hasMeasure = true;
        if (++_midiClocks < _clocksPerBeat) { return; }
        _midiClocks = 0;
        if (++_beats >= _beatsPerMeasure) { _beats = 0; }
    }
}
