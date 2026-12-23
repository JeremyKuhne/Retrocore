// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Basic;
using Retrocore.Media.Ti99;

namespace Retrocore.Hosting;

/// <summary>
///  The BASIC programs in a TI-99/4A's files, in the three forms that the two BASICs save them in.
/// </summary>
/// <remarks>
///  <para>
///   A program is mostly a file of type <c>PROGRAM</c>, in one form for TI BASIC and Extended BASIC. Extended BASIC
///   writes one that fits only in the 32K memory expansion as records of type <c>INT/VAR 254</c>: the first has $ABCD and
///   the words that a <c>PROGRAM</c> starts with, in another order, and the others the same bytes as it. With
///   <c>MERGE</c>, it writes a record of type <c>DIS/VAR 163</c> for each line, with its number, its tokens and a zero,
///   and a last one with $FFFF.
///  </para>
/// </remarks>
internal static class Ti99Programs
{
    /// <summary>
    ///  The type of a program for the memory expansion.
    /// </summary>
    internal const string LongType = "INT/VAR 254";

    /// <summary>
    ///  The type of a program that <c>MERGE</c> takes.
    /// </summary>
    internal const string MergeType = "DIS/VAR 163";

    /// <summary>
    ///  The last address that a program has in the memory expansion.
    /// </summary>
    internal const int ExpansionTop = 0xFFE7;

    // The first record of a program for the memory expansion, its length and its mark.
    private const int LongHeader = 10;
    private const int LongMark = 0xABCD;
    private const int HeaderSize = 8;
    private const ushort MergeEnd = 0xFFFF;

    // Extended BASIC's tokens that no TI BASIC program's text gives by chance, as a variable's name would.
    private const byte DisplayToken = 0xA2;
    private const byte AtToken = 0xF0;

    /// <summary>
    ///  Reads a program.
    /// </summary>
    /// <param name="type">The file's type.</param>
    /// <param name="contents">The file's contents.</param>
    /// <returns>
    ///  The program, in TI BASIC when that one can have all of it and else in Extended BASIC; or null for a file of
    ///  another type or with something else.
    /// </returns>
    /// <exception cref="InvalidDataException">The file has no program.</exception>
    internal static BasicProgram? Read(string type, byte[] contents)
    {
        if (type == MergeType) { return Merge(contents); }
        if (Image(type, contents) is not { } image) { return null; }
        if (type == LongType)
        {
            return BasicProgram.FromImage(BasicDialect.TiExtendedBasic, image);
        }

        try
        {
            BasicProgram program = BasicProgram.FromImage(BasicDialect.TiBasic, image);
            if (program.Lines.All(IsTiBasic)) { return program; }
        }
        catch (InvalidDataException)
        {
            // One that Extended BASIC protects has another header.
        }

        return BasicProgram.FromImage(BasicDialect.TiExtendedBasic, image);
    }

    /// <summary>
    ///  Gets a program's file as one of type <c>PROGRAM</c> would have it, whose fourth word is the last address of the
    ///  memory it was in.
    /// </summary>
    /// <param name="type">The file's type.</param>
    /// <param name="contents">The file's contents.</param>
    /// <returns>The contents, or null when they are no such program's.</returns>
    internal static byte[]? Image(string type, byte[] contents)
    {
        if (type == Ti99FileType.Program.ToString())
        {
            return contents.Length > HeaderSize ? contents : null;
        }

        if (type != LongType
            || contents is not [LongHeader, LongMark >> 8, LongMark & 0xFF, ..]
            || Ti99Records.Read(Ti99FileType.Parse(type), contents) is not { } records)
        {
            return null;
        }

        ReadOnlySpan<byte> header = records[0].Span;
        List<byte> image = [with(capacity: contents.Length)];
        image.AddRange(header[6..8]);
        image.AddRange(header[4..6]);
        image.AddRange(header[2..4]);
        image.AddRange(header[8..10]);
        foreach (ReadOnlyMemory<byte> record in records.Skip(1)) { image.AddRange(record.Span); }
        return [.. image];
    }

    /// <summary>
    ///  Gives a program's file.
    /// </summary>
    /// <param name="type">The file's type, as for <see cref="Read"/>.</param>
    /// <param name="program">The program.</param>
    /// <param name="top">The last address of the memory it is for.</param>
    /// <returns>The contents.</returns>
    /// <exception cref="InvalidDataException">The program does not fit.</exception>
    internal static byte[] Write(string type, BasicProgram program, int top)
    {
        if (type == MergeType) { return Merge(program); }
        byte[] image;
        try
        {
            image = program.ToImage(top);
        }
        catch (InvalidOperationException exception)
        {
            throw new InvalidDataException(exception.Message, exception);
        }

        if (type != LongType) { return image; }
        List<byte[]> records = [[LongMark >> 8, LongMark & 0xFF, .. image[4..6], .. image[2..4], .. image[..2], .. image[6..8]]];
        records.AddRange(image[HeaderSize..].Chunk(Ti99FileType.LongestVariable));
        return Ti99Records.Write(Ti99FileType.Parse(type), records);
    }

    /// <summary>
    ///  Tells whether a listing that names no BASIC is Extended BASIC's: it has more than one statement in a line, a
    ///  remark after one, a statement after <c>THEN</c>, or a word such as <c>IMAGE</c>, <c>ACCEPT</c> or <c>DISPLAY AT</c>.
    /// </summary>
    /// <param name="program">The listing as a program in Extended BASIC.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsExtended(BasicProgram program)
    {
        foreach (BasicLine line in program.Lines)
        {
            byte last = 0;
            foreach (byte token in Tokens(line))
            {
                bool isExtended = token switch
                {
                    TiBasicDialect.Separator or TiBasicDialect.TailRemark => true,

                    // From IMAGE to LINPUT, USING, VALIDATE and DISPLAY AT.
                    >= 0xA3 and <= 0xAA or 0xED or 0xFE => true,
                    AtToken => last == DisplayToken,

                    // OR, AND and XOR after a value (RND is $D7). TI BASIC can take them for names, where none goes.
                    >= 0xBA and <= 0xBC => last is TiBasicDialect.RightParenthesis or TiBasicDialect.Quoted or TiBasicDialect.Unquoted or 0xD7 or (> 0 and < 0x80),
                    _ => IsStatementAfter(last, token)
                };

                if (isExtended) { return true; }
                last = token;
            }
        }

        return false;
    }

    // Whether TI BASIC can have a line: no token is a word of Extended BASIC's alone, and only a line's number follows
    // THEN and ELSE.
    private static bool IsTiBasic(BasicLine line)
    {
        byte last = 0;
        foreach (byte token in Tokens(line))
        {
            bool isWord = token < 0x80
                || token is TiBasicDialect.Quoted or TiBasicDialect.Unquoted or TiBasicDialect.LineNumber
                || BasicDialect.TiBasic.Keywords[token - 0x80].Length != 0;

            if (!isWord || IsStatementAfter(last, token)) { return false; }
            last = token;
        }

        return true;
    }

    private static bool IsStatementAfter(byte last, byte token) =>
        last is TiBasicDialect.Then or TiBasicDialect.Else && token != TiBasicDialect.LineNumber;

    // A line's tokens and the characters of its names, without what strings, numbers and remarks have in them.
    private static IEnumerable<byte> Tokens(BasicLine line)
    {
        ReadOnlyMemory<byte> tokens = line.Tokens;
        for (int at = 0; at < tokens.Length; at++)
        {
            byte token = tokens.Span[at];
            yield return token;
            switch (token)
            {
                case TiBasicDialect.Rem or TiBasicDialect.TailRemark:
                    yield break;
                case TiBasicDialect.Quoted or TiBasicDialect.Unquoted when at + 1 < tokens.Length:
                    at += 1 + tokens.Span[at + 1];
                    break;
                case TiBasicDialect.LineNumber:
                    at += 2;
                    break;
            }
        }
    }

    private static BasicProgram? Merge(byte[] contents)
    {
        if (Ti99Records.Read(Ti99FileType.Parse(MergeType), contents) is not { Count: > 1 } records
            || records[^1].Length != 2
            || BinaryPrimitives.ReadUInt16BigEndian(records[^1].Span) != MergeEnd)
        {
            return null;
        }

        List<BasicLine> lines = [];
        foreach (ReadOnlyMemory<byte> record in records.SkipLast(1))
        {
            if (record.Length < 3 || record.Span[^1] != 0) { return null; }
            int number = BinaryPrimitives.ReadUInt16BigEndian(record.Span);
            if (number is 0 or > short.MaxValue || (lines.Count != 0 && number <= lines[^1].Number))
            {
                return null;
            }

            lines.Add(new(number, record[2..^1]));
        }

        return new(BasicDialect.TiExtendedBasic, lines);
    }

    private static byte[] Merge(BasicProgram program)
    {
        Ti99FileType type = Ti99FileType.Parse(MergeType);
        List<byte[]> records = [];
        foreach (BasicLine line in program.Lines)
        {
            if (line.Tokens.Length + 3 > type.RecordLength)
            {
                throw new InvalidDataException($"Line {line.Number} is longer than the {type.RecordLength - 3} bytes that a file for MERGE takes.");
            }

            records.Add([(byte)(line.Number >> 8), (byte)line.Number, .. line.Tokens.Span, 0]);
        }

        records.Add([MergeEnd >> 8, MergeEnd & 0xFF]);
        return Ti99Records.Write(type, records);
    }
}
