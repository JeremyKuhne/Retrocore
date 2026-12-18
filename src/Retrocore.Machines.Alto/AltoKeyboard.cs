// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Alto II's keyboard, as the program sees it: four words at KBDAD (177034B-177037B), a bit for each key, 0 while
///  the key is down and 1 while it is up (the <i>Alto Hardware Manual</i>, May 1979, section 5.1).
/// </summary>
/// <remarks>
///  <para>
///   The words are undecoded: the program reads the keys' state, and nothing in the hardware queues or repeats keys.
///   The bits no key uses (figure 6's "xxx") read 1. The memory board's keyboard logic also takes an encoded
///   keyboard through its PROMs (A90, A91, drawing 216645's "Keyboard Logic" sheet), the path the earlier ADL
///   keyboard takes; that path isn't modeled, as the Microswitch keyboard doesn't use it.
///  </para>
/// </remarks>
public sealed class AltoKeyboard
{
    /// <summary>
    ///  KBDAD, the first keyboard word, 177034B.
    /// </summary>
    public const ushort Address = 0xFE1C;

    /// <summary>
    ///  The keyboard's words.
    /// </summary>
    public const int Words = 4;

    private readonly ushort[] _words = [0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF];

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns><see langword="true"/> if it is down.</returns>
    public bool IsDown(AltoKey key) => (_words[(int)key >> 4] & Bit(key)) == 0;

    /// <summary>
    ///  Presses a key.
    /// </summary>
    /// <param name="key">The key.</param>
    public void Press(AltoKey key) => _words[(int)key >> 4] &= (ushort)~Bit(key);

    /// <summary>
    ///  Releases a key.
    /// </summary>
    /// <param name="key">The key.</param>
    public void Release(AltoKey key) => _words[(int)key >> 4] |= Bit(key);

    /// <summary>
    ///  Releases every key.
    /// </summary>
    public void ReleaseAll() => _words.AsSpan().Fill(0xFFFF);

    /// <summary>
    ///  Reads a keyboard word.
    /// </summary>
    /// <param name="word">The word, 0-3: KBDAD plus this.</param>
    /// <returns>The word.</returns>
    public ushort Read(int word) => _words[word];

    private static ushort Bit(AltoKey key) => (ushort)(0x8000 >> ((int)key & 0xF));
}
