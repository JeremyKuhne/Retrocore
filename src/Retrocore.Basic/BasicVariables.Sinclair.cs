// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

// Spectrum BASIC's and ZX81 BASIC's variables: from VARS up to a byte of $80, each starting with its name's first letter in bits 4 to 0
// and its kind in bits 7 to 5. A string is its length and its text, so that one that changes moves all that follows.
public sealed partial class BasicVariables
{
    private const int SinclairKind = 0xE0;
    private const int SinclairString = 0x40;
    private const int SinclairNumberVariable = 0x60;
    private const int SinclairArray = 0x80;
    private const int SinclairLongName = 0xA0;
    private const int SinclairStringArray = 0xC0;
    private const int SinclairLoop = 0xE0;
    private const int SinclairLetter = 0x1F;

    private const string SinclairNoRoom = "4 Out of memory: there is no room for the variable.";

    private SinclairBasicDialect? Sinclair => _dialect as SinclairBasicDialect;

    private SinclairBasicDialect SinclairWords => (SinclairBasicDialect)_dialect;

    private SinclairLayout SinclairPlaces => SinclairWords.Layout;

    // The variables: each kind, name, first byte and what comes after the name.
    private List<(int Kind, string Name, int Address, int Data)> SinclairEntries()
    {
        List<(int, string, int, int)> entries = [];
        int at = Word(SinclairPlaces.Variables);
        int end = Word(SinclairPlaces.EditLine);
        while (at < end && entries.Count < MaximumEntries && _memory.Read(at) is not SinclairBasicDialect.VariablesEnd and byte first)
        {
            int kind = first & SinclairKind;
            string name = SinclairWords.VariableName(((char)('@' + ((first - SinclairWords.LetterOffset) & SinclairLetter))).ToString());
            int data = at + 1;
            if (kind == SinclairLongName)
            {
                // The last letter has bit 7 set.
                byte letter;
                do
                {
                    letter = _memory.Read(data++);
                    name += (char)SinclairWords.FromMachine((byte)(letter & ~High));
                }
                while ((letter & High) == 0 && data < end);
            }

            // One that isn't as the ROM makes them ends the list.
            int size = kind switch
            {
                SinclairString or SinclairArray or SinclairStringArray => 2 + Word(data),
                SinclairNumberVariable or SinclairLongName => SpectrumNumber.Size,
                SinclairLoop => SinclairPlaces.LoopSize,
                _ => 0
            };

            if (size == 0 || data + size > end) { break; }
            entries.Add((kind, kind is SinclairString or SinclairStringArray ? name + "$" : name, at, data));
            at = data + size;
        }

        return entries;
    }

    // An array's dimensions, which follow its size and their count.
    private int[] SinclairDimensions(int data)
    {
        int[] dimensions = new int[_memory.Read(data + 2)];
        for (int index = 0; index < dimensions.Length; index++) { dimensions[index] = Word(data + 3 + (2 * index)); }
        return dimensions;
    }

    // The numbers and strings. DIM a$(10) makes a string of a fixed length, which has no subscripts.
    private List<BasicVariable> SinclairSimple()
    {
        List<BasicVariable> variables = [];
        foreach ((int kind, string name, int address, int data) in SinclairEntries())
        {
            if (kind == SinclairStringArray && SinclairDimensions(data).Length == 1)
            {
                variables.Add(new(name, BasicVariableKind.String, address, data + 5));
            }
            else if (kind is not (SinclairArray or SinclairStringArray))
            {
                variables.Add(new(name, kind == SinclairString ? BasicVariableKind.String : BasicVariableKind.Real, address, data));
            }
        }

        return variables;
    }

    // The arrays. The last dimension of one of strings is their length.
    private List<BasicArray> SinclairArrays()
    {
        List<BasicArray> arrays = [];
        foreach ((int kind, string name, int address, int data) in SinclairEntries())
        {
            if (kind is not (SinclairArray or SinclairStringArray)) { continue; }
            int[] dimensions = SinclairDimensions(data);
            bool strings = kind == SinclairStringArray;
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
    private (int Text, int Length, bool Fixed) SinclairStringAt(int address)
    {
        foreach ((int kind, _, _, int data) in SinclairEntries())
        {
            if (kind == SinclairString && address == data) { return (data + 2, Word(data), false); }
            if (kind == SinclairStringArray && address > data && address < data + 2 + Word(data))
            {
                int[] dimensions = SinclairDimensions(data);
                return (address, dimensions.Length == 0 ? 0 : dimensions[^1], true);
            }
        }

        return (address, 0, true);
    }

    /// <summary>
    ///  Gets whether the Spectrum BASIC or ZX81 BASIC string at an address keeps its length, as one that DIM made does.
    /// </summary>
    /// <param name="address">The string's address.</param>
    /// <returns>Whether it does.</returns>
    internal bool IsFixedSinclairString(int address) => SinclairStringAt(address).Fixed;

    private BasicValue SinclairRead(BasicVariableKind kind, int address)
    {
        if (kind != BasicVariableKind.String)
        {
            return new(SinclairWords.ReadNumber(SinclairBytes(address, SpectrumNumber.Size)).Value);
        }

        (int text, int length, _) = SinclairStringAt(address);
        return BasicValue.Of(SinclairWords.FromMachineText(SinclairBytes(text, length)));
    }

    private byte[] SinclairBytes(int address, int length)
    {
        byte[] bytes = new byte[length];
        for (int index = 0; index < length; index++) { bytes[index] = _memory.Read((address + index) & 0xFFFF); }
        return bytes;
    }

    // A number in its five bytes; or a string, for one of a fixed length cut or filled with spaces, as LET does.
    private void SinclairWrite(BasicVariableKind kind, int address, BasicValue value)
    {
        if (kind != BasicVariableKind.String)
        {
            Store(address, SinclairWords.NumberBytes(value.Number));
            return;
        }

        byte[] text = SinclairWords.ToMachineText(value.Text ?? []);
        (int place, int length, bool isFixed) = SinclairStringAt(address);
        if (isFixed)
        {
            byte[] padded = new byte[length];
            padded.AsSpan().Fill(SinclairWords.ToMachine((byte)' '));
            text.AsSpan(0, Math.Min(text.Length, length)).CopyTo(padded);
            Store(place, padded);
            return;
        }

        if (text.Length != length) { SinclairMove(place + length, text.Length - length); }
        BasicProgram.WriteWord(_memory, address, text.Length);
        Store(place, text);
    }

    // Moves what is from a place up to the calculator's stack's end, with the pointers to it, as the ROM's MakeRoom and
    // Reclaim do. A pointer to the place itself stays, as VARS does when there are no variables yet.
    private void SinclairMove(int place, int distance)
    {
        int end = Word(SinclairPlaces.CalculatorTop);
        if (end + distance + SinclairPlaces.StackRoom > Word(SinclairPlaces.ErrorStack))
        {
            throw new InvalidOperationException(SinclairNoRoom);
        }

        byte[] moved = SinclairBytes(place, end - place);
        for (int index = 0; index < SinclairPlaces.PointerCount; index++)
        {
            int pointer = SinclairPlaces.FirstPointer + (2 * index);
            int target = Word(pointer);
            if (target > place) { BasicProgram.WriteWord(_memory, pointer, target + distance); }
        }

        Store(place + distance, moved);
    }

    // Makes a variable at the end of the others, as LET does: a number, or a string with a name of one letter.
    private BasicVariable SinclairCreate(string name)
    {
        string plain = SinclairWords.VariableName(name);
        bool isString = plain.EndsWith('$');
        string letters = isString ? plain[..^1] : plain;
        if (letters.Length == 0
            || !char.IsAsciiLetter(letters[0])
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

        byte letter = (byte)((letters[0] + SinclairWords.LetterOffset) & SinclairLetter);
        List<byte> bytes = [];
        if (isString) { bytes.AddRange([(byte)(SinclairString | letter), 0, 0]); }
        else if (letters.Length == 1) { bytes.AddRange([(byte)(SinclairNumberVariable | letter), 0, 0, 0, 0, 0]); }
        else
        {
            bytes.Add((byte)(SinclairLongName | letter));
            bytes.AddRange(letters[1..].Select(character => SinclairWords.ToMachine((byte)character)));
            bytes[^1] |= High;
            bytes.AddRange(new byte[SpectrumNumber.Size]);
        }

        int place = Word(SinclairPlaces.EditLine) - 1;
        SinclairMove(place, bytes.Count);
        Store(place, [.. bytes]);
        return Find(plain) ?? throw new InvalidOperationException($"'{name}' was not made.");
    }

    // The FOR loops: every variable that a FOR has made, as one stays a loop's when the loop is done.
    private List<BasicLoop> SinclairLoops()
    {
        List<BasicLoop> loops = [];
        foreach ((int kind, _, _, int data) in SinclairEntries())
        {
            if (kind != SinclairLoop) { continue; }
            double limit = SinclairRead(BasicVariableKind.Real, data + SpectrumNumber.Size).Number;
            double step = SinclairRead(BasicVariableKind.Real, data + (2 * SpectrumNumber.Size)).Number;
            loops.Add(new(data, step, limit, Word(data + (3 * SpectrumNumber.Size)) - SinclairPlaces.LoopLineOffset));
        }

        return loops;
    }
}
