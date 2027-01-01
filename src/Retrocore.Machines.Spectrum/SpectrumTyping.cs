// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  Types on the Spectrum's keyboard, a T-state at a time on the machine's thread, in the order typed: each key is held
///  for some of the display's frames, then let go for some.
/// </summary>
/// <remarks>
///  <para>
///   The ROM reads the keyboard in each frame's interrupt. It takes a key once, and won't take the same one again until
///   it has been up for four readings, nor a third within five of the first of two others (<i>The Complete Spectrum ROM
///   Disassembly</i>, "The 'keyboard' subroutine"), so a key is down for <see cref="DownFrames"/> frames and up for
///   <see cref="UpFrames"/>, with a little to spare.
///  </para>
///  <para>
///   After ENTER it is up for <see cref="EnterFrames"/>. If another key waits by then, as one of a pasted program does,
///   that waits on until BASIC looks for a key again, for at most <see cref="LongestWaitFrames"/>. The ROM keeps one key
///   only while it stores a line and shows the program, which takes 128 BASIC's editor about a second, and the 48K
///   machine's 0.6 s with a screen full of long lines. A key pressed later goes at once, as what runs by then may read
///   the keyboard itself.
///  </para>
///  <para>
///   A shift is down for <see cref="ShiftFrames"/> before its key, as it is under a person's fingers. The ROM reads CAPS
///   SHIFT's half-row before the others, so if both closed between those reads it would take the key without the shift:
///   a 0 for DELETE.
///  </para>
///  <para>
///   The keyboard has a character on each key that BASIC's mode chooses: this types the characters of its L and C
///   modes, and the 48K machine's keywords come from the keys that it shows them on, in K mode.
///  </para>
/// </remarks>
/// <param name="keyboard">The keyboard.</param>
/// <param name="cyclesPerFrame">The T-states of a frame.</param>
public sealed class SpectrumTyping(SpectrumKeyboard keyboard, int cyclesPerFrame)
{
    /// <summary>
    ///  The frames a key is held.
    /// </summary>
    public const int DownFrames = 3;

    /// <summary>
    ///  The frames a shift is down before its key.
    /// </summary>
    public const int ShiftFrames = 1;

    /// <summary>
    ///  The frames a key is up before the next.
    /// </summary>
    public const int UpFrames = 6;

    /// <summary>
    ///  The frames after ENTER.
    /// </summary>
    public const int EnterFrames = 20;

    /// <summary>
    ///  The most frames that the key after ENTER then waits for BASIC, which are 2 seconds.
    /// </summary>
    public const int LongestWaitFrames = 100;

    /// <summary>
    ///  The code of the first key without a character, <see cref="SpectrumKey.Edit"/>, which the others to
    ///  <see cref="SpectrumKey.ExtendMode"/> follow.
    /// </summary>
    public const int FirstSpecialKey = 0x80;

    /// <summary>
    ///  The largest code.
    /// </summary>
    public const int LastSpecialKey = FirstSpecialKey + (SpectrumKey.ExtendMode - SpectrumKey.Edit);

    private readonly Queue<(SpectrumKey Key, SpectrumKey? With)> _keys = new();
    private (SpectrumKey Key, SpectrumKey? With)? _down;
    private bool _shifting;
    private bool _lastReturn;
    private int _remaining;

    // The T-states that a key queued behind ENTER may still wait for BASIC; 0 for another.
    private int _patience;

    /// <summary>
    ///  Gets or sets what says that BASIC may be busy with a line and lose a key, or null for a keyboard without BASIC.
    /// </summary>
    internal Func<bool>? IsBasicBusy { get; set; }

    /// <summary>
    ///  Gets the keys typed that have not yet been let go, the one held among them.
    /// </summary>
    public int Pending => _keys.Count + (_down is null ? 0 : 1);

    /// <summary>
    ///  Gets whether a key is held, let go or waiting, so <see cref="Tick"/> has something to do.
    /// </summary>
    public bool IsActive => _remaining > 0 || _keys.Count > 0;

    /// <summary>
    ///  Queues a character's key.
    /// </summary>
    /// <param name="code">
    ///  The character: ASCII, with 8 for DELETE, 13 or 10 for ENTER, 3 for BREAK, 27 for EDIT, 28 to 31 for the cursor
    ///  keys, right, left, up and down, <c>^</c> for the up arrow, <c>`</c> for the pound sign; then the keys without a
    ///  character from <see cref="FirstSpecialKey"/>.
    /// </param>
    /// <returns>
    ///  Whether the keyboard has a key for it, or it is a line feed after a return, which is part of that return.
    /// </returns>
    public bool Type(int code)
    {
        bool lineFeedAfterReturn = _lastReturn && code == '\n';
        _lastReturn = code == '\r';
        if (lineFeedAfterReturn) { return true; }
        if (Key(code) is not { } key) { return false; }
        _keys.Enqueue(key);
        return true;
    }

    /// <summary>
    ///  Queues a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="with">A shift to hold with it, or null.</param>
    /// <exception cref="ArgumentOutOfRangeException">One of them isn't a key.</exception>
    public void Type(SpectrumKey key, SpectrumKey? with = null)
    {
        SpectrumKeyboard.Contacts(key);
        if (with is { } shift) { SpectrumKeyboard.Contacts(shift); }
        _lastReturn = false;
        _keys.Enqueue((key, with));
    }

    /// <summary>
    ///  Runs one T-state: lets go of the key held when its time is up, and presses the next, its shift first, when the
    ///  last has been let go long enough, and behind ENTER once BASIC is ready or has had its time.
    /// </summary>
    public void Tick()
    {
        if (_remaining > 0 && --_remaining > 0) { return; }
        if (_down is { } down)
        {
            if (_shifting)
            {
                PressKey(down.Key);
                return;
            }

            if (down.With is { } with) { keyboard.Hold(with, down: false); }
            keyboard.Hold(down.Key, down: false);
            _down = null;
            bool isEnter = down.Key == SpectrumKey.Enter;
            _remaining = (isEnter ? EnterFrames : UpFrames) * cyclesPerFrame;
            _patience = isEnter ? LongestWaitFrames * cyclesPerFrame : 0;
            return;
        }

        if (_keys.Count == 0)
        {
            _patience = 0;
            return;
        }

        if (_patience > 0 && IsBasicBusy?.Invoke() == true)
        {
            _patience--;
            return;
        }

        (SpectrumKey Key, SpectrumKey? With) next = _keys.Dequeue();
        _down = next;
        (SpectrumKey first, SpectrumKey? second) = SpectrumKeyboard.Contacts(next.Key);
        if (next.With is null && second is null)
        {
            PressKey(next.Key);
            return;
        }

        if (next.With is { } shift) { keyboard.Hold(shift, down: true); }
        if (second is not null) { keyboard.Hold(first, down: true); }
        _shifting = true;
        _remaining = ShiftFrames * cyclesPerFrame;
    }

    /// <summary>
    ///  Gets the key for a character, and the shift that goes with it.
    /// </summary>
    /// <param name="code">The character, as <see cref="Type(int)"/> takes it.</param>
    /// <returns>The key and its shift or null, or null for a character the keyboard has none for.</returns>
    public static (SpectrumKey Key, SpectrumKey? With)? Key(int code)
    {
        const string Symbols = "!@#$%&'()_<>;\"=+-^:`?/*,.";
        ReadOnlySpan<SpectrumKey> keys =
        [
            SpectrumKey.D1, SpectrumKey.D2, SpectrumKey.D3, SpectrumKey.D4, SpectrumKey.D5, SpectrumKey.D6,
            SpectrumKey.D7, SpectrumKey.D8, SpectrumKey.D9, SpectrumKey.D0, SpectrumKey.R, SpectrumKey.T,
            SpectrumKey.O, SpectrumKey.P, SpectrumKey.L, SpectrumKey.K, SpectrumKey.J, SpectrumKey.H, SpectrumKey.Z,
            SpectrumKey.X, SpectrumKey.C, SpectrumKey.V, SpectrumKey.B, SpectrumKey.N, SpectrumKey.M
        ];

        switch (code)
        {
            case 3: return (SpectrumKey.Break, null);
            case '\b': return (SpectrumKey.Delete, null);
            case '\r' or '\n': return (SpectrumKey.Enter, null);
            case 0x1B: return (SpectrumKey.Edit, null);
            case 28: return (SpectrumKey.Right, null);
            case 29: return (SpectrumKey.Left, null);
            case 30: return (SpectrumKey.Up, null);
            case 31: return (SpectrumKey.Down, null);
            case ' ': return (SpectrumKey.Space, null);
            case >= FirstSpecialKey and <= LastSpecialKey: return (SpectrumKey.Edit + (code - FirstSpecialKey), null);
            case >= '0' and <= '9': return (Digit(code - '0'), null);
            case >= 'a' and <= 'z': return (Letter(code), null);
            case >= 'A' and <= 'Z': return (Letter(code | 0x20), SpectrumKey.CapsShift);
        }

        int symbol = code is > ' ' and < 0x7F ? Symbols.IndexOf((char)code) : -1;
        return symbol < 0 ? null : (keys[symbol], SpectrumKey.SymbolShift);
    }

    private static SpectrumKey Digit(int digit) => digit switch
    {
        0 => SpectrumKey.D0,
        <= 5 => SpectrumKey.D1 + (digit - 1),
        _ => SpectrumKey.D9 + (9 - digit)
    };

    private static SpectrumKey Letter(int letter) => Enum.Parse<SpectrumKey>([(char)(letter & 0xDF)]);

    // Closes a key's own contact, the second for a key that closes a shift's as well.
    private void PressKey(SpectrumKey key)
    {
        (SpectrumKey first, SpectrumKey? second) = SpectrumKeyboard.Contacts(key);
        keyboard.Hold(second ?? first, down: true);
        _shifting = false;
        _remaining = DownFrames * cyclesPerFrame;
    }
}
