// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.JupiterAce;

/// <summary>
///  The keyboard matrix: eight half-rows of five keys, each selected by a 0 on one of the address lines A8 to A15 and
///  read on D0 to D4, where a key that is down is 0.
/// </summary>
/// <remarks>
///  <para>
///   Several half-rows selected together read as their keys together. The keys held (<see cref="SetKey"/>) and the one
///   being typed (<see cref="JupiterAceTyping"/>) are kept apart, so neither lets go of the other's. The model has no
///   ghost keys.
///  </para>
/// </remarks>
public sealed class JupiterAceKeyboard
{
    /// <summary>
    ///  The half-rows.
    /// </summary>
    public const int Rows = 8;

    // How many hold each key down, and the keys down in each half-row, a bit each.
    private readonly byte[] _holds = new byte[Rows * 8];
    private readonly byte[] _down = new byte[Rows];

    // The keys that SetKey holds, so that a key pressed twice is held once.
    private readonly HashSet<JupiterAceKey> _held = [];

    /// <summary>
    ///  Presses or lets go of a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="key"/> isn't a key.</exception>
    public void SetKey(JupiterAceKey key, bool down)
    {
        Check(key);
        if (down ? _held.Add(key) : _held.Remove(key)) { Hold(key, down); }
    }

    /// <summary>
    ///  Gets whether a key is down, whoever presses it.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is down.</returns>
    public bool IsDown(JupiterAceKey key)
    {
        Check(key);
        return _holds[(int)key] > 0;
    }

    /// <summary>
    ///  Lets go of every key <see cref="SetKey"/> holds.
    /// </summary>
    public void ReleaseAll()
    {
        foreach (JupiterAceKey key in _held) { Hold(key, down: false); }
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
    internal void Hold(JupiterAceKey key, bool down)
    {
        ref byte holds = ref _holds[(int)key];
        holds = (byte)(down ? holds + 1 : holds - 1);
        int bit = 1 << ((int)key & 7);
        ref byte row = ref _down[(int)key >> 3];
        row = (byte)(holds > 0 ? row | bit : row & ~bit);
    }

    /// <summary>
    ///  Throws unless a value is a key.
    /// </summary>
    /// <param name="key">The value.</param>
    /// <exception cref="ArgumentOutOfRangeException">It isn't.</exception>
    internal static void Check(JupiterAceKey key)
    {
        if (!Enum.IsDefined(key)) { throw new ArgumentOutOfRangeException(nameof(key)); }
    }
}
