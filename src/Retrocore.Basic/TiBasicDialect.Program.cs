// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Basic;

internal partial class TiBasicDialect
{
    /// <summary>
    ///  StringTop: the strings' first address, the highest (2 bytes).
    /// </summary>
    internal const int StringTop = 0x8318;

    /// <summary>
    ///  ValueStackLimit: the strings' next free address, where the value stack has to end (2 bytes).
    /// </summary>
    internal const int ValueStackLimit = 0x831A;

    /// <summary>
    ///  ProgramPointer: the program's next byte, in VDP RAM; the statement's first as it starts (2 bytes).
    /// </summary>
    internal const int ProgramPointer = 0x832C;

    /// <summary>
    ///  LinePointer: while a program runs, the place of the line's text's address in the line number table, 2 past its
    ///  number (2 bytes).
    /// </summary>
    internal const int LinePointer = 0x832E;

    /// <summary>
    ///  FirstLine: the line number table's start, whose last entry is the program's first line (2 bytes).
    /// </summary>
    internal const int FirstLine = 0x8330;

    /// <summary>
    ///  LastLine: the line number table's last byte, or the same as FirstLine without a program (2 bytes).
    /// </summary>
    internal const int LastLine = 0x8332;

    /// <summary>
    ///  DataPointer: the next DATA item (2 bytes).
    /// </summary>
    internal const int DataPointer = 0x8334;

    /// <summary>
    ///  In Extended BASIC, the first of the program's subprograms, or 0 (2 bytes).
    /// </summary>
    internal const int FirstSubprogram = 0x833A;

    /// <summary>
    ///  FirstFile: the first of the open files, or 0 (2 bytes).
    /// </summary>
    internal const int FirstFile = 0x833C;

    /// <summary>
    ///  SymbolTable: the first of the symbols, or 0 (2 bytes).
    /// </summary>
    internal const int SymbolTable = 0x833E;

    /// <summary>
    ///  FreeEnd: the address below the last symbol or file (2 bytes).
    /// </summary>
    internal const int FreeEnd = 0x8340;

    /// <summary>
    ///  OptionBase: the arrays' first subscript, 0 or 1.
    /// </summary>
    internal const int OptionBase = 0x8343;

    /// <summary>
    ///  ProgramRuns: 0 for a statement that was typed (2 bytes).
    /// </summary>
    internal const int ProgramRuns = 0x8344;

    /// <summary>
    ///  ValueStack: the value stack's top (2 bytes).
    /// </summary>
    internal const int ValueStack = 0x836E;

    /// <summary>
    ///  MemoryTop: the last address of VDP RAM (2 bytes).
    /// </summary>
    internal const int MemoryTop = 0x8370;

    /// <summary>
    ///  BasicFlags: TI BASIC's flags.
    /// </summary>
    internal const int BasicFlags = 0x8388;

    /// <summary>
    ///  In <see cref="BasicFlags"/>, FLAG_COMMAND: commands are read, and nothing runs.
    /// </summary>
    internal const byte ReadsCommands = 0x20;

    /// <summary>
    ///  ContinuePlace: the line CONTINUE goes on from, or 0, in VDP RAM (2 bytes).
    /// </summary>
    internal const int ContinuePlace = 0x03EC;

    /// <summary>
    ///  The bytes of a line in the line number table: its number and its text's address.
    /// </summary>
    internal const int EntrySize = 4;

    // MakeRoom keeps 64 bytes from the value stack's start, but doesn't count a new text's length byte.
    // This is the 99/4A's start. The 99/4's is 256 bytes lower, so a program that only fits there is refused.
    private const int LowestProgram = 0x06F8 + 64 - 1;

    /// <summary>
    ///  VDP RAM's end.
    /// </summary>
    private protected const int VideoMemory = 0x4000;

    // A saved program's header: FirstLine and LastLine exclusive-ored, LastLine, FirstLine and MemoryTop.
    private const int HeaderSize = 8;

    // The bit that BREAK sets, of a text's address in TI BASIC, and of a line's number in Extended BASIC.
    private const int Breakpoint = 0x8000;

    // A line's text can have what CrunchBuffer has, with the 0 at its end.
    private const int LongestText = 159;

    /// <summary>
    ///  Gets where a line's text is from its address in the line number table, which a breakpoint of BREAK marks.
    /// </summary>
    /// <param name="entry">The second word of the line's entry.</param>
    /// <returns>The address of its first token.</returns>
    internal static int TextAddress(int entry) => entry & ~Breakpoint;

    /// <summary>
    ///  Gets a line's number from the line number table.
    /// </summary>
    /// <param name="entry">The first word of the line's entry.</param>
    /// <returns>The number.</returns>
    private protected virtual int EntryNumber(int entry) => entry;

    /// <summary>
    ///  Gets where a line's text is from the line number table.
    /// </summary>
    /// <param name="entry">The second word of the line's entry.</param>
    /// <returns>The address of its first token.</returns>
    private protected virtual int EntryText(int entry) => TextAddress(entry);

    /// <summary>
    ///  Gets the last address of the memory the program is in, where it ends.
    /// </summary>
    /// <param name="memory">VDP RAM below $4000, and the processor's memory from there.</param>
    /// <returns>The address.</returns>
    private protected virtual int ProgramTop(IBasicMemory memory) => BasicProgram.Word(memory, MemoryTop);

    /// <summary>
    ///  Gets the lowest address a program can start at.
    /// </summary>
    /// <param name="top">The last address of the memory the program is in.</param>
    /// <returns>The address.</returns>
    private protected virtual int LowestStart(int top) => LowestProgram;

    /// <summary>
    ///  Gets whether an address is in memory that can have a program.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is in VDP RAM, or in memory that the BASIC uses besides.</returns>
    private protected virtual bool InProgramMemory(int address) => address < VideoMemory;

    /// <inheritdoc/>
    public override bool InDirectMode(IBasicMemory memory) =>
        (memory.Read(BasicFlags) & ReadsCommands) != 0 || BasicProgram.Word(memory, ProgramRuns) == 0;

    /// <inheritdoc/>
    internal override (int Start, int End) ProgramBounds(IBasicMemory memory)
    {
        int end = ProgramTop(memory);
        int start = BasicProgram.Word(memory, FirstLine);

        // Without a program FirstLine is the memory's last address, whose byte isn't used.
        return (start == end ? end + 1 : start, end + 1);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The program ends at the memory's end, wherever it starts, so that <paramref name="start"/> gives that end by
    ///   the program's size.
    ///  </para>
    /// </remarks>
    internal override byte[] MemoryImage(BasicProgram program, int start) =>
        Layout(program, start + program.Lines.Sum(line => line.Tokens.Length + LineOverhead) - 1);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Where a text is depends on when its line was typed, and BREAK marks its address in the table, so a program's
    ///   identity comes from its lines read back.
    ///  </para>
    /// </remarks>
    internal override bool RewritesLines => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   These are the addresses of the lines' first tokens.
    ///  </para>
    /// </remarks>
    internal override IReadOnlyDictionary<int, int>? LineAddresses(IBasicMemory memory)
    {
        Dictionary<int, int> addresses = [];
        (int start, int end) = Table(memory);
        for (int entry = start; entry < end; entry += EntrySize)
        {
            addresses[EntryNumber(BasicProgram.Word(memory, entry))] = EntryText(BasicProgram.Word(memory, entry + 2));
        }

        return addresses;
    }

    /// <summary>
    ///  Reads the program in the machine's memory.
    /// </summary>
    /// <param name="memory">VDP RAM below $4000, and the processor's memory from there.</param>
    /// <returns>The program.</returns>
    /// <exception cref="InvalidDataException">The pointers or a line do not describe a program.</exception>
    internal BasicProgram Read(IBasicMemory memory)
    {
        (int start, int end) = Table(memory);
        int top = ProgramTop(memory);
        List<BasicLine> lines = [];
        for (int entry = end - EntrySize; entry >= start; entry -= EntrySize)
        {
            int number = EntryNumber(BasicProgram.Word(memory, entry));
            int text = EntryText(BasicProgram.Word(memory, entry + 2));
            int length = text > end && text <= top ? memory.Read(text - 1) : 0;
            byte[] tokens = new byte[Math.Max(0, length - 1)];
            for (int index = 0; index < tokens.Length && text + index <= top; index++)
            {
                tokens[index] = memory.Read(text + index);
            }

            if (length == 0 || text + length - 1 > top || memory.Read(text + length - 1) != 0)
            {
                throw new InvalidDataException($"Line {number} at ${text:X4} is not a {DisplayName} line.");
            }

            if (number is 0 or > LastLineNumber)
            {
                throw new InvalidDataException(
                    $"The table at ${entry:X4} has a line {number}, which {DisplayName} can't have.");
            }

            if (lines.Count > 0 && number <= lines[^1].Number)
            {
                throw new InvalidDataException(
                    $"Line {number} does not follow the one before it in the table at ${entry:X4}.");
            }

            lines.Add(new(number, tokens));
        }

        return new(this, lines);
    }

    /// <summary>
    ///  Reads a program as SAVE writes it: a header of four words, the line number table and the lines' texts.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The header has the first two of the other words exclusive-ored, LastLine, FirstLine and MemoryTop of the
    ///   console that saved the program, whose addresses the table has. What is after the program, such as a disk
    ///   file's last sector, isn't read.
    ///  </para>
    /// </remarks>
    /// <param name="bytes">The file's contents.</param>
    /// <returns>The program.</returns>
    /// <exception cref="InvalidDataException">The header or a line is not a TI BASIC program's.</exception>
    internal BasicProgram FromImage(ReadOnlySpan<byte> bytes)
    {
        if (bytes.Length < HeaderSize)
        {
            throw new InvalidDataException($"The file is too short for a {DisplayName} program.");
        }

        int check = BinaryPrimitives.ReadUInt16BigEndian(bytes);
        int last = BinaryPrimitives.ReadUInt16BigEndian(bytes[2..]);
        int first = BinaryPrimitives.ReadUInt16BigEndian(bytes[4..]);
        int top = BinaryPrimitives.ReadUInt16BigEndian(bytes[6..]);
        if (!IsCheck(check, first ^ last) || first > last || last > top || !InProgramMemory(top))
        {
            throw new InvalidDataException(
                $"The file is not a {DisplayName} program: its header is "
                    + $"${check:X4}, ${last:X4}, ${first:X4} and ${top:X4}.");
        }

        if (first < top && bytes.Length < HeaderSize + top - first + 1)
        {
            throw new InvalidDataException($"The file ends inside the {DisplayName} program.");
        }

        byte[] memory = new byte[0x10000];
        if (first < top) { bytes.Slice(HeaderSize, top - first + 1).CopyTo(memory.AsSpan(first)); }
        BinaryPrimitives.WriteUInt16BigEndian(memory.AsSpan(FirstLine), (ushort)first);
        BinaryPrimitives.WriteUInt16BigEndian(memory.AsSpan(LastLine), (ushort)last);
        BinaryPrimitives.WriteUInt16BigEndian(memory.AsSpan(top < VideoMemory ? MemoryTop : TiExtendedBasicDialect.ExpansionTop), (ushort)top);
        return Read(new TiBasicImageMemory(memory));
    }

    /// <summary>
    ///  Gets how much of a saved program's file the program is, as its header says.
    /// </summary>
    /// <param name="bytes">The file's contents, which <see cref="FromImage"/> reads.</param>
    /// <returns>The length.</returns>
    internal static int SavedLength(ReadOnlySpan<byte> bytes) =>
        HeaderSize + BinaryPrimitives.ReadUInt16BigEndian(bytes[6..]) - BinaryPrimitives.ReadUInt16BigEndian(bytes[4..]) + 1;

    /// <summary>
    ///  Checks a saved program's first word.
    /// </summary>
    /// <param name="check">The word.</param>
    /// <param name="expected">FirstLine and LastLine exclusive-ored.</param>
    /// <returns>Whether it is one that SAVE writes.</returns>
    private protected virtual bool IsCheck(int check, int expected) => check == expected;

    /// <summary>
    ///  Gets a program as SAVE writes it, had its lines been typed in order.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <param name="top">The last address of the memory of the console that saves it.</param>
    /// <returns>The file's contents.</returns>
    /// <exception cref="InvalidOperationException">The program does not fit in the console's memory.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The BASIC has no program at the address.</exception>
    internal byte[] Image(BasicProgram program, int top)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(top);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(top, ushort.MaxValue);
        if (!InProgramMemory(top))
        {
            throw new ArgumentOutOfRangeException(nameof(top), top, $"{DisplayName} has no program there.");
        }

        byte[] layout = Layout(program, top);
        int first = layout.Length == 0 ? top : top - layout.Length + 1;
        int last = layout.Length == 0 ? top : first + (program.Lines.Count * EntrySize) - 1;
        byte[] image = new byte[HeaderSize + layout.Length];
        BinaryPrimitives.WriteUInt16BigEndian(image, (ushort)(first ^ last));
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(2), (ushort)last);
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(4), (ushort)first);
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(6), (ushort)top);
        layout.CopyTo(image, HeaderSize);
        return image;
    }

    /// <summary>
    ///  Writes a program into the machine's memory as typing its lines in order after NEW would, and clears the
    ///  variables.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Files that are open are forgotten, not closed.
    ///  </para>
    /// </remarks>
    /// <param name="program">The program.</param>
    /// <param name="memory">VDP RAM below $4000, and the processor's memory from there.</param>
    /// <exception cref="InvalidOperationException">
    ///  TI BASIC is not set up, or the program does not fit in the console's memory.
    /// </exception>
    internal void Write(BasicProgram program, IBasicMemory memory)
    {
        int top = ProgramTop(memory);
        if (!InProgramMemory(top) || top <= LowestStart(top))
        {
            throw new InvalidOperationException($"{DisplayName} is not set up: its memory ends at ${top:X4}.");
        }

        byte[] layout = Layout(program, top);
        int first = layout.Length == 0 ? top : top - layout.Length + 1;
        for (int index = 0; index < layout.Length; index++) { memory.Write(first + index, layout[index]); }
        BasicProgram.WriteWord(memory, FirstLine, first);
        int last = layout.Length == 0 ? top : first + (program.Lines.Count * EntrySize) - 1;
        BasicProgram.WriteWord(memory, LastLine, last);
        Clear(memory);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   ClearVariables, and FirstFile, as CloseFiles leaves it.
    ///  </para>
    /// </remarks>
    internal override void Clear(IBasicMemory memory)
    {
        int first = BasicProgram.Word(memory, FirstLine);
        int free = first == BasicProgram.Word(memory, MemoryTop) ? first : first - 1;
        BasicProgram.WriteWord(memory, FreeEnd, free);
        BasicProgram.WriteWord(memory, FirstFile, 0);
        BasicProgram.WriteWord(memory, SymbolTable, 0);
        BasicProgram.WriteWord(memory, StringTop, free - 1);
        BasicProgram.WriteWord(memory, ValueStackLimit, free - 1);
        memory.Write(OptionBase, 0);
        BasicProgram.WriteWord(memory, ContinuePlace, 0);
    }

    // The table and the texts as they are up to the memory's end after typing the lines in order.
    private byte[] Layout(BasicProgram program, int top)
    {
        int size = program.Lines.Sum(line => line.Tokens.Length + EntrySize + 2);
        int first = top - size + 1;
        int lowest = LowestStart(top);
        if (size > 0 && first < lowest)
        {
            throw new InvalidOperationException(
                $"The program needs {size} bytes, but {DisplayName} has room for {top + 1 - lowest}.");
        }

        byte[] layout = new byte[size];
        int entry = program.Lines.Count * EntrySize;
        int text = size;
        foreach (BasicLine line in program.Lines)
        {
            if (line.Tokens.Length >= LongestText)
            {
                throw new InvalidOperationException($"Line {line.Number} is too long for {DisplayName}.");
            }

            // The length, the text and its 0
            text -= line.Tokens.Length + 2;
            layout[text] = (byte)(line.Tokens.Length + 1);
            line.Tokens.Span.CopyTo(layout.AsSpan(text + 1));
            entry -= EntrySize;
            BinaryPrimitives.WriteUInt16BigEndian(layout.AsSpan(entry), (ushort)line.Number);
            BinaryPrimitives.WriteUInt16BigEndian(layout.AsSpan(entry + 2), (ushort)(first + text + 1));
        }

        return layout;
    }

    // The line number table: its first address, and the one past it.
    private (int Start, int End) Table(IBasicMemory memory)
    {
        int first = BasicProgram.Word(memory, FirstLine);
        int last = BasicProgram.Word(memory, LastLine);
        int top = ProgramTop(memory);
        if (first == last && first == top) { return (first, first); }
        if (first == 0 || last <= first || last >= top || !InProgramMemory(top) || (last + 1 - first) % EntrySize != 0)
        {
            throw new InvalidDataException(
                $"{DisplayName} is not set up: its line number table is from ${first:X4} to ${last:X4}, "
                    + $"and its memory ends at ${top:X4}.");
        }

        return (first, last + 1);
    }
}
