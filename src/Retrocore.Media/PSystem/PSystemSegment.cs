// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media;

/// <summary>
///  A segment of a p-System IV.0 code file.
/// </summary>
public sealed class PSystemSegment
{
    /// <summary>
    ///  Gets the segment's name, up to eight characters.
    /// </summary>
    public required string Name { get; init; }

    /// <summary>
    ///  Gets the number its program or unit knows it by.
    /// </summary>
    public required int Number { get; init; }

    /// <summary>
    ///  Gets what it is.
    /// </summary>
    public required PSystemSegmentKind Kind { get; init; }

    /// <summary>
    ///  Gets the processor it has native code for.
    /// </summary>
    public required PSystemMachineType MachineType { get; init; }

    /// <summary>
    ///  Gets the name of the program or unit a segment procedure is in, or its own name for an outer segment. It is
    ///  empty for assembled code that isn't linked.
    /// </summary>
    public required string Owner { get; init; }

    /// <summary>
    ///  Gets the size in words of a program's or unit's global variables, or 0 for another segment.
    /// </summary>
    public required int DataSize { get; init; }

    /// <summary>
    ///  Gets the code, from the segment's first word to its last; empty for one that is not in the file.
    /// </summary>
    public required ReadOnlyMemory<byte> Code { get; init; }

    /// <summary>
    ///  Gets whether its words have their most significant byte first.
    /// </summary>
    public required bool MostSignificantFirst { get; init; }

    /// <summary>
    ///  Gets the offset in bytes of its constants, or 0 when it has none.
    /// </summary>
    public required int Constants { get; init; }

    /// <summary>
    ///  Gets the procedures the segment has code for, by number.
    /// </summary>
    public required IReadOnlyList<PSystemProcedure> Procedures { get; init; }

    /// <summary>
    ///  Gets the names of the units an outer segment uses, by the numbers its code calls them by. The one named
    ///  <c>***</c> isn't a unit: a unit's initialization calls it to go on with the next one's, and at last to the
    ///  program.
    /// </summary>
    public required IReadOnlyDictionary<int, string> References { get; init; }

    /// <summary>
    ///  Gets the offsets of the words in native code that are changed as the segment is loaded.
    /// </summary>
    public required IReadOnlySet<int> Relocations { get; init; }

    /// <summary>
    ///  Reads a word of the code.
    /// </summary>
    /// <param name="offset">Its offset in bytes.</param>
    /// <returns>The word, or null when the segment ends before it.</returns>
    public int? Word(int offset) => offset < 0 || offset + 2 > Code.Length
        ? null
        : Word(Code.Span[offset..], MostSignificantFirst);

    /// <summary>
    ///  Reads a word.
    /// </summary>
    /// <param name="data">Where it is.</param>
    /// <param name="mostFirst">Whether its most significant byte is first.</param>
    /// <returns>The word.</returns>
    internal static int Word(ReadOnlySpan<byte> data, bool mostFirst) => mostFirst
        ? BinaryPrimitives.ReadUInt16BigEndian(data)
        : BinaryPrimitives.ReadUInt16LittleEndian(data);
}
