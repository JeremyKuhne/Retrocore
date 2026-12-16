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
    private bool _counterPreset;
    private bool _compareInhibited;
    private bool _captureInhibited;
    private bool _capturePending;
    private bool _lastCaptureInput;
    private bool _outputLevel;

    /// <summary>
    ///  Gets the free-running counter.
    /// </summary>
    public ushort Counter => _counter;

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
        _counterPreset = false;
        _compareInhibited = false;
        _captureInhibited = false;
        _capturePending = false;
        _lastCaptureInput = (_pins.ReadPort(2) & 0x01) != 0;
    }

    // The counter, the compare and the capture all act on E's negative half cycle, after the cycle's bus access.
    private void TickTimer()
    {
        if (_counterPreset)
        {
            _counterPreset = false;
        }
        else
        {
            _counter++;
        }

        if (_counter == 0xFFFF)
        {
            _timerControl |= OverflowFlag;
        }

        if (_compareInhibited)
        {
            _compareInhibited = false;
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

    private void PresetCounter()
    {
        _counter = 0xFFF8;
        _counterPreset = true;
    }

    private void WriteCompare(bool high, byte value)
    {
        ClearArmedTimerFlag(OutputCompareFlag);
        if (high)
        {
            _compare = (ushort)((value << 8) | (_compare & 0xFF));
            _compareInhibited = true;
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
        _timerFlagsArmed &= unchecked((byte)~flag);
        _timerControl &= unchecked((byte)~flag);
    }
}
