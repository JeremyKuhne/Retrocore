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

    /// <summary>
    ///  How long a typed character's key is held, and then let go, in processor cycles: 34 ms, a little over two of
    ///  the operating system's keyboard polls, which come every 16 ms (the <i>Alto Operating System Reference
    ///  Manual</i>, October 1979, "Low-level keyboard functions"). SHIFT is down for as long before its key.
    /// </summary>
    public const int TypingCycles = 200_000;

    private readonly ushort[] _words = [0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF];
    private readonly Queue<(AltoKey Key, bool Shift)> _typed = new();
    private (AltoKey Key, bool Shift)? _typing;
    private bool _shifting;
    private int _typingCycles;

    /// <summary>
    ///  Gets how many typed characters are still to be pressed or let go.
    /// </summary>
    public int Pending => _typed.Count + (_typing is null ? 0 : 1);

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

    /// <summary>
    ///  Queues an ASCII character to be typed: its key (with SHIFT for the shifted characters) is pressed for
    ///  <see cref="TypingCycles"/> and then let go for as long, one character after another, as <see cref="Tick"/>
    ///  runs. SHIFT goes down that long before its key.
    /// </summary>
    /// <param name="code">
    ///  The character: printable ASCII but ~ and `, or Return (13), Line Feed (10), Backspace (8), Tab (9), Escape
    ///  (27) or Delete (127).
    /// </param>
    /// <returns><see langword="false"/> if no key types it.</returns>
    /// <remarks>
    ///  <para>
    ///   The <i>Alto Hardware Manual</i> names the keys (figure 6) but not the characters they type, so each types
    ///   what the US typewriter layout puts on it, unshifted and shifted: the key figure 6 calls + types = and +,
    ///   and the one it calls " types ' and ". The ← key types ASCII's underscore. No key types ~ or `.
    ///  </para>
    /// </remarks>
    public bool Type(int code)
    {
        if (!TryMap(code, out AltoKey key, out bool shift))
        {
            return false;
        }

        _typed.Enqueue((key, shift));
        return true;
    }

    /// <summary>
    ///  Runs typing for one processor cycle.
    /// </summary>
    public void Tick()
    {
        if (_typingCycles > 0)
        {
            _typingCycles--;
            return;
        }

        if (_typing is null && _typed.Count == 0)
        {
            return;
        }

        if (_typing is (AltoKey key, bool shift))
        {
            Release(key);
            if (shift)
            {
                Release(AltoKey.LeftShift);
            }

            _typing = null;
            _typingCycles = TypingCycles;
            return;
        }

        if (!_typed.TryPeek(out (AltoKey Key, bool Shift) next))
        {
            return;
        }

        _typingCycles = TypingCycles;
        if (next.Shift && !_shifting)
        {
            // A program that sees both keys in one poll can take the character before the SHIFT, as Bravo does.
            _shifting = true;
            Press(AltoKey.LeftShift);
            return;
        }

        _shifting = false;
        Press(next.Key);
        _typing = _typed.Dequeue();
    }

    /// <summary>
    ///  Drops what is still to be typed and lets go of every key.
    /// </summary>
    public void Clear()
    {
        _typed.Clear();
        _typing = null;
        _shifting = false;
        _typingCycles = 0;
        ReleaseAll();
    }

    private static bool TryMap(int code, out AltoKey key, out bool shift)
    {
        shift = false;
        key = default;
        if (code is < 0 or > 0x7F)
        {
            return false;
        }

        switch (code)
        {
            case >= 'a' and <= 'z':
                key = s_letterKeys[code - 'a'];
                return true;
            case >= 'A' and <= 'Z':
                key = s_letterKeys[code - 'A'];
                shift = true;
                return true;
        }

        int index = Unshifted.IndexOf((char)code);
        if (index >= 0)
        {
            key = s_unshiftedKeys[index];
            return true;
        }

        index = Shifted.IndexOf((char)code);
        if (index >= 0)
        {
            key = s_unshiftedKeys[index];
            shift = true;
            return true;
        }

        (bool found, key) = code switch
        {
            '\r' => (true, AltoKey.Return),
            '\n' => (true, AltoKey.LineFeed),
            '\b' => (true, AltoKey.Backspace),
            '\t' => (true, AltoKey.Tab),
            0x1B => (true, AltoKey.Escape),
            0x7F => (true, AltoKey.Delete),
            _ => (false, default(AltoKey)),
        };

        return found;
    }

    private const string Unshifted = "1234567890-=[]\\;',./ _";
    // Minus's shifted character is left out (\uFFFF, which TryMap's range check keeps any code from matching): the
    // US layout's _ is the ← key's own.
    private const string Shifted = "!@#$%^&*()\uFFFF+{}|:\"<>?";

    private static readonly AltoKey[] s_letterKeys =
    [
        AltoKey.A, AltoKey.B, AltoKey.C, AltoKey.D, AltoKey.E, AltoKey.F, AltoKey.G, AltoKey.H, AltoKey.I,
        AltoKey.J, AltoKey.K, AltoKey.L, AltoKey.M, AltoKey.N, AltoKey.O, AltoKey.P, AltoKey.Q, AltoKey.R,
        AltoKey.S, AltoKey.T, AltoKey.U, AltoKey.V, AltoKey.W, AltoKey.X, AltoKey.Y, AltoKey.Z,
    ];

    private static readonly AltoKey[] s_unshiftedKeys =
    [
        AltoKey.One, AltoKey.Two, AltoKey.Three, AltoKey.Four, AltoKey.Five, AltoKey.Six, AltoKey.Seven,
        AltoKey.Eight, AltoKey.Nine, AltoKey.Zero, AltoKey.Minus, AltoKey.Plus, AltoKey.LeftBracket,
        AltoKey.RightBracket, AltoKey.Backslash, AltoKey.Semicolon, AltoKey.Quote, AltoKey.Comma, AltoKey.Period,
        AltoKey.Slash, AltoKey.Space, AltoKey.LeftArrow,
    ];

    private static ushort Bit(AltoKey key) => (ushort)(0x8000 >> ((int)key & 0xF));
}
