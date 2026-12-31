// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Basic;
using Retrocore.Media;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Ti99;
using Touki.Text;

using Retrocore.Media.Trs80;
namespace Retrocore.Hosting;

/// <summary>
///  A file of a disk image as something to read: a BASIC program's listing, text, or its bytes in hex.
/// </summary>
/// <remarks>
///  <para>
///   The file's type decides where its file system gives one: a program lists in its BASIC's words, and a file the
///   system calls text is text. A file that does not say, as on a CP/M, TRS-80 or Acorn disk, is a program when it has
///   its BASIC's form, text when nearly all of it is characters and line ends, and bytes otherwise. The programs of the
///   Model 4's BASIC, on TRSDOS 6 and LS-DOS disks, show as bytes.
///  </para>
///  <para>
///   Text has the machine's line ends made line feeds, and shows a byte that is no character as <c>\x</c> and its code
///   in hex. It ends at a CP/M or MSX-DOS file's first end mark, <c>$1A</c>. An Apple's text may have its top bits set,
///   which are left out. A Commodore's has the case the lower case character set shows once it has a letter from that set's capitals,
///   and is in capitals otherwise.
///  </para>
/// </remarks>
/// <param name="Kind">What the file shows as.</param>
/// <param name="Text">The listing, text or hex, its lines ending in line feeds.</param>
/// <param name="Dialect">The BASIC a listing is in, or the processor whose instructions are shown, or null.</param>
public sealed record FilePreview(FilePreviewKind Kind, string Text, string? Dialect = null)
{
    /// <summary>
    ///  Gets the name of the BASIC a listing is in, as <see cref="BasicDialect.FromName"/> takes it, or null.
    /// </summary>
    public string? DialectName { get; init; }

    /// <summary>
    ///  Gets whether each line of <see cref="Text"/> is code or data, as far as can be told, or null when it shows no
    ///  instructions.
    /// </summary>
    public IReadOnlyList<CodeKind>? CodeKinds { get; init; }

    /// <summary>
    ///  The pound sign, which an Acorn has where ASCII has the grave accent.
    /// </summary>
    internal const char Pound = '\u00A3';

    /// <summary>
    ///  Where the characters start that stand for bytes with no character, in Unicode's private use area.
    /// </summary>
    internal const char Odd = '\uE000';

    private const byte EndOfText = 0x1A;

    /// <summary>
    ///  Shows a file.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <param name="contents">Its contents, as its volume reads them.</param>
    /// <returns>The preview.</returns>
    public static FilePreview Of(string fileSystem, MediaFile file, ReadOnlySpan<byte> contents)
    {
        ArgumentNullException.ThrowIfNull(fileSystem);
        ArgumentNullException.ThrowIfNull(file);
        if (Program(fileSystem, file, contents) is { } program)
        {
            return new(FilePreviewKind.Listing, Listing(fileSystem, program), program.Dialect.DisplayName)
            {
                DialectName = program.Dialect.Name
            };
        }

        return IsPlainText(fileSystem, file, contents)
            ? new(FilePreviewKind.Text, AsText(fileSystem, file, contents))
            : Bytes(fileSystem, file, contents);
    }

    /// <summary>
    ///  Shows a file as text, whatever its type.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <param name="contents">Its contents.</param>
    /// <returns>The text.</returns>
    public static string AsText(string fileSystem, MediaFile file, ReadOnlySpan<byte> contents) =>
        AsText(fileSystem, file, contents, controls: false);

    /// <inheritdoc cref="AsText(string, MediaFile, ReadOnlySpan{byte})"/>
    /// <param name="controls">
    ///  Whether a control code stays as it is, and a byte that is no character of Unicode's is <see cref="Odd"/> and its
    ///  value, as a Commodore's control codes are too.
    /// </param>
    internal static string AsText(string fileSystem, MediaFile file, ReadOnlySpan<byte> contents, bool controls)
    {
        ArgumentNullException.ThrowIfNull(fileSystem);
        ArgumentNullException.ThrowIfNull(file);

        // Pascal's pages, made one run of lines.
        if (IsPascalText(fileSystem, file))
        {
            contents = System.Text.Encoding.Latin1.GetBytes(PascalTextFile.Read(contents));
        }

        if (Ti99Lines(fileSystem, file, contents) is { } lines) { contents = lines; }
        bool commodore = IsCommodore(fileSystem);
        bool apple = IsApple(fileSystem);
        bool atascii = IsAtari(fileSystem) && !AtasciiText.IsAscii(contents);
        bool cased = commodore && PetsciiText.IsCased(contents);
        bool macintosh = IsMacintosh(fileSystem);
        int end = HasEndMark(fileSystem) ? contents.IndexOf(EndOfText) : -1;
        if (end >= 0) { contents = contents[..end]; }
        using ValueStringBuilder text = new(stackalloc char[256]);
        for (int index = 0; index < contents.Length; index++)
        {
            byte value = contents[index];
            if (apple) { value &= 0x7F; }
            if (atascii && value == AtasciiText.LineEnd)
            {
                text.Append('\n');
                continue;
            }

            if (!atascii && value is (byte)'\r' or (byte)'\n')
            {
                // A line ends in a carriage return, a line feed, or both in either order.
                byte other = value == '\r' ? (byte)'\n' : (byte)'\r';
                int next = index + 1 < contents.Length ? contents[index + 1] & (apple ? 0x7F : 0xFF) : -1;
                if (next == other) { index++; }
                text.Append('\n');
                continue;
            }

            char? character = value is >= 0x20 and < 0x7F or (byte)'\t' ? (char)value : null;
            if (commodore) { character = PetsciiText.Shown(value, cased); }
            if (atascii)
            {
                character = AtasciiText.Shown(value) ?? AtasciiText.ShownInverse(value);
            }

            if (macintosh && value >= 0x80) { character = MacText.Read([value])[0]; }
            if (value == '`' && IsAcorn(fileSystem)) { character = Pound; }
            if (controls)
            {
                character ??= value < 0x80 && !commodore && !atascii ? (char)value : (char)(Odd + value);
            }

            if (character is { } shown)
            {
                text.Append(shown);
            }
            else
            {
                text.Append($"\\x{value:X2}");
            }
        }

        return text.ToString();
    }

    /// <summary>
    ///  Shows a file's bytes, 16 to a line, with their addresses or, for a file without one, their offsets.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <param name="contents">Its contents.</param>
    /// <returns>The preview.</returns>
    public static FilePreview Bytes(string fileSystem, MediaFile file, ReadOnlySpan<byte> contents)
    {
        ArgumentNullException.ThrowIfNull(fileSystem);
        ArgumentNullException.ThrowIfNull(file);

        long first = FirstAddress(fileSystem, file);
        int digits = first < 0 || first + contents.Length <= 0x10000 ? 4 : 8;
        using ValueStringBuilder text = new(stackalloc char[256]);
        for (int offset = 0; offset < contents.Length; offset += 16)
        {
            ReadOnlySpan<byte> line = contents[offset..Math.Min(offset + 16, contents.Length)];
            long address = (first + offset) & (digits == 4 ? 0xFFFF : 0xFFFFFFFF);
            text.Append(address.ToString($"X{digits}", System.Globalization.CultureInfo.InvariantCulture));
            text.Append(' ');
            for (int index = 0; index < 16; index++)
            {
                text.Append(index < line.Length ? $" {line[index]:X2}" : "   ");
            }

            text.Append("  ");
            foreach (byte value in line)
            {
                int character = value & 0x7F;
                text.Append(character is >= 0x20 and < 0x7F ? (char)character : '.');
            }

            text.Append('\n');
        }

        return new(FilePreviewKind.Bytes, text.ToString());
    }

    /// <summary>
    ///  Gives a file the address that its contents have for it, where they can have changed since its volume read them: a
    ///  Commodore program's, and those in an Adam's and a TI's header.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file, as its volume lists it.</param>
    /// <param name="contents">Its contents, as they are being edited.</param>
    /// <returns>The file, with its address now.</returns>
    internal static MediaFile AsEdited(string fileSystem, MediaFile file, ReadOnlySpan<byte> contents)
    {
        if (file.Address is null || IsTape(fileSystem)) { return file; }
        if (IsAdam(fileSystem))
        {
            return contents.Length < AdamHeader
                ? file
                : file with { Address = BinaryPrimitives.ReadUInt16LittleEndian(contents[(AdamHeader - 2)..]) };
        }

        if (IsTi99(fileSystem))
        {
            return contents.Length < Ti99Header
                ? file
                : file with { Address = BinaryPrimitives.ReadUInt16BigEndian(contents[(Ti99Header - 2)..]) };
        }

        if (IsDragonDos(fileSystem))
        {
            return contents.Length < DragonDosProgram.HeaderLength
                ? file
                : file with
                {
                    Address = BinaryPrimitives.ReadUInt16BigEndian(contents[2..]),
                    ExecutionAddress = BinaryPrimitives.ReadUInt16BigEndian(contents[6..])
                };
        }

        return IsPrg(file) && contents.Length >= 2
            ? file with { Address = BinaryPrimitives.ReadUInt16LittleEndian(contents) }
            : file;
    }

    /// <summary>
    ///  Gets the address that a file's first byte loads at.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <returns>The address, or 0 for a file without one, whose bytes are shown with their offsets.</returns>
    internal static long FirstAddress(string fileSystem, MediaFile file)
    {
        // The auxiliary type is an address for a ProDOS or SOS binary file, AppleSoft program or system program.
        bool loads = fileSystem switch
        {
            "ProDOS" or "SOS" => file.TypeCode is 0x06 or 0xFC or 0xFF,

            // A program there has its addresses in its contents too, as on a disk.
            _ when IsTape(fileSystem) => false,
            _ => file.Address is not null
        };

        // A Commodore program's contents start with its address, so its bytes load two places before their offsets, and an
        // Adam's, a TI's and DragonDOS's with a header.
        int before = fileSystem switch
        {
            _ when IsAdam(fileSystem) => AdamHeader,
            _ when IsTi99(fileSystem) => Ti99Header,
            _ when IsDragonDos(fileSystem) => DragonDosProgram.HeaderLength,
            _ => IsPrg(file) ? 2 : 0
        };

        return loads ? (file.Address ?? 0) - before : 0;
    }

    /// <summary>
    ///  Tells whether a file that is no program is text, by its type or else its contents.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <param name="contents">Its contents.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsPlainText(string fileSystem, MediaFile file, ReadOnlySpan<byte> contents) =>
        IsText(fileSystem, file) ?? LooksLikeText(
            fileSystem,
            Ti99Lines(fileSystem, file, contents) is { } lines ? WithoutTabs(lines) : contents);

    // TI-Writer's files on real disks end in a record with the margins and tabs, whose bytes all have their top bits set.
    private static ReadOnlySpan<byte> WithoutTabs(ReadOnlySpan<byte> lines)
    {
        int last = lines.TrimEnd((byte)'\n').LastIndexOf((byte)'\n') + 1;
        return last > 0 && lines[last..].TrimEnd((byte)'\n').IndexOfAnyInRange((byte)0, (byte)0x7F) < 0 ? lines[..last] : lines;
    }

    /// <summary>
    ///  How many bytes a TI-99/4A's program in machine code has before its own, its address among them.
    /// </summary>
    internal const int Ti99Header = 6;

    /// <summary>
    ///  Tells whether a file system is the TI-99/4A's.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsTi99(string fileSystem) => fileSystem is "TI-99/4A disk" or "TI-99/4A hard disk" or "TI-99/4A tape";

    /// <summary>
    ///  Tells whether a file system is a Macintosh's.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsMacintosh(string fileSystem) => fileSystem is "MFS" or "HFS";

    /// <summary>
    ///  The type and the creator of a text file on a Macintosh's volume, those of TeachText, which came with the system.
    /// </summary>
    internal const string MacintoshText = "TEXT ttxt";

    /// <summary>
    ///  Gets the records of a TI-99/4A's file for text as lines with line feeds after them. The spaces that fill a record
    ///  of fixed length are left out.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <param name="contents">Its contents.</param>
    /// <returns>The lines, or null for any other file, and one whose contents are not such records.</returns>
    internal static byte[]? Ti99Lines(string fileSystem, MediaFile file, ReadOnlySpan<byte> contents)
    {
        if (!IsTi99(fileSystem) || !file.Type.StartsWith("DIS/", StringComparison.Ordinal))
        {
            return null;
        }

        bool isFixed = file.Type.StartsWith("DIS/FIX", StringComparison.Ordinal);
        if (!Ti99FileType.TryParse(file.Type, out Ti99FileType type) || Ti99Records.Read(type, contents.ToArray()) is not { } records)
        {
            return null;
        }

        List<byte> lines = [];
        foreach (ReadOnlyMemory<byte> record in records)
        {
            lines.AddRange(isFixed ? record.Span.TrimEnd((byte)' ') : record.Span);
            lines.Add((byte)'\n');
        }

        return [.. lines];
    }

    /// <summary>
    ///  How many bytes SmartBASIC's <c>BSAVE</c> puts before a file's own, its address among them.
    /// </summary>
    internal const int AdamHeader = 5;

    /// <summary>
    ///  Tells whether a file system is the Adam's.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsAdam(string fileSystem) => fileSystem == "Adam EOS";

    /// <summary>
    ///  Tells whether a file system is one of Commodore's.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsCommodore(string fileSystem) => fileSystem.StartsWith("Commodore", StringComparison.Ordinal);

    /// <summary>
    ///  Lists a program, with a pound sign where an Acorn shows one.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="program">The program.</param>
    /// <param name="pragma">Whether the first line names the dialect.</param>
    /// <returns>The listing.</returns>
    internal static string Listing(string fileSystem, BasicProgram program, bool pragma = false)
    {
        string text = program.ToText(pragma);
        return IsAcorn(fileSystem) ? text.Replace('`', Pound) : text;
    }

    /// <summary>
    ///  Tells whether a file system is Acorn's DFS or ADFS, or its tape.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsAcorn(string fileSystem) => fileSystem is "Acorn DFS" or "Acorn ADFS" or "Acorn tape";

    /// <summary>
    ///  Tells whether a file system is one of the Atari 8-bit computers'.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsAtari(string fileSystem) =>
        fileSystem is "MyDOS" or "Atari tape" || fileSystem.StartsWith("Atari DOS", StringComparison.Ordinal);

    /// <summary>
    ///  Tells whether a file system is one of CP/M's.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsCpm(string fileSystem) => fileSystem.StartsWith("CP/M", StringComparison.Ordinal);

    /// <summary>
    ///  Tells whether a file system's text files end at a mark, <c>$1A</c>: CP/M's, and MSX-DOS's.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether they do.</returns>
    internal static bool HasEndMark(string fileSystem) => fileSystem == "MSX-DOS" || IsCpm(fileSystem);

    /// <summary>
    ///  Tells whether a file system is one of the Apple II's or III's, whose characters can have their top bits set.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsApple(string fileSystem) => fileSystem is "DOS 3.2" or "DOS 3.3" or "ProDOS" or "SOS";

    /// <summary>
    ///  Tells whether a file system keeps files as the Color Computer's Disk BASIC does, on a disk or a tape.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsRsDos(string fileSystem) => fileSystem is "RS-DOS" or "Color Computer tape";

    /// <summary>
    ///  Tells whether a file system is the Dragon's DragonDOS, whose programs have a header.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsDragonDos(string fileSystem) => fileSystem == "DragonDOS";

    /// <summary>
    ///  Tells whether a file system keeps the files of a Model 100, whose kinds are their names' extensions.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsModel100(string fileSystem) => fileSystem is "Portable Disk Drive" or "Model 100 tape";

    /// <summary>
    ///  Tells whether a volume is a tape of the TRS-80's Level I BASIC, whose files have an address beside their contents.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsLevel1Tape(string fileSystem) => fileSystem == "TRS-80 Level I tape";

    // Whether a volume is a tape whose programs are in the form that they have on a disk.
    private static bool IsTape(string fileSystem) => fileSystem is "TRS-80 tape" or "Color Computer tape" or "Model 100 tape";

    private static bool IsPrg(MediaFile file) => file.Type == "PRG";

    /// <summary>
    ///  Tells whether a file is text in the form that Apple Pascal's Editor, and the Lisa Workshop's, keep it.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsPascalText(string fileSystem, MediaFile file) =>

        // ProDOS and SOS share their types' codes, whose names differ, and either can have the other's files.
        (fileSystem, file.TypeCode) is ("ProDOS" or "SOS", 0x03)
            || (fileSystem, file.Type) is ("Apple Pascal" or "UCSD p-System", nameof(PascalFileKind.Text)) or ("Lisa", "TEXT");

    /// <summary>
    ///  Tells whether a file system is Apple Pascal's or another p-System's.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsPascal(string fileSystem) => fileSystem is "Apple Pascal" or "UCSD p-System";

    /// <summary>
    ///  Tells whether the file system says that a file is text.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <returns>Whether it does, or null when it says nothing.</returns>
    internal static bool? IsText(string fileSystem, MediaFile file) => fileSystem switch
    {
        "DOS 3.2" or "DOS 3.3" => file.Type == "T",
        "ProDOS" or "SOS" => file.TypeCode == 0x04 || IsPascalText(fileSystem, file),
        _ when IsPascal(fileSystem) => IsPascalText(fileSystem, file),
        "Lisa" when IsPascalText(fileSystem, file) => true,
        _ when IsRsDos(fileSystem) && file.Type.EndsWith("ASCII", StringComparison.Ordinal) => true,
        _ when IsCommodore(fileSystem) && IsPrg(file) => false,
        _ when IsDragonDos(fileSystem) && file.Type is "BASIC" or "machine" => false,
        "OS-9" when file.Type == "module" => false,
        _ when IsTi99(fileSystem) && !file.Type.StartsWith("DIS/", StringComparison.Ordinal) => false,
        _ when IsModel100(fileSystem) && file.Name.EndsWith(".DO", StringComparison.OrdinalIgnoreCase) => true,
        _ when IsMacintosh(fileSystem) && file.Type.StartsWith("TEXT", StringComparison.Ordinal) => true,
        _ => null
    };

    // Whether the bytes are characters and line ends, with no zero among them and no more than one in 50 anything else, as
    // a printer's codes are. A CP/M or MSX-DOS text file ends at its mark, which is within its last block: a file with one before
    // that is a program, or has more to show than its text.
    private static bool LooksLikeText(string fileSystem, ReadOnlySpan<byte> contents)
    {
        bool commodore = IsCommodore(fileSystem);
        int end = HasEndMark(fileSystem) ? contents.IndexOf(EndOfText) : -1;
        if (end >= 0)
        {
            if (end < contents.Length - 1024) { return false; }
            contents = contents[..end];
        }

        bool atascii = IsAtari(fileSystem) && !AtasciiText.IsAscii(contents);
        int others = 0;
        foreach (byte value in contents)
        {
            if (value == 0) { return false; }
            if (atascii)
            {
                bool shown = value == AtasciiText.LineEnd || (AtasciiText.Shown(value) ?? AtasciiText.ShownInverse(value)) is not null;
                if (!shown) { others++; }
                continue;
            }

            bool character = commodore ? PetsciiText.Shown(value, cased: true) is not null : value is >= 0x20 and < 0x7F;
            if (!character && value is not ((byte)'\r' or (byte)'\n' or (byte)'\t' or (byte)'\f')) { others++; }
        }

        return contents.Length != 0 && others <= contents.Length / 50;
    }

    /// <summary>
    ///  Gets how many bytes a file system's BASIC writes before a program in its file.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>The count.</returns>
    internal static int ProgramStart(string fileSystem) => fileSystem switch
    {
        // Disk BASIC's file starts with $FF and the program's length.
        _ when IsRsDos(fileSystem) => 3,
        _ when IsDragonDos(fileSystem) => DragonDosProgram.HeaderLength,

        // Microsoft's Disk BASICs start a file with $FF, and Commodore's with its address.
        _ when IsLevel2(fileSystem) || IsCpm(fileSystem) || fileSystem == "MSX-DOS" => 1,
        _ when IsCommodore(fileSystem) => 2,
        _ => 0
    };

    /// <summary>
    ///  Reads the BASIC program that a file holds, as its type or its form says.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <param name="contents">Its contents, as its volume reads them.</param>
    /// <returns>The program, or null when the file holds none with any lines.</returns>
    internal static BasicProgram? Program(string fileSystem, MediaFile file, ReadOnlySpan<byte> contents)
    {
        // The BASIC a file may be in, and where its program starts.
        (BasicDialect? dialect, int start) = fileSystem switch
        {
            // A damaged file has its length before its program, or only some of it.
            "DOS 3.2" or "DOS 3.3" when file.Problem is not null => ((BasicDialect?)null, 0),
            "DOS 3.2" or "DOS 3.3" when file.Type == "A" => (BasicDialect.AppleSoft, 0),
            "DOS 3.2" or "DOS 3.3" when file.Type == "I" => (BasicDialect.Integer, 0),
            "ProDOS" or "SOS" => (file.TypeCode switch
            {
                0x09 => BasicDialect.BusinessBasic,
                0xFA => BasicDialect.Integer,
                0xFC => BasicDialect.AppleSoft,
                _ => null
            }, 0),

            // Disk BASIC's file starts with $FF and the program's length.
            _ when IsRsDos(fileSystem) && file.Type == "BASIC" && contents is [0xFF, _, _, ..] => (BasicDialect.ColorBasic, 3),
            _ when IsDragonDos(fileSystem) && file.Type == "BASIC" => (BasicDialect.DragonBasic, DragonDosProgram.HeaderLength),
            _ when IsAcorn(fileSystem) && contents is [0x0D, .., 0x0D, 0xFF] => (BasicDialect.BbcBasic, 0),
            _ when IsAtari(fileSystem) => (BasicDialect.AtariBasic, 0),
            _ when IsModel100(fileSystem) && file.Name.EndsWith(".BA", StringComparison.OrdinalIgnoreCase) => (BasicDialect.Model100, 0),

            // Microsoft's Disk BASICs start a file with $FF, and Commodore's with its address.
            _ when IsLevel1Tape(fileSystem) && file.Type == "BASIC" => (BasicDialect.Level1, 0),
            _ when IsLevel2(fileSystem) && contents is [0xFF, ..] => (BasicDialect.Level2, 1),
            _ when IsCpm(fileSystem) && file.Type == "BAS" && contents is [0xFF, ..] => (BasicDialect.Mbasic, 1),
            "MSX-DOS" when contents is [0xFF, ..] => (BasicDialect.Msx, 1),
            _ when IsCommodore(fileSystem) && IsPrg(file) => (file.Address switch
            {
                0x0401 => BasicDialect.PetBasic4,
                0x0801 => BasicDialect.C64Basic,
                0x1001 or 0x1201 => BasicDialect.Vic20Basic,
                0x1C01 => BasicDialect.Basic7,
                _ => null
            }, 2),
            _ => ((BasicDialect?)null, 0)
        };

        if (IsTi99(fileSystem)) { return Ti99Program(file, contents.ToArray()); }
        if (dialect is null || contents.Length <= start) { return null; }

        // A Model 100 saves a program without the zero link that ends it in memory.
        if (IsModel100(fileSystem)) { contents = (byte[])[.. contents, 0, 0]; }
        try
        {
            BasicProgram program = BasicProgram.FromImage(dialect, contents[start..]);
            if (program.Dialect is AtariBasicDialect && !AtariBasicDialect.IsWhole(program))
            {
                return null;
            }

            bool prg = IsCommodore(fileSystem);
            if ((prg || IsLevel2(fileSystem) || fileSystem == "MSX-DOS") && !IsLinked(program, contents[start..], prg ? file.Address : null))
            {
                return null;
            }

            return program.Lines.Count == 0 ? null : program;
        }
        catch (Exception exception) when (exception is InvalidDataException or ArgumentException or FormatException or IndexOutOfRangeException)
        {
            return null;
        }
    }

    private static BasicProgram? Ti99Program(MediaFile file, byte[] contents)
    {
        try
        {
            return Ti99Programs.Read(file.Type, contents) is { Lines.Count: not 0 } program ? program : null;
        }
        catch (InvalidDataException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Tells whether a file system is LDOS 5's or another's of the Models I and III, whose Disk BASIC has Level II's
    ///  tokens for its programs.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsLevel2(string fileSystem) => fileSystem is "TRS-80 DOS" or "TRSDOS 2 or NEWDOS/80" or "TRSDOS 1.3" or "TRS-80 tape" || fileSystem.StartsWith("LDOS", StringComparison.Ordinal);

    // Whether the lines' links are the next lines' addresses, from one start, and their numbers rise. Machine code that
    // loads where a BASIC's programs do, or that starts with the byte they start with, breaks off or fails this.
    private static bool IsLinked(BasicProgram program, ReadOnlySpan<byte> image, long? start)
    {
        // No Model I or III program is below the end of the ROM's own memory, at $4000, nor an MSX's below $8000.
        int lowestStart = program.Dialect is MsxBasicDialect ? 0x8000 : 0x4000;
        if (start is null && program.Lines.Count != 0)
        {
            start = (image[0] | (image[1] << 8)) - (4 + program.Lines[0].Tokens.Length + 1);
            if (start < lowestStart || program.Lines[^1].Number > program.Dialect.MaximumLineNumber) { return false; }
        }

        int offset = 0;
        int previous = -1;
        foreach (BasicLine line in program.Lines)
        {
            int link = image[offset] | (image[offset + 1] << 8);
            offset += 4 + line.Tokens.Length + 1;

            // The last line's can point at the line's own zero: that and the zero link after it read as one too.
            bool ends = line.Equals(program.Lines[^1]) && link == start + offset - 1;
            if ((link != start + offset && !ends) || line.Number <= previous) { return false; }
            previous = line.Number;
        }

        return true;
    }
}
