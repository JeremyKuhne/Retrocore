// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

// Spectrum BASIC's variables: from VARS up to a byte of $80, each starting with its name's first letter in bits 4 to 0
// and its kind in bits 7 to 5. A string is its length and its text, so that one that changes moves all that follows.
public sealed partial class BasicVariables
{
    /// <summary>
    ///  The bytes that the ROM keeps free below the machine's stack.
    /// </summary>
    internal const int SpectrumStackRoom = 80;

    private const int SpectrumKind = 0xE0;
    private const int SpectrumString = 0x40;
    private const int SpectrumNumberVariable = 0x60;
    private const int SpectrumArray = 0x80;
    private const int SpectrumLongName = 0xA0;
    private const int SpectrumStringArray = 0xC0;
    private const int SpectrumLoop = 0xE0;
    private const int SpectrumLetter = 0x1F;

    // The bytes of a FOR's variable after its name: the value, the limit, the step, the line and the statement.
    private const int SpectrumLoopSize = 18;

    private const string SpectrumNoRoom = "4 Out of memory: there is no room for the variable.";

    private bool Spectrum => _dialect is SpectrumBasicDialect;

    // The variables: each kind, name, first byte and what comes after the name.
    private List<(int Kind, string Name, int Address, int Data)> SpectrumEntries()
    {
        List<(int, string, int, int)> entries = [];
        int at = Word(SpectrumBasicDialect.Vars);
        int end = Word(SpectrumBasicDialect.EditLine);
        while (at < end && entries.Count < MaximumEntries && _memory.Read(at) is not SpectrumBasicDialect.VariablesEnd and byte first)
        {
            int kind = first & SpectrumKind;
            string name = ((char)('`' + (first & SpectrumLetter))).ToString();
            int data = at + 1;
            if (kind == SpectrumLongName)
            {
                // The last letter has bit 7 set.
                byte letter;
                do
                {
                    letter = _memory.Read(data++);
                    name += (char)(letter & ~High);
                }
                while ((letter & High) == 0 && data < end);
            }

            // One that isn't as the ROM makes them ends the list.
            int size = kind switch
            {
                SpectrumString or SpectrumArray or SpectrumStringArray => 2 + Word(data),
                SpectrumNumberVariable or SpectrumLongName => SpectrumNumber.Size,
                SpectrumLoop => SpectrumLoopSize,
                _ => 0
            };

            if (size == 0 || data + size > end) { break; }
            entries.Add((kind, kind is SpectrumString or SpectrumStringArray ? name + "$" : name, at, data));
            at = data + size;
        }

        return entries;
    }

    // An array's dimensions, which follow its size and their count.
    private int[] SpectrumDimensions(int data)
    {
        int[] dimensions = new int[_memory.Read(data + 2)];
        for (int index = 0; index < dimensions.Length; index++) { dimensions[index] = Word(data + 3 + (2 * index)); }
        return dimensions;
    }

    // The numbers and strings. DIM a$(10) makes a string of a fixed length, which has no subscripts.
    private List<BasicVariable> SpectrumSimple()
    {
        List<BasicVariable> variables = [];
        foreach ((int kind, string name, int address, int data) in SpectrumEntries())
        {
            if (kind == SpectrumStringArray && SpectrumDimensions(data).Length == 1)
            {
                variables.Add(new(name, BasicVariableKind.String, address, data + 5));
            }
            else if (kind is not (SpectrumArray or SpectrumStringArray))
            {
                variables.Add(new(name, kind == SpectrumString ? BasicVariableKind.String : BasicVariableKind.Real, address, data));
            }
        }

        return variables;
    }

    // The arrays. The last dimension of one of strings is their length.
    private List<BasicArray> SpectrumArrays()
    {
        List<BasicArray> arrays = [];
        foreach ((int kind, string name, int address, int data) in SpectrumEntries())
        {
            if (kind is not (SpectrumArray or SpectrumStringArray)) { continue; }
            int[] dimensions = SpectrumDimensions(data);
            bool strings = kind == SpectrumStringArray;
            if (dimensions.Length < (strings ? 2 : 1)) { continue; }
            arrays.Add(new(
                name,
                strings ? BasicVariableKind.String : BasicVariableKind.Real,
                address,
                strings ? dimensions[..^1] : dimensions,
                data + 3 + (2 * dimensions.Length),
                strings ? dimensions[^1] : SpectrumNumber.Size,
                LowerBound: 1,
                LastFastest: true));
        }

        return arrays;
    }

    // Where the string at an address has its text, how long it is, and whether that can change.
    private (int Text, int Length, bool Fixed) SpectrumStringAt(int address)
    {
        foreach ((int kind, _, _, int data) in SpectrumEntries())
        {
            if (kind == SpectrumString && address == data) { return (data + 2, Word(data), false); }
            if (kind == SpectrumStringArray && address > data && address < data + 2 + Word(data))
            {
                int[] dimensions = SpectrumDimensions(data);
                return (address, dimensions.Length == 0 ? 0 : dimensions[^1], true);
            }
        }

        return (address, 0, true);
    }

    /// <summary>
    ///  Gets whether the Spectrum BASIC string at an address keeps its length, as one that DIM made does.
    /// </summary>
    /// <param name="address">The string's address.</param>
    /// <returns>Whether it does.</returns>
    internal bool IsFixedSpectrumString(int address) => SpectrumStringAt(address).Fixed;

    private BasicValue SpectrumRead(BasicVariableKind kind, int address)
    {
        if (kind != BasicVariableKind.String)
        {
            return new(SpectrumNumber.Read(SpectrumBytes(address, SpectrumNumber.Size)).Value);
        }

        (int text, int length, _) = SpectrumStringAt(address);
        return BasicValue.Of(SpectrumBytes(text, length));
    }

    private byte[] SpectrumBytes(int address, int length)
    {
        byte[] bytes = new byte[length];
        for (int index = 0; index < length; index++) { bytes[index] = _memory.Read((address + index) & 0xFFFF); }
        return bytes;
    }

    // A number in its five bytes; or a string, for one of a fixed length cut or filled with spaces, as LET does.
    private void SpectrumWrite(BasicVariableKind kind, int address, BasicValue value)
    {
        if (kind != BasicVariableKind.String)
        {
            Store(address, SpectrumNumber.FromDouble(value.Number).ToBytes());
            return;
        }

        byte[] text = value.Text ?? [];
        (int place, int length, bool isFixed) = SpectrumStringAt(address);
        if (isFixed)
        {
            byte[] padded = new byte[length];
            padded.AsSpan().Fill((byte)' ');
            text.AsSpan(0, Math.Min(text.Length, length)).CopyTo(padded);
            Store(place, padded);
            return;
        }

        if (text.Length != length) { SpectrumMove(place + length, text.Length - length); }
        BasicProgram.WriteWord(_memory, address, text.Length);
        Store(place, text);
    }

    // Moves what is from a place up to the calculator's stack's end, with the pointers to it, as the ROM's MakeRoom and
    // Reclaim do. A pointer to the place itself stays, as VARS does when there are no variables yet.
    private void SpectrumMove(int place, int distance)
    {
        int end = Word(SpectrumBasicDialect.CalculatorTop);
        if (end + distance + SpectrumStackRoom > Word(SpectrumBasicDialect.ErrorStack))
        {
            throw new InvalidOperationException(SpectrumNoRoom);
        }

        byte[] moved = SpectrumBytes(place, end - place);
        for (int index = 0; index < SpectrumBasicDialect.PointerCount; index++)
        {
            int pointer = SpectrumBasicDialect.Vars + (2 * index);
            int target = Word(pointer);
            if (target > place) { BasicProgram.WriteWord(_memory, pointer, target + distance); }
        }

        Store(place + distance, moved);
    }

    // Makes a variable at the end of the others, as LET does: a number, or a string with a name of one letter.
    private BasicVariable SpectrumCreate(string name)
    {
        string plain = SpectrumName(name);
        bool isString = plain.EndsWith('$');
        string letters = isString ? plain[..^1] : plain;
        if (letters.Length == 0
            || !char.IsAsciiLetterLower(letters[0])
            || !letters.All(char.IsAsciiLetterOrDigit)
            || (isString && letters.Length > 1))
        {
            throw new ArgumentException($"'{name}' {BadName}");
        }

        // The ROM finds the array first.
        if (isString && FindArray(plain) is not null)
        {
            throw new InvalidOperationException($"3 Subscript wrong: {plain} is an array of strings.");
        }

        byte letter = (byte)(letters[0] & SpectrumLetter);
        List<byte> bytes = [];
        if (isString) { bytes.AddRange([(byte)(SpectrumString | letter), 0, 0]); }
        else if (letters.Length == 1) { bytes.AddRange([(byte)(SpectrumNumberVariable | letter), 0, 0, 0, 0, 0]); }
        else
        {
            bytes.Add((byte)(SpectrumLongName | letter));
            bytes.AddRange(letters[1..].Select(character => (byte)character));
            bytes[^1] |= High;
            bytes.AddRange(new byte[SpectrumNumber.Size]);
        }

        int place = Word(SpectrumBasicDialect.EditLine) - 1;
        SpectrumMove(place, bytes.Count);
        Store(place, [.. bytes]);
        return Find(plain) ?? throw new InvalidOperationException($"'{name}' was not made.");
    }

    // The FOR loops: every variable that a FOR has made, as one stays a loop's when the loop is done.
    private List<BasicLoop> SpectrumLoops()
    {
        List<BasicLoop> loops = [];
        foreach ((int kind, _, _, int data) in SpectrumEntries())
        {
            if (kind != SpectrumLoop) { continue; }
            double limit = SpectrumRead(BasicVariableKind.Real, data + SpectrumNumber.Size).Number;
            double step = SpectrumRead(BasicVariableKind.Real, data + (2 * SpectrumNumber.Size)).Number;
            loops.Add(new(data, step, limit, Word(data + (3 * SpectrumNumber.Size))));
        }

        return loops;
    }

    /// <summary>
    ///  Gets a name as Spectrum BASIC compares it: in lower case, without spaces.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The other form.</returns>
    internal static string SpectrumName(string name) => string.Concat(name.Where(character => character != ' ')).ToLowerInvariant();
}
