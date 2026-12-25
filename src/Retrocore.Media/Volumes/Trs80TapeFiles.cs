// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A TRS-80 tape, whose files can be changed: Level II BASIC's and <c>SYSTEM</c>'s programs, or Level I's.
/// </summary>
internal class Trs80TapeFiles : TapeFiles
{
    private const int LeaderLength = 255;
    private const int FastLeaderLength = 256;
    private const int Level1LeaderLength = 128;

    private static readonly NameRule s_names = NameRule.Whole(SystemTape.NameLength, char.IsAsciiLetterOrDigit, fromLetter: true);

    private readonly bool _isFast;
    private readonly bool _isLevel1;

    /// <summary>
    ///  Creates the volume.
    /// </summary>
    /// <param name="tape">The image.</param>
    /// <param name="recordings">The files on it, in order, at least one.</param>
    protected Trs80TapeFiles(byte[] tape, IReadOnlyList<TapeRecording> recordings)
        : this(tape, recordings, recordings.All(recording => recording.File.Name is "LEVEL1" or "DATA" && recording.NameAt is null))
    {
    }

    private Trs80TapeFiles(byte[] tape, IReadOnlyList<TapeRecording> recordings, bool isLevel1)
        : base(isLevel1 ? "TRS-80 Level I tape" : "TRS-80 tape", tape, recordings)
    {
        _isLevel1 = isLevel1;
        _isFast = recordings.Count != 0 && tape[recordings[0].Start] == Trs80TapeReader.FastLeader;
    }

    /// <summary>
    ///  Opens a tape.
    /// </summary>
    /// <param name="tape">The image.</param>
    /// <returns>The volume, or null when the image is no such tape.</returns>
    internal static Trs80TapeFiles? Open(byte[] tape)
    {
        IReadOnlyList<TapeRecording> recordings = Trs80TapeReader.Read(tape);
        return recordings.Count == 0 ? null : new(tape, recordings);
    }

    /// <summary>
    ///  Makes a Level II tape with no files, which is only a leader.
    /// </summary>
    /// <returns>The image.</returns>
    internal static byte[] Blank() => new byte[LeaderLength];

    /// <summary>
    ///  Opens a tape with no files.
    /// </summary>
    /// <param name="tape">The image.</param>
    /// <returns>The volume, or null when the image has more than such a leader.</returns>
    internal static Trs80TapeFiles? OpenBlank(byte[] tape) =>
        tape.Length is LeaderLength && !tape.AsSpan().ContainsAnyExcept((byte)0) ? new([], [], isLevel1: false) : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A leader alone would not say that a tape is for Level I.
    ///  </para>
    /// </remarks>
    protected override bool CanBeEmpty => !_isLevel1;

    /// <inheritdoc/>
    protected override byte[] ToImage(byte[] tape) => tape.Length == 0 ? Blank() : tape;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Level I records 250 bits a second and Level II 500. The Model III and 4 record 1500, with a start bit to a byte.
    ///  </para>
    /// </remarks>
    protected override double BytesPerSecond => _isLevel1 ? 250 / 8.0 : _isFast ? 1500 / 9.0 : 500 / 8.0;

    /// <inheritdoc/>
    protected override IReadOnlyList<TapeRecording> Reads(byte[] tape) => Trs80TapeReader.Read(tape);

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        return s_names.Fit(Stem(name), number);
    }

    /// <inheritdoc/>
    protected override byte[] Record(string name, ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there)
    {
        if (there?.File.Type == Trs80TapeReader.Data)
        {
            throw new IOException("What a program recorded as data is not changed.");
        }

        if (options.Type is not null)
        {
            throw new ArgumentException("A TRS-80 tape's files have no types but what their contents say.", nameof(options));
        }

        if (_isLevel1)
        {
            return (options.Address ?? there?.File.Address) is { } address
                ? Level1(contents, (int)address)
                : throw new ArgumentException("A file on a Level I tape needs its address, which for a BASIC program is $4200.", nameof(options));
        }

        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A TRS-80 program has its addresses in its contents.", nameof(options));
        }

        name = Stem(name);
        if (contents is [0xFF, .. var program])
        {
            if (Trs80TapeReader.ProgramEnd(program, 0) is not { } end || program[end..].IndexOfAnyExcept((byte)0) >= 0)
            {
                throw new ArgumentException("The contents are no whole BASIC program.", nameof(contents));
            }

            // CSAVE keeps a name's first character.
            if (there is null) { CheckName(name); }
            return [.. Leader(), 0xD3, 0xD3, 0xD3, there?.NameAt is { } at ? Image[at] : (byte)char.ToUpperInvariant(name[0]), .. program[..end]];
        }

        List<(int Address, byte[] Bytes)> blocks;
        int entry;
        try
        {
            (blocks, entry) = LoadModule.Read(contents);
        }
        catch (InvalidDataException exception)
        {
            throw new ArgumentException("A TRS-80 tape takes a BASIC program, or a machine-language one as a /CMD file has it.", nameof(contents), exception);
        }

        // A program that is replaced keeps its name's bytes, which can be others than a new name has.
        if (there is { NameAt: { } nameAt, File.Type: Trs80TapeReader.System })
        {
            byte[] recorded = SystemTape.Write("", blocks, entry);
            Image.Slice(nameAt, SystemTape.NameLength).CopyTo(recorded.AsSpan(1));
            return [.. Leader(), .. recorded];
        }

        name = there?.File.Name ?? name;
        CheckName(name);
        return [.. Leader(), .. SystemTape.Write(name.ToUpperInvariant(), blocks, entry)];
    }

    // The leader and sync byte that the tape's other recordings have.
    private byte[] Leader() => _isFast
        ? [.. Enumerable.Repeat(Trs80TapeReader.FastLeader, FastLeaderLength), Trs80TapeReader.FastSync]
        : [.. new byte[LeaderLength], Trs80TapeReader.Sync];

    // A block as Level I's CSAVE writes it: its start and end, high bytes first, and what makes its bytes sum to zero.
    private static byte[] Level1(ReadOnlySpan<byte> contents, int address)
    {
        int end = address + contents.Length;
        if (contents.IsEmpty || address < 0x4000 || end > 0xFFFF)
        {
            throw new ArgumentException("A Level I recording is 1 or more bytes of RAM, which starts at $4000.", nameof(contents));
        }

        byte sum = 0;
        foreach (byte value in contents) { sum += value; }
        return
        [
            .. new byte[Level1LeaderLength],
            Trs80TapeReader.Sync,
            (byte)(address >> 8), (byte)address,
            (byte)(end >> 8), (byte)end,
            .. contents,
            (byte)-sum
        ];
    }

    /// <inheritdoc/>
    protected override byte[] Renamed(int at, string name, TapeRecording recording)
    {
        byte[] tape = [.. Image];
        if (recording.File.Type == Trs80TapeReader.Basic)
        {
            // Any one character but the quote that ends it, which CLOAD takes as it is typed.
            if (name.Length != 1 || name[0] is <= ' ' or > '~' or '"')
            {
                throw new ArgumentException("A BASIC program's name on a tape is one character.", nameof(name));
            }

            tape[at] = (byte)char.ToUpperInvariant(name[0]);
            return tape;
        }

        CheckName(name);
        name.ToUpperInvariant().PadRight(SystemTape.NameLength).Select(character => (byte)character).ToArray().CopyTo(tape, at);
        return tape;
    }

    private static void CheckName(string name)
    {
        if (!SystemTape.IsName(name.ToUpperInvariant()))
        {
            throw new ArgumentException(
                $"'{name}' is not a tape file's name: 1 to {SystemTape.NameLength} letters and digits from a letter, of which a BASIC program keeps the first.",
                nameof(name));
        }
    }
}
