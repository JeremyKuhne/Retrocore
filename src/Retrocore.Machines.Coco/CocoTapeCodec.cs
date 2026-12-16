// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Trs80;

namespace Retrocore.Machines.Coco;

/// <summary>
///  Writes a Color Computer tape as the other of its two formats: a <c>.cas</c> tape as the <c>.wav</c> sound it plays,
///  and a <c>.wav</c> recording as the <c>.cas</c> bytes Color BASIC reads from it.
/// </summary>
/// <remarks>
///  <para>
///   Both run the cassette itself. The sound is what PA0 reads as the tape plays, as a 16-bit mono square wave at
///   44.1 kHz with silence where the motor would stop, before each leader and after the tape, and an edge that ends
///   the last cycle, which a real CoCo and other emulators load. The bytes
///   are what the recorder makes of the comparator's levels (<see cref="CocoCassette.Levels"/>), aligned to each
///   block's leader as a recording through the DAC is: a recording's blocks, but not its sound, its timing or anything
///   between the blocks that is not a leader, so that save lists a loss.
///  </para>
/// </remarks>
public sealed class CocoTapeCodec : IImageCodec
{
    /// <summary>
    ///  The rate the sound is written at.
    /// </summary>
    public const int SampleRate = 44_100;

    private const short Amplitude = 16_000;
    private const double UnitsPerSecond = CocoTiming.CrystalHertz / 8;

    // Silence after the last bit, so a player does not cut the end of the tape off.
    private const double TailSeconds = 0.5;

    /// <summary>
    ///  Makes the codec for a format.
    /// </summary>
    /// <param name="format"><c>CAS</c> or <c>WAV</c>, as the image's extension says.</param>
    /// <exception cref="ArgumentException">The format is neither.</exception>
    public CocoTapeCodec(string format)
    {
        ArgumentNullException.ThrowIfNull(format);
        Format = format.TrimStart('.').ToUpperInvariant() switch
        {
            CassetteCodec.Name => CassetteCodec.Name,
            WaveTapeCodec.Name => WaveTapeCodec.Name,
            _ => throw new ArgumentException($"A Color Computer tape saves as CAS or WAV, not {format}.", nameof(format)),
        };
    }

    /// <inheritdoc/>
    public string Format { get; }

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        return (snapshot.Kind, Format) switch
        {
            (CassetteImage.SnapshotKind, CassetteCodec.Name) or (WaveTape.SnapshotKind, WaveTapeCodec.Name) => new(snapshot.Image.ToArray(), []),
            (CassetteImage.SnapshotKind, WaveTapeCodec.Name) => new(ToWave(new CassetteImage(snapshot.Image.Span)), [])
            {
                Notes = ["The tape is written as the square wave Color BASIC reads, at 44.1 kHz."]
            },
            (WaveTape.SnapshotKind, CassetteCodec.Name) => new(ToCas(new WaveTape(snapshot.Image.Span)),
                ["A CAS file keeps the blocks Color BASIC reads from the recording, not its sound or anything between them."]),
            _ => throw new ArgumentException($"A Color Computer {Format} file holds a tape, not a {snapshot.Kind} snapshot.", nameof(snapshot)),
        };
    }

    /// <summary>
    ///  Writes a tape as the sound it plays: a 16-bit mono WAV file at <see cref="SampleRate"/>.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <returns>The file's bytes.</returns>
    public static byte[] ToWave(CassetteImage tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        CocoCassette cassette = new();
        cassette.Play(tape);

        // The tape starts in the silence before its first leader, which playing finds on the first tick.
        cassette.Tick(0, motor: true, dac: 0);
        List<short> samples = [];
        double due = 0;
        double done = 0;
        int tail = (int)(TailSeconds * SampleRate);

        // After the last cycle, half a cycle of 2400 Hz high, so the last bit's cycle ends on a rising edge, as the
        // next byte's would end it: Color BASIC waits for that edge, and a tape CSAVE recorded here ends without its
        // last trailer, since the motor stops before the trailer's last cycle ends.
        int closing = tape.Bytes.Count > 0 ? (int)Math.Round(SampleRate / 4800.0) : 0;
        while (tail > 0)
        {
            short sample;
            if (cassette.AtEnd)
            {
                sample = closing-- > 0 ? Amplitude : (short)0;
            }
            else
            {
                sample = cassette.InGap ? (short)0 : cassette.Input ? Amplitude : (short)-Amplitude;
            }

            samples.Add(sample);
            if (cassette.AtEnd) { tail--; }

            // Each sample is the level at its start; the units between samples alternate so they do not drift.
            due += UnitsPerSecond / SampleRate;
            int units = (int)(due - done);
            done += units;
            cassette.Tick(units, motor: true, dac: 0);
        }

        byte[] wave = WaveFile.Create(samples.Count, SampleRate);
        for (int i = 0; i < samples.Count; i++) { WaveFile.Put(wave, i, samples[i]); }
        return wave;
    }

    /// <summary>
    ///  Reads the blocks of a recording as the recorder would take them from the DAC: the bytes of a <c>.cas</c> file.
    /// </summary>
    /// <param name="recording">The recording.</param>
    /// <returns>The bytes.</returns>
    public static byte[] ToCas(WaveTape recording)
    {
        ArgumentNullException.ThrowIfNull(recording);
        ulong[] levels = CocoCassette.Levels(recording);
        CassetteImage tape = new();
        CocoCassette recorder = new();
        recorder.Record(tape);
        double due = 0;
        double done = 0;
        for (int frame = 0; frame < recording.Frames; frame++)
        {
            due += UnitsPerSecond / recording.SampleRate;
            int units = (int)(due - done);
            done += units;
            bool high = (levels[frame >> 6] & (1UL << (frame & 63))) != 0;
            recorder.Tick(units, motor: true, dac: high ? 63 : 0);
        }

        return tape.ToArray();
    }
}
