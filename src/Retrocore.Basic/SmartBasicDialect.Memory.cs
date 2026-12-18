// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

// SmartBASIC's program and variables in memory: the line index, the lines' tokens and the symbol table.
internal sealed partial class SmartBasicDialect
{
    /// <summary>
    ///  DATA_LINE: the line index entry READ takes its next DATA from (2 bytes).
    /// </summary>
    internal const int DataLine = 0x3EF5;

    /// <summary>
    ///  DATA_LEFT: the items left in the DATA statement READ is in (1 byte).
    /// </summary>
    internal const int DataLeft = 0x3EF9;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   From the line index to the end of the highest line's tokens.
    ///  </para>
    /// </remarks>
    internal override (int Start, int End) ProgramBounds(IBasicMemory memory)
    {
        int index = BasicProgram.Word(memory, LineIndex);
        int count = Math.Min(BasicProgram.Word(memory, LineCount), MaximumLines);
        int end = index + (count * IndexEntrySize);
        for (int line = 0; line < count; line++)
        {
            int at = BasicProgram.Word(memory, index + (line * IndexEntrySize) + 2);
            int limit = at + 0x10000;
            while (at < 0xFFFF && at < limit && memory.Read(at) != 0) { at += memory.Read(at) + 1; }
            end = Math.Max(end, Math.Min(at + 1, 0x10000));
        }

        return (index, end);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   From the line index: each entry is a line's number and the address of its first statement.
    ///  </para>
    /// </remarks>
    internal override IReadOnlyDictionary<int, int>? LineAddresses(IBasicMemory memory)
    {
        ArgumentNullException.ThrowIfNull(memory);
        int index = BasicProgram.Word(memory, LineIndex);
        int count = Math.Min(BasicProgram.Word(memory, LineCount), MaximumLines);
        Dictionary<int, int> addresses = [];
        for (int line = 0; line < count; line++)
        {
            int entry = index + (line * IndexEntrySize);
            addresses.TryAdd(BasicProgram.Word(memory, entry), BasicProgram.Word(memory, entry + 2));
        }

        return addresses;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Where a line's tokens go depends on the order the lines were typed in (STORE_LINE puts each new line's
    ///   tokens just above the index), so a program's identity comes from its lines read back.
    ///  </para>
    /// </remarks>
    internal override bool RewritesLines => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The line index and the lines' tokens as typing the lines in order after a NEW leaves them: the index from
    ///   <paramref name="start"/>, then each line's statements and the 0 that ends them, the last line's first and
    ///   the first line's just below <see cref="ProgramTop"/>. <paramref name="start"/> is where they begin when the
    ///   image ends at <see cref="ProgramTop"/>: <see cref="ProgramTop"/> less the image's length.
    ///  </para>
    /// </remarks>
    internal override byte[] MemoryImage(BasicProgram program, int start)
    {
        ArgumentNullException.ThrowIfNull(program);
        IReadOnlyList<BasicLine> lines = program.Lines;
        int length = ImageLength(program);
        byte[] image = new byte[length];
        int top = length;
        for (int line = 0; line < lines.Count; line++)
        {
            ReadOnlySpan<byte> tokens = lines[line].Tokens.Span;
            top -= tokens.Length + 1;
            tokens.CopyTo(image.AsSpan(top));
            image[top + tokens.Length] = 0;
            int entry = line * IndexEntrySize;
            int address = start + top;
            image[entry] = (byte)lines[line].Number;
            image[entry + 1] = (byte)(lines[line].Number >> 8);
            image[entry + 2] = (byte)address;
            image[entry + 3] = (byte)(address >> 8);
        }

        return image;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The program's top, <see cref="ProgramTop"/>, which it grows down from. Its lower bound moves with the
    ///   symbols and arrays below it: the index may start no lower than just above ARRAYS_END, as STORE_LINE checks,
    ///   and <see cref="Write"/> checks that.
    ///  </para>
    /// </remarks>
    internal override int WriteLimit(IBasicMemory memory) => ProgramTop;

    /// <summary>
    ///  Writes a program into memory as typing its lines after a NEW would leave it, then clears the variables.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The symbol table becomes the program's: SmartBASIC's 29 built-in functions, which must be those in memory,
    ///   then the program's variables and functions, each with no value. The built-in functions' names, which follow
    ///   the table, move with its end, and any arrays are dropped. The lines are laid out by
    ///   <see cref="MemoryImage"/>, ending at <see cref="ProgramTop"/>. One thing differs from typing: typing leaves
    ///   CONTINUE_POINTER as it was and stops CONT through B''s flags, out of memory's reach, so the write sets the
    ///   pointer to 0, which stops CONT too.
    ///  </para>
    /// </remarks>
    /// <param name="program">The program.</param>
    /// <param name="memory">The memory.</param>
    /// <exception cref="InvalidOperationException">
    ///  SmartBASIC's symbol table is not in memory, or the program does not fit.
    /// </exception>
    internal static void Write(BasicProgram program, IBasicMemory memory)
    {
        ArgumentNullException.ThrowIfNull(program);
        ArgumentNullException.ThrowIfNull(memory);
        IReadOnlyList<SmartBasicSymbol> symbols = ((SmartBasicDialect)program.Dialect).Symbols;
        List<SmartBasicSymbol> current;
        try
        {
            current = ReadSymbols(memory);
        }
        catch (InvalidDataException exception)
        {
            throw new InvalidOperationException($"SmartBASIC's symbol table is not in memory: {exception.Message}", exception);
        }

        if (current.Count < BuiltinCount
            || symbols.Count < BuiltinCount
            || !current.Take(BuiltinCount).SequenceEqual(symbols.Take(BuiltinCount)))
        {
            throw new InvalidOperationException("The symbol table in memory does not start with SmartBASIC's built-in functions.");
        }

        // The built-in functions' counted names, after the table, end with the furthest of them.
        int table = BasicProgram.Word(memory, SymbolTable);
        int arrays = BasicProgram.Word(memory, ArraysStart);
        int names = 0;
        for (int number = 0; number < BuiltinCount; number++)
        {
            int entry = table + (number * SymbolSize);
            if ((memory.Read(entry) & SmartBasicSymbol.NameLength) != 0) { continue; }
            int offset = BasicProgram.Word(memory, entry + 3);
            names = Math.Max(names, offset + 1 + memory.Read((arrays + offset) & 0xFFFF));
        }

        byte[] nameBytes = new byte[names];
        for (int index = 0; index < names; index++) { nameBytes[index] = memory.Read((arrays + index) & 0xFFFF); }

        int newArrays = table + (symbols.Count * SymbolSize);
        int arraysEnd = newArrays + names;
        int length = ImageLength(program);
        int start = ProgramTop - length;
        if (start <= arraysEnd)
        {
            throw new InvalidOperationException(
                $"The program needs {length} bytes below ${ProgramTop:X4}, but the symbol table ends at ${arraysEnd:X4}.");
        }

        // The table's new entries, each with no value, and the names after them.
        for (int number = BuiltinCount; number < symbols.Count; number++)
        {
            SmartBasicSymbol symbol = symbols[number];
            int entry = table + (number * SymbolSize);
            memory.Write(entry, symbol.Flags);
            memory.Write(entry + 1, 0);
            memory.Write(entry + 2, 0);
            memory.Write(entry + 3, symbol.Name.Length > 0 ? (byte)symbol.Name[0] : (byte)0);
            memory.Write(entry + 4, symbol.Name.Length > 1 ? (byte)symbol.Name[1] : (byte)0);
        }

        for (int index = 0; index < names; index++) { memory.Write(newArrays + index, nameBytes[index]); }
        BasicProgram.WriteWord(memory, SymbolCount, symbols.Count);
        BasicProgram.WriteWord(memory, ArraysStart, newArrays);
        BasicProgram.WriteWord(memory, ArraysEnd, arraysEnd);

        // The lines, and the index's pointers, as STORE_LINE leaves them.
        byte[] image = Instance.MemoryImage(program, start);
        for (int index = 0; index < image.Length; index++) { memory.Write(start + index, image[index]); }
        BasicProgram.WriteWord(memory, LineIndex, start);
        BasicProgram.WriteWord(memory, LineCount, program.Lines.Count);
        BasicProgram.WriteWord(memory, LineIndexSize, program.Lines.Count * IndexEntrySize);
        Instance.Clear(memory);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As CLEAR_VARIABLES does, after STMT_RESTORE: the values grow down from just below the line index again, each
    ///   symbol after the built-in functions has no value, the built-in functions' names (and any arrays after them)
    ///   move to the table's end, the strings start after them, and READ starts again from the first line. CONT can't
    ///   go on, as the base's Clear has it, though SmartBASIC's own CLEAR leaves that to B''s flags.
    ///  </para>
    /// </remarks>
    internal override void Clear(IBasicMemory memory)
    {
        ArgumentNullException.ThrowIfNull(memory);
        int index = BasicProgram.Word(memory, LineIndex);
        BasicProgram.WriteWord(memory, DataLine, index);
        memory.Write(DataLeft, 0);
        BasicProgram.WriteWord(memory, DataPointer, 0);

        // CONT has nothing to go on: STMT_CONT reports Can't Continue for a 0 pointer.
        BasicProgram.WriteWord(memory, ContinuePointer, 0);
        BasicProgram.WriteWord(memory, VariablesBottom, index - 1);

        int table = BasicProgram.Word(memory, SymbolTable);
        int count = BasicProgram.Word(memory, SymbolCount);
        for (int number = BuiltinCount; number < count; number++)
        {
            int entry = table + (number * SymbolSize);
            memory.Write(entry + 1, 0);
            memory.Write(entry + 2, 0);
        }

        int end = table + (count * SymbolSize);
        int arrays = BasicProgram.Word(memory, ArraysStart);
        int arraysEnd = BasicProgram.Word(memory, ArraysEnd);
        if (arrays != end && arraysEnd >= arrays)
        {
            // CLEAR_VARIABLES_MOVE: downwards, as NEW leaves fewer symbols.
            for (int at = arrays; at < arraysEnd; at++) { memory.Write(end + (at - arrays), memory.Read(at)); }
            arraysEnd = end + (arraysEnd - arrays);
            BasicProgram.WriteWord(memory, ArraysStart, end);
            BasicProgram.WriteWord(memory, ArraysEnd, arraysEnd);
        }

        BasicProgram.WriteWord(memory, StringsStart, arraysEnd);
        BasicProgram.WriteWord(memory, StringsTop, arraysEnd);
    }

    /// <summary>
    ///  Gets whether a statement in memory runs machine code: a CALL or <c>&amp;</c>, one after THEN, or a use of USR.
    /// </summary>
    /// <param name="memory">The memory the program is in.</param>
    /// <param name="statement">The address of the statement's length byte.</param>
    /// <returns>
    ///  True when the statement calls machine code; false otherwise, or where its tokens are not SmartBASIC's.
    /// </returns>
    internal static bool CallsMachine(IBasicMemory memory, int statement)
    {
        ArgumentNullException.ThrowIfNull(memory);
        int end = statement + 1 + memory.Read(statement);
        int at = statement + 1;
        if (at >= end || memory.Read(at) is SmartBasicSyntax.CallStatement or SmartBasicSyntax.AmpersandStatement)
        {
            return at < end;
        }

        at++;
        while (at < end)
        {
            byte token = memory.Read(at++);
            if (token == SmartBasicSyntax.ThenStatement)
            {
                // The statement after THEN: its length byte, then its token.
                if (at + 1 >= end) { return false; }
                byte nested = memory.Read(at + 1);
                if (nested is SmartBasicSyntax.CallStatement or SmartBasicSyntax.AmpersandStatement) { return true; }
                at += 2;
            }
            else if (token >= SmartBasicSyntax.FirstOperator || token < SmartBasicSyntax.ByteNumber)
            {
                // An operator, or a small number, is its token alone; a statement token here is not SmartBASIC's.
                if (token < SmartBasicSyntax.SmallNumber) { return false; }
            }
            else if (token == SmartBasicSyntax.ByteNumber)
            {
                at++;
            }
            else if (token == SmartBasicSyntax.WordNumber)
            {
                at += 2;
            }
            else if ((token & ~0x03) == SmartBasicSyntax.Variable)
            {
                // The symbol's number, then the count of the name's characters the line keeps past the table's two.
                int index = ((token & 0x03) << 8) | memory.Read(at);
                if (index == UsrSymbol) { return true; }
                at += 2 + memory.Read(at + 1);
            }
            else if (token is SmartBasicSyntax.Text or SmartBasicSyntax.QuotedString)
            {
                at += 1 + memory.Read(at);
            }
            else if (token == SmartBasicSyntax.Float)
            {
                at += SmartBasicNumbers.Size;
            }
            else
            {
                return false;
            }
        }

        return false;
    }

    // The index's entries and the lines' statements, each with the 0 that ends it.
    private static int ImageLength(BasicProgram program) =>
        program.Lines.Sum(line => IndexEntrySize + line.Tokens.Length + 1);
}
