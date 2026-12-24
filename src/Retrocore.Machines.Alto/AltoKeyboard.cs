// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Alto's keyboard, as the program sees it: four words at KBDAD (177034B-177037B), a bit for each key, 0 while
///  the key is down and 1 while it is up (the <i>Alto Hardware Manual</i>, May 1979, section 5.1).
/// </summary>
/// <remarks>
///  <para>
///   The words are undecoded: the program reads the keys' state, and nothing in the hardware queues or repeats keys.
///   The bits no key uses (figure 6's "xxx") read 1. The memory board's keyboard logic also takes an encoded
///   keyboard through its PROMs (<see cref="AltoEncodedKeyboardProms"/>), the path the earlier ADL keyboard takes; that
///   path isn't modeled, as the Microswitch keyboard doesn't use it.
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
    ///  Manual</i>, October 1979, "Low-level keyboard functions"). SHIFT or CTRL is down for as long before its key.
    /// </summary>
    public const int TypingCycles = 200_000;

    private readonly ushort[] _words = [0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF];
    private readonly Queue<(AltoKey Key, AltoKey? Modifier)> _typed = new();
    private (AltoKey Key, AltoKey? Modifier)? _typing;
    private bool _modifying;
    private int _typingCycles;

    // The keys held at the boot, the word whose reading ends that, and the cycles left once it is read.
    private AltoKey[] _bootKeys = [];
    private int _lastBootWord;
    private int _bootKeyCycles;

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
    ///  Holds keys down as the boot button is pressed, until the program has read them.
    /// </summary>
    /// <param name="keys">The keys.</param>
    /// <remarks>
    ///  <para>
    ///   The microcode reads the first keyboard word at once (the <i>Alto Hardware Manual</i>, section 3.3): without BS
    ///   the keys of that word are the address of the sector to boot from. With BS it waits for a boot server's loader
    ///   on the Ethernet, which reads the second word for the number of the file to boot (<i>Alto Boot Protocol</i>,
    ///   "Mayday"), so the keys stay down until then.
    ///  </para>
    /// </remarks>
    public void HoldForBoot(IReadOnlyCollection<AltoKey> keys)
    {
        ArgumentNullException.ThrowIfNull(keys);
        LetGoOfBootKeys();
        _bootKeys = [.. keys];
        _lastBootWord = keys.Contains(AltoKey.Backspace) ? 1 : 0;
        _bootKeyCycles = 0;
        foreach (AltoKey key in _bootKeys)
        {
            Press(key);
        }
    }

    /// <summary>
    ///  Notes that the processor reads a keyboard word, after which the keys held for the boot can go up.
    /// </summary>
    /// <param name="word">The word, 0-3.</param>
    internal void NoteRead(int word)
    {
        if (_bootKeys.Length != 0 && word == _lastBootWord && _bootKeyCycles == 0)
        {
            _bootKeyCycles = TypingCycles;
        }
    }

    private void LetGoOfBootKeys()
    {
        foreach (AltoKey key in _bootKeys)
        {
            Release(key);
        }

        _bootKeys = [];
    }

    /// <summary>
    ///  Finds the key that types a character without SHIFT or CTRL.
    /// </summary>
    /// <param name="character">The character: a letter of either case, or another.</param>
    /// <param name="key">The key.</param>
    /// <returns><see langword="false"/> if none does.</returns>
    public static bool TryGetKey(char character, out AltoKey key) =>
        TryMap(char.ToLowerInvariant(character), out key, out AltoKey? modifier) && modifier is null;

    /// <summary>
    ///  Queues an ASCII character to be typed: its key (with SHIFT for the shifted characters, and CTRL for the control
    ///  ones) is pressed for <see cref="TypingCycles"/> and then let go for as long, one character after another, as
    ///  <see cref="Tick"/> runs. SHIFT or CTRL goes down that long before its key.
    /// </summary>
    /// <param name="code">
    ///  The character: printable ASCII but ~ and `, Return (13), Line Feed (10), Backspace (8), Tab (9), Escape (27) or
    ///  Delete (127), which have keys of their own, or another from 1 to 26, which is CTRL with a letter.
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
        if (!TryMap(code, out AltoKey key, out AltoKey? modifier))
        {
            return false;
        }

        _typed.Enqueue((key, modifier));
        return true;
    }

    /// <summary>
    ///  Runs typing, and the keys held at the boot, for one processor cycle.
    /// </summary>
    public void Tick()
    {
        if (_bootKeyCycles > 0 && --_bootKeyCycles == 0)
        {
            LetGoOfBootKeys();
        }

        if (_typingCycles > 0)
        {
            _typingCycles--;
            return;
        }

        if (_typing is null && _typed.Count == 0)
        {
            return;
        }

        if (_typing is (AltoKey key, var modifier))
        {
            Release(key);
            if (modifier is AltoKey held)
            {
                Release(held);
            }

            _typing = null;
            _typingCycles = TypingCycles;
            return;
        }

        if (!_typed.TryPeek(out (AltoKey Key, AltoKey? Modifier) next))
        {
            return;
        }

        _typingCycles = TypingCycles;
        if (next.Modifier is AltoKey first && !_modifying)
        {
            // A program that sees both keys in one poll can take the character before the SHIFT, as Bravo does.
            _modifying = true;
            Press(first);
            return;
        }

        _modifying = false;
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
        _modifying = false;
        _typingCycles = 0;
        _bootKeys = [];
        _bootKeyCycles = 0;
        ReleaseAll();
    }

    private static bool TryMap(int code, out AltoKey key, out AltoKey? modifier)
    {
        modifier = null;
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
                modifier = AltoKey.LeftShift;
                return true;
            case >= 1 and <= 26 and not ('\b' or '\t' or '\n' or '\r'):
                key = s_letterKeys[code - 1];
                modifier = AltoKey.Control;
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
            modifier = AltoKey.LeftShift;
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
