// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media.Trs80;

namespace Retrocore.Machines.Trs80;

/// <summary>
///  The cassette interface: port <c>$FF</c> drives the output, the motor relay and the input latch.
/// </summary>
/// <remarks>
///  <para>
///   Each bit is a cell starting with a clock pulse; a 1 adds a data pulse half a cell later. A cell is 2 ms at
///   Level II's 500 baud and 4 ms at Level I's 250. Playing sets the input latch at each pulse, which reading
///   port <c>$FF</c> bit 7 shows and writing the port clears. Recording times the pulses the program writes
///   (output going positive) and turns them back into bytes, aligned so the <c>$A5</c> sync byte after the
///   leader starts a byte.
///  </para>
///  <para>
///   The Model III's and 4's interface also plays and records 1500 baud tapes (<see cref="Trs80HighSpeedTape"/>):
///   a tape that opens with the 1500 baud leader plays at that speed, and a recording holding a 1500 baud leader
///   and sync byte is saved as one.
///  </para>
///  <para>
///   A recording holds its bits until the motor stops, then packs them into bytes. Meanwhile the tape counts each bit
///   heard as a change, and its snapshot takes the bytes they make so far (<see cref="Buffered"/>) without stopping.
///  </para>
/// </remarks>
public sealed partial class Trs80Cassette : ICassetteRecorder
{
    private const byte SyncByte = 0xA5;

    private readonly int _cellCycles;
    private CassetteImage? _tape;
    private bool _recording;
    private bool _latch;
    private int _outputLevel;
    private long _time;

    // Playback: the byte and bit under the head, and when the next pulse comes.
    private int _byte;
    private int _bit;
    private long _cellStart;
    private bool _dataPending;

    // Recording: the bits heard and the clock pulse that started the current cell.
    private readonly List<bool> _bits = [];
    private long _lastClock = -1;
    private bool _cellHasData;

    // The Model III's and 4's 1500 baud signal, and the same while a 1500 baud tape plays.
    private readonly Trs80HighSpeedTape? _highSpeed;
    private Trs80HighSpeedTape? _playingHighSpeed;

    /// <summary>
    ///  Creates the interface.
    /// </summary>
    /// <param name="baud">500 for Level II, 250 for Level I.</param>
    /// <param name="clockHertz">The rate <see cref="Tick"/> is called at: the Model I's Z80 clock by default.</param>
    /// <param name="highSpeed">
    ///  Whether the interface also plays and records 1500 baud tapes, as the Model III's does.
    /// </param>
    internal Trs80Cassette(int baud, int clockHertz = Trs80Timing.ClockHertz, bool highSpeed = false)
    {
        _cellCycles = clockHertz / baud;
        _highSpeed = highSpeed ? new() : null;
    }

    /// <summary>
    ///  Gets the output that the program last wrote, bits 0-1 of port <c>$FF</c>: 1 for one side, 2 for the other and
    ///  0 for rest.
    /// </summary>
    internal int OutputLevel => _outputLevel;

    /// <summary>
    ///  Gets the 1500 baud signal's level, which port <c>$FF</c> bit 0 reads: true while high.
    /// </summary>
    internal bool Level => _playingHighSpeed is { Level: true };

    /// <summary>
    ///  Gets whether the 1500 baud signal has risen since <see cref="TakeEdges"/>.
    /// </summary>
    internal bool Rose => _playingHighSpeed is { Rose: true };

    /// <summary>
    ///  Gets whether the 1500 baud signal has fallen since <see cref="TakeEdges"/>.
    /// </summary>
    internal bool Fell => _playingHighSpeed is { Fell: true };

    /// <summary>
    ///  Clears the 1500 baud edges seen.
    /// </summary>
    internal void TakeEdges() => _highSpeed?.TakeEdges();

    /// <summary>
    ///  Gets whether the input latch holds a pulse the program has not cleared.
    /// </summary>
    internal bool Latch => _latch;

    /// <summary>
    ///  Gets whether the motor relay is closed.
    /// </summary>
    public bool MotorOn { get; private set; }

    /// <summary>
    ///  Gets the T-states of one bit cell.
    /// </summary>
    public int CellCycles => _cellCycles;

    /// <summary>
    ///  Loads a tape to play from the start; the motor moves it.
    /// </summary>
    /// <param name="tape">The tape.</param>
    public void Play(CassetteImage tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Stop();
        _tape = tape;
        _byte = 0;
        _bit = 0;
        _cellStart = -1;
        _playingHighSpeed = _highSpeed is not null && Trs80HighSpeedTape.IsHighSpeed(tape.Bytes) ? _highSpeed : null;
        _playingHighSpeed?.Play(tape.Bytes);
    }

    /// <summary>
    ///  Loads a tape to record onto, appending what the program writes while the motor runs.
    /// </summary>
    /// <param name="tape">The tape.</param>
    public void Record(CassetteImage tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Stop();
        _tape = tape;
        _recording = true;
        tape.Recorder = this;
    }

    /// <summary>
    ///  Stops the deck, finishing a recording, and ejects the tape.
    /// </summary>
    public void Stop()
    {
        if (_recording) { Flush(); }
        if (_tape is { } tape && ReferenceEquals(tape.Recorder, this)) { tape.Recorder = null; }
        _tape = null;
        _recording = false;
        _playingHighSpeed = null;
    }

    /// <summary>
    ///  Gets the transport's mode.
    /// </summary>
    public TapeMode Mode => _tape is null ? TapeMode.Stopped : _recording ? TapeMode.Recording : TapeMode.Playing;

    /// <summary>
    ///  Gets the bytes played, or for a recording the whole bytes recorded so far.
    /// </summary>
    public long Position => _tape is null ? 0 : _recording ? Length : _playingHighSpeed?.Position ?? _byte;

    /// <summary>
    ///  Gets the tape's bytes: its length when playing, and when recording what is recorded, counting the bits
    ///  not yet saved.
    /// </summary>
    public long Length => _tape is not { } tape ? 0 : tape.Bytes.Count + (_recording ? _bits.Count / 8 : 0);

    /// <summary>
    ///  Gets whether a playing tape has run out.
    /// </summary>
    public bool AtEnd => _tape is { } tape && !_recording && (_playingHighSpeed?.AtEnd ?? _byte >= tape.Bytes.Count);

    /// <summary>
    ///  Moves a playing 500 or 250 baud tape's head from the end of one byte to the end of a later one, keeping where it
    ///  is in the bit cell, as if the bytes between had played. The head must be in the last cell of the byte before
    ///  <paramref name="from"/> with its data pulse past and read, or between that cell and the next.
    /// </summary>
    /// <param name="from">The byte the head would play next.</param>
    /// <param name="to">The later byte it is to play next instead, before the tape's end.</param>
    /// <returns>Whether the head was moved.</returns>
    internal bool TrySkip(int from, int to)
    {
        if (!MotorOn
            || _recording
            || _playingHighSpeed is not null
            || _tape is not { } tape
            || _latch
            || _dataPending
            || from <= 0
            || to <= from
            || to >= tape.Bytes.Count)
        {
            return false;
        }

        bool lastCell = _byte == from - 1 && _bit == 7 && _cellStart >= 0 && _time - _cellStart > _cellCycles / 2;
        bool betweenCells = _byte == from && _bit == 0 && _cellStart < 0;
        if (!lastCell && !betweenCells) { return false; }
        _byte += to - from;
        return true;
    }

    /// <summary>
    ///  Reads port <c>$FF</c>: bit 7 is the input latch.
    /// </summary>
    /// <returns>The port's value.</returns>
    internal byte Read() => (byte)(_latch ? 0xFF : 0x7F);

    /// <summary>
    ///  Writes port <c>$FF</c>: bits 0-1 the output level, bit 2 the motor; any write clears the input latch.
    /// </summary>
    /// <param name="value">The value.</param>
    internal void Write(byte value)
    {
        SetMotor((value & 0x04) != 0);
        WriteLevel(value);
    }

    /// <summary>
    ///  Opens or closes the motor relay, which the Model III and 4 drive from port <c>$EC</c>.
    /// </summary>
    /// <param name="motor">Whether the motor runs.</param>
    internal void SetMotor(bool motor)
    {
        if (motor == MotorOn) { return; }
        MotorOn = motor;
        if (!motor && _recording) { Flush(); }
    }

    /// <summary>
    ///  Writes the output level from bits 0-1, clearing the input latch, as port <c>$FF</c> does.
    /// </summary>
    /// <param name="value">The value.</param>
    internal void WriteLevel(byte value)
    {
        _latch = false;
        int level = value & 0x03;
        if (level == 1 && _outputLevel != 1 && MotorOn && _recording) { Pulse(); }

        // 1500 baud writes each cycle as 2, high, then 1, low.
        if (_highSpeed is { } highSpeed && MotorOn && _recording)
        {
            if (level == 2 && _outputLevel != 2) { highSpeed.RecordRise(_time); }
            else if (level == 1 && _outputLevel == 2 && highSpeed.RecordFall(_time)) { _tape?.Heard(); }
        }

        _outputLevel = level;
    }

    /// <summary>
    ///  Advances the tape one T-state.
    /// </summary>
    internal void Tick()
    {
        _time++;
        if (_playingHighSpeed is { } highSpeed)
        {
            if (MotorOn) { highSpeed.Tick(); }
            return;
        }

        if (!MotorOn || _recording || _tape is not { } tape || _byte >= tape.Bytes.Count) { return; }

        // CAS drops the silent gaps where the writer paused, such as while CSAVE handled the file name. A pulse
        // due while the latch still holds an unread one waits, recreating the gap for a reader that is busy.
        bool due = _cellStart < 0
            || (_dataPending && _time - _cellStart == _cellCycles / 2)
            || _time - _cellStart >= _cellCycles;

        if (_latch && due)
        {
            if (_cellStart >= 0) { _cellStart++; }
            return;
        }

        // A cell's clock pulse at its start, then for a 1 its data pulse halfway.
        if (_cellStart < 0)
        {
            _cellStart = _time;
            _latch = true;
            _dataPending = ((tape.Bytes[_byte] >> (7 - _bit)) & 1) != 0;
            return;
        }

        long elapsed = _time - _cellStart;
        if (_dataPending && elapsed == _cellCycles / 2)
        {
            _latch = true;
            _dataPending = false;
        }

        if (elapsed < _cellCycles) { return; }
        if (++_bit == 8)
        {
            _bit = 0;
            _byte++;
        }

        _cellStart = -1;
    }

    // A pulse within the middle half of a cell is its data; any other starts the next cell.
    private void Pulse()
    {
        long since = _time - _lastClock;
        if (_lastClock >= 0 && !_cellHasData && since > _cellCycles / 4 && since < _cellCycles * 3 / 4)
        {
            _cellHasData = true;
            _tape?.Heard();
            return;
        }

        if (_lastClock >= 0) { _bits.Add(_cellHasData); }
        _lastClock = _time;
        _cellHasData = false;
        _tape?.Heard();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The bytes are those <see cref="Stop"/> or the motor stopping would append now: the cell under way counts as a
    ///   bit, and a 1500 baud recording's leader and sync byte make it 1500 baud.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<byte> Buffered()
    {
        if (!_recording) { return []; }
        if (_highSpeed?.Recorded() is { } highSpeed) { return highSpeed; }
        List<bool> bits = [.. _bits];
        if (_lastClock >= 0) { bits.Add(_cellHasData); }
        return Pack(bits);
    }

    // Appends the recorded bits to the tape as bytes, and lets them go.
    private void Flush()
    {
        if (_lastClock >= 0) { _bits.Add(_cellHasData); }
        _lastClock = -1;
        _cellHasData = false;

        // A 1500 baud leader and sync byte make the recording 1500 baud; otherwise it is 500 baud's pulses.
        IReadOnlyList<byte> bytes = _highSpeed?.TakeRecording() ?? Pack(_bits);
        _bits.Clear();
        if (_tape is not { } tape) { return; }
        foreach (byte value in bytes) { tape.Append(value); }
    }

    // Packs recorded bits into bytes, aligning the first sync byte after the leader to a byte boundary.
    private static List<byte> Pack(List<bool> bits)
    {
        List<byte> bytes = [];
        int start = 0;
        for (int index = 0; index + 8 <= bits.Count; index++)
        {
            if (ByteAt(bits, index) == SyncByte)
            {
                start = index % 8;
                break;
            }
        }

        for (int index = start; index + 8 <= bits.Count; index += 8) { bytes.Add(ByteAt(bits, index)); }
        return bytes;
    }

    private static byte ByteAt(List<bool> bits, int index)
    {
        int value = 0;
        for (int bit = 0; bit < 8; bit++) { value = (value << 1) | (bits[index + bit] ? 1 : 0); }
        return (byte)value;
    }
}
