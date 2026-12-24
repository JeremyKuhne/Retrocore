// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Chips;

public sealed partial class GeminiPrinter
{
    private const int LongestMacro = 16;
    private const int FirstDefined = 0x20;
    private const int LastDefined = 0x7E;

    // A definition's bytes: the code, the drop and nine columns.
    private const int DefinitionLength = 11;
    private const int DefinedDrop = 2;

    private readonly List<byte> _macro = [];
    private readonly List<byte> _definition = [];

    // The characters that the computer has defined, or copied; the others print nothing (chapter 8).
    private readonly EpsonCharacter?[] _defined = new EpsonCharacter?[LastDefined - FirstDefined + 1];

    private static readonly EpsonCharacter s_blank = new(' ', [], isItalic: false);

    private bool _isInMacro;
    private bool _usesDefinitions;

    private void AddToMacro(byte value)
    {
        if ((value & 0x7F) == 0x1E) { _phase = InputPhase.Text; }
        else if (_macro.Count < LongestMacro) { _macro.Add(value); }
    }

    // A macro in a macro does nothing, or it would go on for ever.
    private void RunMacro()
    {
        if (!_isInMacro)
        {
            _isInMacro = true;
            foreach (byte value in _macro.ToArray()) { Act(value); }
            _isInMacro = false;
        }
    }

    private void CopyCharacters()
    {
        for (int code = FirstDefined; code <= LastDefined; code++)
        {
            _defined[code - FirstDefined] = GeminiFont.Character((byte)code, _country, isItalic: false);
        }
    }

    private void AddToDefinition(byte value)
    {
        _definition.Add(value);
        if (_definition.Count < DefinitionLength)
        {
            return;
        }

        _phase = InputPhase.Text;
        byte code = _definition[0];
        if (code is < FirstDefined or > LastDefined)
        {
            return;
        }

        // A pin can't strike in two columns side by side, which are half a dot apart.
        int drop = (_definition[1] & 1) != 0 ? DefinedDrop : 0;
        ushort[] columns = new ushort[DefinitionLength - 2];
        int before = 0;
        for (int column = 0; column < columns.Length; column++)
        {
            before = _definition[column + 2] & 0x7F & ~before;
            columns[column] = (ushort)(before << drop);
        }

        _defined[code - FirstDefined] = new((char)code, columns, isItalic: false) { Drop = drop };
    }

    // The special characters from 160 on can't be defined.
    private EpsonCharacter? Defined(byte code, EpsonCharacter? own) =>
        code <= LastDefined && own is not null
            ? _defined[code - FirstDefined] ?? s_blank
            : own;

    // Prints the defined characters or the printer's own, on all of the line (chapter 8).
    private void UseDefinitions(bool isOn)
    {
        _usesDefinitions = isOn;
        foreach (ref LineItem item in CollectionsMarshal.AsSpan(_line))
        {
            if (item.Own is { } own) { item = item with { Character = isOn ? Defined(item.Code, own) : own }; }
        }
    }
}
