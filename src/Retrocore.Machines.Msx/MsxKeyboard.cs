// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  The MSX's keyboard matrix: nine rows of eight keys on the CX5M, ten on the SVI-728, eleven on the NMS 8250 and
///  twelve on the FS-A1WX. The 8255's port C selects a row at a time and its port B reads it, where a key that is
///  down is 0.
/// </summary>
/// <remarks>
///  <para>
///   The keys held (<see cref="SetKey"/>) and the one being typed (<see cref="MsxTyping"/>) are kept apart, so typing
///   doesn't let go of a key the user holds. The model has no ghost keys.
///  </para>
///  <para>
///   The Japanese keyboard of the FS-A1WX and the FS-A1ST has a twelfth row with two keys for its built-in programs,
///   <see cref="MsxKey.Execute"/> and <see cref="MsxKey.Cancel"/>. Its characters differ (<see cref="MsxTyping"/>),
///   but <see cref="MsxKey"/>'s places don't.
///  </para>
///  <para>
///   The models differ in the keypad: the CX5M has none (the matrix is on page 27 of its service manual), the
///   SVI-728's digits, comma and point are the main keyboard's keys, wired in parallel, and the MSX2s' has rows 9 and
///   10 to itself (keyboard layout /00 of the NMS 8250's service manual, PDF page 26, and the FS-A1WX's schematic;
///   the FS-A1ST's technical guide, page 26, has the same).
///  </para>
/// </remarks>
/// <param name="model">The MSX.</param>
public sealed class MsxKeyboard(MsxModel model)
{
    // Keys down, a bit each: the user's, and those being typed.
    private readonly byte[] _held = new byte[16];
    private readonly byte[] _typed = new byte[16];

    /// <summary>
    ///  Gets whether the keys' characters are a Japanese keyboard's.
    /// </summary>
    public bool IsJapanese => model is MsxModel.FsA1wx or MsxModel.FsA1st;

    /// <summary>
    ///  Gets whether the model has a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it does.</returns>
    public bool Has(MsxKey key) =>
        Enum.IsDefined(key) && (key switch
        {
            MsxKey.Execute or MsxKey.Cancel => IsJapanese,
            >= MsxKey.KeypadPlus => model != MsxModel.Cx5m,
            _ => true
        });

    /// <summary>
    ///  Presses or lets go of a key.
    /// </summary>
    /// <param name="key">The key, one the model has.</param>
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
                >= MsxKey.Keypad0 and <= MsxKey.Keypad9 => ((digit >> 3) << 4) | (digit & 7),
                _ => (int)key
            };
        }

        // Row 11's two keys, and rows 9, "* + / 0 1 2 3 4", and 10, "5 6 7 8 9 - , .".
        return key switch
        {
            MsxKey.Execute => 0xB1,
            MsxKey.Cancel => 0xB3,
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
