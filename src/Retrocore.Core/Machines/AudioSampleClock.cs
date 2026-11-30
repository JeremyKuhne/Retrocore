// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  Integer phase accumulator for exact input-clock-to-PCM conversion.
/// </summary>
/// <remarks>
///  The input clock is <c>clocks</c> ticks every <c>seconds</c> seconds, so a rate that is not a whole number of
///  hertz, such as the Apple III's 14.318 MHz / 14 (11,250,000 ticks every 11 seconds), is still exact. A tick
///  advances the phase by <see cref="Step"/>, and a frame ends each time it passes <see cref="Period"/>.
/// </remarks>
internal sealed class AudioSampleClock
{
    private readonly int _step;
    private readonly int _period;
    private int _phase;

    /// <summary>
    ///  Creates a clock with at most one PCM frame per input tick.
    /// </summary>
    /// <param name="sampleRate">PCM frames per second.</param>
    /// <param name="clocks">Input ticks every <paramref name="seconds"/> seconds.</param>
    /// <param name="seconds">The seconds that <paramref name="clocks"/> ticks take.</param>
    internal AudioSampleClock(int sampleRate, int clocks, int seconds = 1)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(clocks, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(clocks, int.MaxValue / 2);
        ArgumentOutOfRangeException.ThrowIfLessThan(seconds, 1);
        ArgumentOutOfRangeException.ThrowIfLessThan(sampleRate, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan((long)sampleRate * seconds, clocks, nameof(sampleRate));
        _step = sampleRate * seconds;
        _period = clocks;
    }

    /// <summary>
    ///  Gets the elapsed fraction of a PCM frame, in units of which <see cref="Period"/> make a frame.
    /// </summary>
    internal int Phase => _phase;

    /// <summary>
    ///  Gets the phase one input tick adds.
    /// </summary>
    internal int Step => _step;

    /// <summary>
    ///  Gets the phase of a whole PCM frame, which is also the number of input ticks that leave the phase unchanged.
    /// </summary>
    internal int Period => _period;

    /// <summary>
    ///  Advances one input tick and reports a completed PCM frame.
    /// </summary>
    /// <returns>Whether a frame boundary was crossed.</returns>
    internal bool Tick()
    {
        _phase += _step;
        if (_phase < _period)
        {
            return false;
        }

        _phase -= _period;
        return true;
    }

    /// <summary>
    ///  Advances discarded ticks while retaining their exact fractional phase.
    /// </summary>
    /// <param name="cycles">The number of input ticks.</param>
    internal void Advance(int cycles)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(cycles);
        _phase = (int)((_phase + ((long)cycles * _step)) % _period);
    }

    /// <summary>
    ///  Moves the phase on by part of a frame that does not reach its end.
    /// </summary>
    /// <param name="phase">The phase to add, less than what is left of the frame.</param>
    internal void AddWithinFrame(int phase) => _phase += phase;

    /// <summary>
    ///  Restarts the fractional clock.
    /// </summary>
    internal void Reset() => _phase = 0;
}
