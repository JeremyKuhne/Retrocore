// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Touki.Text;

namespace Retrocore.Hosting;

/// <summary>
///  Reads the dictionary of a Jupiter Ace's FORTH: the words, and what the lists that <c>:</c> makes hold.
/// </summary>
/// <remarks>
///  <para>
///   The ROM's source describes a word's parts (<c>Interpreter.asm</c>), and the names here are its. A word that a
///   compiling word such as <c>IF</c> puts in a list has no header; the way to the compiling word's name is before it,
///   with how many bytes it has as operands.
///  </para>
/// </remarks>
internal sealed class JupiterAceDictionary
{
    // Bit 7 is set in a name's last character.
    private const byte Last = 0x80;
    private const byte LengthMask = 0x3F;

    // A word's fields after its name: in RAM its length, then the link and the name's length.
    private const int LinkSize = 3;
    private const int LengthSize = 2;
    private const int LengthFollows = 0xFF;

    // The way to a compiling word's name is negative, and this where there is none.
    private const ushort Backwards = 0x8000;
    private const ushort NoWord = 0xFFFF;

    // The ROM's words have no length field.
    private const int RomEnd = 0x2000;

    // An exponent of 0, and the number's sign beside it.
    private const int FloatBias = 0x40;
    private const byte Negative = 0x80;

    private readonly Func<uint, byte> _peek;
    private readonly ushort _firstWord;
    private readonly ushort _dictionaryEnd;
    private readonly ushort _list;
    private readonly ushort _defining;
    private readonly ushort _compiling;
    private readonly ushort _number;
    private readonly ushort _float;
    private readonly ushort _byte;
    private readonly ushort _structure;
    private readonly ushort _vocabulary;
    private readonly ushort _text;
    private readonly ushort _comment;
    private readonly HashSet<ushort> _jumps;

    // The names of the ROM's words by their code fields.
    private readonly Dictionary<ushort, string> _rom = [];

    /// <summary>
    ///  Creates the reader.
    /// </summary>
    /// <param name="peek">Reads a byte of memory without side effects.</param>
    /// <param name="symbols">The symbols of the ROM's source.</param>
    /// <param name="labels">The source's labels, which name the ROM's words that have no name in FORTH.</param>
    internal JupiterAceDictionary(
        Func<uint, byte> peek,
        IReadOnlyDictionary<string, long> symbols,
        IEnumerable<(string Name, long Value)> labels)
    {
        _peek = peek;
        _firstWord = Symbol("FirstWord");
        _dictionaryEnd = Symbol("DictionaryEnd");
        _list = Symbol("ListCode");
        _defining = Symbol("DefiningCode");
        _compiling = Symbol("CompilingCode");
        _number = Symbol("PushNumber");
        _float = Symbol("PushFloat");
        _byte = Symbol("PushByte");
        _structure = Symbol("CheckStructure");
        _vocabulary = Symbol("SetContext");
        _text = Symbol("PrintText");
        _comment = Symbol("SkipComment");
        _jumps =
        [
            Symbol("IfJump"),
            Symbol("ElseJump"),
            Symbol("WhileJump"),
            Symbol("RepeatJump"),
            Symbol("UntilJump"),
            Symbol("LoopEnd"),
            Symbol("AddLoopEnd")
        ];

        foreach ((string name, long value) in labels)
        {
            if (value < _firstWord && !name.Contains("::", StringComparison.Ordinal))
            {
                _rom.TryAdd((ushort)value, name);
            }
        }

        // `FORTH` is the vocabulary that the ROM puts in RAM, before the first word.
        _rom[Symbol("Zero")] = "0";
        _rom[(ushort)(Symbol("ForthVocabulary") - 2)] = "FORTH";
        ushort length = Symbol("LastWord");
        while (length != 0)
        {
            int size = Peek(length) & LengthMask;
            _rom[(ushort)(length + 1)] = Text(length - LengthSize - size, size);
            length = Word(length - LengthSize);
        }

        ushort Symbol(string name) => (ushort)symbols[name];
    }

    /// <summary>
    ///  Gets the words in RAM, from the first made to the newest.
    /// </summary>
    /// <returns>The words, up to one that isn't finished.</returns>
    internal IEnumerable<JupiterAceWord> Words()
    {
        int end = Word(_dictionaryEnd);
        for (int start = _firstWord; start < end;)
        {
            int size = 1;
            while ((Peek(start + size - 1) & Last) == 0)
            {
                if (++size > LengthMask) { yield break; }
            }

            // The length counts from its own address, and the newest word doesn't have it yet.
            int field = start + size;
            int code = field + LengthSize + LinkSize;
            int length = Word(field);
            int next = length == 0 ? end : field + length;
            if (next < code + 2 || next > end) { yield break; }
            yield return new(Text(start, size), (ushort)start, (ushort)code, (ushort)next);
            start = next;
        }
    }

    /// <summary>
    ///  Finds the word in RAM that an address is in.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The word, or null.</returns>
    internal JupiterAceWord? WordAt(uint address)
    {
        if (address < _firstWord || address >= Word(_dictionaryEnd)) { return null; }
        foreach (JupiterAceWord word in Words())
        {
            if (address >= word.Start && address < word.End) { return word; }
        }

        return null;
    }

    /// <summary>
    ///  Gets where a word has a list of others, if it has one.
    /// </summary>
    /// <param name="word">The word.</param>
    /// <returns>
    ///  Where the list starts: what <c>:</c> made is one, and what <c>DEFINER</c> and <c>COMPILER</c> made has one
    ///  after a cell for what its own words run. Null for the others, which have data.
    /// </returns>
    internal ushort? ListStart(in JupiterAceWord word)
    {
        ushort code = Word(word.Code);
        if (code == _list) { return word.Parameters; }
        return code == _defining || code == _compiling ? (ushort)(word.Parameters + 2) : null;
    }

    /// <summary>
    ///  Gets the size in a list of the word at an address, with its operands.
    /// </summary>
    /// <param name="address">The address in the list.</param>
    /// <returns>The bytes.</returns>
    internal int CellSize(uint address)
    {
        ushort word = Word((int)address);
        if (word == _number) { return 4; }
        if (word == _float) { return 6; }
        if (word == _structure) { return 3; }
        if (NameBefore(word) is null) { return 2; }
        int operands = Peek(word - 3);
        return operands == LengthFollows ? 4 + Word((int)address + 2) : 2 + operands;
    }

    /// <summary>
    ///  Writes what is at an address as FORTH has it: a word of a list with its operands, or a word's header.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="available">The bytes there are from the address on.</param>
    /// <returns>The bytes that it takes, and its text.</returns>
    internal (int Size, string Text) Disassemble(uint address, int available)
    {
        if (WordAt(address) is { } within)
        {
            if (address == within.Start)
            {
                return (Math.Min(within.Parameters - within.Start, available), $"{Maker(within)} {within.Name}");
            }

            if (ListStart(within) is not { } list || !IsCell(list, address))
            {
                return (1, $"${Peek((int)address):X2} C,");
            }
        }

        if (available < 2) { return (1, $"${Peek((int)address):X2} C,"); }
        ushort word = Word((int)address);
        int operand = (int)address + 2;
        int size = CellSize(address);
        if (size > available) { return (2, Name(word) ?? $"${word:X4} ,"); }
        if (word == _number) { return (size, ((short)Word(operand)).ToString(CultureInfo.InvariantCulture)); }
        if (word == _float) { return (size, Float(operand)); }
        if (word == _byte) { return (size, $"ASCII {Character(Peek(operand))}"); }
        string? name = Name(word);
        if (word == _text) { return (size, $"{name} {Text(operand + 2, size - 4)}\""); }
        if (word == _comment) { return (size, $"{name} {Text(operand + 2, size - 4)})"); }
        if (name is null) { return (2, $"${word:X4} ,"); }

        // A jump's distance counts from the operand's second byte.
        if (_jumps.Contains(word)) { return (size, $"{name} ${(ushort)(operand + 1 + Word(operand)):X4}"); }
        using ValueStringBuilder text = new(stackalloc char[64]);
        text.Append(name);
        for (int index = 2; index < size; index++) { text.Append($" ${Peek((int)address + index):X2}"); }
        return (size, text.ToString());
    }

    /// <summary>
    ///  Gets the name that a word has in a list: its own, or that of the compiling word that puts it there.
    /// </summary>
    /// <param name="word">The word.</param>
    /// <returns>The name, or null when there is none. The rest of the ROM has the names of its source.</returns>
    internal string? Name(ushort word)
    {
        if (NameBefore(word) is { } before) { return before; }
        if (_rom.TryGetValue(word, out string? name)) { return name; }
        return WordAt(word) is { } found && found.Code == word ? found.Name : null;
    }

    // Whether a word of a list starts at an address, and not what one has after it.
    private bool IsCell(uint list, uint address)
    {
        while (list < address) { list += (uint)CellSize(list); }
        return list == address;
    }

    // The defining word that made a word, by the way to its name before the word's code.
    private string Maker(in JupiterAceWord word)
    {
        ushort code = Word(word.Code);
        return code == _vocabulary ? "VOCABULARY" : NameBefore(code) ?? "CREATE";
    }

    // The name that the two bytes before a word or a word's code lead to, which always is before them. Most of the
    // ROM's words have other code there, so it counts only where a word's header is: one with the length of its name.
    private string? NameBefore(ushort word)
    {
        ushort way = Word(word - 2);
        if (way < Backwards || way == NoWord) { return null; }
        int start = (ushort)(word - 1 + way);
        int size = 1;
        while ((Peek(start + size - 1) & Last) == 0)
        {
            if (++size > LengthMask) { return null; }
        }

        int length = start + size + LinkSize - 1 + (start < RomEnd ? 0 : LengthSize);
        return (Peek(length) & LengthMask) == size ? Text(start, size) : null;
    }

    // Six digits after the point, two to a byte with the highest last, and the exponent of ten.
    private string Float(int address)
    {
        byte exponent = Peek(address + 3);
        int digits = 0;
        for (int index = 2; index >= 0; index--)
        {
            byte pair = Peek(address + index);
            digits = (digits * 100) + ((pair >> 4) * 10) + (pair & 0x0F);
        }

        double value = digits * Math.Pow(10, (exponent & ~Negative) - FloatBias - 6);
        string text = ((exponent & Negative) == 0 ? value : -value).ToString("G6", CultureInfo.InvariantCulture);
        return text.IndexOfAny(['.', 'E']) >= 0 ? text : $"{text}.";
    }

    private string Text(int address, int length) => string.Create(
        length,
        (Dictionary: this, Address: address),
        static (span, from) =>
        {
            for (int index = 0; index < span.Length; index++)
            {
                span[index] = Character(from.Dictionary.Peek(from.Address + index));
            }
        });

    // The character set has the pound sign at ASCII's grave accent, and the copyright sign at DEL.
    private static char Character(byte code) => (code & ~Last) switch
    {
        JupiterAceDebugTarget.Pound => '\u00A3',
        0x7F => '\u00A9',
        < ' ' => '.',
        int value => (char)value
    };

    private byte Peek(int address) => _peek((ushort)address);

    private ushort Word(int address) => (ushort)(Peek(address) | (Peek(address + 1) << 8));
}
