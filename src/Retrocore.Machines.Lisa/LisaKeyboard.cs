// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa's keyboard: its keys in the matrix the keyboard's COP scans (see <see cref="LisaCops.Keys"/>), and typing,
///  which presses and releases keys in emulated time.
/// </summary>
/// <remarks>
///  <para>
///   The keyboard's COP sends a code when a key goes down and when it goes up (see <see cref="LisaKey"/>), so a typed
///   key is held for <see cref="HoldClocks"/> and then left up for as long before the next. Typing covers the US
///   keyboard's characters: for a capital or a shifted symbol, Shift goes down <see cref="HoldClocks"/> before the key
///   and comes up with it, so its down code comes first. Typing releases only the keys it pressed, so a key
///   already held through <see cref="Press"/> stays down. Each press and release happens at the first step at or
///   after its time.
///  </para>
/// </remarks>
public sealed class LisaKeyboard
{
    /// <summary>
    ///  The 68000 clocks a typed key is held down for, and then left up for: 50 ms.
    /// </summary>
    public const ulong HoldClocks = LisaMachine.ClocksPerSecond / 20;

    // The US keyboard's symbols, unshifted and shifted, in the order of their keys.
    private const string Plain = "1234567890-=[]\\;',./` ";
    private const string Shifted = "!@#$%^&*()_+{}|:\"<>?~\0";

    private static readonly LisaKey[] s_symbolKeys =
    [
        LisaKey.D1, LisaKey.D2, LisaKey.D3, LisaKey.D4, LisaKey.D5,
        LisaKey.D6, LisaKey.D7, LisaKey.D8, LisaKey.D9, LisaKey.D0,
        LisaKey.Minus, LisaKey.Equals, LisaKey.LeftBracket, LisaKey.RightBracket, LisaKey.Backslash,
        LisaKey.Semicolon, LisaKey.Quote, LisaKey.Comma, LisaKey.Period, LisaKey.Slash, LisaKey.Grave, LisaKey.Space
    ];

    private static readonly LisaKey[] s_letterKeys =
    [
        LisaKey.A, LisaKey.B, LisaKey.C, LisaKey.D, LisaKey.E, LisaKey.F, LisaKey.G, LisaKey.H, LisaKey.I,
        LisaKey.J, LisaKey.K, LisaKey.L, LisaKey.M, LisaKey.N, LisaKey.O, LisaKey.P, LisaKey.Q, LisaKey.R,
        LisaKey.S, LisaKey.T, LisaKey.U, LisaKey.V, LisaKey.W, LisaKey.X, LisaKey.Y, LisaKey.Z
    ];

    private readonly LisaCops _cops;
    private readonly Queue<byte> _typed = new();
    private (LisaKey Key, bool Shift, bool KeyDown)? _holding;
    private bool _pressedKey;
    private bool _pressedShift;
    private ulong _next = ulong.MaxValue;

    /// <summary>
    ///  Creates the keyboard, with nothing pressed.
    /// </summary>
    /// <param name="cops">The COPs that read it.</param>
    internal LisaKeyboard(LisaCops cops) => _cops = cops;

    /// <summary>
    ///  Gets how many typed characters are queued or held down.
    /// </summary>
    public int Pending => _typed.Count + (_holding is not null ? 1 : 0);

    /// <summary>
    ///  Gets the 68000 clock of typing's next press or release, or <see cref="ulong.MaxValue"/> once nothing is
    ///  queued or held and the last key's time up has passed.
    /// </summary>
    public ulong NextEvent => _next;

    /// <summary>
    ///  Presses a key.
    /// </summary>
    /// <param name="key">The key.</param>
    public void Press(LisaKey key) => _cops.Keys[Line(key)] &= (byte)~Bit(key);

    /// <summary>
    ///  Releases a key.
    /// </summary>
    /// <param name="key">The key.</param>
    public void Release(LisaKey key) => _cops.Keys[Line(key)] |= (byte)Bit(key);

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is down.</returns>
    public bool IsDown(LisaKey key) => (_cops.Keys[Line(key)] & Bit(key)) == 0;

    /// <summary>
    ///  Releases every key and forgets what was typed.
    /// </summary>
    public void ReleaseAll()
    {
        _cops.Keys.Fill(0xF);
        _typed.Clear();
        _holding = null;
        _pressedKey = false;
        _pressedShift = false;
        _next = ulong.MaxValue;
    }

    /// <summary>
    ///  Queues a character to type.
    /// </summary>
    /// <param name="code">
    ///  An ASCII character the US keyboard has, carriage return for Return, 8 or 127 for Backspace, or 9 for Tab. A line
    ///  feed has no key: a host typing text passes its line ends as carriage returns.
    /// </param>
    /// <returns>Whether the keyboard has a key for it; one it has none for is left out.</returns>
    public bool Type(int code)
    {
        if (!TryMap(code, out _, out _)) { return false; }
        _typed.Enqueue((byte)code);
        if (_next == ulong.MaxValue) { _next = 0; }
        return true;
    }

    /// <summary>
    ///  Gets the key and whether Shift, that type a character.
    /// </summary>
    /// <param name="code">The character, as <see cref="Type"/> takes it.</param>
    /// <param name="key">Receives the key.</param>
    /// <param name="shift">Receives whether Shift is held with it.</param>
    /// <returns>Whether the keyboard has a key for it.</returns>
    public static bool TryMap(int code, out LisaKey key, out bool shift)
    {
        shift = false;
        key = LisaKey.Space;
        switch (code)
        {
            case >= 'a' and <= 'z':
                key = s_letterKeys[code - 'a'];
                return true;
            case >= 'A' and <= 'Z':
                key = s_letterKeys[code - 'A'];
                shift = true;
                return true;
            case '\r':
                key = LisaKey.Return;
                return true;
            case 8 or 127:
                key = LisaKey.Backspace;
                return true;
            case '\t':
                key = LisaKey.Tab;
                return true;
            case > ' ' and < 127:
                int index = Plain.IndexOf((char)code, StringComparison.Ordinal);
                if (index < 0)
                {
                    index = Shifted.IndexOf((char)code, StringComparison.Ordinal);
                    shift = true;
                }

                if (index < 0) { return false; }
                key = s_symbolKeys[index];
                return true;
            case ' ':
                return true;
            default:
                return false;
        }
    }

    /// <summary>
    ///  Presses or releases typed keys due by a clock.
    /// </summary>
    /// <param name="clock">The 68000 clock.</param>
    internal void Advance(ulong clock)
    {
        if (clock < _next) { return; }
        if (_holding is { KeyDown: false } shifted)
        {
            // Shift is down; now the key.
            Down(shifted.Key, ref _pressedKey);
            _holding = shifted with { KeyDown = true };
            _next = clock + HoldClocks;
            return;
        }

        if (_holding is { } held)
        {
            if (_pressedKey) { Release(held.Key); }
            if (_pressedShift) { Release(LisaKey.Shift); }
            _pressedKey = false;
            _pressedShift = false;
            _holding = null;
            _next = clock + HoldClocks;
            return;
        }

        if (!_typed.TryDequeue(out byte code))
        {
            _next = ulong.MaxValue;
            return;
        }

        TryMap(code, out LisaKey key, out bool shift);
        if (shift)
        {
            Down(LisaKey.Shift, ref _pressedShift);
            _holding = (key, true, false);
        }
        else
        {
            Down(key, ref _pressedKey);
            _holding = (key, false, true);
        }

        _next = clock + HoldClocks;
    }

    // Presses a key for typing, noting whether typing pressed it, so it releases only that.
    private void Down(LisaKey key, ref bool pressed)
    {
        pressed = !IsDown(key);
        Press(key);
    }

    private static int Line(LisaKey key) => (int)key & 0x1F;

    private static int Bit(LisaKey key) => 1 << ((int)key >> 5);
}
