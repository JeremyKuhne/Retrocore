// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

// The commands, sections 5 and 6 of the manual.
public sealed partial class Mpu401
{
    private const byte Version = 0x15;
    private const byte Revision = 1;

    // What the next bytes from the host are for, in the order that they were asked for.
    private readonly LinkedList<Expected> _expected = [];

    private bool _sendsAllNotesOff;
    private bool _sendsRealTime;
    private bool _isThruOffForAll;
    private bool _hasTimingInStop;
    private bool _passesModeMessages;
    private bool _passesExclusiveThru;
    private bool _passesCommonToHost;
    private bool _passesRealTimeToHost;

    private ClockSource _clockSource;
    private bool _passesBender;
    private bool _isThru;
    private bool _passesDataInStop;
    private bool _sendsMeasureEnd;
    private bool _hasConductor;
    private bool _followsRealTime;
    private bool _sendsClockToHost;
    private bool _passesExclusiveToHost;

    private int _timebase;
    private int _tempo;
    private int _relativeTempo;
    private int _targetTempo;
    private int _graduation;
    private int _clocksPerBeat;
    private int _beatsPerMeasure;
    private int _clockToHostPeriod;
    private int _acceptedChannels;

    private void ResetSettings()
    {
        _expected.Clear();
        _sendsAllNotesOff = _sendsRealTime = true;
        _isThruOffForAll = _hasTimingInStop = _passesModeMessages = _passesExclusiveThru = false;
        _passesCommonToHost = _passesRealTimeToHost = false;
        _clockSource = ClockSource.Internal;
        _isThru = _sendsMeasureEnd = _followsRealTime = true;
        _passesBender = _passesDataInStop = _hasConductor = _sendsClockToHost = _passesExclusiveToHost = false;
        _timebase = 120;
        _tempo = 100;
        _relativeTempo = _targetTempo = 0x40;
        _graduation = 0;
        _clocksPerBeat = 12;
        _beatsPerMeasure = 8;
        _clockToHostPeriod = 240;
        _acceptedChannels = 0xFFFF;
    }

    private void TakeCommand(byte command)
    {
        if (command == ResetCommand)
        {
            ResetState();
            SendToHost(Acknowledge);
            return;
        }

        // A start or stop makes its messages after the host knows that the command was taken.
        SendToHost(Acknowledge);
        if (command == UartCommand)
        {
            ResetSequencer();
            ResetReceiver();
            ResetExclusives();
            _isUart = true;
            _tempoClockAt = Never;
            return;
        }

        if (ExpectedFor(command) is { } expected)
        {
            _expected.AddLast(expected);
            return;
        }

        Execute(command, value: 0);
    }

    // What must follow a command, or null.
    private static Expected? ExpectedFor(byte command) => command switch
    {
        >= 0xD0 and <= 0xD7 => new(ExpectedKind.Message, command & 7),
        0xDF => new(ExpectedKind.SystemMessage, 0),
        >= 0xE0 and <= 0xEF => new(ExpectedKind.CommandValue, command),
        _ => null
    };

    private void TakeData(byte value)
    {
        // The manual gives no use for a byte that nothing asked for.
        if (_expected.First?.Value is not { } expected) { return; }
        expected.Bytes.Add(value);
        List<byte> bytes = expected.Bytes;
        switch (expected.Kind)
        {
            case ExpectedKind.CommandValue:
                _expected.RemoveFirst();
                Execute((byte)expected.Number, value);
                break;
            case ExpectedKind.Message:
                if (!IsWhole(bytes, _tracks[expected.Number])) { return; }
                _expected.RemoveFirst();
                SendVoice(bytes);
                break;
            case ExpectedKind.SystemMessage:
                TakeSystemByte(bytes);
                break;
            case ExpectedKind.TrackMessage:
                TakeTrackByte(expected.Number, bytes);
                break;
            case ExpectedKind.ConductorCommand:
                TakeConductorByte(bytes);
                break;
        }

        SendRequest();
    }

    // Whether a voice message for a track has all of its bytes. One that starts with data takes the last status again.
    private static bool IsWhole(List<byte> message, Track track)
    {
        if (message[0] >= 0x80)
        {
            track.InputStatus = message[0];
        }
        else if (track.InputStatus != 0)
        {
            message.Insert(0, track.InputStatus);
        }
        else
        {
            // Without a status there is nothing to send it with, so the byte is dropped.
            message.Clear();
            return false;
        }

        return message.Count == LengthOf(track.InputStatus);
    }

    // The bytes of a voice message with its status.
    private static int LengthOf(byte status) => (status & 0xE0) == 0xC0 ? 2 : 3;

    private void TakeSystemByte(List<byte> bytes)
    {
        byte value = bytes[^1];
        if (bytes[0] == 0xF0)
        {
            // Any status ends an exclusive message.
            bool isLast = bytes.Count > 1 && value >= 0x80;
            TransmitExclusive(FromHost, isLast ? (byte)0xF7 : value, isLast);
            if (isLast) { _expected.RemoveFirst(); }
            return;
        }

        int length = bytes[0] switch
        {
            0xF2 => 3,
            0xF3 => 2,
            _ => 1
        };

        if (bytes.Count < length) { return; }
        _expected.RemoveFirst();

        // The end of an exclusive message that never started goes nowhere.
        if (bytes[0] == 0xF7) { return; }
        Transmit(bytes);
    }

    private void Execute(byte command, byte value)
    {
        switch (command)
        {
            case < 0x30:
                ExecuteMode(command);
                break;
            case 0x30:
                _sendsAllNotesOff = false;
                break;
            case 0x32:
                _sendsRealTime = false;
                break;
            case 0x33:
                _isThruOffForAll = true;
                break;
            case 0x34:
                _hasTimingInStop = true;
                break;
            case 0x35:
                _passesModeMessages = true;
                break;
            case 0x37:
                _passesExclusiveThru = true;
                break;
            case 0x38:
                _passesCommonToHost = true;
                break;
            case 0x39:
                _passesRealTimeToHost = true;
                break;
            case >= 0x40 and < 0x80:
                ReferenceTable table = _tables[(command >> 4) - 4];
                table.Clear();
                table.Channel = command & 0x0F;
                table.IsOn = true;
                break;
            case >= 0x80 and <= 0x82:
                _clockSource = (ClockSource)(command & 3);
                _midiClockAt = Never;
                _midiClockPeriod = 0;
                SetTempoClock();
                break;
            case 0x83 or 0x85 when !_isMidiRunning:
                ClearMeasure();
                break;
            case 0x86 or 0x87:
                _passesBender = command == 0x87;
                break;
            case 0x88 or 0x89:
                _isThru = command == 0x89;
                break;
            case 0x8A or 0x8B:
                _passesDataInStop = command == 0x8B;
                break;
            case 0x8C or 0x8D:
                _sendsMeasureEnd = command == 0x8D;
                break;
            case 0x8E or 0x8F:
                _hasConductor = command == 0x8F;
                break;
            case 0x90 or 0x91:
                _followsRealTime = command == 0x91;
                break;
            case 0x94 or 0x95:
                _sendsClockToHost = command == 0x95;
                _clockToHost = 0;
                break;
            case 0x96 or 0x97:
                _passesExclusiveToHost = command == 0x97;
                if (_passesExclusiveToHost) { _passesExclusiveThru = false; }
                break;
            case >= 0x98 and <= 0x9F:
                ReferenceTable switched = _tables[(command - 0x98) >> 1];
                switched.Clear();
                switched.IsOn = (command & 1) != 0;
                break;
            case >= 0xA0 and <= 0xA7:
                SendToHost((byte)_tracks[command & 7].Counter);
                break;
            case 0xAB:
                SendToHost((byte)_recordCounter);
                _recordCounter = 0;
                break;
            case 0xAC:
                SendToHost(Version);
                break;
            case 0xAD:
                SendToHost(Revision);
                break;
            case 0xAF:
                SendToHost(CurrentTempo());
                break;
            case 0xB1:
                Execute(0xE1, 0x40);
                break;
            case 0xB8:
                ClearPlayCounters();
                break;
            case 0xB9:
                ClearPlayMap();
                break;
            case 0xBA:
                _recordCounter = 0;
                break;
            case >= 0xC2 and <= 0xC8:
                _timebase = (command - 0xC0) * 24;
                SetTempoClock();
                break;
            case 0xE0 or 0xE1 when _clockSource != ClockSource.Internal:
                break;
            case 0xE0:
                _tempo = value;
                SetTempoClock();
                break;
            case 0xE1:
                _targetTempo = value;
                if (_graduation == 0) { _relativeTempo = value; }
                SetTempoClock();
                break;
            case 0xE2:
                _graduation = value;
                break;
            case 0xE4:
                _clocksPerBeat = Math.Max(1, (int)value);
                break;
            case 0xE6:
                _beatsPerMeasure = Math.Max(1, (int)value);
                break;
            case 0xE7:
                _clockToHostPeriod = value == 0 ? 256 : value;
                break;
            case 0xEC:
                _chosenTracks = value;
                break;
            case 0xEE:
                _acceptedChannels = (_acceptedChannels & 0xFF00) | value;
                break;
            case 0xEF:
                _acceptedChannels = (_acceptedChannels & 0x00FF) | (value << 8);
                break;
        }
    }

    // The commands below 30h have a pair of bits each for recording, playing and the MIDI messages that go with them.
    private void ExecuteMode(byte command)
    {
        int midi = command & 3;
        int play = (command >> 2) & 3;
        int record = (command >> 4) & 3;
        if (play == 1) { StopPlaying(); }
        if (midi != 0) { SetMidiRunning(starts: midi != 1, continues: midi == 3); }

        if (record == 1) { StopRecording(); }
        else if (record == 2) { StartRecording(); }
        if (play == 2) { StartPlaying(); }
    }
}
