// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  Yamaha's music keyboard, the YK-10 or YK-20: 49 keys, four octaves from a C to a C, on the CX5M's FM unit. The
///  smaller YK-01 has no wires for the lowest five.
/// </summary>
/// <remarks>
///  <para>
///   Eight lines select six keys each, and each key answers with a 0 on its own line, bits 0 to 2 and 4 to 6 from the
///   lowest up. The lowest C is on bit 7 of the first line's. That is how the FM unit's program reads them. Three
///   or more keys together never seem to press another here, whether or not the real one has the diodes for that.
///  </para>
/// </remarks>
public sealed class MsxMusicKeyboard
{
    /// <summary>
    ///  The keys.
    /// </summary>
    public const int Keys = 49;

    private const int KeysPerLine = 6;
    private const int LowestKeyBit = 0x80;

    // The keys down, a bit each, for each line that selects them.
    private readonly byte[] _down = new byte[8];

    /// <summary>
    ///  Presses or lets go of a key.
    /// </summary>
    /// <param name="key">The key, 0 for the lowest C to 48 for the highest.</param>
    /// <param name="down">Whether it is down.</param>
    /// <exception cref="ArgumentOutOfRangeException">The keyboard has no such key.</exception>
    public void SetKey(int key, bool down)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(key);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(key, Keys);
        (int line, int bit) = Place(key);
        _down[line] = (byte)(down ? _down[line] | bit : _down[line] & ~bit);
    }

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is.</returns>
    public bool IsDown(int key)
    {
        (int line, int bit) = Place(key);
        return (_down[line] & bit) != 0;
    }

    /// <summary>
    ///  Lets go of every key.
    /// </summary>
    public void ReleaseAll() => Array.Clear(_down);

    /// <summary>
    ///  Reads the keyboard.
    /// </summary>
    /// <param name="select">The lines that select keys, a bit each.</param>
    /// <returns>The keys' lines, 0 for a key that is down.</returns>
    public byte Read(byte select)
    {
        int down = 0;
        for (int line = 0; line < _down.Length; line++)
        {
            if ((select & (1 << line)) != 0) { down |= _down[line]; }
        }

        return (byte)~down;
    }

    private static (int Line, int Bit) Place(int key)
    {
        if (key == 0) { return (0, LowestKeyBit); }
        (int line, int place) = Math.DivRem(key - 1, KeysPerLine);
        return (line, 1 << (place < 3 ? place : place + 1));
    }
}
