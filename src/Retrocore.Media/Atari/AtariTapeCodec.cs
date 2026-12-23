// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Atari;

/// <summary>
///  Writes an <see cref="AtariTape"/> as a <c>.cas</c> file, or as a WAV recording of its sound.
/// </summary>
public sealed class AtariTapeCodec : IImageCodec
{
    /// <summary>
    ///  Creates a codec.
    /// </summary>
    /// <param name="format"><c>CAS</c> or <c>WAV</c>.</param>
    public AtariTapeCodec(string format = "CAS") => Format = format is "CAS" or "WAV"
        ? format
        : throw new ArgumentException("An Atari tape is written as CAS or WAV.", nameof(format));

    /// <inheritdoc/>
    public string Format { get; }

    /// <summary>
    ///  Reads a tape image, <c>.cas</c> or WAV, by its contents.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>
    ///  The tape, the codec that writes it, and whether writing it to the same file would lose the sound on a
    ///  stereo recording's other channel.
    /// </returns>
    /// <exception cref="InvalidDataException">The file is neither, or can't be read.</exception>
    public static (AtariTape Tape, AtariTapeCodec Codec, bool LosesSound) Load(ReadOnlySpan<byte> image) => WaveFile.IsWave(image)
        ? (AtariTapeWave.Read(image), new("WAV"), WaveFile.Read(image).Channels > 1)
        : (AtariTape.Load(image), new(), false);

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != AtariTape.SnapshotKind)
        {
            throw new ArgumentException($"A {Format} file holds an Atari tape, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        if (Format == "CAS") { return new(snapshot.Image.ToArray(), []); }

        AtariTape tape = AtariTape.Load(snapshot.Image.Span);
        List<string> losses = [];
        if (tape.Description.Length != 0) { losses.Add("The tape's description."); }
        if (tape.Blocks.Any(block => block.Turbo is not null))
        {
            losses.Add("The turbo blocks read back from the recording as their pulses' lengths, without their bytes, and very short blocks not at all.");
        }

        if (tape.Blocks.Any(block => block.Durations?.Any(length => length is > 0 and < AtariTapeWave.ShortestTone) == true))
        {
            losses.Add($"Tones shorter than 0.{AtariTapeWave.ShortestTone} ms can't be read back from the recording.");
        }

        const int FastestBaud = 10_000 / AtariTapeWave.ShortestTone;
        if (tape.Blocks.Any(block => block.Data.Length != 0 && block.Baud > FastestBaud))
        {
            losses.Add($"Records faster than {FastestBaud} baud can't be read back from the recording.");
        }

        return new(AtariTapeWave.Write(tape), losses);
    }
}
