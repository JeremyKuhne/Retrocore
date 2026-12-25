// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Media.Acorn;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files of a BBC Micro's or an Electron's tape, in a UEF image, as the machine's cassette filing system recorded
///  them.
/// </summary>
/// <remarks>
///  <para>
///   The tape is the image's chunks, but for those that describe it before the first of the tape itself. Each file keeps its own, from after the silence before it, so a change leaves the
///   others as they are. As a chunk of the rate holds for all that follow it, a tape that has one gets one before each
///   file when it is changed.
///  </para>
/// </remarks>
internal sealed class AcornTapeFiles : TapeFiles
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string Tape = "Acorn tape";

    private const int LongestName = 10;

    private static readonly NameRule s_names = NameRule.Whole(LongestName, IsNameCharacter, fromLetter: false) with
    {
        KeepsCase = true
    };

    private readonly byte[] _header;
    private readonly bool _isCompressed;
    private readonly AcornTapeMap _map;

    private AcornTapeFiles(byte[] header, bool isCompressed, byte[] chunks, AcornTapeMap map)
        : base(Tape, chunks, map.Recordings)
    {
        _header = header;
        _isCompressed = isCompressed;
        _map = map;
        if (map.Recordings.Count == 0 && map.Loose > 0)
        {
            Report("The tape has a recording, but no file that the machine's own *CAT lists.");
        }
    }

    /// <summary>
    ///  Opens an image.
    /// </summary>
    /// <param name="image">The UEF file.</param>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidDataException">The image is damaged.</exception>
    internal static AcornTapeFiles Open(byte[] image)
    {
        byte[] plain = UefFormat.Plain(image);
        int start = UefFormat.TapeStart(plain);
        byte[] chunks = plain[start..];
        AcornTapeMap map = AcornTapeMap.Read(chunks);
        if (!map.IsApart)
        {
            chunks = map.Cut(chunks);
            map = AcornTapeMap.Read(chunks);
        }

        if (map.HasRates)
        {
            chunks = map.WithRates(chunks);
            map = AcornTapeMap.Read(chunks);
        }

        return new(plain[..start], UefFormat.IsCompressed(image), chunks, map);
    }

    /// <inheritdoc/>
    protected override IReadOnlyList<TapeRecording> Reads(byte[] tape) => AcornTapeMap.Read(tape).Recordings;

    /// <inheritdoc/>
    protected override bool AreApart(byte[] tape, List<byte[]> parts) => ReadAlike(tape, parts);

    /// <inheritdoc/>
    protected override bool CanBeEmpty => true;

    /// <inheritdoc/>
    protected override bool HasLocks => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A file that did not read whole cannot be unlocked, so its lock does not keep it on the tape.
    ///  </para>
    /// </remarks>
    protected override bool HoldsLock(MediaFile file) => file is { Locked: true, Problem: null };

    /// <inheritdoc/>
    public override bool KeepsCase => true;

    /// <inheritdoc/>
    protected override double BytesPerSecond => throw new NotSupportedException();

    /// <inheritdoc/>
    protected override double SecondsAt(int at) => _map.SecondsAt(at);

    /// <inheritdoc/>
    protected override string OnTape(string name) => WithoutRoot(name);

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        return s_names.Fit(WithoutRoot(name), number);
    }

    /// <inheritdoc/>
    protected override byte[] ToImage(byte[] tape)
    {
        byte[] image = [.. _header, .. tape];
        return _isCompressed ? UefFormat.Compress(image) : image;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The addresses are as on an Acorn's disk: one replaced keeps its own unless others are given, and a new
    ///   load address without an execution address is both.
    ///  </para>
    /// </remarks>
    protected override byte[] Record(string name, ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there)
    {
        if (options.Type is not null)
        {
            throw new ArgumentException("An Acorn tape's file has no type.", nameof(options));
        }

        if (contents.Length > 0x10000)
        {
            throw new ArgumentException("The file is larger than an Acorn tape takes here, 64K.", nameof(contents));
        }

        uint load = options.Address is { } given ? Address(given) : (uint)(there?.File.Address ?? 0);
        uint kept = options.Address is null && there is not null ? (uint)(there.File.ExecutionAddress ?? 0) : load;
        uint execute = options.ExecutionAddress is { } own ? Address(own) : kept;

        int rate = there is not null ? _map.RateOf(there) : _map.FirstRate;
        byte[] stored = there is null ? Bytes(WithoutRoot(name)) : _map.NameOf(there);
        AcornTones tones = new() { Baud = rate };
        AcornTapeBuilder.File(tones, stored, load, execute, contents.ToArray(), options.Locked);
        byte[] recording = [.. Chunks(tones, rate), .. rate == 300 && !_map.HasRates ? AcornTapeMap.Rate(1200) : []];
        return Reads(recording) is [{ File.Problem: null } read] && read.Contents.AsSpan().SequenceEqual(contents)
            ? recording
            : throw new IOException("The machine could not read the changed tape.");
    }

    // The chunks of tones, after one of their rate where it could be another.
    private byte[] Chunks(AcornTones tones, int rate) =>
        [.. _map.HasRates ? AcornTapeMap.Rate(1200) : [], .. UefFormat.Write(tones.HalfCycles).AsSpan(UefFormat.HeaderLength)];

    /// <inheritdoc/>
    protected override byte[] Renamed(int at, string name, TapeRecording recording) =>
        Again(recording, Bytes(WithoutRoot(name)), recording.File.Locked);

    /// <inheritdoc/>
    protected override byte[] WithLock(TapeRecording recording, bool locked) =>
        recording.File.Locked == locked ? Image.ToArray() : Again(recording, _map.NameOf(recording), locked);

    // The tape with a file's blocks recorded again, as each has the name and the lock, with the usual
    // carrier between two, and all around them as it was.
    private byte[] Again(TapeRecording recording, byte[] name, bool locked)
    {
        if (recording.File.Problem is not null || recording.Contents is not { } contents)
        {
            throw new IOException($"'{recording.File.Path}' did not read whole, and its blocks would seem good if they were recorded again.");
        }

        (int start, int end, int after) = _map.BlocksOf(recording);
        if (recording.HasOthers || _map.HasNotes(start, end))
        {
            throw new IOException($"'{recording.File.Path}' has other data between its blocks, which a change would lose.");
        }

        int rate = _map.RateOf(recording);
        AcornTones tones = new() { Baud = rate };
        uint load = (uint)(recording.File.Address ?? 0);
        AcornTapeBuilder.Blocks(tones, name, load, (uint)(recording.File.ExecutionAddress ?? 0), contents, locked);
        bool sets = _map.HasRates || rate == 300;
        byte[] tape =
        [
            .. Image[..start],
            .. Chunks(tones, rate),
            .. sets ? AcornTapeMap.Rate(after) : [],
            .. Image[end..]
        ];

        IReadOnlyList<TapeRecording> found = Reads(tape);
        return found.Count == Recordings.Count && found.Index().All(each => IsSame(each.Item, Recordings[each.Index])
            || (ReferenceEquals(Recordings[each.Index], recording)
                && each.Item.File.Problem is null
                && each.Item.Contents.AsSpan().SequenceEqual(contents)))
                    ? tape
                    : throw new IOException("The machine could not read the changed tape.");
    }

    // A disk's main directory says nothing on a tape.
    private static string WithoutRoot(string name) => name.StartsWith("$.", StringComparison.Ordinal) ? name[2..] : name;

    // A disk's catalogue has six digits of an address, whose first two are $FF in the I/O processor's memory.
    private static uint Address(long given) => given is >= 0 and <= uint.MaxValue
        ? given is >= 0xFF0000 and <= 0xFFFFFF ? (uint)given | 0xFF000000 : (uint)given
        : throw new ArgumentException($"An Acorn's address has up to 8 digits, and ${given:X} has more.", nameof(given));

    private static byte[] Bytes(string name) => name.Length is > 0 and <= LongestName && name.All(IsNameCharacter) && name.Trim().Length == name.Length
        ? Encoding.ASCII.GetBytes(name)
        : throw new ArgumentException($"'{name}' is not an Acorn tape's file name, which is up to {LongestName} characters without a quote or a slash, and no space at its start or end.", nameof(name));

    private static bool IsNameCharacter(char character) => character is >= ' ' and <= '~' and not ('"' or '/');
}
