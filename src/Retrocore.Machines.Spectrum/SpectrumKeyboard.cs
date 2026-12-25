// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The Spectrum's keyboard matrix: eight half-rows of five keys, each selected by a 0 on one of the address lines A8
///  to A15 and read on D0 to D4, where a key that is down is 0.
/// </summary>
/// <remarks>
///  <para>
///   Several half-rows selected together read as their keys together. The keys held (<see cref="SetKey"/>) and the one
///   being typed (<see cref="SpectrumTyping"/>) are kept apart, so neither lets go of the other's. The model has no
///   ghost keys.
///  </para>
/// </remarks>
public sealed class SpectrumKeyboard
{
    /// <summary>
    ///  The half-rows.
    /// </summary>
    public const int Rows = 8;

    // How many hold each key down, and the keys down in each half-row, a bit each.
    private readonly byte[] _holds = new byte[Rows * 8];
    private readonly byte[] _down = new byte[Rows];

    // The keys that SetKey holds, so that a key pressed twice is held once.
    private readonly HashSet<SpectrumKey> _held = [];

    /// <summary>
    ///  Presses or lets go of a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="key"/> isn't a key.</exception>
    public void SetKey(SpectrumKey key, bool down)
    {
        Contacts(key);
        if (down ? _held.Add(key) : _held.Remove(key)) { Hold(key, down); }
    }

    /// <summary>
    ///  Gets whether a key is down, whoever presses it.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is down.</returns>
    public bool IsDown(SpectrumKey key)
    {
        (SpectrumKey first, SpectrumKey? second) = Contacts(key);
        return _holds[(int)first] > 0 && (second is not { } other || _holds[(int)other] > 0);
    }

    /// <summary>
    ///  Closes and opens a joystick's switches that are wired to keys.
    /// </summary>
    /// <param name="keys">The keys of left, right, down, up and fire.</param>
    /// <param name="old">The switches that were closed.</param>
    /// <param name="switches">The switches that are.</param>
    internal void SetJoystick(ReadOnlySpan<SpectrumKey> keys, SpectrumJoystick old, SpectrumJoystick switches)
    {
        ReadOnlySpan<SpectrumJoystick> order =
        [
            SpectrumJoystick.Left,
            SpectrumJoystick.Right,
            SpectrumJoystick.Down,
            SpectrumJoystick.Up,
            SpectrumJoystick.Fire
        ];

        for (int i = 0; i < keys.Length; i++)
        {
            bool down = (switches & order[i]) != 0;
            if (down != ((old & order[i]) != 0)) { Hold(keys[i], down); }
        }
    }

    /// <summary>
    ///  Lets go of every key <see cref="SetKey"/> holds.
    /// </summary>
    public void ReleaseAll()
    {
        foreach (SpectrumKey key in _held) { Hold(key, down: false); }
        _held.Clear();
    }

    /// <summary>
    ///  Reads the half-rows that an address selects.
    /// </summary>
    /// <param name="select">The address's high byte: a 0 selects its half-row, A8's in bit 0.</param>
    /// <returns>The five keys in bits 0 to 4, 0 for one that is down; bits 5 to 7 are 0.</returns>
    public byte Read(byte select)
    {
        int down = 0;
        for (int row = 0; row < Rows; row++)
        {
            if ((select & (1 << row)) == 0) { down |= _down[row]; }
        }

        return (byte)(~down & 0x1F);
    }

    /// <summary>
    ///  Adds or takes away one hold on a key, as typing does.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is held.</param>
    internal void Hold(SpectrumKey key, bool down)
    {
        (SpectrumKey first, SpectrumKey? second) = Contacts(key);
        HoldContact((int)first, down);
        if (second is { } other) { HoldContact((int)other, down); }
    }

    /// <summary>
    ///  Gets the contacts a key closes.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>One of the 40 keys, and a second for a key that closes two.</returns>
    internal static (SpectrumKey First, SpectrumKey? Second) Contacts(SpectrumKey key) => key switch
    {
        _ when !Enum.IsDefined(key) => throw new ArgumentOutOfRangeException(nameof(key)),
        < SpectrumKey.Edit => (key, null),
        <= SpectrumKey.Left => (SpectrumKey.CapsShift, SpectrumKey.D1 + (key - SpectrumKey.Edit)),
        <= SpectrumKey.Delete => (SpectrumKey.CapsShift, SpectrumKey.D6 - (key - SpectrumKey.Down)),
        SpectrumKey.Break => (SpectrumKey.CapsShift, SpectrumKey.Space),
        SpectrumKey.ExtendMode => (SpectrumKey.CapsShift, SpectrumKey.SymbolShift),
        SpectrumKey.Semicolon => (SpectrumKey.SymbolShift, SpectrumKey.O),
        SpectrumKey.Quote => (SpectrumKey.SymbolShift, SpectrumKey.P),
        SpectrumKey.Comma => (SpectrumKey.SymbolShift, SpectrumKey.N),
        SpectrumKey.Period => (SpectrumKey.SymbolShift, SpectrumKey.M),
        _ => throw new ArgumentOutOfRangeException(nameof(key))
    };

    private void HoldContact(int contact, bool down)
    {
        ref byte holds = ref _holds[contact];
        holds = (byte)(down ? holds + 1 : holds - 1);
        int bit = 1 << (contact & 7);
        ref byte row = ref _down[contact >> 3];
        row = (byte)(holds > 0 ? row | bit : row & ~bit);
    }
}
