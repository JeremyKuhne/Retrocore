// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files of a tape that a WAV file is a recording of, whose sound is the only form it has.
/// </summary>
/// <remarks>
///  <para>
///   A file keeps its own part of the sound, from its leader on, so that a change leaves the others as they were
///   recorded. A new one is made as the machine records it, in the format of the recording.
///  </para>
/// </remarks>
internal abstract class SoundTapeFiles : TapeFiles
{
    // As many changes of level as a few bytes have. Less is what a motor's start or stop left.
    private const int LeastOther = 256;

    private readonly byte[] _wave;
    private readonly int _rate;
    private readonly int _frame;

    /// <summary>
    ///  Creates the volume.
    /// </summary>
    /// <param name="fileSystem">What the tape is of.</param>
    /// <param name="wave">The WAV file.</param>
    /// <param name="recordings">The files on it, as they are found in it.</param>
    protected SoundTapeFiles(string fileSystem, byte[] wave, IReadOnlyList<TapeRecording> recordings)
        : base(fileSystem, WaveFile.Read(wave).FrameBytes(), recordings)
    {
        WaveFile file = WaveFile.Read(wave);
        _wave = wave;
        _rate = file.SampleRate;
        _frame = file.FrameLength;
        if (file.Truncation is { } truncation) { Report(truncation); }
        IReadOnlyList<MediaFile> files = List();
        for (int index = 0; index < recordings.Count; index++)
        {
            if (!recordings[index].HasOthers) { continue; }
            Report($"Beside '{files[index].Path}' is other sound of no file that reads, which is moved, replaced or deleted with it.");
        }
    }

    /// <summary>
    ///  Finds the files in a recording.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <param name="read">Finds them in its signal.</param>
    /// <param name="describe">Gives a file's name, type and contents, and an exact copy's name.</param>
    /// <returns>The files.</returns>
    protected static List<TapeRecording> Find(
        byte[] wave,
        Func<TapeSignal, List<TapeSound>> read,
        Func<TapeSound, (MediaFile File, byte[] Contents, string HostName)> describe)
    {
        int frame = WaveFile.Read(wave).FrameLength;
        TapeSignal signal = new(wave);
        List<TapeSound> sounds = read(signal);
        List<TapeRecording> recordings = [];
        for (int index = 0; index < sounds.Count; index++)
        {
            TapeSound sound = sounds[index];
            bool isLast = index + 1 == sounds.Count;
            int after = isLast ? signal.Count : sounds[index + 1].Start;
            int others = after - sound.End + (index == 0 ? sound.Start : 0);
            (MediaFile file, byte[] contents, string hostName) = describe(sound);
            recordings.Add(new(
                index == 0 ? 0 : signal.FrameAt(sound.Start) * frame,
                (isLast ? signal.Frames : signal.FrameAt(after)) * frame,
                NameAt: null,
                file,
                contents,
                hostName)
            {
                HasOthers = others >= LeastOther
            });
        }

        return recordings;
    }

    /// <summary>
    ///  Finds the files in a recording.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <returns>The files.</returns>
    protected abstract List<TapeRecording> Find(byte[] wave);

    /// <inheritdoc/>
    protected override bool CanBeEmpty => true;

    /// <inheritdoc/>
    protected override double BytesPerSecond => (double)_rate * _frame;

    /// <inheritdoc/>
    protected override byte[] ToImage(byte[] tape) => TapeMark.Image(_wave, tape, FileSystem);

    /// <inheritdoc/>
    protected override IReadOnlyList<TapeRecording> Reads(byte[] tape) => Find(WaveFile.Replace(_wave, tape));

    /// <inheritdoc/>
    protected override bool AreApart(byte[] tape, List<byte[]> parts)
    {
        if (!ReadAlike(tape, parts)) { return false; }
        IReadOnlyList<TapeRecording> found = Reads(tape);
        return parts.Index().All(part => Reads(part.Item)[0].HasOthers == found[part.Index].HasOthers);
    }

    /// <summary>
    ///  Makes the sound of a new file, in the recording's format.
    /// </summary>
    /// <param name="times">How long the level stays the same each time, in microseconds.</param>
    /// <param name="contents">The contents that it has to read back as.</param>
    /// <returns>The sound.</returns>
    /// <exception cref="IOException">The recording has too few samples a second.</exception>
    protected byte[] Sound(IEnumerable<double> times, ReadOnlySpan<byte> contents)
    {
        short[] samples = TapeSignal.Write(times, _rate);
        WaveFile file = WaveFile.Read(_wave);
        if ((long)samples.Length * _frame > Array.MaxLength)
        {
            throw new InvalidDataException("The file's sound would be larger than a recording can be here.");
        }

        byte[] sound = new byte[samples.Length * _frame];
        for (int index = 0; index < samples.Length; index++)
        {
            file.PutFrame(sound.AsSpan(index * _frame, _frame), samples[index]);
        }

        return Reads(sound) is [{ File.Problem: null } read] && read.Contents.AsSpan().SequenceEqual(contents)
            ? sound
            : throw new IOException($"The recording has {_rate:N0} samples a second, which is too few for the machine's sound.");
    }

    /// <inheritdoc/>
    protected override byte[] Renamed(int at, string name, TapeRecording recording) => throw new NotSupportedException();
}
