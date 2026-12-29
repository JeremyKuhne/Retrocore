// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class FxPrinter
{
    // A character that a program makes has an attribute and then 11 columns.
    private const int DefinitionLength = 12;

    // The degree sign of the extended graphics has more space than the other one (FX-850 manual, B-5).
    private const int DegreeCode = 0xF8;
    private const int DegreeWidth = 11;

    // The one character that the FX-850 has at the codes from 0 to 31, with the extended graphics (B-7).
    private const int SectionCode = 0x15;

    private readonly Dictionary<int, EpsonCharacter> _definitions = [];
    private readonly byte[] _definition = new byte[DefinitionLength];
    private int _definitionCount;
    private int _definedCode;
    private int _lastDefinedCode;
    private bool _printsDefinitions;

    // The typeface that ESC : copied, or null when it copied none.
    private FxTypeface? _copiedTypeface;

    private void Define(byte value)
    {
        _definition[_definitionCount++] = value;
        if (_definitionCount < DefinitionLength)
        {
            return;
        }

        // The attribute's highest bit is for the head's top eight pins and not the lower ones, and the others for the
        // first and the last column of a proportional character.
        int attribute = _definition[0];
        ushort[] columns = new ushort[DefinitionLength - 1];
        for (int column = 0; column < columns.Length; column++)
        {
            columns[column] = (ushort)(Pins(_definition[column + 1]) << (attribute >= 0x80 ? 0 : 1));
        }

        int start = attribute >> 4 & 7;
        _definitions[_definedCode] = new(DefinedSymbol(_definedCode), columns, IsItalicCode(_definedCode))
        {
            Start = start,
            Width = Math.Max(1, (attribute & 0x0F) + 1 - start)
        };

        _definitionCount = 0;
        if (_definedCode++ == _lastDefinedCode) { _phase = InputPhase.Text; }
    }

    // What a code prints. Of the characters that a program made, one that it didn't is a blank, unless it had the
    // printer's own copied first. ESC 4 slants them too (ESC/P Reference Manual, ESC &).
    private EpsonCharacter Character(int code)
    {
        if (_printsDefinitions)
        {
            if (_definitions.TryGetValue(Location(code), out EpsonCharacter? defined))
            {
                defined = Printed(defined);
                if (_isItalic) { defined = FxFont.Italicize(defined); }
                return _isQuality ? FxFont.Enhance(defined) : defined;
            }

            if (_copiedTypeface is null)
            {
                return FxFont.Get(' ', isItalic: false, FxTypeface.Draft, IsFx850);
            }
        }

        EpsonCharacter character = FxFont.Get(Symbol(code), _isItalic || IsItalicCode(code), Typeface, IsFx850);
        if (code != DegreeCode || !_hasExtendedGraphics)
        {
            return character;
        }

        return new(character.Unicode, character.Columns, character.IsItalic)
        {
            SecondColumns = character.SecondColumns,
            SmallColumns = character.SmallColumns,
            Start = character.Start,
            Width = DegreeWidth
        };
    }

    // The columns of a program's character that are printed. A proportional one's others aren't, and in draft a pin
    // can't strike in one column after another.
    private EpsonCharacter Printed(EpsonCharacter character)
    {
        ushort[] columns = [.. character.Columns];
        int last = 0;
        for (int column = 0; column < columns.Length; column++)
        {
            bool isOutside = column < character.Start || column >= character.Start + character.Width;
            if (IsProportional && isOutside) { columns[column] = 0; }
            if (!_isQuality) { columns[column] &= (ushort)~last; }
            last = columns[column];
        }

        return new(character.Unicode, columns, character.IsItalic) { Start = character.Start, Width = character.Width };
    }

    // Where the FX-80 keeps what a code prints: the characters of other languages are those from 0 to 31 (volume 1,
    // chapter 15).
    private int Location(int code)
    {
        char symbol = FxFont.Symbol(code & 0x7F, _language);
        return IsFx850 || symbol == FxFont.Symbol(code & 0x7F, language: 0)
            ? code
            : (code & 0x80) | FxFont.InternationalCode(symbol);
    }

    // What a program's character is taken for in a document. Where the FX-850 has none it is the FX-80's, so that it
    // isn't a blank.
    private char DefinedSymbol(int code)
    {
        char symbol = Symbol(code);
        if (symbol == ' ' && (code & 0x7F) != ' ') { symbol = FxFont.Symbol(code & 0x7F, language: 0); }
        return symbol == FxFont.SlashedZero ? '0' : symbol;
    }

    private bool IsItalicCode(int code) => code >= 0x80 && !_hasExtendedGraphics;

    private char Symbol(int code)
    {
        if (code >= 0x80 && _hasExtendedGraphics)
        {
            return FxFont.ExtendedGraphics[code - 0x80];
        }

        if (IsFx850 && (code & 0x7F) is < 0x20 or 0x7F)
        {
            return code == SectionCode && _hasExtendedGraphics ? '§' : ' ';
        }

        return FxFont.Symbol(code & 0x7F, _language);
    }

    // The head's pins from a byte whose highest bit is the top one's.
    private static int Pins(int value)
    {
        int pins = 0;
        for (int pin = 0; pin < 8; pin++)
        {
            if ((value & (0x80 >> pin)) != 0) { pins |= 1 << pin; }
        }

        return pins;
    }
}
