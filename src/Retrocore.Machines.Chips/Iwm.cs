// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Apple's Integrated Woz Machine: the Disk II's controller in one chip, with a mode, a status and a handshake
///  register, and a mode twice as fast for 3.5-inch drives.
/// </summary>
/// <remarks>
///  <para>
///   Every access sets one of eight state bits, chosen by A1-A3, to A0: the four phases, L Motor-On, Drive-Sel, L6 and
///   L7. The state after that chooses the register the same access reads, if A0 is 0, or writes, if A0 is 1 [1, "State
///   register"]. Motor-On is whether a drive is enabled, which outlasts L Motor-On by about a second,
///   2<sup>23</sup> clocks give or take 100, unless the mode register has the timer off, and a mode is written only
///   while no drive is enabled [1, "Mode register"]. A read with A0 set, which the chip does not answer, gives 0.
///  </para>
///  <para>
///   Reading, with L6 and L7 clear, each transition from the drive is a 1, and each bit cell without one a 0, in
///   windows that start again at every transition [1, "Read data bit cell windows"]. The bits shift in from the right
///   until a 1 reaches the left, which makes a byte. In synchronous mode the register reads as it shifts, but shows a
///   whole byte for two cells and four clocks more. In asynchronous mode it holds the last whole byte, until 14 clocks
///   after it is read. A byte that comes in those 14 clocks stays, which the document does not say.
///  </para>
///  <para>
///   Writing, with L7 set, a 1 is a transition and a 0 none. In synchronous mode a byte is sent from when it is
///   written, and is followed by 0s until the next. The chip takes the last byte written in the first half of a cell,
///   timed by its Q3 input from when writing starts; here the cells are timed from each byte instead, which gives the
///   same bits, as a program writes in step with Q3. In asynchronous mode the first byte is sent seven clocks after
///   writing starts and another every eight cells, from a buffer whose emptiness the handshake register shows; with the
///   buffer empty then, the writing stops, an underrun, until L7 is cleared [1, "Technical Description"].
///  </para>
///  <para>
///   The disk turns only as far as the last access, or <see cref="Run"/>, so whatever else changes the drives has to
///   call that first.
///  </para>
///  <para>
///   Not modeled: the latch mode bit, which only keeps the left bit from changing during a read, the test and reset
///   bits of the mode, port operation, and that a byte written within nine clocks of the buffer's emptying is lost
///   [2].
///  </para>
///  <para>
///   References: [1] <em>Integrated Woz Machine (IWM) Device Specification</em>, revision 19 (Apple, 1982); [2]
///   <em>IWM: Some Undocumented Features</em> (Apple, 1984).
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Iwm
{
    /// <summary>
    ///  The clocks a drive stays enabled for after L Motor-On is cleared, while the timer is on.
    /// </summary>
    public const int TimerClocks = 1 << 23;

    private const int MotorOn = 0x10;
    private const int DriveSelect = 0x20;
    private const int L6 = 0x40;
    private const int L7 = 0x80;
    private const byte Asynchronous = 0x02;
    private const byte TimerDisabled = 0x04;
    private const byte Fast = 0x08;
    private const byte EightMegahertz = 0x10;
    private const int DataHoldClocks = 14;
    private const int BitsPerByte = 8;
    private int _state;
    private ulong _now;
    private ulong? _motorOff;
    private int _lines;

    // The byte being read, the last whole one, and until when, or from when, a read does not give it.
    private byte _shift;
    private byte _data;
    private ulong _dataUntil;

    // The clocks since the last transition, or since the start of the last window that had none.
    private int _sinceEdge;
    private bool _isFirstWindow = true;

    private bool _isWriting;
    private bool _isBufferFull;
    private byte _buffer;
    private byte _output;
    private int _outputBits;
    private int _clocksToBit;

    /// <summary>
    ///  Gets or sets the drives, or null for none.
    /// </summary>
    [NotState("Set as the machine is built")]
    public IIwmDrives? Drives { get; set; }

    /// <summary>
    ///  Gets the mode register's low five bits: latch, asynchronous, timer off, fast and 8 MHz.
    /// </summary>
    public byte Mode { get; private set; }

    /// <summary>
    ///  Gets the phase outputs, phase 0 in bit 0.
    /// </summary>
    public int Phases => _state & 0x0F;

    /// <summary>
    ///  Gets the drive that was enabled at the last access, 1 or 2, or 0 when none was.
    /// </summary>
    public int EnabledDrive => !IsMotorOn ? 0 : (_state & DriveSelect) != 0 ? 2 : 1;

    /// <summary>
    ///  Gets whether it was writing at the last access.
    /// </summary>
    public bool IsWriting => IsMotorOn && _isWriting;

    /// <summary>
    ///  Clears the state and the mode, as the reset input does.
    /// </summary>
    public void Reset()
    {
        _state = 0;
        Mode = 0;
        _motorOff = null;
        _data = 0;
        _isBufferFull = false;
        EndWrite();
        StartReading();
        SetLines();
    }

    /// <summary>
    ///  Reads an address.
    /// </summary>
    /// <param name="address">A0-A3.</param>
    /// <param name="now">The time, in clocks of the FCLK input.</param>
    /// <returns>The value.</returns>
    public byte Read(int address, ulong now)
    {
        Access(address, now);
        return (address & 1) == 0 ? ReadRegister() : (byte)0;
    }

    /// <summary>
    ///  Writes an address.
    /// </summary>
    /// <param name="address">A0-A3.</param>
    /// <param name="value">The value.</param>
    /// <param name="now">The time, in clocks of the FCLK input.</param>
    public void Write(int address, byte value, ulong now)
    {
        Access(address, now);
        if ((address & 1) == 0 || (_state & (L6 | L7)) != (L6 | L7)) { return; }
        if (!IsMotorOn)
        {
            Mode = (byte)(value & 0x1F);
            return;
        }

        if ((Mode & Asynchronous) != 0)
        {
            _buffer = value;
            _isBufferFull = true;
            return;
        }

        _output = value;
        _outputBits = BitsPerByte;
        _clocksToBit = CellClocks / 2;
    }

    /// <summary>
    ///  Brings the drives to a time, reading or writing the disk in the enabled one.
    /// </summary>
    /// <param name="now">The time, in clocks of the FCLK input.</param>
    public void Run(ulong now)
    {
        if (now <= _now) { return; }
        bool wasOn = IsMotorOn;
        ulong end = (_state & MotorOn) == 0 && _motorOff is { } off ? Math.Min(now, off + TimerClocks) : now;
        while (wasOn && Drives is { } drives && _now < end)
        {
            int clocks = (int)Math.Min(end - _now, int.MaxValue);
            _now += (ulong)((_state & L7) != 0 ? RunWriting(drives, clocks) : RunReading(drives, clocks));
        }

        ulong rest = now - _now;
        _now = now;
        if (wasOn && !IsMotorOn)
        {
            EndWrite();
            SetLines();
        }

        if (rest > 0) { Drives?.Wait(rest); }
    }

    private bool IsMotorOn => (_state & MotorOn) != 0 || (_motorOff is { } off && _now - off < TimerClocks);

    // The chip's own clock is FCLK, or half of it in slow mode, and a cell is 14 of those, or 16 with an 8 MHz one.
    private int ChipClocks => (Mode & Fast) != 0 ? 1 : 2;

    private int CellClocks => ((Mode & EightMegahertz) != 0 ? 16 : 14) * ChipClocks;

    private byte ReadRegister()
    {
        switch (_state & (L6 | L7))
        {
            case 0 when !IsMotorOn: return 0xFF;
            case 0: return ReadData();
            case L6:
                bool sense = Drives?.Sense ?? true;
                return (byte)(Mode | (IsMotorOn ? 0x20 : 0) | (sense ? 0x80 : 0));
            case L7: return (byte)(0x3F | (_isWriting ? 0x40 : 0) | (_isBufferFull ? 0 : 0x80));
            default: return 0;
        }
    }

    private byte ReadData()
    {
        if ((Mode & Asynchronous) == 0) { return _now < _dataUntil ? _data : _shift; }
        if (_now >= _dataUntil) { _data = 0; }
        if (_data != 0 && _dataUntil == ulong.MaxValue) { _dataUntil = _now + DataHoldClocks; }
        return _data;
    }

    private void Access(int address, ulong now)
    {
        Run(now);
        int before = _state;
        bool wasWriting = (_state & L7) != 0 && IsMotorOn;
        int bit = 1 << ((address >> 1) & 7);
        _state = (address & 1) != 0 ? _state | bit : _state & ~bit;
        int changed = before ^ _state;
        if (changed == 0) { return; }
        if ((changed & MotorOn) != 0)
        {
            _motorOff = (_state & MotorOn) == 0 && (Mode & TimerDisabled) == 0 ? now : null;
        }

        if ((_state & L7) == 0) { EndWrite(); }
        else if (!wasWriting && IsMotorOn)
        {
            _isWriting = true;
            _output = 0;
            _outputBits = 0;
            _clocksToBit = 7 * ChipClocks;
        }

        if (!IsMotorOn) { EndWrite(); }
        if ((_state & (L6 | L7)) == 0 && (changed & (L6 | L7)) != 0) { StartReading(); }
        if ((changed & (0x0F | MotorOn | DriveSelect)) != 0) { SetLines(); }
    }

    private void SetLines()
    {
        int lines = (EnabledDrive << 4) | Phases;
        if (lines == _lines) { return; }
        _lines = lines;
        Drives?.SetLines(Phases, EnabledDrive);
    }

    private void StartReading()
    {
        _shift = 0;
        _dataUntil = 0;
        _sinceEdge = 0;
        _isFirstWindow = true;
    }

    private void EndWrite()
    {
        _isWriting = false;
        _isBufferFull = false;
    }

    private int RunReading(IIwmDrives drives, int clocks)
    {
        if ((_state & L6) != 0) { return drives.Read(clocks, out _); }

        // A transition within a cell and a half of the last is a 1. Each cell from there on without one is a 0.
        int cell = CellClocks;
        int window = _isFirstWindow ? cell * 3 / 2 : cell;
        int turned = drives.Read(Math.Min(clocks, window - _sinceEdge), out bool pulse);
        _sinceEdge += turned;
        if (_sinceEdge == window)
        {
            Shift(bit: 0, _now + (ulong)turned);
            _sinceEdge = 0;
            _isFirstWindow = false;
        }

        if (pulse)
        {
            Shift(bit: 1, _now + (ulong)turned);
            _sinceEdge = 0;
            _isFirstWindow = true;
        }

        return turned;
    }

    private void Shift(int bit, ulong now)
    {
        _shift = (byte)((_shift << 1) | bit);
        if ((_shift & 0x80) == 0) { return; }
        _data = _shift;
        _shift = 0;
        _dataUntil = (Mode & Asynchronous) != 0
            ? ulong.MaxValue
            : now + (ulong)((2 * CellClocks) + (4 * ChipClocks));
    }

    private int RunWriting(IIwmDrives drives, int clocks)
    {
        if (!_isWriting) { return drives.Read(clocks, out _); }
        if (clocks < _clocksToBit)
        {
            _clocksToBit -= clocks;
            drives.Write(clocks, transition: false);
            return clocks;
        }

        clocks = _clocksToBit;
        if (_outputBits == 0 && (Mode & Asynchronous) != 0)
        {
            if (!_isBufferFull)
            {
                drives.Write(clocks, transition: false);
                _isWriting = false;
                return clocks;
            }

            _output = _buffer;
            _outputBits = BitsPerByte;
            _isBufferFull = false;
        }

        drives.Write(clocks, transition: (_output & 0x80) != 0);
        _output <<= 1;
        if (_outputBits > 0) { _outputBits--; }
        _clocksToBit = CellClocks;
        return clocks;
    }
}
