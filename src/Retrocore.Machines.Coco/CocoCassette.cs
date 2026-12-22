// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Trs80;

namespace Retrocore.Machines.Coco;

/// <summary>
///  The Color Computer's cassette: the 1500 baud signal Color BASIC writes through the DAC and reads on PIA 1's PA0,
///  as <c>.cas</c> bytes, or a recording's sound, played from a <c>.wav</c> file.
/// </summary>
/// <remarks>
///  <para>
///   Each bit is one cycle of a square wave, least significant bit first: 1200 Hz for a 0 and 2400 Hz for a 1. A
///   <c>.cas</c> file holds the bytes, leaders and sync bytes included. The tape moves only while PIA 1's CA2 closes
///   the motor relay. Recording times the DAC's crossings of its midpoint, turns each cycle back into a bit, and
///   aligns the bits to bytes on each block's leader.
///  </para>
///  <para>
///   A recording plays its samples through the cassette input's circuit: the audio reaches the comparator through a
///   coupling capacitor, which takes away any DC offset, and the comparator switches where the signal crosses its
///   middle, with a little hysteresis against noise (<see cref="WaveTape.Levels"/>). PA0 reads the comparator, so
///   Color BASIC times the cycles itself, as it does a real tape's, speed drift and all.
///  </para>
/// </remarks>
public sealed class CocoCassette
{
    // Time units (8 crystal periods) a second, and in a cycle of each tone.
    private readonly double _unitsPerSecond;
    private readonly double _zeroCycleUnits;
    private readonly double _oneCycleUnits;
    private readonly double _thresholdUnits;

    // A .cas file leaves out the silence before each leader, where Color BASIC waits half a second for the motor
    // to come up to speed; playing puts it back so the leader is still running when BASIC starts reading. A $55 inside
    // a block is not a leader: silence there would cut the block's bits apart.
    private readonly double _gapUnits;

    // The $55 bytes in a row, between blocks, that make a leader: Color BASIC writes 128 before the name block and
    // before the data. Between blocks that follow one another there are only the two that end and start them.
    private const int LeaderRun = 32;

    // The $55 bytes of the leaders Color BASIC writes, which one a .cas file has cut short is played with.
    private const int LeaderLength = 128;

    // The type and the length of a tape's name block, and where its data has the gap flag: not 0 for a file whose
    // writer stopped the motor after every block.
    private const int NameBlock = 0;
    private const int NameLength = 15;
    private const int GapFlag = 10;

    private CassetteImage? _tape;

    // A recording that plays: its comparator levels, a bit a sample, its samples a second, and how far it has played,
    // in time units.
    private WaveTape? _wave;
    private ulong[] _levels = [];
    private int _frames;
    private int _rate;
    private double _waveUnits;

    // Where the tape's leaders start, found by walking its blocks, with the $55 bytes to play before each one's own and
    // whether the trailer the silence goes after is to be played too, and the length of tape they were found for.
    private Dictionary<int, (int Bytes, bool Trailer)>? _leaders;
    private int _leadersLength;
    private int _byteIndex;
    private int _bitIndex;
    private double _phase;
    private double _cycleLength;
    private bool _inGap;

    // The leader being played, by where it starts, the bits still to play before its own, and how many of them are left
    // when its silence comes, or -1 once it has.
    private int _leaderAt;
    private int _leaderBits;
    private int _silenceAt;
    private double _sinceCrossing;
    private bool _wasHigh;
    private int _recordByte;
    private int _recordBits;
    private CocoTapeBlockState _recordState;
    private int _blockRemaining;

    /// <summary>
    ///  Creates a stopped cassette on a Color Computer's clock.
    /// </summary>
    public CocoCassette()
        : this(CocoTiming.TimeRate)
    {
    }

    /// <summary>
    ///  Creates a stopped cassette.
    /// </summary>
    /// <param name="timeRate">The rate the machine's time units pass at.</param>
    public CocoCassette(ClockRate timeRate)
    {
        _unitsPerSecond = timeRate.Hertz;
        _zeroCycleUnits = _unitsPerSecond / 1200;
        _oneCycleUnits = _unitsPerSecond / 2400;
        _thresholdUnits = (_zeroCycleUnits + _oneCycleUnits) / 2;
        _gapUnits = _unitsPerSecond / 2;
    }

    /// <summary>
    ///  Gets whether the tape plays, records or is stopped.
    /// </summary>
    public TapeMode Mode { get; private set; }

    /// <summary>
    ///  Gets the level on PA0: the playing tape's signal, or high with none.
    /// </summary>
    public bool Input { get; private set; } = true;

    /// <summary>
    ///  Gets whether the playing tape has run out.
    /// </summary>
    public bool AtEnd => Mode == TapeMode.Playing
        && (_wave is not null ? Frame >= _frames : _tape is not null && _byteIndex >= _tape.Bytes.Count);

    /// <summary>
    ///  Gets the bytes recorded or played so far, or the samples of a recording played so far.
    /// </summary>
    public int Position => _wave is not null ? (int)Math.Min(Frame, _frames) : _byteIndex;

    /// <summary>
    ///  Gets whether the playing tape is in the silence before a leader.
    /// </summary>
    internal bool InGap => _inGap && _wave is null;

    /// <summary>
    ///  Gets the bytes on the tape, or the samples of a recording.
    /// </summary>
    public int Length => _wave is not null ? _frames : _tape?.Bytes.Count ?? 0;

    // The sample the recording has reached.
    private long Frame => (long)(_waveUnits * _rate / _unitsPerSecond);

    /// <summary>
    ///  Starts playing a tape from its start.
    /// </summary>
    /// <param name="tape">The tape.</param>
    public void Play(CassetteImage tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Load(tape, TapeMode.Playing);
    }

    /// <summary>
    ///  Starts playing a recording from its start.
    /// </summary>
    /// <param name="recording">The recording.</param>
    public void Play(WaveTape recording)
    {
        ArgumentNullException.ThrowIfNull(recording);
        ulong[] levels = recording.Levels();
        Load(tape: null, TapeMode.Playing);
        _wave = recording;
        _levels = levels;
        _frames = recording.Frames;
        _rate = recording.SampleRate;
    }

    /// <summary>
    ///  Starts recording onto a tape, appending to it.
    /// </summary>
    /// <param name="tape">The tape.</param>
    public void Record(CassetteImage tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Load(tape, TapeMode.Recording);
    }

    /// <summary>
    ///  Stops and removes the tape.
    /// </summary>
    public void Stop()
    {
        _tape = null;
        _wave = null;
        _levels = [];
        Mode = TapeMode.Stopped;
        Input = true;
    }

    /// <summary>
    ///  Advances the tape while the motor runs.
    /// </summary>
    /// <param name="units">Time units.</param>
    /// <param name="motor">Whether the motor relay is closed.</param>
    /// <param name="dac">The DAC's value, 0-63, which recording reads.</param>
    internal void Tick(int units, bool motor, int dac)
    {
        if (!motor) { return; }
        if (_wave is not null)
        {
            PlayWave(units);
            return;
        }

        if (_tape is not { } tape) { return; }
        if (Mode == TapeMode.Playing)
        {
            Play(tape, units);
        }
        else if (Mode == TapeMode.Recording)
        {
            Listen(tape, units, dac);
        }
    }

    private void Load(CassetteImage? tape, TapeMode mode)
    {
        _tape = tape;
        _wave = null;
        _levels = [];
        _waveUnits = 0;
        _leaders = null;
        Mode = mode;
        _byteIndex = mode == TapeMode.Recording && tape is not null ? tape.Bytes.Count : 0;
        _bitIndex = 0;
        _phase = 0;
        _cycleLength = 0;
        _inGap = false;
        _leaderAt = -1;
        _leaderBits = 0;
        _silenceAt = -1;
        _sinceCrossing = 0;
        _wasHigh = false;
        _recordByte = 0;
        _recordBits = 0;
        _recordState = CocoTapeBlockState.Seeking;
        _blockRemaining = 0;
        Input = true;
    }

    // A recording plays sample by sample while the motor runs; past its end the input rests high, as with no tape.
    private void PlayWave(int units)
    {
        _waveUnits += units;
        long frame = Frame;
        Input = frame >= _frames || (_levels[(int)(frame >> 6)] & (1UL << (int)(frame & 63))) != 0;
    }

    // Where a tape's leaders start: walking it block by block, as Color BASIC reads it (the $55s before a block, its
    // $3C sync byte, its type and length, then its data and checksum, which are passed over), each run of at least
    // LeaderRun $55 bytes between blocks, and one at the tape's start. The $55 straight after a block's checksum is its
    // trailer, which CSAVE writes before it stops the motor, so the silence goes after it, as on a real tape: the
    // checksum's last cycle then ends on the trailer's edges, whichever edge Color BASIC times cycles from (CBTPHA),
    // not half a second later. Where the motor is not known to have stopped, a trailer is not passed over if that would
    // leave a leader one short of LeaderRun, so a leader of just LeaderRun $55 bytes with no trailer before it keeps its
    // silence; on a tape without trailers, which the bytes cannot tell from one with them, the silence comes one $55 into
    // each longer leader, which still leaves it long.
    // Where a run is not followed by a whole block's sync byte, the run and the one byte after it are passed over, and
    // the walk goes on from there. A $55 inside a block is never one.
    //
    // Many .cas files have had their leaders cut to a byte or a few, which no ROM could read from a real tape: BASIC
    // stops the motor after the name block, and the data would pass before it listens again. So where BASIC writes a
    // leader (before a name block, after one, and before every block of a file with gaps) and there is a shorter run,
    // the silence is played and what is missing of the leader before what there is of it, and where not even the trailer is
    // left, a trailer before the silence. The file is not changed.
    private static Dictionary<int, (int Bytes, bool Trailer)> Leaders(IReadOnlyList<byte> bytes)
    {
        Dictionary<int, (int Bytes, bool Trailer)> leaders = [];
        int at = 0;
        bool trailer = true;
        bool stopped = true;
        bool gapped = false;
        while (at < bytes.Count)
        {
            int run = at;
            while (run < bytes.Count && bytes[run] == 0x55) { run++; }
            if (run - at >= LeaderRun || (at == 0 && run > 0)) { leaders.Add(at, (0, false)); }
            if (run >= bytes.Count) { break; }
            if (bytes[run] != 0x3C || run + 2 >= bytes.Count)
            {
                at = run + 1;
                continue;
            }

            bool name = bytes[run + 1] == NameBlock && bytes[run + 2] >= NameLength;
            if (run - at < LeaderLength && (stopped || name))
            {
                leaders[at] = (LeaderLength - (run - at), !trailer && run == at);
            }

            // The sync byte, the type, the length, the data and the checksum, then the trailer.
            int data = run + 3;
            at = data + bytes[run + 2] + 1;
            if (name && data + GapFlag < bytes.Count) { gapped = bytes[data + GapFlag] != 0; }
            stopped = name || gapped;
            int follow = Run(bytes, at);
            trailer = follow != 0 && (stopped || follow != LeaderRun);
            if (trailer) { at++; }
        }

        return leaders;
    }

    // How many $55 bytes there are at an index, counted as far as one past the fewest that make a leader.
    private static int Run(IReadOnlyList<byte> bytes, int at)
    {
        int run = at;
        while (run < bytes.Count && run - at <= LeaderRun && bytes[run] == 0x55) { run++; }
        return run - at;
    }

    private void Play(CassetteImage tape, int units)
    {
        IReadOnlyList<byte> bytes = tape.Bytes;
        _phase += units;
        while (true)
        {
            if (_cycleLength == 0)
            {
                if (_byteIndex >= bytes.Count)
                {
                    Input = true;
                    return;
                }

                if (_leaders is null || _leadersLength != bytes.Count)
                {
                    _leaders = Leaders(bytes);
                    _leadersLength = bytes.Count;
                }

                if (_bitIndex == 0
                    && _leaderAt != _byteIndex
                    && _leaders.TryGetValue(_byteIndex, out (int Bytes, bool Trailer) before))
                {
                    _leaderAt = _byteIndex;
                    _silenceAt = before.Bytes * 8;
                    _leaderBits = _silenceAt + (before.Trailer ? 8 : 0);
                }

                if (_leaderBits == _silenceAt)
                {
                    _inGap = true;
                    _silenceAt = -1;
                    _cycleLength = _gapUnits;
                }
                else
                {
                    // $55's bits, least significant first, are a 1 then a 0.
                    _inGap = false;
                    bool one = _leaderBits > 0 ? (_leaderBits & 1) == 0 : (bytes[_byteIndex] & (1 << _bitIndex)) != 0;
                    _cycleLength = one ? _oneCycleUnits : _zeroCycleUnits;
                }
            }

            if (_phase < _cycleLength) { break; }
            _phase -= _cycleLength;
            _cycleLength = 0;
            if (_inGap) { continue; }
            if (_leaderBits > 0)
            {
                _leaderBits--;
                continue;
            }

            if (++_bitIndex == 8)
            {
                _bitIndex = 0;
                _byteIndex++;
            }
        }

        Input = _inGap || _phase < _cycleLength / 2;
    }

    // Between blocks the bits slide through a window until it reads $55; in the leader they slide until it reads
    // the $3C sync byte, which alone fixes the alignment, since $55 matches at every even offset. Each eight
    // leader bits record one $55.
    private void Bit(CassetteImage tape, bool one)
    {
        if (_recordState is CocoTapeBlockState.Seeking or CocoTapeBlockState.Leader)
        {
            // The newest bit is the most significant of a byte sent least significant bit first.
            _recordByte = (_recordByte >> 1) | (one ? 0x80 : 0);
            if (_recordState == CocoTapeBlockState.Seeking)
            {
                if (_recordByte == 0x55)
                {
                    Append(tape, 0x55);
                    _recordState = CocoTapeBlockState.Leader;
                    _recordBits = 0;
                }

                return;
            }

            if (_recordByte == 0x3C)
            {
                Append(tape, 0x3C);
                _recordState = CocoTapeBlockState.Type;
                _recordByte = 0;
                _recordBits = 0;
            }
            else if (++_recordBits == 8)
            {
                Append(tape, 0x55);
                _recordBits = 0;
            }

            return;
        }

        if (one) { _recordByte |= 1 << _recordBits; }
        if (++_recordBits < 8) { return; }
        byte value = (byte)_recordByte;
        _recordByte = 0;
        _recordBits = 0;
        switch (_recordState)
        {
            case CocoTapeBlockState.Type:
                Append(tape, value);
                _recordState = CocoTapeBlockState.Length;
                return;
            case CocoTapeBlockState.Length:
                Append(tape, value);
                _blockRemaining = value;
                _recordState = value == 0 ? CocoTapeBlockState.Checksum : CocoTapeBlockState.Data;
                return;
            case CocoTapeBlockState.Data:
                Append(tape, value);
                if (--_blockRemaining == 0) { _recordState = CocoTapeBlockState.Checksum; }
                return;
            case CocoTapeBlockState.Checksum:
                Append(tape, value);
                _recordState = CocoTapeBlockState.Trailer;
                return;
            default:
                // The trailer's last cycle runs into whatever BASIC writes next, so it is recorded as written.
                Append(tape, 0x55);
                _recordState = CocoTapeBlockState.Seeking;
                return;
        }
    }

    private void Append(CassetteImage tape, byte value)
    {
        tape.Append(value);
        _byteIndex++;
    }

    // A cycle runs from one rising crossing of the DAC's midpoint to the next; a long one is a 0. A block's trailer
    // that runs into a silence while the motor runs ends there: its last bit is a 0, whose cycle the silence leaves
    // without a closing edge. So a trailer is recorded when silence follows it with the motor running, as during
    // MOTORON's delay and in a recording read as CAS; the last trailer CSAVE writes is not, as the motor stops before
    // its cycle ends.
    private void Listen(CassetteImage tape, int units, int dac)
    {
        _sinceCrossing += units;
        if (_recordState == CocoTapeBlockState.Trailer && _recordBits == 7 && _sinceCrossing >= _zeroCycleUnits * 2)
        {
            Bit(tape, one: false);
        }

        bool high = dac >= 32;
        if (high && !_wasHigh)
        {
            double length = _sinceCrossing;
            _sinceCrossing = 0;
            if (length < _zeroCycleUnits * 2)
            {
                Bit(tape, length < _thresholdUnits);
            }
        }

        _wasHigh = high;
    }
}
