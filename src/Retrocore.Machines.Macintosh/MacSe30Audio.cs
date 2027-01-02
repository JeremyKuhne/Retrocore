// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The Macintosh SE/30's sound output: the sound chip's two channels through the filters and the volume of the two Sony
///  sound chips, as the jack at the back has them. The speaker inside plays their sum.
/// </summary>
/// <remarks>
///  <para>
///   The <em>Guide to the Macintosh Family Hardware</em>, second edition (Apple, 1990), chapter 13, gives the volume's 8
///   levels and a useful bandwidth of about 7.5 kHz. Here a filter of one pole has its corner there, and the levels are
///   evenly spaced from silence; the parts' real curves aren't documented.
///  </para>
/// </remarks>
public sealed class MacSe30Audio
{
    private const int TicksPerSecond = (int)(MacSe30Machine.ClocksPerSecond / MacSe30Bus.ClocksPerViaCycle);
    private const double Bandwidth = 7500;
    private const float Loudest = 7;

    private static readonly float s_follow = (float)(1 - Math.Exp(-2 * Math.PI * Bandwidth / TicksPerSecond));

    private readonly PcmIntegrator _pcm;
    private float _left;
    private float _right;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz, at most a sample a cycle of the E clock.</param>
    /// <exception cref="ArgumentOutOfRangeException">The rate is not 1 to the E clock's.</exception>
    public MacSe30Audio(int sampleRate = 48000) => _pcm = new(sampleRate, ClockRate.FromHertz(TicksPerSecond));

    /// <summary>
    ///  Gets the sample rate in hertz.
    /// </summary>
    public int SampleRate => _pcm.SampleRate;

    /// <summary>
    ///  Gets or sets where samples go, two to a frame, the left first; null turns sound off.
    /// </summary>
    public IAudioSink? Sink
    {
        get => _pcm.Sink;
        set => _pcm.Sink = value;
    }

    /// <summary>
    ///  Sends buffered samples to the sink.
    /// </summary>
    public void Flush() => _pcm.Flush();

    /// <summary>
    ///  Adds a cycle of the E clock.
    /// </summary>
    /// <param name="sound">The sound chip.</param>
    internal void Tick(AppleSoundChip sound)
    {
        if (!_pcm.Listening)
        {
            _pcm.Tick(0, 0);
            return;
        }

        float volume = sound.Volume / Loudest;
        _left += ((sound.Left * volume) - _left) * s_follow;
        _right += ((sound.Right * volume) - _right) * s_follow;
        _pcm.Tick(_left, _right);
    }
}
