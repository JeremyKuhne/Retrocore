// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Tests;

/// <summary>
///  A Commodore's screen codes, each drawn as its own number: letters from $00 and graphics from $40, both again reversed
///  from $80.
/// </summary>
internal sealed class NumberedCharacterSet : ICharacterSet
{
    /// <inheritdoc/>
    public int CharacterWidth => 8;

    /// <inheritdoc/>
    public int CharacterHeight => 1;

    /// <inheritdoc/>
    public bool IsLit(byte code, int line, int pixel, bool flashed) => (code & (0x80 >> pixel)) != 0;

    /// <inheritdoc/>
    public char Character(byte code) => (code & 0x7F) switch
    {
        < 0x20 => (char)((code & 0x7F) + 0x40),
        < 0x40 => (char)(code & 0x7F),
        _ => '\0'
    };
}
