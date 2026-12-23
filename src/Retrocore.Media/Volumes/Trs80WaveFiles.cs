// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files on a recording of a TRS-80's tape, a WAV file, which is only read.
/// </summary>
/// <remarks>
///  <para>
///   The files are those of the bytes in the sound (<see cref="Trs80Sound"/>). A <c>.cas</c> image made from it
///   (<see cref="ImageConverter"/>) can be changed.
///  </para>
/// </remarks>
internal sealed class Trs80WaveFiles : Trs80TapeFiles
{
    private readonly int[] _frames;
    private readonly int _rate;

    private Trs80WaveFiles(byte[] tape, IReadOnlyList<TapeRecording> recordings, int[] frames, WaveTape wave)
        : base(tape, recordings)
    {
        _frames = frames;
        _rate = wave.SampleRate;
        if (wave.Truncation is { } truncation) { Report(truncation); }
    }

    /// <summary>
    ///  Opens a recording.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <returns>The volume, or null when no file of a TRS-80's reads from it.</returns>
    /// <exception cref="InvalidDataException">The WAV file is of a kind that is not read.</exception>
    internal static Trs80WaveFiles? OpenWave(byte[] wave)
    {
        WaveTape sound = new(wave);
        (byte[] bytes, int[] frames, int[] starts) = Trs80Sound.Read(sound);
        IReadOnlyList<TapeRecording> recordings = Trs80TapeReader.Read(bytes, starts);
        return recordings.Count == 0 ? null : new(bytes, recordings, frames, sound);
    }

    /// <inheritdoc/>
    protected override double SecondsAt(int at) => (double)_frames[at] / _rate;

    /// <inheritdoc/>
    protected override byte[] ToImage(byte[] tape) =>
        throw new InvalidDataException("A recording of a TRS-80's tape is only read. Convert it to CAS to change it.");
}
