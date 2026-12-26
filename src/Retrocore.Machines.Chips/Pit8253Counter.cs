// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  One of a <see cref="Pit8253"/>'s counters.
/// </summary>
/// <param name="is8254">Whether the timer is an 8254.</param>
internal sealed class Pit8253Counter(bool is8254)
{
    private const int FullPeriod = 0x10000;

    // The control word's low six bits: which bytes, the mode and whether the count is decimal.
    private byte _control;
    private int _mode;
    private bool _decimal;

    // The count the program wrote and the counter itself.
    private ushort _initial;
    private ushort _count;

    // The low byte written of a count whose high byte has not come yet, or -1.
    private int _lowByte = -1;

    // Whether a whole count has been written since the control word, whether the counter has not taken the last one, and
    // whether the clocks count.
    private bool _written;
    private bool _isNew;
    private bool _counting;

    // Whether the counter has yet to reach the end of its count, in the modes that run on past it.
    private bool _pending;

    // Whether the gate has risen since the last clock.
    private bool _triggered;

    // Whether mode 3 took an odd count last.
    private bool _odd;
    private int _quietStep;

    private bool _readsHigh;
    private bool _countLatched;
    private ushort _latch;
    private int _status = -1;

    /// <summary>
    ///  Gets the level of the output.
    /// </summary>
    internal bool Output { get; private set; }

    /// <summary>
    ///  Gets the level of the gate.
    /// </summary>
    internal bool Gate { get; private set; } = true;

    private int Bytes => _control >> 4;

    /// <summary>
    ///  Takes a control word for the counter.
    /// </summary>
    /// <param name="value">The word's low six bits.</param>
    internal void Control(byte value)
    {
        if ((value & 0x30) == 0)
        {
            LatchCount();
            return;
        }

        _control = value;
        _mode = (value >> 1) & 7;
        if (_mode > 5) { _mode -= 4; }
        _decimal = (value & 1) != 0;
        _initial = 0;
        _lowByte = -1;
        _written = _counting = _pending = _triggered = false;
        _isNew = true;
        _readsHigh = _countLatched = false;
        _status = -1;
        Output = _mode != 0;
    }

    /// <summary>
    ///  Holds the count for the program to read, unless one is held already.
    /// </summary>
    internal void LatchCount()
    {
        if (_countLatched) { return; }
        _countLatched = true;
        _latch = _count;
    }

    /// <summary>
    ///  Holds the status for the program to read, unless it is held already.
    /// </summary>
    internal void LatchStatus()
    {
        if (_status < 0) { _status = (Output ? 0x80 : 0) | (_isNew ? 0x40 : 0) | _control; }
    }

    /// <summary>
    ///  Writes a byte of the count.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void Write(byte value)
    {
        switch (Bytes)
        {
            case 0:
                // No control word has come yet.
                return;
            case 1:
                _initial = value;
                break;
            case 2:
                _initial = (ushort)(value << 8);
                break;
            default:
                if (_lowByte < 0)
                {
                    _lowByte = value;

                    // The first byte of mode 0's count stops the one before it.
                    if (_mode == 0)
                    {
                        _counting = false;
                        if (is8254) { Output = false; }
                    }

                    return;
                }

                _initial = (ushort)((value << 8) | _lowByte);
                _lowByte = -1;
                break;
        }

        _written = _isNew = true;
        if (_mode == 0) { Output = false; }
    }

    /// <summary>
    ///  Reads the next byte of the status or the count.
    /// </summary>
    /// <returns>The byte.</returns>
    internal byte Read()
    {
        byte value = Peek();
        if (_status >= 0)
        {
            _status = -1;
            return value;
        }

        if (Bytes == 3)
        {
            _readsHigh = !_readsHigh;
            if (_readsHigh) { return value; }
        }

        _countLatched = false;
        return value;
    }

    /// <summary>
    ///  Gets what <see cref="Read"/> would read.
    /// </summary>
    /// <returns>The byte.</returns>
    internal byte Peek()
    {
        if (_status >= 0) { return (byte)_status; }
        ushort count = _countLatched ? _latch : _count;
        return (byte)(Bytes == 2 || _readsHigh ? count >> 8 : count);
    }

    /// <summary>
    ///  Sets the level of the gate.
    /// </summary>
    /// <param name="level">Whether it is high.</param>
    internal void SetGate(bool level)
    {
        if (level && !Gate) { _triggered = true; }
        Gate = level;

        // Modes 2 and 3 put the output high at once while the gate is low.
        if (!level && _mode is 2 or 3) { Output = true; }
    }

    /// <summary>
    ///  Runs one clock pulse.
    /// </summary>
    internal void Clock()
    {
        bool triggered = _triggered;
        _triggered = false;
        if (!_written) { return; }
        switch (_mode)
        {
            case 0:
                ClockEventCount();
                break;
            case 1:
                ClockOneShot(triggered);
                break;
            case 2:
                ClockRate(triggered);
                break;
            case 3:
                ClockSquareWave(triggered);
                break;
            default:
                ClockStrobe(triggered);
                break;
        }
    }

    /// <summary>
    ///  Prepares to batch clocks that can change only the count.
    /// </summary>
    /// <returns>The clocks until the next edge, load or reload, not including that clock.</returns>
    internal int PrepareQuietClocks()
    {
        _quietStep = 0;
        if (!_written
            || (_mode == 0 && (_lowByte >= 0 || (!_isNew && (!_counting || !Gate))))
            || (_mode is 2 or 3 && _counting && !Gate))
        {
            return FullPeriod;
        }

        if (_decimal || !_counting || !Gate) { return 0; }
        int count = _count == 0 ? FullPeriod : _count;
        switch (_mode)
        {
            case 0:
                _quietStep = 1;
                return _pending ? count - 1 : FullPeriod;
            case 2 when count > 2:
                _quietStep = 1;
                return count - 2;
            case 3 when !_odd && count > 2:
                _quietStep = 2;
                return (count - 2) / 2;
            default:
                return 0;
        }
    }

    /// <summary>
    ///  Applies the elapsed clocks that could only change the count.
    /// </summary>
    /// <param name="elapsed">The clocks to settle.</param>
    internal void SettleQuietClocks(int elapsed) => _count = (ushort)(_count - (elapsed * _quietStep));

    // Mode 0: the output rises when the count runs out.
    private void ClockEventCount()
    {
        if (_lowByte >= 0) { return; }
        if (_isNew)
        {
            Load();
            return;
        }

        if (!Gate || !_counting) { return; }
        CountDown();
        if (_count == 0 && _pending)
        {
            _pending = false;
            Output = true;
        }
    }

    // Mode 1: each rise of the gate starts a low pulse as long as the count.
    private void ClockOneShot(bool triggered)
    {
        if (triggered)
        {
            Load();
            Output = false;
            return;
        }

        if (!_counting) { return; }
        CountDown();
        if (_count == 0 && _pending)
        {
            _pending = false;
            Output = true;
        }
    }

    // Mode 2: the output is low for the last clock of each count.
    private void ClockRate(bool triggered)
    {
        if (triggered || !_counting)
        {
            Load();
            return;
        }

        if (!Gate) { return; }
        if (_count == 1)
        {
            Load();
            Output = true;
            return;
        }

        CountDown();
        if (_count == 1) { Output = false; }
    }

    // Mode 3: the output is high for half of each count and low for the other, the longer half of an odd one high.
    private void ClockSquareWave(bool triggered)
    {
        if (triggered || !_counting)
        {
            LoadSquareWave();
            return;
        }

        if (!Gate) { return; }
        if (is8254)
        {
            // An odd count goes in less 1, and the high half has a clock more, at 0.
            if (_odd && Output)
            {
                if (_count == 0)
                {
                    Toggle();
                    return;
                }

                CountDown(2);
                return;
            }

            CountDown(2);
        }
        else
        {
            // An odd count goes in whole, and the first clock of a half takes the odd 1 with it.
            CountDown((_count & 1) == 0 ? 2 : Output ? 1 : 3);
        }

        if (_count == 0) { Toggle(); }
    }

    private void Toggle()
    {
        Output = !Output;
        LoadSquareWave();
    }

    private void LoadSquareWave()
    {
        Load();
        _odd = (_count & 1) != 0;
        if (is8254) { _count &= 0xFFFE; }
    }

    // Modes 4 and 5: the output is low for one clock when the count runs out, which the count's writing starts in mode 4
    // and the gate's rise in mode 5.
    private void ClockStrobe(bool triggered)
    {
        Output = true;
        if (_mode == 4 ? _isNew : triggered)
        {
            Load();
            return;
        }

        if (!_counting || (_mode == 4 && !Gate)) { return; }
        CountDown();
        if (_count == 0 && _pending)
        {
            _pending = false;
            Output = false;
        }
    }

    private void Load()
    {
        _count = _initial;
        _isNew = false;
        _counting = _pending = true;
    }

    private void CountDown(int by = 1)
    {
        if (!_decimal)
        {
            _count -= (ushort)by;
            return;
        }

        for (; by > 0; by--)
        {
            // The digits that are 0 borrow from the first that isn't, and become 9.
            int borrowed = 0;
            int digit = 1;
            while (digit <= 0x1000 && (_count & (0xF * digit)) == 0)
            {
                borrowed += 9 * digit;
                digit <<= 4;
            }

            _count = (ushort)(digit <= 0x1000 ? _count - digit + borrowed : 0x9999);
        }
    }
}
