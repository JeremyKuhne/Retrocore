// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Cpc;

/// <summary>
///  The CPC's keyboard matrix: ten rows of eight keys. The 8255's port C selects a row at a time, through a decoder,
///  and the sound chip's port reads it, where a key that is down is 0.
/// </summary>
/// <remarks>
///  <para>
///   The first joystick is most of row 9, and the second is wired across keys of row 6. What is held by
///   <see cref="SetKey"/>, by a joystick and by typing (<see cref="CpcTyping"/>) is kept apart, so none lets go of
///   another's. On the real matrix three keys down at the corners of a rectangle read as the fourth's, too (SOFT 968,
///   3.1); the model has no such ghost keys.
///  </para>
/// </remarks>
public sealed class CpcKeyboard
{
    /// <summary>
    ///  The rows.
    /// </summary>
    public const int Rows = 10;

    private const int FirstJoystickRow = 9;
    private const int SecondJoystickRow = 6;
    private const byte JoystickSwitches = 0x3F;

    // Keys down in each row, a bit each: the user's, and those being typed.
    private readonly byte[] _held = new byte[Rows];
    private readonly byte[] _typed = new byte[Rows];
    private readonly CpcJoystick[] _joysticks = new CpcJoystick[2];

    /// <summary>
    ///  Presses or lets go of a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="key"/> isn't a key.</exception>
    public void SetKey(CpcKey key, bool down) => Set(_held, key, down);

    /// <summary>
    ///  Gets whether a key is down, whoever presses it.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is down.</returns>
    public bool IsDown(CpcKey key) => (Read((int)key >> 3) & (1 << ((int)key & 7))) == 0;

    /// <summary>
    ///  Lets go of every key <see cref="SetKey"/> holds.
    /// </summary>
    public void ReleaseAll() => Array.Clear(_held);

    /// <summary>
    ///  Sets a joystick's switches.
    /// </summary>
    /// <param name="number">The joystick, 0 or 1.</param>
    /// <param name="switches">The closed switches.</param>
    public void SetJoystick(int number, CpcJoystick switches) =>
        _joysticks[number] = (CpcJoystick)((byte)switches & JoystickSwitches);

    /// <summary>
    ///  Gets a joystick's closed switches.
    /// </summary>
    /// <param name="number">The joystick, 0 or 1.</param>
    /// <returns>The switches.</returns>
    public CpcJoystick Joystick(int number) => _joysticks[number];

    /// <summary>
    ///  Reads a row.
    /// </summary>
    /// <param name="row">The row, 0 to 15; there are no keys in the last six.</param>
    /// <returns>The columns, 0 for a key that is down.</returns>
    public byte Read(int row)
    {
        if ((uint)row >= Rows) { return 0xFF; }
        int down = _held[row] | _typed[row];
        if (row == FirstJoystickRow) { down |= (byte)_joysticks[0]; }
        if (row == SecondJoystickRow) { down |= (byte)_joysticks[1]; }
        return (byte)~down;
    }

    /// <summary>
    ///  Presses or lets go of a key being typed.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    internal void SetTyped(CpcKey key, bool down) => Set(_typed, key, down);

    private static void Set(byte[] rows, CpcKey key, bool down)
    {
        if (!Enum.IsDefined(key)) { throw new ArgumentOutOfRangeException(nameof(key)); }
        int bit = 1 << ((int)key & 7);
        ref byte row = ref rows[(int)key >> 3];
        row = (byte)(down ? row | bit : row & ~bit);
    }
}
