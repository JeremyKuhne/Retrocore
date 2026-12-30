// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Cpc;

/// <summary>
///  The CPC's sound: the AY-3-8912's three channels, as the stereo socket has them, and the tape; at 48 kHz.
/// </summary>
/// <remarks>
///  <para>
///   Channel A goes to the left through 10K, channel C to the right through 10K, and channel B to both through 22K each
///   (the circuit diagram in the <i>CPC464 Service Manual</i>). The loudspeaker in the case has all three alike.
///  </para>
///  <para>
///   The clocks are only counted until something looks at the sound or changes it, or a block of samples is full.
///  </para>
/// </remarks>
public sealed class CpcAudio
{
    private const int ClockHertz = 1_000_000;

    // The most a side can be is one channel and 10/22 of another.
    private const float SideLevel = 0.6f;
    private const float MiddleLevel = SideLevel * 10 / 22;
    private const float TapeLevel = 0.05f;

    // Bounds the work of the next observation.
    private const int MostOwed = 4096;

    // At 48 kHz a microsecond is 6 of a sample's 125 parts, so sums of the levels, which are floats, are exact in the
    // integrator's doubles, and a run of clocks adds up to what they do one by one.
    private readonly PcmIntegrator _pcm;
    private readonly Ay38910 _chip = new();
    private bool _tape;

    // The clocks not run yet, and how many there can be.
    private int _owed;
    private int _due = MostOwed;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    internal CpcAudio(int sampleRate = 48000)
    {
        _pcm = new(sampleRate, ClockRate.FromHertz(ClockHertz));
    }

    /// <summary>
    ///  Gets the sound chip, an AY-3-8912, whose port reads the keyboard, as it is now. Get it again after the
    ///  machine has run, rather than keep it.
    /// </summary>
    public Ay38910 Chip
    {
        get
        {
            CatchUp();
            return _chip;
        }
    }

    /// <summary>
    ///  Gets the sample rate in hertz.
    /// </summary>
    public int SampleRate => _pcm.SampleRate;

    /// <summary>
    ///  Gets or sets where samples go; null turns sound off.
    /// </summary>
    public IAudioSink? Sink
    {
        get => _pcm.Sink;
        set
        {
            CatchUp();
            _pcm.Sink = value;
            FindNextBlock();
        }
    }

    /// <summary>
    ///  Sends buffered samples to the sink.
    /// </summary>
    public void Flush()
    {
        CatchUp();
        _pcm.Flush();
        FindNextBlock();
    }

    /// <summary>
    ///  Counts one microsecond, a clock of the sound chip's, and makes the samples owed when they fill a block.
    /// </summary>
    /// <param name="tape">What the tape makes heard.</param>
    internal void Advance(bool tape)
    {
        if (tape != _tape)
        {
            CatchUp();
            _tape = tape;
        }

        if (++_owed >= _due) { CatchUp(); }
    }

    private void CatchUp()
    {
        if (_owed == 0) { return; }
        int clocks = _owed;
        _owed = 0;
        if (!_pcm.Listening || _chip.IsSteady)
        {
            _chip.Advance(clocks);
            Send(clocks);
        }
        else
        {
            while (clocks > 0)
            {
                // The clocks before the generators', and then theirs.
                int quiet = _chip.PassQuiet(clocks);
                if (quiet > 0) { Send(quiet); }
                clocks -= quiet;
                if (clocks == 0) { break; }
                _chip.Tick();
                Send(1);
                clocks--;
            }
        }

        FindNextBlock();
    }

    private void Send(int clocks)
    {
        if (!_pcm.Listening)
        {
            _pcm.Advance(clocks, 0, 0);
            return;
        }

        float middle = (_chip.ChannelLevel(1) * MiddleLevel) + (_tape ? TapeLevel : 0);
        _pcm.Advance(
            clocks,
            (_chip.ChannelLevel(0) * SideLevel) + middle,
            (_chip.ChannelLevel(2) * SideLevel) + middle);
    }

    // A full block goes to the sink in the clock that fills it.
    private void FindNextBlock() => _due = (int)Math.Min(_pcm.TicksUntilFlush, MostOwed);
}
