// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Atari;

/// <summary>
///  The machine's sound: POKEY's four channels, the console speaker that <c>CONSOL</c> bit 3 drives and the serial bus's
///  AUDIO IN, mixed to the television's one channel and resampled for an <see cref="IAudioSink"/>.
/// </summary>
/// <remarks>
///  <para>
///   The documents give no levels to mix them by: here POKEY has four fifths, and the speaker and AUDIO IN a fifth each.
///  </para>
/// </remarks>
public sealed class AtariAudio
{
    private readonly AtariBus _bus;
    private readonly Pokey _pokey;
    private readonly PcmIntegrator _pcm;

    /// <summary>
    ///  Constructs the sound.
    /// </summary>
    /// <param name="bus">The bus with POKEY and GTIA.</param>
    /// <param name="sampleRate">Samples a second.</param>
    /// <exception cref="ArgumentOutOfRangeException">The rate is not 1 to the machine's clock.</exception>
    internal AtariAudio(AtariBus bus, int sampleRate = 48000)
    {
        _bus = bus;
        _pokey = bus.Pokey;
        _pcm = new(sampleRate, ClockRate.FromHertz(AtariTiming.CpuHertz(bus.Standard)));
    }

    /// <summary>
    ///  Gets the samples a second.
    /// </summary>
    public int SampleRate => _pcm.SampleRate;

    /// <summary>
    ///  Gets or sets where the samples go, interleaved stereo; null to stop.
    /// </summary>
    public IAudioSink? Sink
    {
        get => _pcm.Sink;
        set
        {
            _bus.Settle();
            _pcm.Sink = value;
        }
    }

    /// <summary>
    ///  Gets the level now: POKEY's channels and the speaker, 0 to 1, and a fifth either way for AUDIO IN.
    /// </summary>
    public float Level => (_pokey.Output * (0.8f / 60)) + (_bus.Gtia.Speaker ? 0.2f : 0) + (_bus.Cassette.SoundLevel * 0.2f);

    /// <summary>
    ///  Sends the samples so far to the sink.
    /// </summary>
    public void Flush()
    {
        _bus.Settle();
        _pcm.Flush();
    }

    /// <summary>
    ///  Advances by cycles in which the level stays as it is.
    /// </summary>
    /// <param name="cycles">How many.</param>
    internal void Advance(int cycles) => _pcm.Advance(cycles, _pcm.Listening ? Level : 0);

    /// <summary>
    ///  Takes the level for a machine cycle.
    /// </summary>
    internal void Tick()
    {
        if (!_pcm.Listening)
        {
            _pcm.Tick(0);
            return;
        }

        float level = Level;
        _pcm.Tick(level);
    }
}
