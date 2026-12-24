// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Commodore;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The names and types of a Commodore tape's files, which are a disk's but for the relative and user ones.
/// </summary>
internal static class CommodoreTapeNames
{
    /// <summary>
    ///  The volume's name for its system.
    /// </summary>
    internal const string FileSystem = "Commodore tape";

    /// <summary>
    ///  The most characters of a name that the kernal shows, and that <c>SAVE</c> keeps apart from what follows.
    /// </summary>
    internal const int Length = 16;

    private static readonly NameRule s_names = NameRule.Whole(Length, CbmDosDisk.IsNameCharacter, fromLetter: false);

    /// <summary>
    ///  Gets the nearest name to a file's that a tape's can have.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="number">A number to put at its end, or 1 for none.</param>
    /// <returns>The name.</returns>
    internal static string Fit(string name, int number)
    {
        ArgumentNullException.ThrowIfNull(name);
        string fitted = s_names.Fit(name, number);
        return fitted[0] == '@' || fitted == "$" ? $"-{fitted[1..]}" : fitted;
    }

    /// <summary>
    ///  Gives a name as a header has it.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>Its 16 bytes.</returns>
    /// <exception cref="ArgumentException">A Commodore file cannot have the name.</exception>
    internal static byte[] Bytes(string name)
    {
        byte[] bytes = new byte[Length];
        bytes.AsSpan().Fill((byte)' ');
        CbmDosDisk.EncodeName(name.TrimEnd(' ')).CopyTo(bytes, 0);
        return bytes;
    }

    /// <summary>
    ///  Gives the bytes of a name that <see cref="Text"/> gave, which need not be one that a new file can have.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>Its 16 bytes.</returns>
    internal static byte[] Stored(string name) =>
        [.. (name == "_" ? "" : name).PadRight(Length).Select(character => (byte)character)];

    /// <summary>
    ///  Gives the name in a header.
    /// </summary>
    /// <param name="bytes">Its bytes.</param>
    /// <returns>The name, each character the one with its code, or <c>_</c> for none.</returns>
    internal static string Text(ReadOnlySpan<byte> bytes)
    {
        // A shifted space, which ends a disk's name, and a zero show as nothing either.
        ReadOnlySpan<byte> name = bytes.TrimEnd([(byte)' ', (byte)0xA0, (byte)0]);
        return name.IsEmpty ? "_" : string.Concat(name.ToArray().Select(value => value == '/' ? '_' : (char)value));
    }

    /// <summary>
    ///  Describes a file.
    /// </summary>
    /// <param name="name">Its name.</param>
    /// <param name="isData">Whether it is a data file, not a program.</param>
    /// <param name="contents">Its contents, or null when there are none.</param>
    /// <param name="problem">What is wrong with it, or null.</param>
    /// <returns>The file.</returns>
    internal static MediaFile File(string name, bool isData, byte[]? contents, string? problem)
    {
        CbmDosFileType type = isData ? CbmDosFileType.Sequential : CbmDosFileType.Program;
        return new(
            name,
            name,
            CommodoreFiles.TypeName(type),
            contents?.Length,
            Address: !isData && contents is [byte low, byte high, ..] ? low | (high << 8) : null,
            TypeCode: (int)type,
            Problem: problem);
    }

    /// <summary>
    ///  Gives the name of a file's exact copy.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The name.</returns>
    internal static string HostName(MediaFile file) => $"{file.Name}.{file.Type.ToLowerInvariant()}";

    /// <summary>
    ///  Tells whether a new file is a data file, by the type it is given or what is in it.
    /// </summary>
    /// <param name="contents">Its contents.</param>
    /// <param name="options">Its type.</param>
    /// <param name="there">The file it replaces, or null.</param>
    /// <returns>Whether it is, and is not a program.</returns>
    /// <exception cref="ArgumentException">A tape has no such type, or the file has its address elsewhere.</exception>
    internal static bool IsData(ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there)
    {
        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A Commodore program's address is the first two bytes of its contents.", nameof(options));
        }

        string type = options.Type ?? there?.File.Type ?? CommodoreFiles.TypeName(CommodoreFiles.KindOf(contents));
        return type.ToUpperInvariant() switch
        {
            "PRG" => false,
            "SEQ" => true,
            _ => throw new ArgumentException($"A file on a Commodore tape is PRG or SEQ, not '{type}'.", nameof(options))
        };
    }

    /// <summary>
    ///  Refuses contents that are no program.
    /// </summary>
    /// <param name="contents">The contents.</param>
    /// <returns>Its address.</returns>
    /// <exception cref="ArgumentException">They are not an address and bytes that fit in memory from there.</exception>
    internal static ushort Address(ReadOnlySpan<byte> contents)
    {
        if (contents.Length < 3)
        {
            throw new ArgumentException("A Commodore program is its address and at least a byte.", nameof(contents));
        }

        int start = contents[0] | (contents[1] << 8);
        return start + contents.Length - 2 <= 0x10000
            ? (ushort)start
            : throw new ArgumentException($"The program loads at ${start:X4}, and is too long for the memory from there.", nameof(contents));
    }
}
