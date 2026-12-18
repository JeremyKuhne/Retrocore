// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

// SmartBASIC's variables are its symbol table's entries after the built-in functions: five bytes each, the flags, a
// value word and the name's first two characters. An integer's value is the word itself, and a string's points at the
// string: a word pointing back at whatever points at it, its length and its characters, in string space from
// STRINGS_START up to STRINGS_TOP (or EMPTY_STRING, in the program, before one is set). A real's word points at its
// five bytes below the line index, made when first used (VARIABLE_NEW), and is 0 until then. An array's word points
// at its header, made by DIM or a first use (AUTOMATIC_DIM, ten to each subscript): a count of subscripts, each one's
// size (one more than DIM's), then the elements, the last subscript varying fastest; a real element is five bytes,
// an integer or string two, as the variables' words are. A FOR loop's frame is on the Z80's stack at IY: FOR_FRAME's
// address, the token pointer, HL' (just past the line's index entry), the step and the limit in five bytes each, the
// variable's address, then the IY and IX before it.
public sealed partial class BasicVariables
{
    private const int SmartBasicFrameLine = 4;
    private const int SmartBasicFrameStep = 6;
    private const int SmartBasicFrameLimit = 11;
    private const int SmartBasicFrameVariable = 16;
    private const int SmartBasicFramePrevious = 18;
    private const int SmartBasicIntegerSize = 2;
    private const int SmartBasicStringHeader = 3;
    private const int SmartBasicDirectLine = 0xFFFF;

    private bool SmartBasic => _dialect is SmartBasicDialect;

    // The variables' and arrays' entries after the built-in functions: each one's symbol and entry address.
    private List<(SmartBasicSymbol Symbol, int Entry)> SmartBasicEntries()
    {
        List<(SmartBasicSymbol, int)> entries = [];
        List<SmartBasicSymbol> symbols;
        try
        {
            symbols = SmartBasicDialect.ReadSymbols(_memory);
        }
        catch (InvalidDataException)
        {
            return entries;
        }

        int table = Word(SmartBasicDialect.SymbolTable);
        for (int number = SmartBasicDialect.BuiltinCount; number < symbols.Count; number++)
        {
            SmartBasicSymbol symbol = symbols[number];
            if ((symbol.Flags & SmartBasicSymbol.Callable) != 0) { continue; }
            entries.Add((symbol, table + (number * SmartBasicDialect.SymbolSize)));
        }

        return entries;
    }

    private static BasicVariableKind SmartBasicKind(byte flags) =>
        (flags & (SmartBasicSymbol.String | SmartBasicSymbol.Integer)) switch
        {
            SmartBasicSymbol.String => BasicVariableKind.String,
            SmartBasicSymbol.Integer => BasicVariableKind.Integer,
            _ => BasicVariableKind.Real
        };

    private static string SmartBasicName(SmartBasicSymbol symbol) =>
        symbol.Name + SmartBasicKind(symbol.Flags) switch
        {
            BasicVariableKind.String => "$",
            BasicVariableKind.Integer => "%",
            _ => ""
        };

    // The simple variables. A real's value is where its word points, or the word itself before it has a value, which
    // reads as 0 and gets its five bytes when written.
    private List<BasicVariable> SmartBasicSimple()
    {
        List<BasicVariable> variables = [];
        foreach ((SmartBasicSymbol symbol, int entry) in SmartBasicEntries())
        {
            if ((symbol.Flags & SmartBasicSymbol.Array) != 0) { continue; }
            BasicVariableKind kind = SmartBasicKind(symbol.Flags);
            int value = entry + 1;
            if (kind == BasicVariableKind.Real && SmartBasicHasValue(value)) { value = Word(value); }
            variables.Add(new(SmartBasicName(symbol), kind, entry, value));
        }

        return variables;
    }

    // The arrays that DIM or a first use has made.
    private List<BasicArray> SmartBasicArrays()
    {
        List<BasicArray> arrays = [];
        foreach ((SmartBasicSymbol symbol, int entry) in SmartBasicEntries())
        {
            if ((symbol.Flags & SmartBasicSymbol.Array) == 0 || !SmartBasicHasValue(entry + 1)) { continue; }
            int header = Word(entry + 1);
            int count = _memory.Read(header);
            if (count == 0) { continue; }
            int[] dimensions = new int[count];
            for (int index = 0; index < count; index++) { dimensions[index] = Word(header + 1 + (index * 2)); }
            BasicVariableKind kind = SmartBasicKind(symbol.Flags);
            arrays.Add(new(
                SmartBasicName(symbol),
                kind,
                entry,
                dimensions,
                (header + 1 + (count * 2)) & 0xFFFF,
                ValueSize(kind),
                LowerBound: 0,
                LastFastest: true));
        }

        return arrays;
    }

    // Whether a variable's word has been given a value: VARIABLE_FAC takes a high byte of 0 for none.
    private bool SmartBasicHasValue(int word) => _memory.Read(word + 1) != 0;

    // Whether an address is a value word in the symbol table, rather than an array element or a real's five bytes.
    private bool SmartBasicInTable(int address)
    {
        int table = Word(SmartBasicDialect.SymbolTable);
        int end = table + (Word(SmartBasicDialect.SymbolCount) * SmartBasicDialect.SymbolSize);
        return address >= table && address < end;
    }

    private BasicValue SmartBasicRead(BasicVariableKind kind, int address)
    {
        if (kind == BasicVariableKind.Integer) { return new((short)Word(address)); }
        if (kind == BasicVariableKind.String)
        {
            // A string variable's word is 0 until VARIABLE_NEW points it at EMPTY_STRING.
            if (!SmartBasicHasValue(address)) { return BasicValue.Of([]); }
            int text = Word(address);
            int length = _memory.Read((text + 2) & 0xFFFF);
            byte[] bytes = new byte[length];
            for (int index = 0; index < length; index++)
            {
                bytes[index] = _memory.Read((text + SmartBasicStringHeader + index) & 0xFFFF);
            }

            return BasicValue.Of(bytes);
        }

        if (SmartBasicInTable(address))
        {
            if (!SmartBasicHasValue(address)) { return new(0); }
            address = Word(address);
        }

        byte[] number = new byte[SmartBasicNumbers.Size];
        for (int index = 0; index < number.Length; index++)
        {
            number[index] = _memory.Read((address + index) & 0xFFFF);
        }

        return new(SmartBasicNumbers.ToDouble(number));
    }

    private void SmartBasicWrite(BasicVariableKind kind, int address, BasicValue value)
    {
        if (kind == BasicVariableKind.Integer)
        {
            // FAC_TO_INTEGER drops the fraction, and refuses an exponent of $90 or more: 32768 and beyond, -32768 too.
            double truncated = Math.Truncate(value.Number);
            if (truncated is < -short.MaxValue or > short.MaxValue)
            {
                throw new OverflowException("?Illegal Quantity Error: integers are -32767 to 32767.");
            }

            BasicProgram.WriteWord(_memory, address, (ushort)(short)truncated);
            return;
        }

        if (kind == BasicVariableKind.String)
        {
            SmartBasicWriteString(address, value.Text ?? []);
            return;
        }

        byte[] number = SmartBasicNumbers.FromDouble(value.Number);
        if (SmartBasicInTable(address))
        {
            if (!SmartBasicHasValue(address))
            {
                // VARIABLE_NEW: the five bytes ending at VARIABLES_BOTTOM, which moves down past them, once
                // CHECK_MEMORY has found room.
                SmartBasicCheckMemory(SmartBasicNumbers.Size, "no room for the variable's value");
                int bottom = Word(SmartBasicDialect.VariablesBottom);
                int start = bottom - (SmartBasicNumbers.Size - 1);

                BasicProgram.WriteWord(_memory, SmartBasicDialect.VariablesBottom, start - 1);
                BasicProgram.WriteWord(_memory, address, start);
            }

            address = Word(address);
        }

        Store(address, number);
    }

    // ALLOCATE_STRING: the string goes at STRINGS_TOP, after a word pointing back at the variable's word, and its
    // length; the space a replaced string held is left for COLLECT_GARBAGE, which CHECK_MEMORY runs when short.
    private void SmartBasicWriteString(int address, byte[] text)
    {
        if (text.Length > byte.MaxValue)
        {
            throw new ArgumentException("?String Too Long Error: a string holds up to 255 characters.");
        }

        SmartBasicCheckMemory(SmartBasicStringHeader + text.Length, "string space is full");
        int start = Word(SmartBasicDialect.StringsTop);
        int end = start + SmartBasicStringHeader + text.Length;

        BasicProgram.WriteWord(_memory, start, address);
        _memory.Write(start + 2, (byte)text.Length);
        Store(start + SmartBasicStringHeader, text);
        BasicProgram.WriteWord(_memory, SmartBasicDialect.StringsTop, end);
        BasicProgram.WriteWord(_memory, address, start);
    }

    // CHECK_MEMORY: room for some bytes above STRINGS_TOP and below VARIABLES_BOTTOM, after COLLECT_GARBAGE if
    // there is none at first.
    private void SmartBasicCheckMemory(int size, string what)
    {
        if (SmartBasicHasRoom(size)) { return; }
        SmartBasicCollectGarbage();
        if (!SmartBasicHasRoom(size)) { throw new InvalidOperationException($"?Out of Memory Error: {what}."); }
    }

    private bool SmartBasicHasRoom(int size) =>
        Word(SmartBasicDialect.StringsTop) + size < Word(SmartBasicDialect.VariablesBottom);

    // COLLECT_GARBAGE: string space starts again at ARRAYS_END, and each string whose back pointer's word still
    // points at it moves down in turn, its word following it.
    private void SmartBasicCollectGarbage()
    {
        int destination = Word(SmartBasicDialect.ArraysEnd);
        int at = Word(SmartBasicDialect.StringsStart);
        int top = Word(SmartBasicDialect.StringsTop);
        BasicProgram.WriteWord(_memory, SmartBasicDialect.StringsStart, destination);
        while (at < top)
        {
            int owner = Word(at);
            int size = SmartBasicStringHeader + _memory.Read(at + 2);
            if (Word(owner) == at)
            {
                BasicProgram.WriteWord(_memory, owner, destination);
                for (int index = 0; index < size; index++)
                {
                    _memory.Write(destination + index, _memory.Read(at + index));
                }

                destination += size;
            }

            at += size;
        }

        BasicProgram.WriteWord(_memory, SmartBasicDialect.StringsTop, destination);
    }

    // The FOR loops in progress, most recent first, from IY's frame along the IY each frame saved.
    private List<BasicLoop> SmartBasicLoops(int frame)
    {
        List<BasicLoop> loops = [];
        while (frame < SmartBasicDialect.StackTop && Word(frame) == SmartBasicDialect.ForFrame && loops.Count < MaximumEntries)
        {
            int pointer = Word(frame + SmartBasicFrameLine);
            int line = pointer == SmartBasicDirectLine
                ? SmartBasicDirectLine
                : Word(pointer - SmartBasicDialect.IndexEntrySize);

            double step = SmartBasicRead(BasicVariableKind.Real, frame + SmartBasicFrameStep).Number;
            double limit = SmartBasicRead(BasicVariableKind.Real, frame + SmartBasicFrameLimit).Number;
            loops.Add(new(Word(frame + SmartBasicFrameVariable), step, limit, line));
            int previous = Word(frame + SmartBasicFramePrevious);
            if (previous <= frame) { break; }
            frame = previous;
        }

        return loops;
    }

    // SmartBASIC tells names apart by their first two characters, whatever the case, and their type.
    private static bool SmartBasicNamed(string stored, string wanted)
    {
        string suffix = wanted.EndsWith('$') || wanted.EndsWith('%') ? wanted[^1..] : "";
        string letters = wanted[..^suffix.Length];
        if (letters.Length > 2) { letters = letters[..2]; }
        return string.Equals(stored, letters + suffix, StringComparison.OrdinalIgnoreCase);
    }
}
