// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

// TI BASIC's variables are symbols in VDP RAM, which RUN makes from the program's text before it starts, and a typed
// line for the names in it: six bytes, the flags with the count of subscripts, the name's length, the next symbol's
// address and the name's, then the value. A number's value is its eight bytes, and a string's the address of its
// first character, or 0 for none. An array has its largest subscripts before its values, the last varying fastest. A
// function of DEF has a place in the program's text. The strings go down from StringTop: the address of what points
// at one, its length, its characters, and its length again. A FOR loop has three items on the value stack: the limit,
// the step, and on top the variable, whose third byte is LoopMark.
//
// Extended BASIC's are the same but for its subprograms, whose symbols are in tables of their own, and the 32K memory
// expansion, which has the numbers' values.
public sealed partial class BasicVariables
{
    // A symbol's bytes: its flags, its name's length, the next symbol, the name's address, and its value.
    private const int TiSymbolLength = 1;
    private const int TiSymbolLink = 2;
    private const int TiSymbolName = 4;
    private const int TiSymbolValue = 6;

    // A symbol's flags, over its count of subscripts.
    private const byte TiString = 0x80;
    private const byte TiFunction = 0x40;
    private const byte TiShared = 0x20;
    private const byte TiSubscripts = 0x07;

    // What a string has before its characters: its owner's address, then its length; and with the length after them.
    private const int TiStringHeader = 3;
    private const int TiStringOverhead = 4;

    // The room TI BASIC keeps between the value stack and the strings.
    private const int TiStackRoom = 64;

    // The value stack's items.
    private const int TiStackItem = 8;
    private const byte TiLoopMark = 0x67;
    private const byte TiCallMark = 0x6A;
    private const int TiValueStackBase = 0x8324;
    private const int TiVideoMemory = 0x4000;
    private const int TiMemoryEnd = 0x10000;

    // A line's number in Extended BASIC's table, without BREAK's mark.
    private const int TiLineNumber = 0x7FFF;

    private bool TiBasic => _dialect is TiBasicDialect;

    private bool TiExtended => _dialect is TiExtendedBasicDialect;

    // Whether numbers are in the 32K memory expansion, where a symbol has their address in place of the value.
    private bool TiExpanded => TiExtended && Word(TiExtendedBasicDialect.ExpansionTop) != 0;

    // The symbols, in the order TI BASIC made them. While a function is evaluated its parameter is the newest, which
    // hides the program's variable of that name, and a function without one has a symbol without a name.
    private List<(string Name, byte Flags, int Symbol)> TiSymbols()
    {
        List<(string, byte, int)> symbols = [];
        HashSet<string> names = [with(StringComparer.Ordinal)];
        int symbol = Word(TiBasicDialect.SymbolTable);
        for (int count = 0; symbol is > 0 and < TiVideoMemory && count < MaximumEntries; count++)
        {
            char[] name = new char[_memory.Read(symbol + TiSymbolLength)];
            int text = Word(symbol + TiSymbolName);
            for (int index = 0; index < name.Length; index++) { name[index] = (char)_memory.Read(text + index); }
            string found = new(name);
            if (found.Length > 0 && names.Add(found)) { symbols.Add((found, _memory.Read(symbol), symbol)); }
            symbol = Word(symbol + TiSymbolLink);
        }

        symbols.Reverse();
        return symbols;
    }

    private List<BasicVariable> TiSimple()
    {
        List<BasicVariable> variables = [];
        foreach ((string name, byte flags, int symbol) in TiSymbols())
        {
            bool function = (flags & TiFunction) != 0;
            if (!function && (flags & TiSubscripts) != 0) { continue; }
            BasicVariableKind kind = function ? BasicVariableKind.Function : TiKind(flags);
            variables.Add(new(name, kind, symbol, TiPlace(symbol, flags, inExpansion: kind == BasicVariableKind.Real)));
        }

        return variables;
    }

    // Where a symbol's value is, or an array's largest subscripts. A subprogram's parameter that shares the variable
    // CALL gave it has the place of that variable's, a number's in the expansion in the value's own place there.
    private int TiPlace(int symbol, byte flags, bool inExpansion)
    {
        int place = symbol + TiSymbolValue;
        if (inExpansion && TiExpanded) { place = Word(place); }
        return (flags & TiShared) != 0 ? Word(place) : place;
    }

    private List<BasicArray> TiArrays()
    {
        List<BasicArray> arrays = [];
        int lowest = _memory.Read(TiBasicDialect.OptionBase);
        foreach ((string name, byte flags, int symbol) in TiSymbols())
        {
            int count = flags & TiSubscripts;
            if ((flags & TiFunction) != 0 || count == 0) { continue; }
            int place = TiPlace(symbol, flags, inExpansion: false);
            int[] dimensions = new int[count];
            for (int index = 0; index < count; index++)
            {
                dimensions[index] = Word(place + (index * 2)) + 1 - lowest;
            }

            BasicVariableKind kind = TiKind(flags);
            int elements = place + (count * 2);
            bool expanded = kind == BasicVariableKind.Real && TiExpanded;
            if (expanded) { elements = Word(elements); }

            // An array that doesn't fit in its memory is damaged.
            double size = dimensions.Aggregate(
                (double)ValueSize(kind),
                (total, dimension) => total * Math.Max(dimension, 0));

            if (elements + size > (expanded ? TiMemoryEnd : TiVideoMemory)) { continue; }
            arrays.Add(new(name, kind, symbol, dimensions, elements, ValueSize(kind), lowest, LastFastest: true));
        }

        return arrays;
    }

    private static BasicVariableKind TiKind(byte flags) =>
        (flags & TiString) != 0 ? BasicVariableKind.String : BasicVariableKind.Real;

    private BasicValue TiRead(BasicVariableKind kind, int address)
    {
        if (kind == BasicVariableKind.Function) { return new(0); }
        if (kind == BasicVariableKind.String)
        {
            int text = Word(address);
            byte[] characters = new byte[text == 0 ? 0 : _memory.Read(text - 1)];
            for (int index = 0; index < characters.Length; index++) { characters[index] = _memory.Read(text + index); }
            return BasicValue.Of(characters);
        }

        byte[] number = new byte[TiBasicNumbers.Size];
        for (int index = 0; index < number.Length; index++) { number[index] = _memory.Read(address + index); }
        return new(TiBasicNumbers.ToDouble(number));
    }

    private void TiWrite(BasicVariableKind kind, int address, BasicValue value)
    {
        if (kind == BasicVariableKind.Function) { throw new ArgumentException("A function's value cannot be set."); }
        if (kind != BasicVariableKind.String)
        {
            Store(address, TiBasicNumbers.FromDouble(value.Number));
            return;
        }

        // As AssignValue does: the string there has no owner any more, and an empty one is 0.
        byte[] characters = value.Text ?? [];
        if (characters.Length > byte.MaxValue)
        {
            throw new ArgumentException($"{_dialect.DisplayName}'s strings are up to 255 characters.");
        }

        int place = characters.Length == 0 ? 0 : TiStringSpace(characters.Length);
        int old = Word(address);
        if (old != 0) { BasicProgram.WriteWord(_memory, old - TiStringHeader, 0); }
        if (place != 0)
        {
            Store(place, characters);
            BasicProgram.WriteWord(_memory, place - TiStringHeader, address);
        }

        BasicProgram.WriteWord(_memory, address, place);
    }

    // GetStringSpace: the place for a string's characters below the others, with its lengths around it and no owner.
    private int TiStringSpace(int length)
    {
        int size = length + TiStringOverhead;
        if (!HasRoom())
        {
            TiCollectStrings();
            if (!HasRoom()) { throw new InvalidOperationException("MEMORY FULL: there is no room for the string."); }
        }

        int last = Word(TiBasicDialect.ValueStackLimit);
        int place = last - length;
        _memory.Write(last, (byte)length);
        _memory.Write(place - 1, (byte)length);
        BasicProgram.WriteWord(_memory, place - TiStringHeader, 0);
        BasicProgram.WriteWord(_memory, TiBasicDialect.ValueStackLimit, last - size);
        return place;

        bool HasRoom() =>
            Word(TiBasicDialect.ValueStackLimit) - size > Word(TiBasicDialect.ValueStack) + TiStackRoom;
    }

    // CollectStrings: the strings that something points at move up over the others, from the highest, and what points
    // at each gets its new address.
    private void TiCollectStrings()
    {
        int free = Word(TiBasicDialect.FreeEnd);
        int at = Word(TiBasicDialect.StringTop);
        int limit = Word(TiBasicDialect.ValueStackLimit);
        int to = free;
        while (at > limit)
        {
            int size = _memory.Read(at) + TiStringOverhead;
            int start = at - size + 1;
            int owner = Word(start);
            at -= size;
            if (owner == 0) { continue; }
            for (int index = size - 1; index >= 0; index--)
            {
                _memory.Write(to - size + 1 + index, _memory.Read(start + index));
            }

            to -= size;
            BasicProgram.WriteWord(_memory, owner, to + 1 + TiStringHeader);
        }

        BasicProgram.WriteWord(_memory, TiBasicDialect.StringTop, free);
        BasicProgram.WriteWord(_memory, TiBasicDialect.ValueStackLimit, to);
    }

    private List<BasicLoop> TiLoops(int item)
    {
        List<BasicLoop> loops = [];
        int bottom = Word(TiValueStackBase);
        while (item > bottom && item < TiVideoMemory && loops.Count < MaximumEntries)
        {
            byte mark = _memory.Read(item + 2);

            // The loops under a CALL are its caller's, whose variables the subprogram can't name.
            if (TiExtended && mark == TiCallMark) { break; }
            if (mark != TiLoopMark)
            {
                item -= TiStackItem;
                continue;
            }

            int size = (TiExtended ? 4 : 3) * TiStackItem;

            // FOR starts with three of the variable's item, in whose places the limit and the step go: after an error
            // in either the step's place still has it, and that is no loop. Extended BASIC marks the variable's first,
            // over copies of it: one is where the line's place goes when the loop starts.
            bool unfinished = TiExtended
                ? Word(item - TiStackItem) == Word(item)
                : _memory.Read(item - TiStackItem + 2) == TiLoopMark;

            if (unfinished)
            {
                item -= size;
                continue;
            }

            // Extended BASIC has an item more under the variable's: the line's place in the table, and the text's.
            int step = item - size + (2 * TiStackItem);
            int line = TiExtended ? Word(Word(item - TiStackItem) - 2) & TiLineNumber : Word(Word(item + 6) - 2);
            loops.Add(new(
                Word(item + 4),
                TiRead(BasicVariableKind.Real, step).Number,
                TiRead(BasicVariableKind.Real, step - TiStackItem).Number,
                line));

            item -= size;
        }

        return loops;
    }
}
