// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  Turns a machine's sound levels, one a tick of its clock, into stereo PCM at an exact rate: each level is held for
///  its tick and integrated over the exact fractional sample boundaries (a box filter), then a 20 Hz high-pass
///  removes DC and the result is clamped to ±1.
/// </summary>
/// <remarks>
///  <para>
///   The clock is <c>clocks</c> ticks every <c>seconds</c> seconds, an exact ratio, so a machine whose clock is not a
///   whole number of hertz still gets exactly <see cref="SampleRate"/> frames for each second of its clock. Levels are
///   integrated in double precision; samples, the filter and the clamp are single precision, in that order.
///  </para>
///  <para>
///   While no sink is attached nothing is integrated or buffered, but the ticks are counted, so attaching a sink later
///   finds the phase where it would have been. Members are used on the emulation thread.
///  </para>
/// </remarks>
public sealed class PcmIntegrator
{
    // 256 stereo frames.
    private const int BufferLength = 512;

    private readonly float[] _buffer = new float[BufferLength];
    private readonly float _highPass;
    private readonly int _step;
    private readonly int _period;
    private IAudioSink? _sink;
    private int _count;

    // The elapsed part of the sample being made, in units of which _period make a sample; a tick adds _step. It is the
    // AudioSampleClock's phase, held here so a tick reaches it without another object.
    private int _phase;
    private int _silentTicks;
    private double _leftIntegral;
    private double _rightIntegral;
    private float _previousLeft;
    private float _previousRight;
    private float _filteredLeft;
    private float _filteredRight;

    /// <summary>
    ///  Creates an integrator for a clock of a whole number of hertz, or of an exact ratio.
    /// </summary>
    /// <param name="sampleRate">PCM frames a second, at most one a tick.</param>
    /// <param name="ticksPerSecond">The clock's rate, as an exact ratio.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  The rate's numerator is 0 or more than half of <see cref="int.MaxValue"/>, its denominator 0 or more than
    ///  <see cref="int.MaxValue"/>, or the sample rate is above the clock's.
    /// </exception>
    public PcmIntegrator(int sampleRate, ClockRate ticksPerSecond)
        : this(sampleRate, Checked(ticksPerSecond.Numerator), Checked(ticksPerSecond.Denominator))
    {
    }

    /// <summary>
    ///  Creates an integrator whose clock is <paramref name="clocks"/> ticks every <paramref name="seconds"/> seconds.
    /// </summary>
    /// <param name="sampleRate">PCM frames a second, at most one a tick.</param>
    /// <param name="clocks">
    ///  Ticks every <paramref name="seconds"/> seconds, at most half of <see cref="int.MaxValue"/>.
    /// </param>
    /// <param name="seconds">The seconds those ticks take.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  A value is out of range, or the sample rate is above the clock's.
    /// </exception>
    public PcmIntegrator(int sampleRate, int clocks, int seconds)
    {
        // The clock checks the arguments and gives the phase's step and period.
        AudioSampleClock clock = new(sampleRate, clocks, seconds);
        _step = clock.Step;
        _period = clock.Period;
        SampleRate = sampleRate;
        _highPass = MathF.Exp(-2 * MathF.PI * 20 / sampleRate);
    }

    /// <summary>
    ///  Gets the PCM frame rate.
    /// </summary>
    public int SampleRate { get; }

    /// <summary>
    ///  Gets whether a sink is attached, so levels given are heard; a machine can skip working them out otherwise.
    /// </summary>
    public bool Listening => _sink is not null;

    /// <summary>
    ///  Gets the input ticks until a full block is sent, or <see cref="long.MaxValue"/> when there is no sink.
    /// </summary>
    public long TicksUntilFlush => _sink is null
        ? long.MaxValue
        : ((((BufferLength - _count) / 2) * (long)_period) - _phase + _step - 1) / _step;

    /// <summary>
    ///  Gets or sets the caller-owned synchronous sink, or null for none. Changing it discards PCM not yet flushed and
    ///  the filter's history, but keeps the clock's phase; flush first to keep the samples.
    /// </summary>
    public IAudioSink? Sink
    {
        get => _sink;
        set
        {
            if (ReferenceEquals(_sink, value))
            {
                return;
            }

            _phase = (int)((_phase + ((long)_silentTicks * _step)) % _period);
            _silentTicks = 0;
            _sink = value;
            ClearSignal();
        }
    }

    /// <summary>
    ///  Integrates one tick of the clock, for a stereo source.
    /// </summary>
    /// <param name="left">The left level.</param>
    /// <param name="right">The right level.</param>
    public void Tick(float left, float right)
    {
        if (_sink is null)
        {
            // A whole period of ticks does not change the fractional PCM phase.
            if (++_silentTicks == _period) { _silentTicks = 0; }
            return;
        }

        int phase = _phase;
        int next = phase + _step;
        if (next < _period)
        {
            _phase = next;
            _leftIntegral += left * (double)_step;
            _rightIntegral += right * (double)_step;
            return;
        }

        int weight = _period - phase;
        _phase = next - _period;
        _leftIntegral += left * (double)weight;
        _rightIntegral += right * (double)weight;
        Emit(left, right);
    }

    /// <summary>
    ///  Integrates one tick of a mono source's clock: the sample goes to both channels. A source uses these one-level
    ///  overloads or the two-level ones, not both, as each keeps only the integrals and filter it needs: mixed, the
    ///  right channel's would go stale.
    /// </summary>
    /// <param name="level">The level.</param>
    public void Tick(float level)
    {
        if (_sink is null)
        {
            if (++_silentTicks == _period) { _silentTicks = 0; }
            return;
        }

        int phase = _phase;
        int next = phase + _step;
        if (next < _period)
        {
            _phase = next;
            _leftIntegral += level * (double)_step;
            return;
        }

        _phase = next - _period;
        _leftIntegral += level * (double)(_period - phase);
        EmitMono(level);
    }

    /// <summary>
    ///  Integrates a run of a mono source's ticks at one level, as that many calls to <see cref="Tick(float)"/> would,
    ///  but for the rounding of the sums within a sample.
    /// </summary>
    /// <param name="ticks">The ticks, zero or more.</param>
    /// <param name="level">The level.</param>
    public void Advance(int ticks, float level)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(ticks);
        if (_sink is null)
        {
            // Short runs, as a machine gives a cycle at a time, need no division.
            long silent = _silentTicks + (long)ticks;
            _silentTicks = silent < _period ? (int)silent : (int)(silent % _period);
            return;
        }

        while (ticks > 0)
        {
            int phase = _phase;
            long end = phase + ((long)ticks * _step);
            if (end < _period)
            {
                _leftIntegral += level * (double)(end - phase);
                _phase = (int)end;
                return;
            }

            int toBoundary = ((_period - phase) + _step - 1) / _step;
            _leftIntegral += level * (double)(_period - phase);
            _phase = phase + (toBoundary * _step) - _period;
            EmitMono(level);
            ticks -= toBoundary;
        }
    }

    /// <summary>
    ///  Integrates a run of a stereo source's ticks at one pair of levels, as that many calls to
    ///  <see cref="Tick(float, float)"/> would, but for the rounding of the sums within a sample.
    /// </summary>
    /// <param name="ticks">The ticks, zero or more.</param>
    /// <param name="left">The left level.</param>
    /// <param name="right">The right level.</param>
    public void Advance(int ticks, float left, float right)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(ticks);
        if (_sink is null)
        {
            // Short runs, as a machine gives a cycle at a time, need no division.
            long silent = _silentTicks + (long)ticks;
            _silentTicks = silent < _period ? (int)silent : (int)(silent % _period);
            return;
        }

        while (ticks > 0)
        {
            // A run that ends within the sample, as one of a cycle or two does but at a boundary, needs no division.
            int phase = _phase;
            long end = phase + ((long)ticks * _step);
            if (end < _period)
            {
                double within = (double)(end - phase);
                _leftIntegral += left * within;
                _rightIntegral += right * within;
                _phase = (int)end;
                return;
            }

            // The ticks to the one that ends the sample: the first n with phase + n * step at or past the period.
            int toBoundary = ((_period - phase) + _step - 1) / _step;
            _leftIntegral += left * (double)(_period - phase);
            _rightIntegral += right * (double)(_period - phase);
            _phase = phase + (toBoundary * _step) - _period;
            Emit(left, right);
            ticks -= toBoundary;
        }
    }

    /// <summary>
    ///  Delivers the partial block, without rounding up an incomplete sample or resetting the phase.
    /// </summary>
    public void Flush()
    {
        int count = _count;
        _count = 0;
        if (count != 0)
        {
            _sink?.WriteSamples(_buffer.AsSpan(0, count));
        }
    }

    /// <summary>
    ///  Discards PCM not yet flushed and resets the phase and the filter, keeping the sink.
    /// </summary>
    public void Reset()
    {
        _phase = 0;
        _silentTicks = 0;
        ClearSignal();
    }

    /// <summary>
    ///  Resets as <see cref="Reset()"/> does, with the filter settled at the levels the signal goes on from, so that
    ///  sound taken up partway, as from a save state, does not begin with a step that is heard as a pop.
    /// </summary>
    /// <param name="left">The left level now.</param>
    /// <param name="right">The right level now.</param>
    public void Reset(float left, float right)
    {
        Reset();
        _previousLeft = left;
        _previousRight = right;
    }

    private static int Checked(ulong value)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan(value, (ulong)int.MaxValue, "ticksPerSecond");
        return (int)value;
    }

    // Ends a sample: the box filter's average, the high-pass, the clamp. The tick that ended it, at the given levels,
    // starts the next one with what is left of it past the boundary.
    private void Emit(float left, float right)
    {
        float sampleLeft = (float)(_leftIntegral / _period);
        float sampleRight = (float)(_rightIntegral / _period);
        _leftIntegral = left * (double)_phase;
        _rightIntegral = right * (double)_phase;
        _filteredLeft = _highPass * (_filteredLeft + (sampleLeft - _previousLeft));
        _filteredRight = _highPass * (_filteredRight + (sampleRight - _previousRight));
        _previousLeft = sampleLeft;
        _previousRight = sampleRight;
        _buffer[_count++] = Math.Clamp(_filteredLeft, -1, 1);
        _buffer[_count++] = Math.Clamp(_filteredRight, -1, 1);
        if (_count == _buffer.Length)
        {
            Flush();
        }
    }

    // Ends a mono sample, as Emit does for both channels with equal levels, and writes it to both.
    private void EmitMono(float level)
    {
        float sample = (float)(_leftIntegral / _period);
        _leftIntegral = level * (double)_phase;
        _filteredLeft = _highPass * (_filteredLeft + (sample - _previousLeft));
        _previousLeft = sample;
        float value = Math.Clamp(_filteredLeft, -1, 1);
        _buffer[_count++] = value;
        _buffer[_count++] = value;
        if (_count == _buffer.Length)
        {
            Flush();
        }
    }

    private void ClearSignal()
    {
        _count = 0;
        _leftIntegral = _rightIntegral = 0;
        _previousLeft = _previousRight = 0;
        _filteredLeft = _filteredRight = 0;
    }
}
