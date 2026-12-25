// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files on a recording of a Model 100's tape, a WAV file, which can be changed.
/// </summary>
/// <remarks>
///  <para>
///   A file keeps its own part of the sound, from the leader before its header on, so that a change leaves the others as
///   they were recorded. A new one is made as the machine records it (<see cref="Trs80Model100TapeFiles"/>), in the
///   format of the recording.
///  </para>
///  <para>
///   The contents are those that the machine gives a Portable Disk Drive: a <c>.BA</c> file's lines without the zero link
///   after them, a <c>.DO</c> file's text without its <c>$1A</c>, and a <c>.CO</c> file with its load address, length and
///   entry before its bytes.
///  </para>
/// </remarks>
internal sealed class Model100TapeFiles : TapeFiles
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string Tape = "Model 100 tape";

    private const byte EndOfText = 0x1A;

    private static readonly NameRule s_names = new(
        Longest: 9,
        LongestStem: 6,
        LongestExtension: 2,
        Mark: '.',
        Allows: character => character is > ' ' and <= '~' and not ('.' or '/'),
        InPlace: null,
        FromLetter: false);

    private readonly byte[] _wave;
    private readonly int _rate;
    private readonly int _frame;

    private Model100TapeFiles(byte[] wave, WaveFile file, byte[] sound, IReadOnlyList<TapeRecording> recordings)
        : base(Tape, sound, recordings)
    {
        _wave = wave;
        _rate = file.SampleRate;
        _frame = file.FrameLength;
        if (file.Truncation is { } truncation) { Report(truncation); }
        IReadOnlyList<MediaFile> files = List();
        for (int index = 0; index < recordings.Count; index++)
        {
            if (!recordings[index].HasOthers) { continue; }
            Report($"Beside '{files[index].Path}' is the sound of a block of no file that reads, which goes with it when it is moved or deleted, and can be lost when it is replaced.");
        }
    }

    /// <summary>
    ///  Opens a recording.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <returns>
    ///  The volume, or null when no file of a Model 100's reads from it and it does not say that it is for one.
    /// </returns>
    /// <exception cref="InvalidDataException">The WAV file is of a kind that is not read.</exception>
    internal static Model100TapeFiles? Open(byte[] wave)
    {
        WaveFile file = WaveFile.Read(wave);
        List<TapeRecording> recordings = Recorded(wave);
        return recordings.Count == 0 && !TapeMark.Is(wave, Tape) ? null : new(wave, file, file.FrameBytes(), recordings);
    }

    /// <inheritdoc/>
    protected override double BytesPerSecond => (double)_rate * _frame;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Quiet or noise between two parts can be found in either, so the files say that they are the same, not where they
    ///   are.
    ///  </para>
    /// </remarks>
    protected override bool AreApart(byte[] tape, List<byte[]> parts)
    {
        IReadOnlyList<TapeRecording> found = Reads(tape);
        if (found.Count != parts.Count) { return false; }
        for (int index = 0; index < parts.Count; index++)
        {
            if (Reads(parts[index]) is not [{ } alone] || !IsSame(alone, found[index])) { return false; }
        }

        return true;
    }

    /// <inheritdoc/>
    protected override string OnTape(string name) => name.Replace('/', '_');

    /// <inheritdoc/>
    protected override byte[] ToImage(byte[] tape) => TapeMark.Image(_wave, tape, Tape);

    /// <inheritdoc/>
    protected override bool CanBeEmpty => true;

    /// <inheritdoc/>
    protected override IReadOnlyList<TapeRecording> Reads(byte[] tape) => Recorded(WaveFile.Replace(_wave, tape));

    private static List<TapeRecording> Recorded(byte[] wave)
    {
        WaveFile file = WaveFile.Read(wave);
        IReadOnlyList<Trs80Model100Recording> found = Trs80Model100TapeFiles.Find(Trs80Model100Tape.FromWave(wave));
        List<TapeRecording> recordings = [];
        for (int index = 0; index < found.Count; index++)
        {
            int start = index == 0 ? 0 : At(file, found[index].Start);
            int end = index + 1 == found.Count ? file.Frames * file.FrameLength : At(file, found[index + 1].Start);
            recordings.Add(Recording(found[index], start, end) with
            {
                // What is before the first header is in its file's part.
                NameAt = At(file, found[index].Start),
                HeaderEnd = At(file, found[index].HeaderEnd),
                HasOthers = found[index].HasOthers
            });
        }

        return recordings;
    }

    // Where the frame that FromWave gave a time is. It rounds a frame's time down to whole cycles, so this rounds up.
    private static int At(WaveFile file, long cycles)
    {
        const int Clock = Trs80Model100Tape.ClockHertz;
        return (int)Math.Min(((cycles * file.SampleRate) + Clock - 1) / Clock, file.Frames) * file.FrameLength;
    }

    private static TapeRecording Recording(Trs80Model100Recording found, int start, int end)
    {
        (_, string extension, byte[] bytes) = found.File;
        string name = string.Concat(found.Name.Select(value => value is >= 0x20 and < 0x7F and not (byte)'/' ? (char)value : '_')).TrimEnd();
        string shown = $"{(name.Length == 0 ? "_" : name)}.{extension}";
        byte[]? contents = !found.IsWhole ? null : extension switch
        {
            "BA" => bytes[..^2],
            "DO" => bytes[..^1],
            _ => bytes
        };

        bool isMachine = extension == "CO";
        MediaFile file = new(
            shown,
            shown,
            extension switch { "BA" => "BASIC", "DO" => "text", _ => "machine" },
            contents?.Length,
            Address: isMachine ? BinaryPrimitives.ReadUInt16LittleEndian(bytes) : null,
            ExecutionAddress: isMachine ? BinaryPrimitives.ReadUInt16LittleEndian(bytes.AsSpan(4)) : null,
            Problem: found.IsWhole ? null : "Its data is cut short or has a bad checksum.");

        return new(start, end, NameAt: null, file, contents, shown);
    }

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);

        // The machine knows a file's kind by its extension, and any other is taken as text's.
        string extension = Path.GetExtension(name).ToUpperInvariant() switch
        {
            ".BA" or ".BAS" => "BA",
            ".CO" => "CO",
            _ => "DO"
        };

        return s_names.Fit($"{Stem(name).Replace('.', '-')}.{extension}", number);
    }

    /// <inheritdoc/>
    protected override byte[] Record(string name, ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there)
    {
        if (options.Type is not null)
        {
            throw new ArgumentException("A Model 100 file's type is its name's extension: BA, DO or CO.", nameof(options));
        }

        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A Model 100 program has its addresses in its contents.", nameof(options));
        }

        // The machine has 32K of memory, and this much text already takes over 20 minutes to play.
        const int Most = 0x10000;
        if (contents.Length > Most)
        {
            throw new ArgumentException("The file is larger than a Model 100's tape takes here, 64K.", nameof(contents));
        }

        name = there?.File.Name ?? name;
        string extension = Path.GetExtension(name).TrimStart('.').ToUpperInvariant();
        byte[] bytes = [.. contents];
        switch (extension)
        {
            case "BA":
                // With or without the link that ends the lines in memory.
                if (!Trs80Model100TapeFiles.IsProgram(bytes)) { bytes = [.. bytes, 0, 0]; }
                if (!Trs80Model100TapeFiles.IsProgram(bytes))
                {
                    throw new ArgumentException("The contents are no whole BASIC program. One that is a listing is a .DO file.", nameof(contents));
                }

                break;
            case "DO":
                if (contents.TrimEnd(EndOfText).ContainsAny((byte)0, EndOfText))
                {
                    throw new ArgumentException("A .DO file is text, and the contents have a zero or a $1A, which would end it.", nameof(contents));
                }

                bytes = [.. contents.TrimEnd(EndOfText), EndOfText];
                break;
            case "CO":
                if (contents.Length < 6 || BinaryPrimitives.ReadUInt16LittleEndian(contents[2..]) != contents.Length - 6)
                {
                    throw new ArgumentException("A .CO file is its load address, its length, its entry and as many bytes as the length says.", nameof(contents));
                }

                break;
            default:
                throw new ArgumentException($"'{name}' is not a Model 100 file's name, which ends in .BA, .DO or .CO.", nameof(name));
        }

        Trs80Model100TapeFile file = new(name[..^(extension.Length + 1)], extension, bytes);
        byte[] sound = Sound(there is null ? Trs80Model100TapeFiles.ToTape([file]) : Trs80Model100TapeFiles.ToTape(file, Found(there).Name));

        // A recording of few samples a second can be too coarse for the machine's tones.
        return Trs80Model100TapeFiles.FromTape(Trs80Model100Tape.FromWave(WaveFile.Replace(_wave, sound))) is [{ } read]
            && read.Bytes.AsSpan().SequenceEqual(bytes)
                ? [.. there is { NameAt: { } at } ? Image[there.Start..at] : [], .. sound]
                : throw TooCoarse();
    }

    private IOException TooCoarse() =>
        new($"The recording has {_rate:N0} samples a second, which is too few for the machine's sound.");

    /// <inheritdoc/>
    protected override byte[] Renamed(int at, string name, TapeRecording recording)
    {
        ReadOnlySpan<char> own = Path.GetExtension(recording.File.Name.AsSpan());
        ReadOnlySpan<char> extension = Path.GetExtension(name.AsSpan());
        if (extension.Length != 0 && !extension.Equals(own, StringComparison.OrdinalIgnoreCase))
        {
            throw new ArgumentException($"The file stays a {own} file, as its contents are.", nameof(name));
        }

        // Its own data follows a new header.
        string stem = extension.Length == 0 ? name : name[..^extension.Length];
        byte[] sound = Sound(Trs80Model100TapeFiles.Header(Found(recording), stem));
        return Trs80Model100TapeFiles.Find(Trs80Model100Tape.FromWave(WaveFile.Replace(_wave, sound))) is [{ } read]
            && read.File.Name == Trs80Model100TapeFiles.CheckName(stem)
                ? [.. Image[..at], .. sound, .. Image[recording.HeaderEnd..]]
                : throw TooCoarse();
    }

    private Trs80Model100Recording Found(TapeRecording recording) =>
        Trs80Model100TapeFiles.Find(Trs80Model100Tape.FromWave(_wave))[Recordings.TakeWhile(each => each != recording).Count()];

    // A tape's sound in the recording's format.
    private byte[] Sound(Trs80Model100Tape tape)
    {
        WaveFile made = WaveFile.Read(tape.ToWave(_rate));
        WaveFile file = WaveFile.Read(_wave);
        if ((long)made.Frames * _frame > Array.MaxLength)
        {
            throw new InvalidDataException("The file's sound would be larger than a recording can be here.");
        }

        byte[] sound = new byte[made.Frames * _frame];
        for (int frame = 0; frame < made.Frames; frame++)
        {
            file.PutFrame(sound.AsSpan(frame * _frame, _frame), (short)made.Sample(frame));
        }

        return sound;
    }
}
