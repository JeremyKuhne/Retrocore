// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Hosting;

/// <summary>
///  The 64's characters as the debugger draws and reads them.
/// </summary>
/// <remarks>
///  <para>
///   The dots come from wherever the VIC-II fetches them now, the character ROM or RAM. Text reads as the character
///   ROM's upper-case and graphics set or, with the VIC-II pointed at the second 2K of a character set (the ROM's
///   lower-case set, at <c>$1800</c> in its bank), as that set. Codes from <c>$80</c> are the reversed copies of those
///   below them.
///  </para>
/// </remarks>
/// <param name="machine">The machine.</param>
internal sealed class C64CharacterSet(C64Machine machine) : ICharacterSet
{
    /// <inheritdoc/>
    public int CharacterWidth => 8;

    /// <inheritdoc/>
    public int CharacterHeight => 8;

    // The lower-case set: the second half of the character ROM, which SHIFT with the Commodore key chooses.
    private bool Lowercase => (machine.Vic.CharacterAddress & 0x0800) != 0;

    /// <inheritdoc/>
    public bool IsLit(byte code, int line, int pixel, bool flashed)
    {
        int address = machine.Vic.CharacterAddress + (code * 8) + (line & 7);
        byte dots = ((IVicIIMemory)machine.Bus).Fetch(address);
        return (dots & (0x80 >> pixel)) != 0;
    }

    /// <inheritdoc/>
    public char Character(byte code)
    {
        int value = code & 0x7F;
        if (Lowercase)
        {
            return value switch
            {
                0 => '@',
                >= 1 and <= 26 => (char)('a' + value - 1),
                >= 0x1B and < 0x20 => "[\\]^_"[value - 0x1B],
                < 0x40 => (char)value,
                >= 0x41 and <= 0x5A => (char)('A' + value - 0x41),
                _ => '\0'
            };
        }

        return value switch
        {
            < 0x20 => (char)(value + 0x40),
            < 0x40 => (char)value,
            _ => '\0'
        };
    }
}
