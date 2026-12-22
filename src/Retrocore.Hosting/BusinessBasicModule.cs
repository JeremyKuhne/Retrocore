// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using System.Buffers.Binary;

namespace Retrocore.Hosting;

/// <summary>
///  Builds an invokable module of Business BASIC's, a <c>.INV</c> file, from a source in the shape
///  <c>ModuleCalls.asm</c> gives it.
/// </summary>
/// <remarks>
///  <para>
///   The file is an Apple III Pascal code file with one segment: a dictionary block, the code, and the linker records
///   from the block after it. The source assembles the code as BASIC has it in memory, with each procedure's attribute
///   table empty. A second assembly at another address tells the words that hold an address in the module, which the
///   tables list for <c>INVOKE</c> to relocate.
///  </para>
/// </remarks>
internal static class BusinessBasicModule
{
    // Where the two assemblies start. The difference changes both bytes of every address, and is even, as the
    // assembler aligns the attribute tables.
    private const int Origin = 0x3000;
    private const int Distance = 0x0102;

    // What a module and its records can take: the rest of the bank from the second origin.
    private const int Space = 0x8000 - Distance - (Origin - WindowStart);

    // Where a bank shows; the procedure dictionary's addresses count from it.
    private const int WindowStart = 0x2000;

    private const int BlockSize = 512;
    private const int RecordSize = 16;
    private const int NameSize = 8;

    // The dictionary block's fields for the segment, which Apple's files have in slot 1: its block and length, its
    // name, its kind, and its number and machine type.
    private const int SegmentBlockField = 4;
    private const int SegmentLengthField = 6;
    private const int NameField = 0x40;
    private const int NameFieldEnd = 0xC0;
    private const int KindField = 0xC2;
    private const int SeparateKind = 4;
    private const int InformationField = 0x102;
    private const int SegmentInformation = 0x4701;

    // A table's words besides its lists' pointers: the assembled code's zero, the start's pointer and four counts.
    private const int TableWords = 6;

    // What each procedure's table is called in the source.
    private const string TableSymbol = "::AttributeTable";

    /// <summary>
    ///  Assembles a module and builds its file.
    /// </summary>
    /// <param name="path">The module's source.</param>
    /// <returns>The file.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or isn't a module's.</exception>
    internal static byte[] Build(string path)
    {
        AssemblyResult result = Assemble(path, Origin);
        byte[] code = Code(result, Origin).ToArray();
        ReadOnlySpan<byte> moved = Code(Assemble(path, Origin + Distance), Origin + Distance);
        if (moved.Length != code.Length)
        {
            throw new InvalidDataException($"{path} assembles to another length when it moves.");
        }

        // The dictionary runs down from the segment's number and the count of procedures.
        int count = code[^1];
        int dictionary = Symbol(result, "Dictionary") - Origin;
        if (dictionary != code.Length - 2 - (2 * count))
        {
            throw new InvalidDataException($"{path}'s dictionary has another count than its procedures.");
        }

        int[] tables = [.. result.SymbolsWithHistoricalNames
            .Where(symbol => symbol.Key.EndsWith(TableSymbol, StringComparison.Ordinal))
            .Select(symbol => (int)symbol.Value - Origin)
            .Order()];

        if (tables.Length != count)
        {
            throw new InvalidDataException($"{path} has {tables.Length} attribute tables for {count} procedures.");
        }

        int[] starts = new int[count + 1];
        for (int procedure = 0; procedure < count; procedure++)
        {
            starts[procedure] = Word(code, code.Length - 4 - (2 * procedure)) + WindowStart - Origin;
        }

        starts[count] = dictionary;
        if (starts[0] != 0)
        {
            throw new InvalidDataException($"{path} has code before its first procedure.");
        }

        List<int> relocated = MovedWords(code.AsSpan(0, dictionary), moved);
        for (int procedure = 0; procedure < count; procedure++)
        {
            int start = starts[procedure];
            int end = starts[procedure + 1];
            int[] words = [.. relocated.Where(offset => offset >= start && offset < end).OrderDescending()];
            int needed = 2 * (TableWords + words.Length);
            if (end - tables[procedure] != needed)
            {
                throw new InvalidDataException($"{path}'s procedure {procedure + 1} has {words.Length} words to relocate, not what its EndProcedure says.");
            }

            // A word's address counts from the procedure if it is in it, and from the segment otherwise. A pointer in the
            // bank is WindowStart below the address, so it counts from the segment, and relocates the same.
            List<int> inSegment = [];
            List<int> inProcedure = [];
            foreach (int offset in words)
            {
                int target = Word(code, offset) - Origin;
                bool own = target >= start && target < end;
                (own ? inProcedure : inSegment).Add(offset);
                SetWord(code, offset, own ? target - start : target);
            }

            // The table is written from its top down.
            int at = end - 2;
            SetWord(code, code.Length - 4 - (2 * procedure), code.Length - 4 - (2 * procedure) - at);
            Put(0);
            Point(start);
            Put(0);
            PutList(inSegment);
            PutList(inProcedure);
            Put(0);

            void Put(int value)
            {
                SetWord(code, at, value);
                at -= 2;
            }

            void Point(int offset) => Put(at - offset);

            void PutList(List<int> offsets)
            {
                Put(offsets.Count);
                foreach (int offset in offsets) { Point(offset); }
            }
        }

        return File(code, Records(result, path));
    }

    // Lays out the file: the dictionary block, the code from block 1, and the records from the block after it, ended by
    // one whose type is 0.
    private static byte[] File(ReadOnlySpan<byte> code, ReadOnlySpan<byte> records)
    {
        int recordsStart = BlockSize + RoundUp(code.Length);
        byte[] file = new byte[recordsStart + RoundUp(records.Length + RecordSize)];
        SetWord(file, SegmentBlockField, 1);
        SetWord(file, SegmentLengthField, code.Length);
        file.AsSpan(NameField..NameFieldEnd).Fill((byte)' ');
        records[..NameSize].CopyTo(file.AsSpan(NameField + NameSize));
        SetWord(file, KindField, SeparateKind);
        SetWord(file, InformationField, SegmentInformation);
        code.CopyTo(file.AsSpan(BlockSize));
        records.CopyTo(file.AsSpan(recordsStart));
        file.AsSpan(recordsStart + records.Length, NameSize).Fill((byte)' ');
        return file;
    }

    private static int RoundUp(int size) => (size + BlockSize - 1) / BlockSize * BlockSize;

    // The offsets of the words that differ between the two assemblies.
    private static List<int> MovedWords(ReadOnlySpan<byte> code, ReadOnlySpan<byte> moved)
    {
        List<int> words = [];
        for (int offset = 0; offset < code.Length; offset++)
        {
            if (code[offset] == moved[offset]) { continue; }
            if (offset + 1 == code.Length || (ushort)(Word(code, offset) + Distance) != Word(moved, offset))
            {
                throw new InvalidDataException($"The byte at ${offset:X4} depends on the module's address, and is not in a word.");
            }

            words.Add(offset++);
        }

        return words;
    }

    // The module's code: all before its linker records.
    private static ReadOnlySpan<byte> Code(AssemblyResult result, int origin) =>
        result.Sections[0].Bytes.Span[..(Symbol(result, "LinkerRecords") - origin)];

    // The linker records: from their symbol to the last byte the source emits.
    private static ReadOnlySpan<byte> Records(AssemblyResult result, string path)
    {
        int start = Symbol(result, "LinkerRecords") - Origin;
        int end = result.SourceMap.Where(entry => entry.Section == 0).Select(entry => entry.Offset + entry.Size).DefaultIfEmpty(0).Max();
        return end > start && (end - start) % RecordSize == 0
            ? result.Sections[0].Bytes.Span[start..end]
            : throw new InvalidDataException($"{path} has no whole linker records.");
    }

    private static int Symbol(AssemblyResult result, string name) =>
        result.SymbolsWithHistoricalNames.TryGetValue(name, out long value)
            ? (int)value
            : throw new InvalidDataException($"The module's source has no {name}.");

    private static AssemblyResult Assemble(string path, int origin) => Apple3SdkModules.Assemble(path, origin, Space);

    private static int Word(ReadOnlySpan<byte> bytes, int offset) => BinaryPrimitives.ReadUInt16LittleEndian(bytes[offset..]);

    private static void SetWord(Span<byte> bytes, int offset, int value) =>
        BinaryPrimitives.WriteUInt16LittleEndian(bytes[offset..], (ushort)value);
}
