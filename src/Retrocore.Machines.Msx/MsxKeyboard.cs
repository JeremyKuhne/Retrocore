// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  The MSX's keyboard matrix: ten rows of eight keys on the SVI-728 and eleven on the NMS 8250, a row at a time selected
///  by the 8255's port C and read on its port B, where a key that is down is 0.
/// </summary>
/// <remarks>
///  <para>
///   The keys held (<see cref="SetKey"/>) and the one being typed (<see cref="MsxTyping"/>) are kept apart, so typing
///   doesn't let go of a key the user holds. The model has no ghost keys.
///  </para>
///  <para>
///   The two differ in the keypad: the SVI-728's digits, comma and point are the main keyboard's keys, wired in parallel,
///   and the NMS 8250's keypad has rows 9 and 10 to itself (keyboard layout /00 of its service manual, PDF page 26).
///  </para>
/// </remarks>
/// <param name="model">The MSX.</param>
public sealed class MsxKeyboard(MsxModel model)
{
    // Keys down, a bit each: the user's, and those being typed.
    private readonly byte[] _held = new byte[16];
    private readonly byte[] _typed = new byte[16];

    /// <summary>
    ///  Presses or lets go of a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    public void SetKey(MsxKey key, bool down) => Set(_held, key, down);

    /// <summary>
    ///  Gets whether a key is down, held or typed.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is down.</returns>
    public bool IsDown(MsxKey key)
    {
        int place = Place(key);
        return (Read(place >> 4) & (1 << (place & 7))) == 0;
    }

    /// <summary>
    ///  Lets go of every key held.
    /// </summary>
    public void ReleaseAll() => Array.Clear(_held);

    /// <summary>
    ///  Reads a row.
    /// </summary>
    /// <param name="row">The row, 0 to 15.</param>
    /// <returns>The columns, 0 for a key that is down.</returns>
    public byte Read(int row) => (byte)~(_held[row & 15] | _typed[row & 15]);

    /// <summary>
    ///  Presses or lets go of a key being typed.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    internal void SetTyped(MsxKey key, bool down) => Set(_typed, key, down);

    private void Set(byte[] rows, MsxKey key, bool down)
    {
        int place = Place(key);
        int bit = 1 << (place & 7);
        ref byte row = ref rows[place >> 4];
        row = (byte)(down ? row | bit : row & ~bit);
    }

    // A key's row, times 16, and column.
    private int Place(MsxKey key)
    {
        if (key < MsxKey.KeypadPlus) { return (int)key; }
        int digit = key - MsxKey.Keypad0;
        if (model == MsxModel.Svi728)
        {
            return key switch
            {
                MsxKey.KeypadComma => (int)MsxKey.Comma,
                MsxKey.KeypadPeriod => (int)MsxKey.Period,
                >= MsxKey.Keypad0 => ((digit >> 3) << 4) | (digit & 7),
                _ => (int)key
            };
        }

        // Rows 9, "* + / 0 1 2 3 4", and 10, "5 6 7 8 9 - , .".
        return key switch
        {
            MsxKey.KeypadMultiply => 0x90,
            MsxKey.KeypadPlus => 0x91,
            MsxKey.KeypadDivide => 0x92,
            MsxKey.KeypadMinus => 0xA5,
            MsxKey.KeypadComma => 0xA6,
            MsxKey.KeypadPeriod => 0xA7,
            _ => digit < 5 ? 0x93 + digit : 0xA0 + digit - 5
        };
    }
}
