// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Touki.Text;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A file from a volume as the local file system keeps it.
/// </summary>
/// <remarks>
///  <para>
///   An Apple II file's type and address are in its name, as <c>NAME#TTAAAA</c>: its ProDOS type and auxiliary type in
///   hex, as CiderPress II names files. An Acorn file's addresses are in an <c>.inf</c> file beside it, as
///   <see cref="Acorn.AcornTapeFile"/> reads one. Other systems keep the type in the extension, and the address, when
///   there is one, in the contents.
///  </para>
/// </remarks>
/// <param name="Name">The file's name, one every local file system takes.</param>
/// <param name="Contents">The file's contents.</param>
/// <param name="Inf">The text of an <c>.inf</c> file to go beside it, or null.</param>
/// <param name="Problem">What is wrong with the file, though it read, or null.</param>
public sealed record HostFile(string Name, byte[] Contents, string? Inf = null, string? Problem = null)
{
    private static readonly string[] s_devices = ["CON", "PRN", "AUX", "NUL"];

    /// <summary>
    ///  Takes the name of an Apple II file's copy apart: the file's own name, and its type and auxiliary type when the
    ///  copy's name has them.
    /// </summary>
    /// <param name="name">The copy's name, without its folder.</param>
    /// <returns>
    ///  The name, and the type as <see cref="MediaFileOptions.Type"/> takes it. A name that does not end in <c>#</c> and
    ///  six hex digits is the file's own, whole.
    /// </returns>
    public static (string Name, string? Type, int? Address) ParseName(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        const int Digits = 6;
        int mark = name.Length - Digits - 1;
        return mark > 0 && name[mark] == '#' && int.TryParse(name.AsSpan(mark + 1), NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out int value)
            ? (OriginalName(name[..mark]), $"${value >> 16:X2}", value & 0xFFFF)
            : (name, null, null);
    }

    /// <summary>
    ///  Takes the name of a Commodore file's copy apart: the file's own name, and its type when that is the copy's
    ///  extension.
    /// </summary>
    /// <param name="name">The copy's name, without its folder.</param>
    /// <returns>
    ///  The name, its letters in capitals but for the characters that stand for shifted ones, and <c>PRG</c>, <c>SEQ</c>
    ///  or <c>USR</c>. A name with another extension, or none, is the file's own, whole.
    /// </returns>
    public static (string Name, string? Type) ParseCommodoreName(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        string type = Path.GetExtension(name).TrimStart('.').ToUpperInvariant();
        return type is "PRG" or "SEQ" or "USR" && name.Length > type.Length + 1
            ? (NameRule.Capitals(OriginalName(name[..^(type.Length + 1)])), type)
            : (NameRule.Capitals(name), null);
    }

    /// <summary>
    ///  Takes the name of an Adam file's copy apart: the file's own name, and its type when that is the copy's extension.
    /// </summary>
    /// <param name="name">The copy's name, without its folder.</param>
    /// <returns>
    ///  The name, and the type: <c>A</c> or <c>H</c>, or <c>$</c> and a code in hex. A name with another extension, or none,
    ///  is the file's own, whole.
    /// </returns>
    public static (string Name, string? Type) ParseAdamName(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        string extension = Path.GetExtension(name).TrimStart('.').ToUpperInvariant();
        string? type = extension switch
        {
            "A" or "H" => extension,
            ['X', var high, var low] when char.IsAsciiHexDigit(high) && char.IsAsciiHexDigit(low) => $"${high}{low}",
            _ => null
        };

        return type is not null && name.Length > extension.Length + 1
            ? (OriginalName(name[..^(extension.Length + 1)]), type)
            : (name, null);
    }

    /// <summary>
    ///  Gives the extension that says an Adam file's type in the name of its copy, as <see cref="ParseAdamName"/> reads it.
    /// </summary>
    /// <param name="type">The type.</param>
    /// <returns>The extension, without a period.</returns>
    internal static string AdamExtension(string type) => type switch
    {
        "A" or "H" => type,
        ['$', ..] => $"x{type[1..]}",
        [var letter] => $"x{(int)letter:X2}",
        _ => "x20"
    };

    /// <summary>
    ///  Reads the <c>.inf</c> file beside an Acorn file's copy, as <see cref="Inf"/> has one.
    /// </summary>
    /// <param name="inf">The text.</param>
    /// <returns>The file's own name, with its directory if it has one, and its addresses and lock.</returns>
    /// <exception cref="InvalidDataException">The text is not an <c>.inf</c> description.</exception>
    public static (string Name, MediaFileOptions Options) ParseInf(string inf)
    {
        ArgumentNullException.ThrowIfNull(inf);
        (string name, uint load, uint execute, bool locked) = Acorn.AcornTapeFile.ParseInf(inf);
        return (name, new(Address: load, ExecutionAddress: execute, Locked: locked));
    }

    /// <summary>
    ///  Gives the name that <see cref="SafeName"/> made another of.
    /// </summary>
    /// <param name="name">The name for the local file system.</param>
    /// <returns>The file's own name.</returns>
    internal static string OriginalName(string name)
    {
        using ValueStringBuilder original = new(stackalloc char[64]);
        for (int index = 0; index < name.Length; index++)
        {
            if (name[index] == '%' && index + 2 < name.Length && byte.TryParse(name.AsSpan(index + 1, 2), NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out byte code))
            {
                original.Append((char)code);
                index += 2;
                continue;
            }

            original.Append(name[index]);
        }

        return original.ToString();
    }

    /// <summary>
    ///  Makes a name one that Windows, macOS and Linux all take: a character one of them refuses, or a <c>%</c>,
    ///  becomes <c>%</c> and its code in hex, as does a last period or space, and the first letter of a device's name.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The name for the local file system.</returns>
    public static string SafeName(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        if (name.Length == 0) { return "%"; }
        string stem = name.Split('.')[0].TrimEnd(' ');
        bool device = s_devices.Contains(stem, StringComparer.OrdinalIgnoreCase)
            || (stem.Length == 4
                && stem[3] is >= '0' and <= '9'
                && (stem.StartsWith("COM", StringComparison.OrdinalIgnoreCase) || stem.StartsWith("LPT", StringComparison.OrdinalIgnoreCase)));

        using ValueStringBuilder safe = new(stackalloc char[64]);
        for (int index = 0; index < name.Length; index++)
        {
            char character = name[index];
            bool refused = char.IsControl(character)
                || "<>:\"/\\|?*%".Contains(character, StringComparison.Ordinal)
                || (index == name.Length - 1 && character is '.' or ' ')
                || (index == 0 && device);

            if (!refused)
            {
                safe.Append(character);
                continue;
            }

            safe.Append('%');
            safe.Append(((int)character).ToString("X2", CultureInfo.InvariantCulture));
        }

        return safe.ToString();
    }
}
