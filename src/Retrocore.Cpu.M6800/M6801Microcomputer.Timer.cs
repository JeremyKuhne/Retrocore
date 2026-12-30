// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

public sealed partial class M6801Microcomputer<TBus, TPins>
{
    private const byte OutputLevel = 0x01;
    private const byte InputEdge = 0x02;
    private const byte EnableOverflowInterrupt = 0x04;
    private const byte EnableOutputCompareInterrupt = 0x08;
    private const byte EnableInputCaptureInterrupt = 0x10;
    private const byte OverflowFlag = 0x20;
    private const byte OutputCompareFlag = 0x40;
    private const byte InputCaptureFlag = 0x80;
    private const byte TimerFlags = OverflowFlag | OutputCompareFlag | InputCaptureFlag;

    private ushort _counter;
    private ushort _compare;
    private ushort _capture;
    private byte _timerControl;
    private byte _timerFlagsArmed;
    private byte _counterBuffer;
    private byte _counterPresetHigh;
    private bool _counterPreset;
    private int _compareInhibited;
    private bool _captureInhibited;
    private bool _capturePending;
    private bool _lastCaptureInput;
    private bool _outputLevel;

    /// <summary>
    ///  Gets the free-running counter.
    /// </summary>
    public ushort Counter
    {
        get
        {
            Wake();
            return _counter;
        }
    }

    private void ResetTimer()
    {
        // The output level register is not affected by reset, as the manual's TCSR description says (Figure 7-5);
        // a footnote a page later says reset clears it.
        _counter = 0;
        _compare = 0xFFFF;
        _capture = 0;
        _timerControl = 0;
        _timerFlagsArmed = 0;
        _counterBuffer = 0;
        _counterPresetHigh = 0;
        _counterPreset = false;
        _compareInhibited = 0;
        _captureInhibited = false;
        _capturePending = false;
        _lastCaptureInput = _hasCaptureInput && (_pins.ReadPort(2) & 0x01) != 0;
    }

    // The counter, the compare and the capture all act on E's negative half cycle, after the cycle's bus access.
    private void TickTimer()
    {
        bool counted = !_counterPreset;
        if (_counterPreset)
        {
            _counterPreset = false;
        }
        else
        {
            _counter++;
        }

        // The MC6801's manual sets the flag at $FFFF, the HD6301V1's handbook at $0000 "as a result of counting-up".
        if (_isHd6301 ? counted && _counter == 0 : _counter == 0xFFFF)
        {
            _timerControl |= OverflowFlag;
        }

        if (_compareInhibited > 0)
        {
            _compareInhibited--;
        }
        else if (_counter == _compare)
        {
            _timerControl |= OutputCompareFlag;
            bool level = (_timerControl & OutputLevel) != 0;
            if (level != _outputLevel)
            {
                _outputLevel = level;
                UpdatePort(2);
            }
        }

        if (!_hasCaptureInput) { return; }

        // A capture takes the counter on the second negative half cycle after the edge, unless a read of the capture
        // register's high byte holds it off for one.
        if (_capturePending)
        {
            if (_captureInhibited)
            {
                _captureInhibited = false;
            }
            else
            {
                _capture = _counter;
                _timerControl |= InputCaptureFlag;
                _capturePending = false;
            }
        }

        _captureInhibited = false;
        bool input = (_pins.ReadPort(2) & 0x01) != 0;
        if (input != _lastCaptureInput && input == ((_timerControl & InputEdge) != 0))
        {
            _capturePending = true;
        }

        _lastCaptureInput = input;
    }

    private byte ReadCounterHigh()
    {
        ClearArmedTimerFlag(OverflowFlag);
        _counterBuffer = (byte)_counter;
        return (byte)(_counter >> 8);
    }

    private byte ReadCaptureHigh()
    {
        ClearArmedTimerFlag(InputCaptureFlag);
        _captureInhibited = true;
        return (byte)(_capture >> 8);
    }

    private void PresetCounter(byte value)
    {
        _counter = 0xFFF8;
        _counterPreset = true;
        _counterPresetHigh = value;
        if (_isHd6301) { _compareInhibited = 1; }
    }

    // The HD6301V1 loads both bytes with the low one, where the MC6801 can only be preset to $FFF8. The handbook
    // inhibits the compare "in same manner" as for a write to the compare register: the model does so for the cycles
    // that write the counter.
    private void WriteCounterLow(byte value)
    {
        _counter = (ushort)((_counterPresetHigh << 8) | value);
        _counterPreset = true;
        _compareInhibited = 1;
    }

    private void WriteCompare(bool high, byte value)
    {
        ClearArmedTimerFlag(OutputCompareFlag);
        if (high)
        {
            _compare = (ushort)((value << 8) | (_compare & 0xFF));

            // The HD6301V1 also holds the compare off in the cycle after, where STD writes the low byte.
            _compareInhibited = _isHd6301 ? 2 : 1;
        }
        else
        {
            _compare = (ushort)((_compare & 0xFF00) | value);
        }
    }

    // A flag clears only when it was set at the last read of the TCSR.
    private void ClearArmedTimerFlag(byte flag)
    {
        if ((_timerFlagsArmed & flag) == 0) { return; }
        if (_events is { } events) { events.Quiet = 0; }
        _timerFlagsArmed &= unchecked((byte)~flag);
        _timerControl &= unchecked((byte)~flag);
    }
}
