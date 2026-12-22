// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.RegularExpressions;
using Retrocore.Basic;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  Converts text and BASIC programs between the forms that systems keep them in and the local file system's.
/// </summary>
/// <remarks>
///  <para>
///   Here text is UTF-8 in a <c>.txt</c> file, and a BASIC program is its listing in a <c>.bas</c> file, which starts
///   with a line that names its dialect. On an image text has the system's own characters and line ends, and a program
///   the tokens of the BASIC that the system starts, as its <c>SAVE</c> writes them.
///  </para>
/// </remarks>
public static partial class TextConversion
{
    private const byte EndOfText = 0x1A;
    private const int CpmRecord = 128;

    /// <summary>
    ///  Gives a file as text that can be read here: a BASIC program's listing or its text, or its exact copy when it
    ///  is neither, or is damaged.
    /// </summary>
    /// <param name="volume">The volume the file is on.</param>
    /// <param name="file">The file, as the volume lists it.</param>
    /// <returns>The copy.</returns>
    /// <exception cref="InvalidDataException">The file does not read.</exception>
    public static HostFile Readable(IMediaVolume volume, MediaFile file)
    {
        ArgumentNullException.ThrowIfNull(volume);
        ArgumentNullException.ThrowIfNull(file);
        HostFile copy = volume.Export(file.Path);
        if (copy.Problem is not null) { return copy; }
        string name = AppleType().Replace(copy.Name, "");
        if (volume.FileSystem.StartsWith("Commodore", StringComparison.Ordinal))
        {
            // Its type, such as .prg.
            name = Path.GetFileNameWithoutExtension(name);
        }

        if (FilePreview.Program(volume.FileSystem, file, copy.Contents) is { } program)
        {
            return Copy(EndsWith(name, ".bas") ? name : $"{name}.bas", program.ToText(pragma: true));
        }

        if (Plain(volume.FileSystem, file, copy.Contents) is not { } text) { return copy; }
        if (EndsWith(name, ".TEXT")) { name = name[..^".TEXT".Length]; }
        return Copy(EndsWith(name, ".txt") || EndsWith(name, ".bas") ? name : $"{name}.txt", text);

        static HostFile Copy(string name, string text) => new(name, Encoding.UTF8.GetBytes(text));
    }

    /// <summary>
    ///  Converts a local file to a system's form: a <c>.bas</c> file to a program of the system's BASIC, and any other
    ///  to text.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A listing that is not a program of a BASIC the system has is copied as text, with what is wrong with it. So is
    ///   one for CP/M that names no dialect and has lines without numbers, as other BASICs' source files there do.
    ///  </para>
    /// </remarks>
    /// <param name="fileSystem">The volume's <see cref="IMediaVolume.FileSystem"/>.</param>
    /// <param name="name">The file's name.</param>
    /// <param name="contents">The file's contents.</param>
    /// <returns>
    ///  The converted file, or null when the file is to be copied as it is: it is not UTF-8 text, or has the zeros or
    ///  the end marks of a system's own files, or the system's form is not one that Retrocore writes.
    /// </returns>
    public static ConvertedFile? FromLocal(string fileSystem, string name, byte[] contents)
    {
        ArgumentNullException.ThrowIfNull(fileSystem);
        ArgumentNullException.ThrowIfNull(name);
        ArgumentNullException.ThrowIfNull(contents);
        TextFamily to = TextFamilyOf(fileSystem);
        if (to == TextFamily.None || Utf8(contents) is not { } text) { return null; }
        if (!EndsWith(name, ".bas")) { return AsText(fileSystem, to, name, text); }

        // The dialect that the name has before its extension is the program's, not a part of its name.
        string stem = name[..^".bas".Length];
        BasicDialect? named = BasicDialect.FromName(BasicText.DialectOfPath(name));
        if (named is not null) { stem = Path.GetFileNameWithoutExtension(stem); }
        name = to is TextFamily.Dos or TextFamily.ProDos ? stem : $"{stem}.BAS";
        BasicDialect[] dialects = Dialects(fileSystem);
        if (dialects.Length == 0) { return AsText(fileSystem, to, name, WithoutPragma(text)); }
        BasicParseResult result = BasicProgram.Parse(text, named ?? dialects[0]);
        string? problem = null;
        if (result.Program is not { } program)
        {
            BasicDiagnostic error = result.Diagnostics.First(diagnostic => diagnostic.Severity == BasicSeverity.Error);
            problem = $"Line {error.Line + 1}: {error.Message} It was copied as text.";
        }
        else if (Array.TrueForAll(dialects, dialect => dialect.Name != program.Dialect.Name))
        {
            problem = $"It is {program.Dialect.DisplayName}, which {fileSystem} does not have, so it was copied as text.";
        }
        else if (to == TextFamily.Cpm && named is null && !IsNumbered(text))
        {
            problem = "It has lines without numbers and names no dialect, so it was copied as text.";
        }
        else if (program.Lines.Count != 0)
        {
            (byte[] stored, string? type, int? address) = Stored(to, program);
            string? warning = result.Diagnostics.Count == 0
                ? null
                : $"Line {result.Diagnostics[0].Line + 1}: {result.Diagnostics[0].Message}";

            return new(name, stored, type, address, warning);
        }

        ConvertedFile copy = AsText(fileSystem, to, name, text);
        return copy with { Problem = problem ?? copy.Problem };
    }

    /// <summary>
    ///  Converts a file of one system's volume to another system's form: text to its characters and line ends, and a
    ///  program that its BASIC does not take to the text of a listing.
    /// </summary>
    /// <param name="from">The <see cref="IMediaVolume.FileSystem"/> of the volume the file is on.</param>
    /// <param name="file">The file, as the volume lists it.</param>
    /// <param name="contents">The file's contents.</param>
    /// <param name="to">The <see cref="IMediaVolume.FileSystem"/> of the volume it goes to.</param>
    /// <param name="name">The name to give the file.</param>
    /// <returns>
    ///  The converted file, or null when a copy as stored serves: the file is neither, or both systems keep it the same
    ///  way, or the other's way is not one that Retrocore writes.
    /// </returns>
    public static ConvertedFile? Between(string from, MediaFile file, byte[] contents, string to, string name)
    {
        ArgumentNullException.ThrowIfNull(from);
        ArgumentNullException.ThrowIfNull(file);
        ArgumentNullException.ThrowIfNull(contents);
        ArgumentNullException.ThrowIfNull(to);
        ArgumentNullException.ThrowIfNull(name);
        TextFamily family = TextFamilyOf(to);
        if (family == TextFamily.None || family == TextFamilyOf(from) || file.Problem is not null) { return null; }
        if (FilePreview.Program(from, file, contents) is { } program)
        {
            return Array.Exists(Dialects(to), dialect => dialect.Name == program.Dialect.Name)
                ? null
                : AsText(to, family, name, program.ToText());
        }

        // ProDOS keeps Pascal's text files as Pascal does.
        if (FilePreview.IsPascalText(from, file) && family is TextFamily.ProDos or TextFamily.Pascal) { return null; }
        if (Plain(from, file, contents) is not { } text) { return null; }
        ConvertedFile converted = AsText(to, family, name, text);
        return converted.Contents.AsSpan().SequenceEqual(contents) ? null : converted;
    }

    private static TextFamily TextFamilyOf(string fileSystem) => fileSystem switch
    {
        "DOS 3.2" or "DOS 3.3" => TextFamily.Dos,
        "ProDOS" or "SOS" => TextFamily.ProDos,
        "Apple Pascal" => TextFamily.Pascal,
        "RS-DOS" => TextFamily.RsDos,
        _ when FilePreview.IsLevel2(fileSystem) => TextFamily.Ldos,
        _ when fileSystem.StartsWith("TRSDOS 6", StringComparison.Ordinal) || fileSystem.StartsWith("LS-DOS", StringComparison.Ordinal) => TextFamily.Trsdos6,
        _ when FilePreview.IsCpm(fileSystem) => TextFamily.Cpm,
        _ => TextFamily.None
    };

    // The BASICs whose stored programs a system's files hold, that of a listing that names none first. TRSDOS 6's own has
    // tokens that Retrocore does not have, and loads a program that is text.
    private static BasicDialect[] Dialects(string fileSystem) => TextFamilyOf(fileSystem) switch
    {
        TextFamily.Dos => [BasicDialect.AppleSoft, BasicDialect.Integer],
        TextFamily.ProDos when fileSystem == "SOS" => [BasicDialect.BusinessBasic, BasicDialect.AppleSoft, BasicDialect.Integer],
        TextFamily.ProDos => [BasicDialect.AppleSoft, BasicDialect.Integer, BasicDialect.BusinessBasic],
        TextFamily.RsDos => [BasicDialect.ColorBasic],
        TextFamily.Ldos => [BasicDialect.Level2],
        TextFamily.Cpm => [BasicDialect.Mbasic],
        _ => []
    };

    // A program as the system's SAVE writes it, with the file's type and address.
    private static (byte[] Contents, string? Type, int? Address) Stored(TextFamily family, BasicProgram program)
    {
        byte[] image = program.ToImage();
        if (family == TextFamily.RsDos)
        {
            return image.Length <= 0xFFFF
                ? ([0xFF, (byte)(image.Length >> 8), (byte)image.Length, .. image], "BASIC", null)
                : throw new InvalidDataException("The program is larger than 65,535 bytes.");
        }

        return family is TextFamily.Ldos or TextFamily.Cpm
            ? ([0xFF, .. image], null, null)
            : program.Dialect.Name switch
            {
                "integer" => (image, "$FA", null),

                // The auxiliary type is a record's length, 512 bytes.
                "business" => (image, "$09", 0x0200),
                _ => (image, "$FC", 0x0801)
            };
    }

    // A file's text, with a control code as it is, or null when it is not text: a zero before its end is a record's.
    private static string? Plain(string fileSystem, MediaFile file, byte[] contents)
    {
        if (!FilePreview.IsPlainText(fileSystem, file, contents)) { return null; }

        // Pascal's pages end in zeros.
        ReadOnlySpan<byte> text = contents.AsSpan().TrimEnd((byte)0);
        return text.Contains((byte)0) && !FilePreview.IsPascalText(fileSystem, file)
            ? null
            : FilePreview.AsText(fileSystem, file, text, controls: true);
    }

    private static ConvertedFile AsText(string fileSystem, TextFamily family, string name, string text)
    {
        text = text.ReplaceLineEndings("\n");
        int lost = 0;
        int first = -1;
        char[] characters = text.ToCharArray();
        for (int index = 0; index < characters.Length; index++)
        {
            if (characters[index] < 0x80) { continue; }
            if (first < 0) { first = index; }

            // The halves of one character become one mark each.
            characters[index] = '?';
            lost++;
        }

        string? problem = null;
        if (first >= 0)
        {
            int line = text.AsSpan(0, first).Count('\n') + 1;
            string which = lost == 1 ? $"A character on line {line} is" : $"{lost:N0} characters, the first on line {line}, are";
            problem = $"{which} not in {fileSystem}'s text, and became '?'.";
        }

        text = new(characters);
        if (family == TextFamily.Pascal)
        {
            if (EndsWith(name, ".txt")) { name = name[..^".txt".Length]; }
            return new(EndsWith(name, ".TEXT") ? name : $"{name}.TEXT", PascalTextFile.Write(text), "TEXT", Problem: problem);
        }

        bool apple = family is TextFamily.Dos or TextFamily.ProDos;
        if (!apple && EndsWith(name, ".TEXT")) { name = $"{name[..^".TEXT".Length]}.TXT"; }
        byte[] stored = Encoding.ASCII.GetBytes(text.Replace("\n", family == TextFamily.Cpm ? "\r\n" : "\r", StringComparison.Ordinal));
        if (family == TextFamily.Dos)
        {
            foreach (ref byte value in stored.AsSpan()) { value |= 0x80; }
        }

        if (family == TextFamily.Cpm && stored.Length % CpmRecord != 0)
        {
            int length = stored.Length;
            Array.Resize(ref stored, (length + CpmRecord - 1) / CpmRecord * CpmRecord);
            stored.AsSpan(length).Fill(EndOfText);
        }

        string? type = apple ? "TXT" : family != TextFamily.RsDos ? null : EndsWith(name, ".BAS") ? "BASIC ASCII" : "TXT";
        return new(name, stored, type, Problem: problem);
    }

    // A local file's text, or null when it is not UTF-8, or has what only a system's own file does.
    private static string? Utf8(byte[] contents)
    {
        ReadOnlySpan<byte> bytes = contents;
        if (bytes.StartsWith(Encoding.UTF8.Preamble)) { bytes = bytes[Encoding.UTF8.Preamble.Length..]; }
        return bytes.ContainsAny((byte)0, EndOfText) || !System.Text.Unicode.Utf8.IsValid(bytes) ? null : Encoding.UTF8.GetString(bytes);
    }

    // Whether the text names its dialect, or every line of it starts with a number.
    private static bool IsNumbered(string text)
    {
        string[] lines = [.. text.ReplaceLineEndings("\n").Split('\n').Where(line => !string.IsNullOrWhiteSpace(line))];
        return (lines.Length != 0 && BasicText.Pragma(lines[0], out _) is not null)
            || Array.TrueForAll(lines, line => char.IsAsciiDigit(line.TrimStart()[0]));
    }

    // A listing without the line that names its dialect, which has no number, so that a BASIC which loads text takes it.
    private static string WithoutPragma(string text)
    {
        int end = text.IndexOf('\n', StringComparison.Ordinal);
        return end >= 0 && BasicText.Pragma(text[..end], out bool numbered) is not null && !numbered ? text[(end + 1)..] : text;
    }

    private static bool EndsWith(string name, string end) => name.EndsWith(end, StringComparison.OrdinalIgnoreCase);

    [GeneratedRegex("#[0-9A-F]{6}$")]
    private static partial Regex AppleType();
}
