// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Media.Ti99;

/// <summary>
///  What a file of the TI-99/4A is: a program, or records of a kind and a length.
/// </summary>
/// <param name="IsProgram">Whether it is a program, whose contents are one run of bytes.</param>
/// <param name="IsInternal">Whether its records are for the computer rather than text.</param>
/// <param name="IsVariable">Whether its records have lengths of their own.</param>
/// <param name="RecordLength">The length of its records, or of the longest that it takes.</param>
public readonly record struct Ti99FileType(bool IsProgram, bool IsInternal, bool IsVariable, int RecordLength)
{
    /// <summary>
    ///  The flag of a program.
    /// </summary>
    internal const byte ProgramFlag = 0x01;

    /// <summary>
    ///  The flag of a file for the computer rather than text.
    /// </summary>
    internal const byte InternalFlag = 0x02;

    /// <summary>
    ///  The flag of a protected file.
    /// </summary>
    internal const byte ProtectedFlag = 0x08;

    /// <summary>
    ///  The flag of records with lengths of their own.
    /// </summary>
    internal const byte VariableFlag = 0x80;

    /// <summary>
    ///  The flags that a type sets.
    /// </summary>
    internal const byte Flags = ProgramFlag | InternalFlag | VariableFlag;

    /// <summary>
    ///  The longest record of a file whose records have lengths of their own.
    /// </summary>
    public const int LongestVariable = 254;

    /// <summary>
    ///  The longest record of any other.
    /// </summary>
    public const int LongestFixed = 255;

    private const string ProgramName = "PROGRAM";

    /// <summary>
    ///  Gets the type of a program.
    /// </summary>
    public static Ti99FileType Program => new(IsProgram: true, IsInternal: false, IsVariable: false, RecordLength: 0);

    /// <summary>
    ///  Gets the type of a file of text with records of up to a length.
    /// </summary>
    /// <param name="length">The length.</param>
    /// <returns>The type.</returns>
    public static Ti99FileType Text(int length) => new(IsProgram: false, IsInternal: false, IsVariable: true, length);

    /// <summary>
    ///  Gets how many records a sector has room for, as the disk's own software counts them.
    /// </summary>
    internal int RecordsPerSector
    {
        get
        {
            if (IsProgram || RecordLength == 0) { return 0; }
            return IsVariable ? LongestFixed / (RecordLength + 1) : Ti99Directory.SectorSize / RecordLength;
        }
    }

    /// <summary>
    ///  Gets the type that flags and a record's length say.
    /// </summary>
    /// <param name="flags">The flags.</param>
    /// <param name="recordLength">The record's length.</param>
    /// <returns>The type.</returns>
    internal static Ti99FileType From(byte flags, byte recordLength) => (flags & ProgramFlag) != 0
        ? Program
        : new(IsProgram: false, (flags & InternalFlag) != 0, (flags & VariableFlag) != 0, recordLength);

    /// <summary>
    ///  Gets the flags of the type.
    /// </summary>
    /// <returns>The flags.</returns>
    internal byte ToFlags() => IsProgram
        ? ProgramFlag
        : (byte)((IsInternal ? InternalFlag : 0) | (IsVariable ? VariableFlag : 0));

    /// <summary>
    ///  Reads a type as the TI's Disk Manager writes it, such as <c>DIS/VAR 80</c>, or in short, <c>DV80</c>.
    /// </summary>
    /// <param name="text">The text, in any case.</param>
    /// <returns>The type.</returns>
    /// <exception cref="ArgumentException">It is not one.</exception>
    public static Ti99FileType Parse(string text) => TryParse(text, out Ti99FileType type)
        ? type
        : throw new ArgumentException(
            $"'{text}' is not a type of a TI-99/4A's file: one is PROGRAM, or DIS/FIX, DIS/VAR, INT/FIX or INT/VAR and a record's length, up to {LongestFixed} or for VAR {LongestVariable}, as in DIS/VAR 80.",
            nameof(text));

    /// <summary>
    ///  Reads a type as the TI's Disk Manager writes it, if it is one. A damaged file can say that its records are of no
    ///  length, which is none.
    /// </summary>
    /// <param name="text">The text, in any case.</param>
    /// <param name="type">The type.</param>
    /// <returns>Whether it is one.</returns>
    public static bool TryParse(string text, out Ti99FileType type)
    {
        type = Program;
        string compact = text.Replace(" ", "", StringComparison.Ordinal).Replace("/", "", StringComparison.Ordinal).ToUpperInvariant();
        if (compact == ProgramName) { return true; }
        foreach ((string start, bool isInternal, bool isVariable) in Kinds)
        {
            if (compact.StartsWith(start, StringComparison.Ordinal)
                && int.TryParse(compact.AsSpan(start.Length), NumberStyles.None, CultureInfo.InvariantCulture, out int length)
                && length > 0
                && length <= (isVariable ? LongestVariable : LongestFixed))
            {
                type = new(IsProgram: false, isInternal, isVariable, length);
                return true;
            }
        }

        return false;
    }

    /// <inheritdoc/>
    public override string ToString() => IsProgram
        ? ProgramName
        : string.Create(CultureInfo.InvariantCulture, $"{(IsInternal ? "INT" : "DIS")}/{(IsVariable ? "VAR" : "FIX")} {RecordLength}");

    private static (string Start, bool IsInternal, bool IsVariable)[] Kinds =>
    [
        ("DISFIX", false, false),
        ("DISVAR", false, true),
        ("INTFIX", true, false),
        ("INTVAR", true, true),
        ("DF", false, false),
        ("DV", false, true),
        ("IF", true, false),
        ("IV", true, true)
    ];
}
