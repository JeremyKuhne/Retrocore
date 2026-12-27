// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The IBM PC's speaker, which a timer's output and a bit that the program sets move together: it is driven while
///  both are high. An Ad Lib card's sound joins it here, as the two make the machine's.
/// </summary>
/// <remarks>
///  <para>
///   From sheet 8 of the system board's diagrams in the <i>IBM Personal Computer Technical Reference</i> (April 1983).
///  </para>
/// </remarks>
public sealed class PcSpeaker
{
    private const float Volume = 0.25f;

    // The speaker's clocks to a sample of the card's.
    private const int ClocksPerSample = AdLibCard.DotsPerSample / PcTiming.DotsPerClock;

    private readonly PcmIntegrator _pcm;
    private AdLibCard? _card;
    private int _clocks;
    private int _untilSample = ClocksPerSample;
    private bool _driven;

    /// <summary>
    ///  Creates the speaker.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    public PcSpeaker(int sampleRate = 48000) => _pcm = new(sampleRate, PcTiming.Clock);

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
        set => _pcm.Sink = value;
    }

    /// <summary>
    ///  Gets or sets whether the speaker is driven.
    /// </summary>
    public bool IsDriven
    {
        get => _driven;
        internal set
        {
            if (value == _driven) { return; }
            Send();
            _driven = value;
        }
    }

    /// <summary>
    ///  Sets the Ad Lib card whose sound joins the speaker's.
    /// </summary>
    internal AdLibCard? Card
    {
        set
        {
            _card = value;
            value?.CatchUp = Send;
        }
    }

    /// <summary>
    ///  Sends buffered samples to the sink.
    /// </summary>
    public void Flush()
    {
        Send();
        _pcm.Flush();
    }

    /// <summary>
    ///  Runs one of the processor's clocks.
    /// </summary>
    internal void Clock()
    {
        if (++_clocks >= 1024) { Send(); }
    }

    private void Send()
    {
        if (_clocks == 0) { return; }
        int clocks = _clocks;
        _clocks = 0;
        float level = _driven ? Volume : 0;
        if (_card is { } card)
        {
            // The card's timers run whether or not anyone listens.
            while (clocks >= _untilSample)
            {
                _pcm.Advance(_untilSample, level + card.Level);
                clocks -= _untilSample;
                _untilSample = ClocksPerSample;
                card.Sample();
            }

            _untilSample -= clocks;
            level += card.Level;
        }

        _pcm.Advance(clocks, level);
    }
}
