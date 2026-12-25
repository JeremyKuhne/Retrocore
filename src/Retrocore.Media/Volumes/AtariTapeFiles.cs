// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Atari;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files of an Atari 8-bit computer's tape, in a <c>.cas</c> image or a recording of its sound, as the operating
///  system's <c>C:</c> handler recorded them.
/// </summary>
/// <remarks>
///  <para>
///   The tape is the image's chunks after its description, or those of what a recording has. The files have no names, so
///   each is called by what it is, and where it is on the tape tells two of a kind apart.
///  </para>
/// </remarks>
internal sealed class AtariTapeFiles : TapeFiles
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string Tape = "Atari tape";

    // The gaps between records, in milliseconds. CSAVE, CLOAD and the start of a boot tape keep the tape going, and
    // other programs stop it after each record.
    private const int ShortGap = 250;
    private const int LongGap = 3000;

    private static readonly NameRule s_names = NameRule.Whole(8, char.IsAsciiLetterOrDigit, fromLetter: true);

    private readonly byte[] _description;
    private readonly int? _sampleRate;
    private readonly AtariTapeMap _map;

    // When each file's part starts, and the last one's end.
    private readonly Dictionary<int, double> _times = [];

    private AtariTapeFiles(byte[] description, byte[] tape, AtariTapeMap map, int? sampleRate, bool hasSound)
        : base(Tape, tape, map.Recordings)
    {
        _description = description;
        _map = map;
        _sampleRate = sampleRate;
        HasSound = hasSound;
        double time = 0;
        foreach (TapeRecording recording in map.Recordings)
        {
            _times[recording.Start] = time;
            time += AtariTape.Load([.. description, .. tape.AsSpan(recording.Start, recording.End - recording.Start)]).Duration;
            _times[recording.End] = time;
        }

        if (map.Recordings.Count == 0 && map.Loose > 0)
        {
            Report("The tape has a recording, but no file that the machine's C: device reads.");
        }
    }

    /// <summary>
    ///  Opens a <c>.cas</c> image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidDataException">The image is damaged.</exception>
    internal static AtariTapeFiles Open(byte[] image)
    {
        _ = AtariTape.Load(image);
        return Open(image, sampleRate: null, hasSound: false);
    }

    /// <summary>
    ///  Opens a recording of a tape's sound.
    /// </summary>
    /// <param name="image">The WAV file.</param>
    /// <returns>The volume, or null when it has no Atari's file.</returns>
    /// <exception cref="InvalidDataException">It is no recording that reads.</exception>
    internal static AtariTapeFiles? OpenWave(byte[] image)
    {
        AtariTape tape = AtariTapeWave.Read(image);
        AtariTapeFiles files = Open(tape.ToCas(), WaveFile.Read(image).SampleRate, tape.Sound is not null);
        return files.Recordings.Count == 0 ? null : files;
    }

    private static AtariTapeFiles Open(byte[] image, int? sampleRate, bool hasSound)
    {
        int start = AtariTapeMap.ChunkHeader + BinaryPrimitives.ReadUInt16LittleEndian(image.AsSpan(4));

        // Less than a chunk after the last one is no part of the tape.
        int end = start;
        while (end + AtariTapeMap.ChunkHeader <= image.Length)
        {
            end += AtariTapeMap.ChunkHeader + BinaryPrimitives.ReadUInt16LittleEndian(image.AsSpan(end + 4));
        }

        byte[] tape = AtariTapeMap.Read(image.AsSpan(start, end - start)).WithSettings(image.AsSpan(start, end - start));
        return new(image[..start], tape, AtariTapeMap.Read(tape), sampleRate, hasSound);
    }

    /// <summary>
    ///  Gets whether a stereo recording has other sound beside the files.
    /// </summary>
    internal bool HasSound { get; }

    /// <summary>
    ///  Gets the tape.
    /// </summary>
    internal AtariTape Recorded => AtariTape.Load([.. _description, .. Image]);

    /// <inheritdoc/>
    protected override IReadOnlyList<TapeRecording> Reads(byte[] tape) => AtariTapeMap.Read(tape).Recordings;

    /// <inheritdoc/>
    protected override bool AreApart(byte[] tape, List<byte[]> parts) => ReadAlike(tape, parts);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Nothing in silence says that it is an Atari's.
    ///  </para>
    /// </remarks>
    protected override bool CanBeEmpty => _sampleRate is null;

    /// <inheritdoc/>
    protected override double BytesPerSecond => throw new NotSupportedException();

    /// <inheritdoc/>
    protected override double SecondsAt(int at) => _times[at];

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        return s_names.Fit(Stem(name), number);
    }

    /// <inheritdoc/>
    protected override byte[] ToImage(byte[] tape)
    {
        if (_sampleRate is not { } rate) { return [.. _description, .. tape]; }
        if (HasSound)
        {
            throw new IOException("The recording has the tape's sound beside its files, which a change would lose. A .cas image of it can be changed.");
        }

        // The sound is made again, and only the records are sure to read back.
        if (Recordings.Any(recording => recording.Loose > MostStray))
        {
            throw new IOException("The recording has more than files, such as a turbo loader's data, which a change could lose. A .cas image of it can be changed.");
        }

        byte[] image = AtariTapeWave.Write(AtariTape.Load([.. _description, .. tape]), rate);
        IReadOnlyList<TapeRecording> found = Reads(tape);
        return OpenWave(image) is { } read
            && read.Recordings.Count == found.Count
            && found.Index().All(each => IsSame(each.Item, read.Recordings[each.Index]))
                ? image
                : throw new IOException("The machine could not read the changed recording.");
    }

    /// <inheritdoc/>
    protected override byte[] Record(string name, ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there)
    {
        if (options.Type is not null || options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("An Atari tape's file has no type and no addresses.", nameof(options));
        }

        AtariTapeFile? first = there is not null ? _map.FileOf(there) : Recordings.Count != 0 ? _map.FileOf(Recordings[0]) : null;
        int baud = first?.Baud ?? AtariTape.StandardBaud;
        bool runs = KeepsRunning(contents);
        int gap = runs ? ShortGap : LongGap;
        if (there is not null && first is { Gap: { } own } && KeepsRunning(first.Contents) == runs)
        {
            gap = own;
        }

        AtariTape recording = new(AtariTapeBuilder.File(contents, gap, baud));
        return recording.ToCas()[AtariTapeMap.ChunkHeader..];
    }

    // Whether the machine reads such a file without a stop.
    private static bool KeepsRunning(ReadOnlySpan<byte> contents) => AtariTapeFile.IsBasic(contents) || AtariTapeFile.IsBoot(contents);

    /// <inheritdoc/>
    protected override byte[] Renamed(int at, string name, TapeRecording recording) => throw new NotSupportedException();
}
