// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Dmp100Printer
{
    private const int LastCharacterPosition = 79;

    private InputPhase _phase;
    private int _number;
    private bool _isGraphic;
    private bool _isWide;
    private bool _isUnderlined;

    /// <inheritdoc/>
    private protected override void Take(byte value)
    {
        InputPhase phase = _phase;
        _phase = InputPhase.Data;
        switch (phase)
        {
            case InputPhase.Data:
                TakeData(value);
                break;
            case InputPhase.Escape:
                if (value == 0x10) { _phase = InputPhase.DotHigh; }
                else { TakeData(value); }
                break;
            case InputPhase.Tens:
                _number = Digit(value) * 10;
                _phase = InputPhase.Ones;
                break;
            case InputPhase.Ones:
                MoveTo((_number + Digit(value)) * CharacterColumns, LastCharacterPosition * CharacterColumns);
                break;
            case InputPhase.DotHigh:
                _number = value << 8;
                _phase = InputPhase.DotLow;
                break;
            case InputPhase.DotLow:
                MoveTo(_number + value, LineColumns - 1);
                break;
            case InputPhase.Count:
                // 0 is 256 (operation manual, "Repeat Code").
                _number = value == 0 ? 256 : value;
                _phase = InputPhase.Pattern;
                break;
            case InputPhase.Pattern:
                if (value < 0x80)
                {
                    TakeData(value);
                    break;
                }

                for (int count = 0; count < _number; count++)
                {
                    TakeData(value);
                }

                break;
        }

        // Something that isn't a digit makes the position too large.
        static int Digit(byte value) => value is >= (byte)'0' and <= (byte)'9' ? value - '0' : 1000;
    }

    private void TakeData(byte value)
    {
        switch (value)
        {
            case 0x0A or 0x0D:
                PrintLine();
                FeedLine();
                break;
            case 0x0E:
                _isUnderlined = false;
                break;
            case 0x0F:
                _isUnderlined = true;
                break;
            case 0x10:
                _phase = InputPhase.Tens;
                break;
            case 0x12:
                _isGraphic = true;
                break;
            case 0x1A:
                PrintLine();
                GoBack(steps: 0);
                break;
            case 0x1B:
                _phase = InputPhase.Escape;
                break;
            case 0x1C:
                _phase = InputPhase.Count;
                break;
            case 0x1E:
                _isGraphic = false;
                _isWide = false;
                break;
            case 0x1F:
                _isGraphic = false;
                _isWide = true;
                break;
            case >= 0x80 when _isGraphic:
                AddPicture(value);
                break;
            case >= 0x20 and < 0x80 when !_isGraphic:
                AddCharacter(value);
                break;
        }
    }

    // Positions count from the line's start; one past the last is ignored (operation manual, "Some Programming Notes").
    private void MoveTo(int column, int last)
    {
        if (column <= last) { _column = column; }
    }
}
