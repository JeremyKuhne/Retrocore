// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Hosting;

/// <summary>
///  Collects a machine's audio between display frames as 16-bit PCM, for the display panel to play.
/// </summary>
/// <remarks>
///  <para>
///   The panel only plays in time when the machine runs at its real speed; the run loop takes what has collected
///   with each frame. While nothing takes it, such as when stepping, only the latest second is kept.
///  </para>
/// </remarks>
/// <param name="channels">1 to mix to mono, as for the speaker alone; 2 for stereo, as for the Mockingboard.</param>
/// <param name="sampleRate">The samples per second the machine's audio produces.</param>
internal sealed class DebugAudioSink(int channels, int sampleRate) : IAudioSink
{
    // A second of samples, the most kept.
    private readonly short[] _samples = new short[sampleRate * channels];
    private int _count;

    /// <summary>
    ///  Gets the channels each sample frame holds.
    /// </summary>
    public int Channels { get; } = channels;

    /// <summary>
    ///  Gets the sample frames per second.
    /// </summary>
    public int SampleRate { get; } = sampleRate;

    /// <inheritdoc cref="IAudioOutput.Format"/>
    internal (int Rate, int Channels) Format => (SampleRate, Channels);

    /// <inheritdoc/>
    public void WriteSamples(ReadOnlySpan<float> interleavedStereo)
    {
        int frames = interleavedStereo.Length / 2;
        int needed = frames * Channels;

        // More than a second: only its last second is kept.
        if (needed > _samples.Length)
        {
            int skip = (needed - _samples.Length) / Channels;
            interleavedStereo = interleavedStereo[(skip * 2)..];
            frames -= skip;
            needed = frames * Channels;
            _count = 0;
        }

        // Too little room: the oldest samples go.
        if (_count + needed > _samples.Length)
        {
            int drop = _count + needed - _samples.Length;
            _samples.AsSpan(drop, _count - drop).CopyTo(_samples);
            _count -= drop;
        }

        Span<short> destination = _samples.AsSpan(_count, needed);
        if (Channels == 1)
        {
            for (int frame = 0; frame < frames; frame++)
            {
                destination[frame] = Pcm((interleavedStereo[frame * 2] + interleavedStereo[frame * 2 + 1]) / 2);
            }
        }
        else
        {
            for (int index = 0; index < needed; index++) { destination[index] = Pcm(interleavedStereo[index]); }
        }

        _count += needed;
    }

    /// <summary>
    ///  Takes what has collected since the last call, after the machine's sound sends what it holds.
    /// </summary>
    /// <param name="audio">The machine's sound, which this sink is attached to.</param>
    /// <param name="block">The samples, valid until the machine makes or takes more sound.</param>
    /// <returns>Whether any samples had collected.</returns>
    public bool Take(IAudioSource audio, out PcmBlock block)
    {
        audio.Flush();
        block = new PcmBlock(SampleRate, Channels, _samples.AsSpan(0, _count));
        bool any = _count != 0;
        _count = 0;
        return any;
    }

    private static short Pcm(float sample) => (short)(Math.Clamp(sample, -1f, 1f) * short.MaxValue);
}
