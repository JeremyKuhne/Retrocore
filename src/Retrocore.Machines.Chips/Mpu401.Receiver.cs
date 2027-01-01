// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

// MIDI IN: recording, passing messages to the host and to MIDI OUT, and following another device's clock.
public sealed partial class Mpu401
{
    private const byte SystemMessage = 0xFF;

    // The longest exclusive message kept for the host, which gets a longer one with its end cut off. The manual's
    // version 1.4 notes have the unit end a message early when the host is slow to read it.
    private const int LongestExclusive = 4096;

    private readonly byte[] _programs = new byte[16];
    private readonly bool[,] _notesIn = new bool[16, 128];
    private readonly List<byte> _received = [];
    private readonly List<byte> _exclusive = [];

    private byte _receivedStatus;
    private bool _isExclusive;
    private bool _isRecording;
    private bool _isStandingBy;
    private int _recordCounter;
    private byte _recordStatus;
    private bool _hasMeasure;

    // When MIDI IN's last clock came while the unit follows them, and the time since the one before.
    private long _midiClockAt = Never;
    private long _midiClockPeriod;

    /// <summary>
    ///  Takes a byte that MIDI IN has received.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void Receive(byte value)
    {
        if (_isUart) { SendToHost(value); }
        else { TakeReceived(value); }
        Schedule();
    }

    private void ResetReceiver()
    {
        Array.Clear(_programs);
        Array.Clear(_notesIn);
        _received.Clear();
        _exclusive.Clear();
        _receivedStatus = _recordStatus = 0;
        _isExclusive = _isRecording = _isStandingBy = _hasMeasure = false;
        _recordCounter = 0;
    }

    private void StartRecording()
    {
        if (_isRecording) { return; }
        _isStandingBy = true;
        _recordCounter = 0;
        _recordStatus = 0;

        // The programs chosen since the last stop come first. Zero is none, so they are kept one higher.
        for (int channel = 0; channel < _programs.Length; channel++)
        {
            if (_programs[channel] == 0 || !IsAccepted(channel)) { continue; }
            Record(0, [(byte)(0xC0 | channel), (byte)(_programs[channel] - 1)]);
        }

        Array.Clear(_programs);
        if (_isMidiRunning) { BeginRecording(); }
    }

    private void BeginRecording()
    {
        _isStandingBy = false;
        _isRecording = true;
        _recordCounter = 0;
        _hasMeasure = false;
    }

    private void StopRecording()
    {
        if (!_isRecording && !_isStandingBy) { return; }
        _isRecording = _isStandingBy = false;
        SendToHost((byte)_recordCounter);
        SendToHost(DataEnd);
        _recordCounter = 0;
    }

    private void CountRecording()
    {
        if (++_recordCounter < LongestTime) { return; }
        _recordCounter = 0;
        SendToHost(TimingOverflow);
    }

    private void SendMeasureEnd()
    {
        if (!_isRecording || !_sendsMeasureEnd) { return; }
        SendToHost((byte)_recordCounter);
        SendToHost(MeasureEnd);
        _recordCounter = 0;
    }

    // Sends a message to the host with its time, and with its status only when that changes.
    private void Record(int time, ReadOnlySpan<byte> message)
    {
        SendToHost((byte)time);
        if (message[0] != _recordStatus) { SendToHost(message[0]); }
        _recordStatus = message[0];
        foreach (byte value in message[1..]) { SendToHost(value); }
    }

    private bool IsAccepted(int channel) => (_acceptedChannels & (1 << channel)) != 0;

    private void TakeReceived(byte value)
    {
        if (value >= 0xF8)
        {
            TakeRealTime(value);
            return;
        }

        if (_isExclusive)
        {
            if (value < 0x80)
            {
                TakeExclusive(value);
                return;
            }

            EndExclusive();
            if (value == 0xF7) { return; }
        }

        if (value >= 0x80)
        {
            _received.Clear();
            _receivedStatus = value is 0xF4 or 0xF5 or 0xF7 ? (byte)0 : value;
            if (value == 0xF0)
            {
                _receivedStatus = 0;
                _isExclusive = true;
                TakeExclusive(value);
            }
            else if (value == 0xF6)
            {
                TakeCommon([value]);
            }

            return;
        }

        if (_receivedStatus == 0) { return; }
        _received.Add(value);
        int length = _receivedStatus switch
        {
            0xF2 => 3,
            0xF3 => 2,
            _ => LengthOf(_receivedStatus)
        };

        if (_received.Count + 1 < length) { return; }
        byte[] message = [_receivedStatus, .. _received];
        _received.Clear();
        if (message[0] >= 0xF0)
        {
            TakeCommon(message);
        }
        else
        {
            TakeVoice(message);
        }
    }

    private void TakeVoice(byte[] message)
    {
        int kind = message[0] & 0xF0;
        int channel = message[0] & 0x0F;
        bool isNote = kind is 0x80 or 0x90;
        if (kind == 0xB0 && message[1] == 0x7B)
        {
            TurnReceivedNotesOff(channel);
            return;
        }

        if (isNote)
        {
            bool isOn = kind == 0x90 && message[2] != 0;
            bool wasOn = _notesIn[channel, message[1]];
            _notesIn[channel, message[1]] = isOn;
            if (!isOn && !wasOn)
            {
                // Only MIDI OUT doesn't get one that has nothing to turn off.
                PassToHost(message);
                return;
            }

            if (isOn && wasOn) { PassThru([message[0], message[1], 0], isRetrigger: true); }
        }

        PassThru(message);
        if (kind == 0xC0 && !_isRecording) { _programs[channel] = (byte)(message[1] + 1); }
        PassToHost(message);
    }

    private void TurnReceivedNotesOff(int channel)
    {
        bool hasNotes = false;
        for (int note = 0; note < 128; note++)
        {
            if (!_notesIn[channel, note]) { continue; }
            hasNotes = true;
            _notesIn[channel, note] = false;
            byte[] message = [(byte)(0x90 | channel), (byte)note, 0];
            PassThru(message);
            PassToHost(message);
        }

        // With nothing to turn off the message itself goes on, unless the tables have notes or it isn't wanted.
        if (!hasNotes && _sendsAllNotesOff && TableFor(channel) is not { IsEmpty: false })
        {
            PassThru([(byte)(0xB0 | channel), 0x7B, 0]);
        }
    }

    private void PassThru(byte[] message, bool isRetrigger = false)
    {
        if (_isThru || (!_isThruOffForAll && !IsAccepted(message[0] & 0x0F))) { SendVoice([.. message], isRetrigger); }
    }

    private void PassToHost(byte[] message)
    {
        if (!IsAccepted(message[0] & 0x0F) || !IsWanted(message)) { return; }
        if (_isRecording)
        {
            Record(_recordCounter, message);
            _recordCounter = 0;
        }
        else if (_passesDataInStop)
        {
            if (_hasTimingInStop) { SendToHost(0); }
            foreach (byte value in message) { SendToHost(value); }
        }
    }

    private bool IsWanted(byte[] message) => (message[0] & 0xF0) switch
    {
        0xA0 or 0xD0 or 0xE0 => _passesBender,
        0xB0 => message[1] switch
        {
            < 64 => _passesBender,
            >= 122 => _passesModeMessages,
            _ => true
        },
        _ => true
    };

    private void TakeCommon(byte[] message)
    {
        if (!_isThruOffForAll)
        {
            Transmit([.. message]);
        }

        if (message[0] is 0xF2 or 0xF3) { ClearStoppedMeasure(); }
        if (!_passesCommonToHost) { return; }
        SendToHost(SystemMessage);
        foreach (byte value in message) { SendToHost(value); }
        if (_followsRealTime && message[0] is 0xF2 or 0xF3) { ClearPlayCounters(); }
    }

    private void TakeExclusive(byte value)
    {
        // What has started is passed to its end.
        if (value == 0xF0 ? _passesExclusiveThru : IsExclusiveOpen(FromMidiIn))
        {
            TransmitExclusive(FromMidiIn, value, isLast: false);
        }

        if (_passesExclusiveToHost && _exclusive.Count < LongestExclusive) { _exclusive.Add(value); }
    }

    private void EndExclusive()
    {
        _isExclusive = false;
        if (IsExclusiveOpen(FromMidiIn)) { TransmitExclusive(FromMidiIn, 0xF7, isLast: true); }
        if (_exclusive.Count != 0)
        {
            // The message goes in one piece, so that nothing else for the host comes in the middle.
            SendToHost(SystemMessage);
            foreach (byte value in _exclusive) { SendToHost(value); }
            SendToHost(0xF7);
        }

        _exclusive.Clear();
    }

    private void TakeRealTime(byte value)
    {
        switch (value)
        {
            case 0xF8:
                if (_clockSource != ClockSource.Midi) { return; }
                if (_midiClockAt != Never) { _midiClockPeriod = _now - _midiClockAt; }
                _midiClockAt = _now;
                for (int division = _timebase / 24; division > 0; division--) { RunDivision(); }
                return;
            case 0xFA or 0xFB or 0xFC:
                break;
            default:
                // Active sensing and the MIDI reset go nowhere.
                return;
        }

        if (_passesRealTimeToHost)
        {
            SendToHost(SystemMessage);
            SendToHost(value);
        }

        if (!_followsRealTime) { return; }
        if (value == 0xFC)
        {
            if (_isPlaying) { StopPlaying(); }

            // One that is standing by goes on waiting for a start.
            if (_isRecording) { StopRecording(); }
            SetMidiRunning(starts: false, continues: false);
            return;
        }

        if (value == 0xFA) { ClearPlayCounters(); }
        SetMidiRunning(starts: true, continues: value == 0xFB);
        if (_chosenTracks != 0 || _hasConductor) { StartPlaying(); }
    }
}
