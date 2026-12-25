// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;
using System.Globalization;
using System.Text;
using Retrocore.Basic;
using Retrocore.Media;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Ti99;
using Retrocore.Media.Volumes;
using Touki.Text;

namespace Retrocore.Hosting;

/// <summary>
///  A file of a disk image as text to edit: a BASIC program as its listing, or text, whose lines end in line feeds.
/// </summary>
/// <remarks>
///  <para>
///   The text has every byte of the file, so that one opened and not changed is the same file. Most of its characters and
///   line ends say how the file has them: an Apple's with the top bit set or clear, and a line's end as a carriage return,
///   a line feed or both. A byte that is not in that form shows as <c>\x</c> and its value in hex, and one can be typed
///   so. Zeros after the text are not shown, and are kept. A CP/M file's text ends at its first end mark: what a program
///   left after that is not shown either, and end marks take its place when the text changes. An MSX-DOS file's ends there
///   too, and keeps its mark and what is after it.
///  </para>
///  <para>
///   A program goes back to its BASIC's tokens, as that BASIC would save them. What its file has after the program is
///   lost when the program changes, which <see cref="Warning"/> says.
///  </para>
/// </remarks>
internal sealed class FileText
{
    private const byte EndOfText = 0x1A;
    private const int CpmRecord = 128;

    // A line feed, which reads as a line's end, and those with the top bit set.
    private static readonly SearchValues<byte> s_notPascal =
        SearchValues.Create([(byte)'\n', .. Enumerable.Range(0x80, 0x80).Select(value => (byte)value)]);

    private readonly TextFamily _family;
    private readonly byte[] _contents;
    private readonly BasicDialect? _dialect;

    // Where a ProDOS program was in memory, which its type keeps, or a Commodore's, which starts its file: BASIC.SYSTEM moves the links by how far that is from
    // where the program goes, so they are for this address. The other systems' BASICs make the links again.
    private readonly int? _address;

    // A program's lines as the file has them, by their text, so that one not changed keeps its tokens.
    private readonly Dictionary<string, BasicLine> _lines = [];

    // How most of the file has its characters and line ends, and what is after its text.
    private readonly bool _high;
    private readonly bool _cased;
    private readonly bool _atascii;
    private readonly string _lineEnd = "\r";
    private readonly byte[] _tail = [];

    // The type of a program's file.
    private readonly string _type = "";

    // What a TI's file is, whose records are the lines.
    private readonly Ti99FileType _records;

    private FileText(string fileSystem, MediaFile file, byte[] contents)
    {
        _contents = contents;
        _family = TextConversion.FamilyOf(fileSystem);
        if (_family is TextFamily.ProDos or TextFamily.Commodore) { _address = (int?)file.Address; }

        if (FilePreview.Program(fileSystem, file, contents) is { } program)
        {
            if (program.Dialect is AtariBasicDialect && !AtariBasicDialect.HasOwnNames(contents, program))
            {
                throw new NotSupportedException($"{file.Name} is protected: its variables' names were changed, so it is not edited as text.");
            }

            _dialect = program.Dialect;
            _type = file.Type;

            // Where the program was, which its links are for.
            if (_family == TextFamily.DragonDos) { _address = (contents[2] << 8) | contents[3]; }

            // A TI's has where the console's memory ended in its header.
            if (_family == TextFamily.Ti99 && Ti99Programs.Image(file.Type, contents) is { } image)
            {
                _address = (image[6] << 8) | image[7];
                if ((image[2] ^ image[4]) != image[0] || (image[3] ^ image[5]) != image[1])
                {
                    Warning = "The program is protected, which a change to it takes away.";
                }
            }

            Text = FilePreview.Listing(fileSystem, program);
            int previous = -1;
            foreach ((string listed, BasicLine line) in Text.Split('\n').Zip(program.Lines))
            {
                if (line.Number <= previous)
                {
                    throw new NotSupportedException($"{file.Name} has lines out of order, which editing it as text would change.");
                }

                previous = line.Number;
                _lines[listed] = line;
            }

            if (TextConversion.AfterEnd(fileSystem, file, program, contents) is not null)
            {
                Warning = "The file has more after the program's end, which a change to the program leaves out.";
            }

            return;
        }

        // An empty file is text where its type says so, or where files have no types.
        bool isText = contents.Length != 0
            ? FilePreview.IsPlainText(fileSystem, file, contents)
            : FilePreview.IsText(fileSystem, file) ?? _family is TextFamily.Cpm or TextFamily.Ldos or TextFamily.Trsdos6 or TextFamily.DragonDos or TextFamily.Alto or TextFamily.Acorn or TextFamily.Atari or TextFamily.Adam or TextFamily.Ti99 or TextFamily.Gemdos or TextFamily.MsxDos;

        if (!isText)
        {
            throw new NotSupportedException($"{file.Name} is not text, nor a program in a BASIC that Retrocore has.");
        }

        if (FilePreview.IsPascalText(fileSystem, file))
        {
            // Its pages end in zeros, and its characters have no top bits. One with other bytes reads as if it had not.
            if (contents.AsSpan(Math.Min(PascalTextFile.PageSize, contents.Length)).IndexOfAny(s_notPascal) >= 0)
            {
                throw new NotSupportedException($"{file.Name} has bytes that are not in Pascal's text, and is not edited as text.");
            }

            _family = TextFamily.Pascal;
            _lineEnd = "\n";
            Text = Shown(Encoding.Latin1.GetBytes(PascalTextFile.Read(contents)));
            return;
        }

        if (_family == TextFamily.Ti99)
        {
            if (!Ti99FileType.TryParse(file.Type, out _records))
            {
                throw new NotSupportedException($"{file.Name} says a length for its records that none can have, and is not edited as text.");
            }

            _lineEnd = "\n";
            Text = Shown(FilePreview.Ti99Lines(fileSystem, file, contents)
                ?? throw new NotSupportedException($"{file.Name} has something other than whole records, and is not edited as text."));

            return;
        }

        ReadOnlySpan<byte> text = contents;
        int end = FilePreview.HasEndMark(fileSystem) ? text.IndexOf(EndOfText) : -1;
        if (end < 0 && _family != TextFamily.Cpm) { end = text.LastIndexOfAnyExcept((byte)0) + 1; }
        if (end >= 0)
        {
            _tail = text[end..].ToArray();
            int next = (end + CpmRecord) / CpmRecord * CpmRecord;
            if (_family == TextFamily.Cpm && next < contents.Length && contents.AsSpan(next).ContainsAnyExcept((byte)0, EndOfText))
            {
                Warning = "The file has more after its end mark, which a change to the text leaves out.";
            }

            text = text[..end];
        }

        if (text.Contains((byte)0))
        {
            throw new NotSupportedException($"{file.Name} has zeros among its text, as a file of records does, and is not edited as text.");
        }

        if (_family is TextFamily.Dos or TextFamily.ProDos)
        {
            int high = 0;
            foreach (byte value in text) { high += value >> 7; }
            _high = text.Length == 0 ? _family == TextFamily.Dos : high > text.Length / 2;
        }

        _cased = _family == TextFamily.Commodore && PetsciiText.IsCased(text);
        _atascii = _family == TextFamily.Atari && !AtasciiText.IsAscii(text);
        _lineEnd = LineEnd(text);
        Text = Shown(text);
    }

    /// <summary>
    ///  Gets the text to edit.
    /// </summary>
    internal string Text { get; }

    /// <summary>
    ///  Gets the name of the BASIC that the text is a program of, or null for text.
    /// </summary>
    internal string? Dialect => _dialect?.DisplayName;

    /// <summary>
    ///  Gets that BASIC's name as <see cref="BasicDialect.FromName"/> takes it, or null for text.
    /// </summary>
    internal string? DialectName => _dialect?.Name;

    /// <summary>
    ///  Gets what a change loses, or null for nothing.
    /// </summary>
    internal string? Warning { get; }

    /// <summary>
    ///  Opens a file as text.
    /// </summary>
    /// <param name="fileSystem">The <see cref="IMediaVolume.FileSystem"/> of the volume the file is on.</param>
    /// <param name="file">The file, as the volume lists it.</param>
    /// <param name="contents">The file's contents.</param>
    /// <returns>The text.</returns>
    /// <exception cref="NotSupportedException">The file is not one to edit as text.</exception>
    internal static FileText Open(string fileSystem, MediaFile file, byte[] contents)
    {
        if (file.Problem is not null) { throw new NotSupportedException($"{file.Name} is damaged: {file.Problem}"); }
        if (TextConversion.FamilyOf(fileSystem) == TextFamily.None)
        {
            throw new NotSupportedException($"Retrocore does not edit {fileSystem} text yet.");
        }

        FileText text = new(fileSystem, file, contents);
        return text.IsExact()
            ? text
            : throw new NotSupportedException($"{file.Name} would not be the same file as text, so it is not edited as text.");
    }

    /// <summary>
    ///  Gives the file's contents with changed text.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="problems">
    ///  What is wrong with it, by line, or with the line -1 for all of it. Only what a BASIC warns of comes with contents.
    /// </param>
    /// <returns>
    ///  The contents, those the file has when the text is not changed; or null when the text cannot be kept.
    /// </returns>
    internal byte[]? ToContents(string text, out IReadOnlyList<BasicDiagnostic> problems)
    {
        problems = [];
        text = TextConversion.Lines(text);
        return text == Text ? _contents : Encode(text, out problems);
    }

    private byte[]? Encode(string text, out IReadOnlyList<BasicDiagnostic> problems)
    {
        if (_dialect is not null) { return EncodeProgram(text, _dialect, out problems); }
        List<BasicDiagnostic> found = [];
        bool commodore = _family == TextFamily.Commodore;
        bool cased = _cased || (commodore && HasSmallLetters(text));
        string[] lines = text.Split('\n');
        List<byte> bytes = [with(capacity: text.Length + lines.Length)];
        for (int line = 0; line < lines.Length; line++)
        {
            if (line != 0)
            {
                foreach (char end in _lineEnd) { bytes.Add(Stored(end)); }
            }

            string characters = lines[line];
            for (int index = 0; index < characters.Length; index++)
            {
                char character = characters[index];
                if (Escaped(characters.AsSpan(index)) is { } value)
                {
                    bytes.Add(value);
                    index += 3;
                    bool isRefused = _family switch
                    {
                        // Each of these ends or packs the text there.
                        TextFamily.Cpm or TextFamily.MsxDos or TextFamily.Model100 => value is 0 or EndOfText,
                        TextFamily.Pascal => value is 0 or 0x10 or (byte)'\n' or (byte)'\r' or >= 0x80,
                        TextFamily.Ti99 => value is 0 or (byte)'\n',
                        _ => value == 0
                    };

                    if (!isRefused) { continue; }
                    found.Add(new(line, BasicSeverity.Error, $"\\x{value:X2} does not go in this kind of text.", index - 3, index + 1));
                }
                else if (commodore && PetsciiText.Stored(character, cased) is { } petscii)
                {
                    bytes.Add(petscii);
                }
                else if (_atascii && AtasciiText.Stored(character) is { } atascii)
                {
                    bytes.Add(atascii);
                }
                else if (_family == TextFamily.Macintosh && character >= 0x80 && MacText.Code(character) is { } code)
                {
                    bytes.Add(code);
                }
                else if (_family == TextFamily.Acorn && character == FilePreview.Pound)
                {
                    bytes.Add((byte)'`');
                }
                else if (!commodore && !_atascii && character is '\t' or (>= ' ' and < '\x7F'))
                {
                    bytes.Add(Stored(character));
                }
                else
                {
                    int length = char.IsSurrogatePair(characters, index) ? 2 : 1;
                    string shown = length == 1 && char.IsControl(character) ? $"The control code ${(int)character:X2}" : $"'{characters.Substring(index, length)}'";
                    found.Add(new(line, BasicSeverity.Error, $"{shown} is not in the file system's text.", index, index + length));
                    index += length - 1;
                }
            }
        }

        problems = found;
        if (found.Count != 0) { return null; }
        if (_family == TextFamily.Pascal) { return Pages(Encoding.Latin1.GetString([.. bytes]), out problems); }
        if (_family == TextFamily.Ti99) { return Records([.. bytes], out problems); }
        if (_family != TextFamily.Cpm) { return [.. bytes, .. _tail]; }

        // The rest of the last record is end marks, as the systems' own editors leave it.
        while (bytes.Count % CpmRecord != 0) { bytes.Add(EndOfText); }
        return [.. bytes];
    }

    // Whether text has small letters, but for those of its escapes.
    private static bool HasSmallLetters(string text)
    {
        for (int index = 0; index < text.Length; index++)
        {
            if (Escaped(text.AsSpan(index)) is not null) { index += 3; }
            else if (char.IsAsciiLetterLower(text[index])) { return true; }
        }

        return false;
    }

    private byte[]? EncodeProgram(string text, BasicDialect dialect, out IReadOnlyList<BasicDiagnostic> problems)
    {
        // A line that is not changed can be one that its BASIC would not take, as it was not typed: another with its
        // number is read in its place, or none where the number itself is not one.
        string[] typed = text.Split('\n');
        SortedDictionary<int, BasicLine> lines = [];
        for (int index = 0; index < typed.Length; index++)
        {
            if (!_lines.TryGetValue(typed[index], out BasicLine same)) { continue; }
            if (!lines.TryAdd(same.Number, same)) { continue; }
            typed[index] = same.Number <= dialect.MaximumLineNumber ? $"{same.Number} REM" : "";
        }

        text = string.Join('\n', typed);
        if (_family == TextFamily.Acorn) { text = text.Replace(FilePreview.Pound, '`'); }
        BasicParseResult result = BasicProgram.Parse(text, dialect);
        problems = result.Diagnostics;
        if (result.Program is not { } parsed) { return null; }
        if (parsed.Dialect.Name != dialect.Name)
        {
            string message = $"The file's type is for {dialect.DisplayName}, not {parsed.Dialect.DisplayName}.";
            problems = [new(-1, BasicSeverity.Error, message)];
            return null;
        }

        BasicDialect own = parsed.Dialect;
        try
        {
            // Atari BASIC's variables are numbers in the file's own table, which the lines that are not changed have.
            if (dialect is AtariBasicDialect atari)
            {
                own = AtariBasicDialect.WithNames(atari.Names);
            }

            foreach (BasicLine line in parsed.Lines)
            {
                if (lines.ContainsKey(line.Number)) { continue; }
                lines.Add(line.Number, own == parsed.Dialect ? line : new(line.Number, own.Tokenize(parsed.Dialect.Detokenize(line.Tokens.Span))));
            }
        }
        catch (BasicSyntaxException exception)
        {
            problems = [new(-1, BasicSeverity.Error, exception.Message)];
            return null;
        }

        if (lines.Count == 0)
        {
            problems = [new(-1, BasicSeverity.Error, "A program has at least one line.")];
            return null;
        }

        try
        {
            if (_family == TextFamily.Ti99)
            {
                return Ti99Programs.Write(_type, new(own, lines.Values), _address ?? 0);
            }

            return TextConversion.Stored(_family, new(own, lines.Values), _address).Contents;
        }
        catch (InvalidDataException exception)
        {
            problems = [new(-1, BasicSeverity.Error, exception.Message)];
            return null;
        }
    }

    // A record for each line of a TI's text. The spaces at the end of one of fixed length are not lost, as it is filled
    // with them.
    private byte[]? Records(byte[] text, out IReadOnlyList<BasicDiagnostic> problems)
    {
        problems = [];
        List<byte[]> records = [];
        List<BasicDiagnostic> found = [];
        ReadOnlySpan<byte> rest = text;
        while (!rest.IsEmpty)
        {
            int end = rest.IndexOf((byte)'\n');
            ReadOnlySpan<byte> record = end < 0 ? rest : rest[..end];
            rest = end < 0 ? [] : rest[(end + 1)..];
            if (!_records.IsVariable) { record = record.TrimEnd((byte)' '); }
            if (record.Length > _records.RecordLength)
            {
                found.Add(new(records.Count, BasicSeverity.Error, $"The line is longer than the file's records, which have {_records.RecordLength} characters."));
            }

            records.Add(record.ToArray());
        }

        problems = found;
        return found.Count == 0 ? Ti99Records.Write(_records, records) : null;
    }

    // Pascal's pages, after the one that the file has the Editor's settings in.
    private byte[]? Pages(string text, out IReadOnlyList<BasicDiagnostic> problems)
    {
        problems = [];
        if (Paged(text) is { } pages)
        {
            _contents.AsSpan(0, Math.Min(PascalTextFile.PageSize, _contents.Length)).CopyTo(pages);
            return pages;
        }

        int line = Array.FindIndex(text.Split('\n'), each => Paged(each) is null);
        problems = [new(line, BasicSeverity.Error, "The line is longer than a page of Pascal's text.")];
        return null;

        static byte[]? Paged(string text)
        {
            try
            {
                return PascalTextFile.Write(text, trim: false);
            }
            catch (ArgumentException)
            {
                return null;
            }
        }
    }

    // Whether the text, stored again, is what the file has, but for what the file's system fills its last block with.
    private bool IsExact()
    {
        // Links can differ on the systems whose BASICs make them again as they load a program.
        if (_dialect is not null) { return _lines.Count != 0; }
        if (Encode(Text, out _) is not { } again) { return false; }
        return _family switch
        {
            // The pages can be cut in other places.
            TextFamily.Pascal => PascalTextFile.Read(again) == PascalTextFile.Read(_contents),
            TextFamily.Cpm => _contents.AsSpan().StartsWith(again.AsSpan()[..(_contents.Length - _tail.Length)]),

            // What is after a sector's records can be left from before.
            TextFamily.Ti99 => Same(Ti99Records.Read(_records, _contents), Ti99Records.Read(_records, again)),
            _ => _contents.AsSpan().SequenceEqual(again)
        };

        static bool Same(IReadOnlyList<ReadOnlyMemory<byte>>? one, IReadOnlyList<ReadOnlyMemory<byte>>? other) =>
            one is not null && other is not null && one.Count == other.Count && one.Zip(other).All(pair => pair.First.Span.SequenceEqual(pair.Second.Span));
    }

    private byte Stored(char character) => (byte)(_high ? character | 0x80 : character);

    // The text's bytes as characters, with a line feed for each line's end.
    private string Shown(ReadOnlySpan<byte> bytes)
    {
        using ValueStringBuilder text = new(stackalloc char[256]);
        for (int index = 0; index < bytes.Length; index++)
        {
            if (IsLineEnd(bytes[index..]))
            {
                text.Append('\n');
                index += _lineEnd.Length - 1;
                continue;
            }

            // An escape's own characters, where the file has them, are told from it by one for the first.
            byte value = bytes[index];
            if (_family == TextFamily.Commodore && PetsciiText.Shown(value, _cased) is { } petscii)
            {
                text.Append(petscii);
                continue;
            }

            if (_atascii && value != '\\' && AtasciiText.Shown(value) is { } atascii)
            {
                text.Append(atascii);
                continue;
            }

            if (_family == TextFamily.Macintosh && value >= 0x80)
            {
                text.Append(MacText.Read([value]));
                continue;
            }

            int character = _high ? value ^ 0x80 : value;
            bool isPlain = _family != TextFamily.Commodore && (!_atascii || character == '\\') && character is '\t' or (>= ' ' and < 0x7F);
            if (isPlain && !(character == '\\' && IsEscape(bytes[index..])))
            {
                text.Append(character == '`' && _family == TextFamily.Acorn ? FilePreview.Pound : (char)character);
            }
            else
            {
                text.Append($"\\x{value:X2}");
            }
        }

        return text.ToString();
    }

    // How most of the lines end, or the system's own way when there are none.
    private string LineEnd(ReadOnlySpan<byte> text)
    {
        if (_atascii) { return $"{(char)AtasciiText.LineEnd}"; }
        byte carriageReturn = Stored('\r');
        byte lineFeed = Stored('\n');
        int both = text.Count([carriageReturn, lineFeed]);
        int returns = text.Count(carriageReturn) - both;
        int feeds = text.Count(lineFeed) - both;
        if (both + returns + feeds == 0)
        {
            return _family is TextFamily.Cpm or TextFamily.MsxDos or TextFamily.Model100 or TextFamily.Gemdos ? "\r\n" : "\r";
        }

        return both >= Math.Max(returns, feeds) ? "\r\n" : returns >= feeds ? "\r" : "\n";
    }

    private bool IsLineEnd(ReadOnlySpan<byte> bytes)
    {
        if (bytes.Length < _lineEnd.Length) { return false; }
        for (int index = 0; index < _lineEnd.Length; index++)
        {
            if (bytes[index] != Stored(_lineEnd[index])) { return false; }
        }

        return true;
    }

    private bool IsEscape(ReadOnlySpan<byte> bytes)
    {
        Span<char> characters = stackalloc char[4];
        if (bytes.Length < characters.Length) { return false; }
        for (int index = 0; index < characters.Length; index++)
        {
            characters[index] = (char)(_high ? bytes[index] ^ 0x80 : bytes[index]);
        }

        return Escaped(characters) is not null;
    }

    // The byte that an escape at the text's start stands for, or null when there is none.
    private static byte? Escaped(ReadOnlySpan<char> text) =>
        text is ['\\', 'x', var high, var low, ..] && char.IsAsciiHexDigit(high) && char.IsAsciiHexDigit(low)
            ? byte.Parse(text[2..4], NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture)
            : null;
}
