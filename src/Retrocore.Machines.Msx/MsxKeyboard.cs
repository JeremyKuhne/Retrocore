// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  The MSX's keyboard matrix: ten rows of eight keys on the SVI-728, a row at a time selected by the 8255's port C and
///  read on its port B, where a key that is down is 0.
/// </summary>
/// <remarks>
///  <para>
///   The keys held (<see cref="SetKey"/>) and the one being typed (<see cref="MsxTyping"/>) are kept apart, so typing
///   doesn't let go of a key the user holds. The model has no ghost keys.
///  </para>
/// </remarks>
public sealed class MsxKeyboard
{
    /// <summary>
    ///  The rows that have keys; the 7445 that drives them selects none for 10 to 15.
    /// </summary>
    public const int Rows = 10;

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
    public bool IsDown(MsxKey key) => (Read((int)key >> 4) & (1 << ((int)key & 7))) == 0;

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

    private static void Set(byte[] rows, MsxKey key, bool down)
    {
        int bit = 1 << ((int)key & 7);
        ref byte row = ref rows[(int)key >> 4];
        row = (byte)(down ? row | bit : row & ~bit);
    }
}
