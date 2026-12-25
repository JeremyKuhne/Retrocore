// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files on an Altair's tape, in a TAP image of the bytes that the 88-ACR carried: the programs of 8K and Extended
///  BASIC's <c>CSAVE</c>, and MITS's tapes in its loaders' format.
/// </summary>
/// <remarks>
///  <para>
///   <c>CSAVE</c> records three bytes <c>$D3</c>, a name of one character and the program as it is in memory, up to the
///   zero link after its last line. A tape for MITS's loaders has a leader, a checksum loader, load records of <c>$3C</c>, a
///   count, an address, the bytes and a checksum, and an end record of <c>$78</c> and the start address, as
///   <c>Mbl.asm</c> describes.
///  </para>
/// </remarks>
internal sealed class AltairTapeFiles : TapeFiles
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string Tape = "Altair tape";

    private const string Basic = "BASIC";
    private const string Machine = "machine";
    private const byte Mark = 0xD3;
    private const byte LoadRecord = 0x3C;
    private const byte EndRecord = 0x78;

    private static readonly NameRule s_names = NameRule.Whole(8, character => character is > ' ' and <= '~' and not ('"' or '/'), fromLetter: false);

    private AltairTapeFiles(byte[] tape, List<TapeRecording> recordings)
        : base(Tape, tape, recordings)
    {
    }

    /// <summary>
    ///  Opens a tape.
    /// </summary>
    /// <param name="tape">The image.</param>
    /// <returns>The volume, or null when the image has bytes but no file that is known.</returns>
    internal static AltairTapeFiles? Open(byte[] tape)
    {
        List<TapeRecording> recordings = Find(tape);
        return recordings.Count == 0 && tape.Length != 0 ? null : new(tape, recordings);
    }

    /// <inheritdoc/>
    protected override IReadOnlyList<TapeRecording> Reads(byte[] tape) => Find(tape);

    /// <inheritdoc/>
    protected override bool AreApart(byte[] tape, List<byte[]> parts) => ReadAlike(tape, parts);

    /// <inheritdoc/>
    protected override bool CanBeEmpty => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 88-ACR sends 300 bits a second, ten to a byte.
    ///  </para>
    /// </remarks>
    protected override double BytesPerSecond => 30;

    private static List<TapeRecording> Find(byte[] tape)
    {
        List<TapeRecording> found = [];
        int at = 0;

        // Where the bytes that are in no file yet start.
        int loose = 0;
        while (at < tape.Length)
        {
            if ((Program(tape, at) ?? Loader(tape, loose, at)) is { } program)
            {
                int stray = program.Start - loose;
                if (found is [.., { } last] && stray != 0)
                {
                    found[^1] = last with { End = program.Start, Loose = last.Loose + stray };
                    stray = 0;
                }

                found.Add(program with { Start = found.Count == 0 ? 0 : program.Start, Loose = stray });
                (at, loose) = (program.End, program.End);
                continue;
            }

            at++;
        }

        if (found is [.., { } final])
        {
            found[^1] = final with { End = tape.Length, Loose = final.Loose + tape.Length - loose };
        }

        return found;
    }

    // The program that CSAVE recorded there.
    private static TapeRecording? Program(byte[] tape, int at)
    {
        ReadOnlySpan<byte> bytes = tape;
        if (!bytes[at..].StartsWith([Mark, Mark, Mark]) || at + 4 >= bytes.Length) { return null; }

        // More of them than three are a leader.
        int name = at + 3;
        while (name + 1 < bytes.Length && bytes[name] == Mark) { name++; }
        int from = name + 1;
        int? end = Trs80TapeReader.ProgramEnd(bytes, from);
        string shown = bytes[name] is > (byte)' ' and <= (byte)'~' and not (byte)'/' ? $"{(char)bytes[name]}" : "_";
        byte[] contents = tape[from..(end ?? tape.Length)];
        string? problem = end is null ? "The tape ends before the program does." : null;
        MediaFile file = new(shown, shown, Basic, contents.Length, Problem: problem);
        return new(at, end ?? tape.Length, name, file, contents, $"{shown}.BAS");
    }

    // The tape for MITS's loaders whose first load record is there, with its leader and checksum loader, which an image can
    // lack.
    private static TapeRecording? Loader(byte[] tape, int start, int at)
    {
        int records = 0;
        while (Record(tape, at) is { } next)
        {
            at = next;
            records++;

            // Zeros or a pause can be between two.
            while (at < tape.Length && tape[at] == 0) { at++; }
        }

        if (records == 0 || at + 3 > tape.Length || tape[at] != EndRecord) { return null; }
        int end = at + 3;
        byte[] contents = tape[start..end];
        int entry = tape[at + 1] | (tape[at + 2] << 8);
        MediaFile file = new("LOADER", "LOADER", Machine, contents.Length, ExecutionAddress: entry);
        return new(start, end, NameAt: null, file, contents, "LOADER.TAP");
    }

    // The place after a load record whose bytes add up to its checksum, or null.
    private static int? Record(ReadOnlySpan<byte> tape, int at)
    {
        if (at + 2 > tape.Length || tape[at] != LoadRecord) { return null; }

        // The loaders count down to zero, so a count of 0 is 256 bytes.
        int count = tape[at + 1] == 0 ? 256 : tape[at + 1];
        int end = at + 4 + count;
        if (end >= tape.Length) { return null; }
        byte sum = 0;
        foreach (byte value in tape[(at + 2)..end]) { sum += value; }
        return sum == tape[end] ? end + 1 : null;
    }

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        return s_names.Fit(Stem(name), number);
    }

    /// <inheritdoc/>
    protected override byte[] Record(string name, ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there)
    {
        if (options.Address is not null || options.ExecutionAddress is not null || options.Type is not (null or Basic or Machine))
        {
            throw new ArgumentException("An Altair tape's file has no type but what its contents say, and no address.", nameof(options));
        }

        byte[] bytes = [.. contents];
        if (Loader(bytes, 0, FirstRecord(bytes)) is { } loader && loader.End == bytes.Length) { return bytes; }
        if (Trs80TapeReader.ProgramEnd(contents, 0) != contents.Length)
        {
            throw new ArgumentException("The contents are neither a whole program of Altair BASIC's nor a tape for MITS's loaders.", nameof(contents));
        }

        byte letter = there?.NameAt is { } at ? Image[at] : Letter(Stem(name));
        return [Mark, Mark, Mark, letter, .. contents];
    }

    private static int FirstRecord(byte[] tape)
    {
        int at = 0;
        while (at < tape.Length && Record(tape, at) is null) { at++; }
        return at;
    }

    /// <inheritdoc/>
    protected override byte[] Renamed(int at, string name, TapeRecording recording)
    {
        if (name.Length != 1)
        {
            throw new ArgumentException("A program's name on an Altair's tape is one character.", nameof(name));
        }

        byte[] tape = [.. Image];
        tape[at] = Letter(name);
        return tape;
    }

    // CSAVE keeps a name's first character.
    private static byte Letter(string name) => name.Length != 0 && name[0] is > ' ' and <= '~' and not ('"' or '/')
        ? (byte)char.ToUpperInvariant(name[0])
        : throw new ArgumentException($"'{name}' does not start with a character that a program's name on an Altair's tape can be.", nameof(name));
}
