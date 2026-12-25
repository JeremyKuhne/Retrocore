// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Basic;
using Retrocore.Media;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Ti99;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;
using Touki.Text;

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
public static class TextConversion
{
    private const byte EndOfText = 0x1A;
    private const int CpmRecord = 128;

    // The last address of a TI's memory for BASIC below what the disk controller takes for three open files.
    private const int Ti99MemoryTop = 0x37D7;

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

        // The copy of a file with a resource fork is a MacBinary file.
        bool forked = FilePreview.IsMacintosh(volume.FileSystem) || file.ResourceLength is > 0;
        byte[] contents = forked || FilePreview.IsTi99(volume.FileSystem) ? volume.Read(file.Path) : copy.Contents;
        (string name, string? type, _) = forked ? (HostFile.SafeName(file.Name), null, null) : HostFile.ParseName(copy.Name);
        if (FilePreview.IsCommodore(volume.FileSystem) || FilePreview.IsAdam(volume.FileSystem) || FilePreview.IsTi99(volume.FileSystem))
        {
            // Its type, such as .prg or .A, or what a TI's copy ends in.
            name = Path.GetFileNameWithoutExtension(name);
        }

        if (FilePreview.Program(volume.FileSystem, file, contents) is { } program)
        {
            return Copy(
                EndsWith(name, ".bas") ? name : $"{name}.bas",
                FilePreview.Listing(volume.FileSystem, program, pragma: true),
                Joined(LeavesOut(file), AfterEnd(volume.FileSystem, file, program, contents)));
        }

        if (Plain(volume.FileSystem, file, contents) is not { } text) { return copy; }
        if (EndsWith(name, ".TEXT")) { name = name[..^".TEXT".Length]; }
        using ValueStringBuilder shown = new(stackalloc char[256]);
        int odd = 0;
        foreach (char character in text)
        {
            if (character is < FilePreview.Odd or > (char)(FilePreview.Odd + 0xFF))
            {
                shown.Append(character);
                continue;
            }

            shown.Append($"\\x{character - FilePreview.Odd:X2}");
            odd++;
        }

        string? problem = odd == 0
            ? null
            : $"{(odd == 1 ? "A byte that is no character is" : $"{odd:N0} bytes that are no characters are")} written as \\x and the value in hex.";

        if (Inverse(volume.FileSystem, contents) is { } inverse)
        {
            problem = problem is null ? inverse : $"{inverse} {problem}";
        }

        problem = Joined(LeavesOut(file), problem);
        return Copy(EndsWith(name, ".txt") || EndsWith(name, ".bas") ? name : $"{name}.txt", shown.ToString(), problem);

        // An Apple II file's own name can be one that is refused here without its type.
        HostFile Copy(string name, string text, string? problem) =>
            new(type is null ? name : HostFile.SafeName(name), Encoding.UTF8.GetBytes(text), Problem: problem);
    }

    /// <summary>
    ///  Converts a local file to a system's form: a <c>.bas</c> file to a program of the system's BASIC, and any other
    ///  to text.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A listing that is not a program of a BASIC the system has is copied as text, with what is wrong with it. So is
    ///   one for CP/M that names no dialect and has lines without numbers, as other BASICs' source files there do. One
    ///   for a system whose BASIC Retrocore does not have is text, and is checked only when it names its dialect; one that
    ///   does not, and has lines without numbers, is copied with a warning, but for Pascal, which has no BASIC. On a
    ///   Commodore disk a program goes where the 64 has its programs, or the 128 when it names BASIC 7.0.
    ///  </para>
    /// </remarks>
    /// <param name="fileSystem">The volume's <see cref="IMediaVolume.FileSystem"/>.</param>
    /// <param name="name">The file's name.</param>
    /// <param name="contents">The file's contents.</param>
    /// <returns>
    ///  The converted file, or null when the file is to be copied as it is: it is not UTF-8 text, or has the zeros or
    ///  the end marks of a system's own files, or Retrocore does not convert the system's text.
    /// </returns>
    /// <exception cref="InvalidDataException">A line, or the program, is longer than the system keeps.</exception>
    public static ConvertedFile? FromLocal(string fileSystem, string name, byte[] contents)
    {
        ArgumentNullException.ThrowIfNull(fileSystem);
        ArgumentNullException.ThrowIfNull(name);
        ArgumentNullException.ThrowIfNull(contents);
        TextFamily to = FamilyOf(fileSystem);
        if (to == TextFamily.None || Utf8(contents) is not { } text) { return null; }
        if (to == TextFamily.Macintosh) { name = MacBinaryFile.NameOfLocal(name); }
        if (!EndsWith(name, ".bas")) { return AsText(fileSystem, to, name, text); }

        if (to == TextFamily.Acorn) { text = text.Replace(FilePreview.Pound, '`'); }

        // The dialect that the name has before its extension is the program's, not a part of its name.
        string stem = name[..^".bas".Length];
        BasicDialect? named = BasicDialect.FromName(BasicText.DialectOfPath(name));
        if (named is not null) { stem = stem[..stem.LastIndexOf('.')]; }
        name = to switch
        {
            TextFamily.Dos or TextFamily.ProDos or TextFamily.Commodore or TextFamily.Acorn or TextFamily.Adam or TextFamily.Ti99 => stem,
            TextFamily.Alto or TextFamily.Macintosh => $"{stem}.bas",
            TextFamily.Model100 => $"{stem}.BA",
            _ => $"{stem}.BAS"
        };

        BasicDialect[] dialects = Dialects(fileSystem);
        string[] lines = [.. Lines(text).Split('\n').Where(line => !string.IsNullOrWhiteSpace(line))];
        bool isNamed = named is not null || (lines.Length != 0 && BasicText.Pragma(lines[0], out _) is not null);
        bool isNumbered = Array.TrueForAll(lines, line => char.IsAsciiDigit(line.TrimStart()[0]));
        if (!isNamed && (dialects.Length == 0 || (to == TextFamily.Cpm && !isNumbered)))
        {
            // Other BASICs' source files under CP/M have no numbers, and Pascal has no BASIC.
            return AsText(fileSystem, to, name, text, isNumbered || to == TextFamily.Pascal
                ? null
                : "It has lines without numbers and names no dialect, so it was copied as text.");
        }

        BasicParseResult result = BasicProgram.Parse(text, named ?? (dialects.Length == 0 ? null : dialects[0]));
        if (to == TextFamily.Ti99 && !isNamed) { result = Ti99Listing(text, result); }
        if (result.Program is not { } program)
        {
            BasicDiagnostic error = result.Diagnostics.First(diagnostic => diagnostic.Severity == BasicSeverity.Error);
            return AsText(fileSystem, to, name, text, $"Line {error.Line + 1}: {error.Message} It was copied as text.");
        }

        // SmartBASIC keeps its programs as text.
        if (to == TextFamily.Adam && program.Dialect is SmartBasicDialect)
        {
            return AsText(fileSystem, to, name, Listing(program));
        }

        if (!Array.Exists(dialects, dialect => dialect.Name == program.Dialect.Name))
        {
            string problem = $"It is {program.Dialect.DisplayName}, which {fileSystem} does not have, so it was copied as text.";
            return AsText(fileSystem, to, name, Listing(program), problem);
        }

        if (program.Lines.Count == 0) { return AsText(fileSystem, to, name, text); }

        // One name is all of Commodore's BASIC 2 and 4, whose programs differ by where each machine has them.
        int? start = to == TextFamily.Commodore && program.Dialect.Name == BasicDialect.C64Basic.Name
            ? BasicDialect.C64Basic.DefaultLoadAddress
            : null;

        (byte[] stored, string? type, int? address) = Stored(to, program, start);
        const int Shown = 3;
        string? warning = null;
        if (result.Diagnostics.Count != 0)
        {
            warning = string.Join(" ", result.Diagnostics.Take(Shown).Select(each => $"Line {each.Line + 1}: {each.Message}"));
            int more = result.Diagnostics.Count - Shown;
            if (more > 0) { warning += $" There are {more:N0} more such lines."; }
        }

        return new(name, stored, type, address, warning);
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
    ///  The converted file, whose bytes can be the same with another type; or null when a copy as stored serves: the file
    ///  is neither, or both systems are of one <see cref="TextFamily"/>, or Retrocore does not convert the other's text.
    /// </returns>
    /// <exception cref="InvalidDataException">A line is longer than the other system keeps.</exception>
    public static ConvertedFile? Between(string from, MediaFile file, byte[] contents, string to, string name)
    {
        ArgumentNullException.ThrowIfNull(from);
        ArgumentNullException.ThrowIfNull(file);
        ArgumentNullException.ThrowIfNull(contents);
        ArgumentNullException.ThrowIfNull(to);
        ArgumentNullException.ThrowIfNull(name);
        TextFamily family = FamilyOf(to);
        if (family == TextFamily.None || family == FamilyOf(from) || file.Problem is not null) { return null; }

        // A TRS-80's names have a slash before their extensions, and most of a TI's have too.
        if (FamilyOf(from) is TextFamily.Ldos or TextFamily.Trsdos6 or TextFamily.Ti99 && family is not (TextFamily.Ldos or TextFamily.Trsdos6))
        {
            name = name.Replace('/', '.');
        }

        if (FilePreview.Program(from, file, contents) is { } program)
        {
            return Array.Exists(Dialects(to), dialect => dialect.Name == program.Dialect.Name)
                ? null
                : AsText(
                    to,
                    family,
                    name,
                    FilePreview.IsAcorn(from) ? Listing(program).Replace('`', FilePreview.Pound) : Listing(program),
                    Joined(LeavesOut(file), AfterEnd(from, file, program, contents)));
        }

        // ProDOS keeps Pascal's text files as Pascal does. A Lisa's say what they are only by their names.
        if (FilePreview.IsPascalText(from, file) && family is TextFamily.ProDos or TextFamily.Pascal)
        {
            if (to == "Lisa" && EndsWith(name, ".txt")) { name = name[..^".txt".Length]; }
            return from == "Lisa" && family == TextFamily.ProDos
                ? new(name, contents, "$03")
                : to == "Lisa" && (!EndsWith(name, ".TEXT") || LeavesOut(file) is not null)
                    ? new(EndsWith(name, ".TEXT") ? name : $"{name}.TEXT", contents, Problem: LeavesOut(file))
                    : null;
        }

        return Plain(from, file, contents) is { } text ? AsText(to, family, name, text, Inverse(from, contents) ?? LeavesOut(file)) : null;
    }

    // A listing that names no dialect for the TI: in Extended BASIC when TI BASIC does not take it or has no room for it,
    // or it has what only Extended BASIC has, or its mistake there is on a later line.
    private static BasicParseResult Ti99Listing(string text, BasicParseResult inTiBasic)
    {
        BasicParseResult extended = BasicProgram.Parse(text, BasicDialect.TiExtendedBasic);
        bool isExtended = extended.Program is { } program
            ? inTiBasic.Program is not { } own || Ti99Programs.IsExtended(program) || !Fits(own)
            : inTiBasic.Program is null && FirstError(extended) > FirstError(inTiBasic);

        return isExtended ? extended : inTiBasic;

        static bool Fits(BasicProgram program)
        {
            try
            {
                return Ti99Programs.Write(Ti99FileType.Program.ToString(), program, Ti99MemoryTop).Length != 0;
            }
            catch (InvalidDataException)
            {
                return false;
            }
        }

        static int FirstError(BasicParseResult result) =>
            result.Diagnostics.First(diagnostic => diagnostic.Severity == BasicSeverity.Error).Line;
    }

    private static string? Joined(string? first, string? second) =>
        first is null ? second : second is null ? first : $"{first} {second}";

    // What a file with two forks has besides its text or program, or null.
    private static string? LeavesOut(MediaFile file) => file.ResourceLength is > 0 ? "Its resource fork is left out." : null;

    // What an Atari's text loses anywhere else, or null.
    private static string? Inverse(string fileSystem, ReadOnlySpan<byte> contents)
    {
        if (!FilePreview.IsAtari(fileSystem) || AtasciiText.IsAscii(contents)) { return null; }
        int count = 0;
        foreach (byte value in contents)
        {
            count += AtasciiText.ShownInverse(value) is null ? 0 : 1;
        }

        return count == 0
            ? null
            : $"{(count == 1 ? "A character in inverse video is" : $"{count:N0} characters in inverse video are")} written as plain text.";
    }

    /// <summary>
    ///  Says what follows a program in its file, as machine code can, and that its listing lacks. Zeros at the file's end
    ///  do not count, nor a stray byte or two, nor the rest of a CP/M record.
    /// </summary>
    /// <param name="fileSystem">The <see cref="IMediaVolume.FileSystem"/> of the volume the file is on.</param>
    /// <param name="file">The file, as the volume lists it.</param>
    /// <param name="program">The program.</param>
    /// <param name="contents">The file's contents.</param>
    /// <returns>What is said, or null for nothing.</returns>
    internal static string? AfterEnd(string fileSystem, MediaFile file, BasicProgram program, byte[] contents)
    {
        const int Stray = 2;

        // A TI's program ends where its header says, unless it is records.
        if (FilePreview.IsTi99(fileSystem))
        {
            if (Ti99Programs.Image(file.Type, contents) is not { } image) { return null; }
            contents = image;
        }

        // After an Atari's lines is the command that saved them, which is no part of the program.
        int end = program.Dialect switch
        {
            AtariBasicDialect => AtariBasicDialect.SavedLength(contents),
            TiBasicDialect => TiBasicDialect.SavedLength(contents),
            _ => Stored(TextFamily.ProDos, program).Contents.Length + FilePreview.ProgramStart(fileSystem)
        };

        if (FilePreview.IsCpm(fileSystem)) { end = (end + CpmRecord - 1) / CpmRecord * CpmRecord; }
        if (end >= contents.Length) { return null; }
        int length = contents.AsSpan(end).TrimEnd([(byte)0, EndOfText]).Length;
        return length <= Stray ? null : $"The {length:N0} bytes after the program's end are not in its listing.";
    }

    /// <summary>
    ///  Gets the family of a file system.
    /// </summary>
    /// <param name="fileSystem">The volume's <see cref="IMediaVolume.FileSystem"/>.</param>
    /// <returns>The family.</returns>
    internal static TextFamily FamilyOf(string fileSystem) => fileSystem switch
    {
        "DOS 3.2" or "DOS 3.3" => TextFamily.Dos,
        "ProDOS" or "SOS" => TextFamily.ProDos,
        "Apple Pascal" or "UCSD p-System" or "Lisa" => TextFamily.Pascal,
        "Alto" or "OS-9" => TextFamily.Alto,
        "FAT12" or "FAT16" => TextFamily.Gemdos,
        "MSX-DOS" => TextFamily.MsxDos,
        "MFS" or "HFS" => TextFamily.Macintosh,
        _ when FilePreview.IsModel100(fileSystem) => TextFamily.Model100,
        _ when FilePreview.IsRsDos(fileSystem) => TextFamily.RsDos,
        _ when FilePreview.IsDragonDos(fileSystem) => TextFamily.DragonDos,
        _ when FilePreview.IsCommodore(fileSystem) => TextFamily.Commodore,
        _ when FilePreview.IsAcorn(fileSystem) => TextFamily.Acorn,
        _ when FilePreview.IsAtari(fileSystem) => TextFamily.Atari,
        _ when FilePreview.IsLevel2(fileSystem) => TextFamily.Ldos,
        "TRS-80 Level I tape" => TextFamily.Level1,
        _ when FilePreview.IsAdam(fileSystem) => TextFamily.Adam,
        _ when FilePreview.IsTi99(fileSystem) => TextFamily.Ti99,
        _ when fileSystem.StartsWith("TRSDOS 6", StringComparison.Ordinal) || fileSystem.StartsWith("LS-DOS", StringComparison.Ordinal) => TextFamily.Trsdos6,
        _ when fileSystem.EndsWith("(Model II)", StringComparison.Ordinal) => TextFamily.Trsdos6,
        _ when FilePreview.IsCpm(fileSystem) => TextFamily.Cpm,
        _ => TextFamily.None
    };

    // The BASICs whose stored programs a system's files hold, that of a listing that names none first. TRSDOS 6's own has
    // tokens that Retrocore does not have, and loads a program that is text.
    private static BasicDialect[] Dialects(string fileSystem) => FamilyOf(fileSystem) switch
    {
        TextFamily.Dos => [BasicDialect.AppleSoft, BasicDialect.Integer],
        TextFamily.ProDos when fileSystem == "SOS" => [BasicDialect.BusinessBasic, BasicDialect.AppleSoft, BasicDialect.Integer],
        TextFamily.ProDos => [BasicDialect.AppleSoft, BasicDialect.Integer, BasicDialect.BusinessBasic],
        TextFamily.RsDos => [BasicDialect.ColorBasic],
        TextFamily.DragonDos => [BasicDialect.DragonBasic],
        TextFamily.Ldos => [BasicDialect.Level2],
        TextFamily.Level1 => [BasicDialect.Level1],
        TextFamily.Cpm => [BasicDialect.Mbasic],
        TextFamily.MsxDos => [BasicDialect.Msx],
        TextFamily.Model100 => [BasicDialect.Model100],
        TextFamily.Acorn => [BasicDialect.BbcBasic],
        TextFamily.Atari => [BasicDialect.AtariBasic],
        TextFamily.Ti99 => [BasicDialect.TiBasic, BasicDialect.TiExtendedBasic],
        TextFamily.Commodore =>
        [
            BasicDialect.C64Basic,
            BasicDialect.Vic20Basic,
            BasicDialect.PetBasic4,
            BasicDialect.PetBasic,
            BasicDialect.PetBasic1,
            BasicDialect.Basic7
        ],
        _ => []
    };

    /// <summary>
    ///  Gives a program as a system's <c>SAVE</c> writes it, with the file's type and address.
    /// </summary>
    /// <param name="family">The system's family.</param>
    /// <param name="program">The program.</param>
    /// <param name="address">Where its links are for, or null for where the BASIC has a program.</param>
    /// <returns>The file.</returns>
    /// <exception cref="InvalidDataException">A line, or the program, is longer than the system keeps.</exception>
    internal static (byte[] Contents, string? Type, int? Address) Stored(TextFamily family, BasicProgram program, int? address = null)
    {
        if (family == TextFamily.Ti99) { return Ti99Stored(program); }
        if (family == TextFamily.DragonDos) { address ??= DragonDosProgram.BasicStart; }
        byte[] image;
        try
        {
            image = program.ToImage(address);
        }
        catch (InvalidOperationException exception)
        {
            // Such as a line longer than Business BASIC's 255 bytes.
            throw new InvalidDataException(exception.Message, exception);
        }

        if (family == TextFamily.RsDos)
        {
            return image.Length <= 0xFFFF
                ? ([0xFF, (byte)(image.Length >> 8), (byte)image.Length, .. image], "BASIC", null)
                : throw new InvalidDataException("The program is larger than 65,535 bytes.");
        }

        if (family == TextFamily.DragonDos)
        {
            return image.Length <= 0xFFFF
                ? (DragonDosProgram.BasicFile(image, address ?? DragonDosProgram.BasicStart), null, null)
                : throw new InvalidDataException("The program is larger than 65,535 bytes.");
        }

        // The address that its links are for goes first.
        if (family == TextFamily.Commodore)
        {
            int start = address ?? program.Dialect.DefaultLoadAddress;
            return ([(byte)start, (byte)(start >> 8), .. image], "PRG", null);
        }

        // Where the disk interface leaves a program, whatever its file says, as BASIC loads it there.
        if (family == TextFamily.Acorn) { return (image, null, 0xFF1900); }

        // Its tables are what SAVE writes.
        if (family == TextFamily.Atari) { return (image, null, null); }

        // Its files leave out the zero link that ends the lines in memory.
        if (family == TextFamily.Model100) { return (image[..^2], null, null); }
        return family is TextFamily.Ldos or TextFamily.Cpm or TextFamily.MsxDos
            ? ([0xFF, .. image], null, null)
            : program.Dialect.Name switch
            {
                "integer" => (image, "$FA", null),
                "level1" => (image, null, 0x4200),

                // The auxiliary type is a record's length, 512 bytes.
                "business" => (image, "$09", 0x0200),
                _ => (image, "$FC", address ?? 0x0801)
            };
    }

    // A file's text, with a control code as it is, or null when it is not text: a zero before its end is a record's.
    private static string? Plain(string fileSystem, MediaFile file, byte[] contents)
    {
        if (!FilePreview.IsPlainText(fileSystem, file, contents)) { return null; }

        // A TI's records are lines, and the control codes among them are kept.
        if (FilePreview.IsTi99(fileSystem))
        {
            return FilePreview.AsText(fileSystem, file, contents, controls: true);
        }

        // Pascal's pages end in zeros.
        // After a CP/M file's end is what its last records held before.
        ReadOnlySpan<byte> text = contents;
        int end = FilePreview.HasEndMark(fileSystem) ? text.IndexOf(EndOfText) : -1;
        text = (end < 0 ? text : text[..end]).TrimEnd((byte)0);
        return text.Contains((byte)0) && !FilePreview.IsPascalText(fileSystem, file)
            ? null
            : FilePreview.AsText(fileSystem, file, text, controls: true);
    }

    private static ConvertedFile AsText(string fileSystem, TextFamily family, string name, string text, string? problem = null)
    {
        if (fileSystem == "TRS-80 tape" || family == TextFamily.Level1)
        {
            string why = problem?.Replace(" It was copied as text.", "", StringComparison.Ordinal)
                .Replace(", so it was copied as text.", ".", StringComparison.Ordinal) ?? "";

            throw new InvalidDataException($"A {fileSystem} has no text files, only programs. {why}".TrimEnd());
        }

        // The mark that ends a text there is not one of its characters.
        bool hasEnd = family is TextFamily.Cpm or TextFamily.MsxDos or TextFamily.Model100;
        text = Lines(text);
        if (family == TextFamily.Acorn) { text = text.Replace(FilePreview.Pound, '`'); }
        bool commodore = family == TextFamily.Commodore;
        bool atari = family == TextFamily.Atari;
        bool cased = commodore && text.AsSpan().ContainsAnyInRange('a', 'z');
        int lost = 0;
        int first = -1;
        char[] characters = text.ToCharArray();
        for (int index = 0; index < characters.Length; index++)
        {
            bool kept = family == TextFamily.Macintosh ? MacText.Code(characters[index]) is not null : commodore
                ? characters[index] == '\n' || PetsciiText.Stored(characters[index], cased) is not null
                : atari ? characters[index] == '\n' || AtasciiText.Stored(characters[index]) is not null : characters[index] < 0x80 && !(hasEnd && characters[index] == EndOfText);

            if (kept) { continue; }
            if (first < 0) { first = index; }

            // The halves of one character become one mark each.
            characters[index] = '?';
            lost++;
        }

        if (first >= 0)
        {
            int line = text.AsSpan(0, first).Count('\n') + 1;
            string which = lost == 1 ? $"A character on line {line} is" : $"{lost:N0} characters, the first on line {line}, are";
            string marked = $"{which} not in {fileSystem}'s text, and became '?'.";
            problem = problem is null ? marked : $"{problem} {marked}";
        }

        text = new(characters);
        if (family == TextFamily.Pascal)
        {
            if (EndsWith(name, ".txt")) { name = name[..^".txt".Length]; }
            try
            {
                return new(EndsWith(name, ".TEXT") ? name : $"{name}.TEXT", PascalTextFile.Write(text, trim: false), "TEXT", Problem: problem);
            }
            catch (ArgumentException exception)
            {
                throw new InvalidDataException("It has a line longer than the 1,022 characters that Pascal's text takes.", exception);
            }
        }

        // A name there has 10 characters, and its type is beside it.
        if (family == TextFamily.Adam)
        {
            return new(EndsWith(name, ".txt") ? name[..^".txt".Length] : name, Encoding.ASCII.GetBytes(text.Replace('\n', '\r')), "A", Problem: problem);
        }

        if (family == TextFamily.Ti99)
        {
            if (EndsWith(name, ".txt")) { name = name[..^".txt".Length]; }
            (byte[] records, string kind) = Ti99Lines(text);
            return new(name, records, kind, Problem: problem);
        }

        if (family == TextFamily.Macintosh)
        {
            return new(
                EndsWith(name, ".txt") ? name[..^".txt".Length] : name,
                MacText.Write(text.Replace('\n', '\r')) ?? [],
                FilePreview.MacintoshText,
                Problem: problem);
        }

        bool apple = family is TextFamily.Dos or TextFamily.ProDos;
        if (!apple && family != TextFamily.Alto && EndsWith(name, ".TEXT")) { name = $"{name[..^".TEXT".Length]}.TXT"; }
        if (family == TextFamily.Model100) { name = Path.ChangeExtension(name, ".DO"); }
        string lineEnd = family is TextFamily.Cpm or TextFamily.MsxDos or TextFamily.Model100 or TextFamily.Gemdos ? "\r\n" : "\r";
        text = text.Replace("\n", lineEnd, StringComparison.Ordinal);
        if (commodore)
        {
            byte[] petscii = [.. text.Select(character => PetsciiText.Stored(character, cased) ?? (byte)character)];
            return new(name, petscii, "SEQ", Problem: problem);
        }

        if (atari)
        {
            byte[] atascii = [.. text.Select(character => character == '\r' ? AtasciiText.LineEnd : AtasciiText.Stored(character) ?? (byte)character)];
            return new(name, atascii, Problem: problem);
        }

        byte[] stored = Encoding.ASCII.GetBytes(text);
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

        if (family == TextFamily.MsxDos) { stored = [.. stored, EndOfText]; }

        string? type = apple ? "TXT" : family != TextFamily.RsDos ? null : EndsWith(name, ".BAS") ? "BASIC ASCII" : "TXT";
        return new(name, stored, type, Problem: problem);
    }

    // The header has where the program ended in the console that saved it, from which OLD moves it. One for Extended BASIC
    // that is too long for a console with a disk system is for the memory expansion.
    private static (byte[] Contents, string? Type, int? Address) Ti99Stored(BasicProgram program)
    {
        string type = Ti99FileType.Program.ToString();
        try
        {
            return (Ti99Programs.Write(type, program, Ti99MemoryTop), type, null);
        }
        catch (InvalidDataException) when (program.Dialect is TiExtendedBasicDialect)
        {
            return (Ti99Programs.Write(Ti99Programs.LongType, program, Ti99Programs.ExpansionTop), Ti99Programs.LongType, null);
        }
    }

    // Lines as records of up to 80 characters, which TI's own editors read, or of up to the most there are when one is longer.
    private static (byte[] Contents, string Type) Ti99Lines(string text)
    {
        const int EditorsLength = 80;
        string[] lines = text.Split('\n');
        if (lines[^1].Length == 0) { lines = lines[..^1]; }
        int longest = lines.Select(line => line.Length).DefaultIfEmpty().Max();
        if (longest > Ti99FileType.LongestVariable)
        {
            throw new InvalidDataException($"It has a line longer than the {Ti99FileType.LongestVariable} characters that a TI-99/4A's record takes.");
        }

        Ti99FileType type = Ti99FileType.Text(longest > EditorsLength ? Ti99FileType.LongestVariable : EditorsLength);
        return (Ti99Records.Write(type, lines.Select(Encoding.ASCII.GetBytes)), type.ToString());
    }

    // A local file's text, or null when it is not UTF-8, or has what only a system's own file does.
    private static string? Utf8(byte[] contents)
    {
        ReadOnlySpan<byte> bytes = contents;
        if (bytes.StartsWith(Encoding.UTF8.Preamble)) { bytes = bytes[Encoding.UTF8.Preamble.Length..]; }
        return bytes.ContainsAny((byte)0, EndOfText) || !System.Text.Unicode.Utf8.IsValid(bytes) ? null : Encoding.UTF8.GetString(bytes);
    }

    /// <summary>
    ///  Gives text with a line feed after each line. A form feed is within one, as systems keep it.
    /// </summary>
    /// <param name="text">The text, its lines ending in any way.</param>
    /// <returns>The text.</returns>
    internal static string Lines(string text) =>
        text.Replace("\r\n", "\n", StringComparison.Ordinal).Replace('\r', '\n');

    // A program's lines with the bytes themselves that the text form has escapes for. Those that no text file has within
    // a line stand for themselves as in FilePreview.
    private static string Listing(BasicProgram program)
    {
        using ValueStringBuilder listing = new(stackalloc char[256]);
        foreach (string line in program.ToText().Split('\n', StringSplitOptions.RemoveEmptyEntries))
        {
            foreach (int unit in BasicText.Parse(line, zero: true))
            {
                byte value = (byte)unit;
                bool kept = value is < 0x80 and not (0 or (byte)'\n' or (byte)'\r' or EndOfText);
                listing.Append(kept ? (char)value : (char)(FilePreview.Odd + value));
            }

            listing.Append('\n');
        }

        return listing.ToString();
    }

    private static bool EndsWith(string name, string end) => name.EndsWith(end, StringComparison.OrdinalIgnoreCase);
}
