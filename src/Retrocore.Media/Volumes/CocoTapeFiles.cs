// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A Color Computer tape, whose files can be changed.
/// </summary>
internal class CocoTapeFiles : TapeFiles
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string Tape = "Color Computer tape";

    private const string AsciiSuffix = " ASCII";
    private const int LeaderLength = 128;

    private static readonly NameRule s_names = NameRule.Whole(CocoTape.NameLength, char.IsAsciiLetterOrDigit, fromLetter: true);

    /// <summary>
    ///  Creates the volume.
    /// </summary>
    /// <param name="tape">The bytes that the files are in.</param>
    /// <param name="recordings">The files.</param>
    protected CocoTapeFiles(byte[] tape, IReadOnlyList<TapeRecording> recordings)
        : base(Tape, tape, recordings)
    {
    }

    /// <summary>
    ///  Opens a tape.
    /// </summary>
    /// <param name="tape">The image.</param>
    /// <returns>The volume, or null when the image is no such tape.</returns>
    internal static CocoTapeFiles? Open(byte[] tape)
    {
        IReadOnlyList<TapeRecording> recordings = CocoTapeReader.Read(tape);
        return recordings.Count == 0 ? null : new(tape, recordings);
    }

    /// <summary>
    ///  Makes a tape with no files, which is only a leader.
    /// </summary>
    /// <returns>The image.</returns>
    internal static byte[] Blank()
    {
        byte[] tape = new byte[LeaderLength];
        tape.AsSpan().Fill(CocoTape.Leader);
        return tape;
    }

    /// <summary>
    ///  Opens a tape with no files.
    /// </summary>
    /// <param name="tape">The image.</param>
    /// <returns>The volume, or null when the image has more than such a leader.</returns>
    internal static CocoTapeFiles? OpenBlank(byte[] tape) =>
        tape.Length is LeaderLength && !tape.AsSpan().ContainsAnyExcept(CocoTape.Leader) ? new([], []) : null;

    /// <inheritdoc/>
    protected override bool CanBeEmpty => true;

    /// <inheritdoc/>
    protected override byte[] ToImage(byte[] tape) => tape.Length == 0 ? Blank() : tape;

    /// <inheritdoc/>
    protected override double BytesPerSecond => 1500 / 8.0;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine writes a leader's byte after each block, which an image can lack after its last.
    ///  </para>
    /// </remarks>
    protected override int ShortBy => 1;

    /// <inheritdoc/>
    protected override IReadOnlyList<TapeRecording> Reads(byte[] tape) => CocoTapeReader.Read(tape);

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        return s_names.Fit(Stem(name), number);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A type is one that the volume lists, such as <c>BASIC</c> or <c>data ASCII</c>. A new file without one has the
    ///   type that its contents have the form of on a disk, or else is <c>data ASCII</c>.
    ///  </para>
    /// </remarks>
    protected override byte[] Record(string name, ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there)
    {
        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A Color Computer program has its addresses in its contents.", nameof(options));
        }

        (byte type, bool ascii) = Kind(options.Type ?? there?.File.Type ?? KindOf(name, contents));
        int address = 0;
        int entry = 0;
        ReadOnlySpan<byte> bytes = contents;
        if (type == CocoTape.Basic && !ascii)
        {
            if (contents is not [0xFF, _, _, _, _, ..] || BinaryPrimitives.ReadUInt16BigEndian(contents[1..]) != contents.Length - 3)
            {
                throw new ArgumentException("The contents are no BASIC program as a disk has it: $FF, its length and the program.", nameof(contents));
            }

            bytes = contents[3..];
        }
        else if (type == CocoTape.MachineLanguage && !ascii)
        {
            (address, bytes, entry) = Module(contents);
        }

        byte[] header = new byte[CocoTapeReader.TypeAt + 7];
        (there is null ? Named(Stem(name)) : NameOf(there)).CopyTo(header);
        header[CocoTapeReader.TypeAt] = type;
        if (ascii) { header.AsSpan(CocoTapeReader.TypeAt + 1, 2).Fill(0xFF); }
        BinaryPrimitives.WriteUInt16BigEndian(header.AsSpan(CocoTapeReader.TypeAt + 3), (ushort)entry);
        BinaryPrimitives.WriteUInt16BigEndian(header.AsSpan(CocoTapeReader.TypeAt + 5), (ushort)address);
        return CocoTape.WriteFile(header, bytes, hasGaps: ascii);
    }

    /// <inheritdoc/>
    protected override byte[] Renamed(int at, string name, TapeRecording recording)
    {
        byte[] tape = [.. Image];
        // The name block's checksum is its type, 0, its length and its bytes.
        Named(name).CopyTo(tape, at);
        int length = tape[at - 1];
        tape[at + length] = (byte)(length + tape[at..(at + length)].Sum(value => value));
        return tape;
    }

    /// <summary>
    ///  Gives the bytes of a file's name, which need not be ones that a new file can have.
    /// </summary>
    /// <param name="recording">The file.</param>
    /// <returns>The bytes.</returns>
    protected virtual byte[] NameOf(TapeRecording recording) =>
        recording.NameAt is { } at ? Image.Slice(at, CocoTape.NameLength).ToArray() : Named(recording.File.Name);

    /// <summary>
    ///  Gives a name as a name block has it.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="ArgumentException">It is no name of a tape's file.</exception>
    protected static byte[] Named(string name)
    {
        string upper = name.ToUpperInvariant();
        return CocoTape.IsName(upper)
            ? [.. upper.PadRight(CocoTape.NameLength).Select(character => (byte)character)]
            : throw new ArgumentException(
                $"'{name}' is not a tape file's name: 1 to {CocoTape.NameLength} letters and digits from a letter.",
                nameof(name));
    }

    // The type of a new file that is given none.
    private static string KindOf(string name, ReadOnlySpan<byte> contents)
    {
        if (contents is [0xFF, _, _, _, _, ..] && BinaryPrimitives.ReadUInt16BigEndian(contents[1..]) == contents.Length - 3)
        {
            return "BASIC";
        }

        if (contents.Length > 10 && contents[0] == 0 && contents[^5] == 0xFF) { return "machine"; }

        // BASIC opens only a data file that says it is text, whatever is in it.
        bool isText = contents.Length != 0 && contents.IndexOfAnyExceptInRange((byte)0x09, (byte)'~') < 0;
        string kind = name.EndsWith(".BAS", StringComparison.OrdinalIgnoreCase) && isText ? "BASIC" : "data";
        return $"{kind}{AsciiSuffix}";
    }

    private static (byte Type, bool Ascii) Kind(string type)
    {
        bool ascii = type.EndsWith(AsciiSuffix, StringComparison.OrdinalIgnoreCase);
        string name = ascii ? type[..^AsciiSuffix.Length] : type;
        return name.ToUpperInvariant() switch
        {
            "BASIC" or "BAS" => (CocoTape.Basic, ascii),
            "DATA" => (CocoTape.Data, ascii),
            "MACHINE" or "BIN" or "$06" => (CocoTape.MachineLanguage, ascii),

            // A disk's text files are the editor's; a tape has only data.
            "TEXT" => (CocoTape.Data, ascii),
            "TXT" or "$04" => (CocoTape.Data, true),
            _ => throw new ArgumentException($"A Color Computer tape has no file type '{type}'; its types are BASIC, data and machine, with ASCII after one for a file of text.", nameof(type))
        };
    }

    // A program as SAVEM writes it, whose blocks a tape needs to follow one another.
    private static (int Address, byte[] Bytes, int Entry) Module(ReadOnlySpan<byte> contents)
    {
        const int Header = 5;
        List<byte> bytes = [];
        int? first = null;
        for (int at = 0; at + Header <= contents.Length;)
        {
            int length = BinaryPrimitives.ReadUInt16BigEndian(contents[(at + 1)..]);
            int address = BinaryPrimitives.ReadUInt16BigEndian(contents[(at + 3)..]);
            if (contents[at] == 0xFF && first is { } start)
            {
                return contents[(at + Header)..].ContainsAnyExcept((byte)0)
                    ? throw new ArgumentException("The file has more after the program's end, which a tape does not hold.", nameof(contents))
                    : (start, [.. bytes], address);
            }

            if (contents[at] != 0 || at + Header + length > contents.Length) { break; }
            if (first is not null && address != first + bytes.Count)
            {
                throw new ArgumentException("The program loads at more than one place, and a tape's loads at one.", nameof(contents));
            }

            first ??= address;
            bytes.AddRange(contents.Slice(at + Header, length));
            if (first + bytes.Count > 0x10000)
            {
                throw new ArgumentException("The program is larger than memory.", nameof(contents));
            }

            at += Header + length;
        }

        throw new ArgumentException("The contents are no machine-language program as a disk has it.", nameof(contents));
    }
}
