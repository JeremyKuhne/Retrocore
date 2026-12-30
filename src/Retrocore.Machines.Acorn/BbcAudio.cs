// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Acorn;

/// <summary>
///  The BBC Micro's sound: the SN76489, clocked at 4 MHz, through the internal speaker, as 48 kHz stereo.
/// </summary>
/// <remarks>
///  <para>
///   The chip is written over the slow data bus: while the addressable latch's bit 0 (sound write enable) is low, it
///   takes the system VIA's port A. Each sample is the chip's output averaged over the sample's time, then a 20 Hz
///   high-pass filter removes the DC a speaker would.
///  </para>
/// </remarks>
public sealed class BbcAudio
{
    // Bounds the work of the next observation.
    private const int MostOwed = 4096;

    // At 48 kHz a cycle is 3 of a sample's 125 parts, so sums of the levels, which are floats, are exact in the
    // integrator's doubles, and a run of cycles adds up to what they do one by one.
    private readonly PcmIntegrator _pcm;
    private readonly Sn76489 _chip = new();

    // The cycles not run yet, and how many there can be.
    private int _owed;
    private int _due = MostOwed;

    // The cycles since the chip's last step.
    private int _phase;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    /// <exception cref="ArgumentOutOfRangeException">The rate is not 1 to the CPU's 2 MHz.</exception>
    public BbcAudio(int sampleRate = 48000)
    {
        _pcm = new(sampleRate, ClockRate.FromHertz(BbcTiming.CpuHertz));
    }

    /// <summary>
    ///  Gets the sound chip, as it is now. Get it again after running the machine, rather than keep it.
    /// </summary>
    public Sn76489 Chip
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
    ///  Counts one CPU cycle, and runs the chip when a block of samples is due.
    /// </summary>
    internal void Advance()
    {
        if (++_owed >= _due) { CatchUp(); }
    }

    private void CatchUp()
    {
        int cycles = _owed;
        if (cycles == 0) { return; }
        _owed = 0;
        bool listening = _pcm.Listening;
        while (cycles > 0)
        {
            // The cycles at the chip's level, up to the one in which a step changes it.
            int quiet = _chip.QuietSteps;
            int run = Math.Min(cycles, ((quiet + 1) * BbcTiming.CyclesPerSoundStep) - _phase - 1);
            if (run > 0)
            {
                _pcm.Advance(run, listening ? _chip.Output : 0);
                _phase += run;
                _chip.SkipQuietSteps(_phase / BbcTiming.CyclesPerSoundStep);
                _phase %= BbcTiming.CyclesPerSoundStep;
                cycles -= run;
                if (cycles == 0) { break; }
            }

            _chip.Tick();
            _phase = 0;
            _pcm.Advance(1, listening ? _chip.Output : 0);
            cycles--;
        }

        FindNextBlock();
    }

    // A full block goes to the sink in the cycle that fills it.
    private void FindNextBlock() => _due = (int)Math.Min(_pcm.TicksUntilFlush, MostOwed);
}
