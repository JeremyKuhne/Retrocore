// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.JupiterAce;

/// <summary>
///  Types on the keyboard, a T-state at a time on the machine's thread, in the order typed: each key is held for some
///  of the display's frames, then let go for some.
/// </summary>
/// <remarks>
///  <para>
///   The ROM reads the keyboard in each frame's interrupt and takes a key that it finds in three of them, the last
///   again if it was not let go (<c>$0310</c>), so a key is down for <see cref="DownFrames"/> frames and up for
///   <see cref="UpFrames"/>. A shift is down for a frame before its key, as it is under a person's fingers.
///  </para>
///  <para>
///   It loses the keys that come while FORTH works on a line, from ENTER until bit 0 of its variable STATIN, at
///   <c>$3C28</c>, says that it wants another (<c>$0151</c> and <c>$02D0</c>). So the key after ENTER, or the first
///   since the start, waits for that bit, as a person would for the cursor, and comes without it after
///   <see cref="LongestWaitFrames"/> without the tape moving, for a program that reads the keyboard itself.
///  </para>
/// </remarks>
public sealed class JupiterAceTyping
{
    /// <summary>
    ///  The frames a key is held.
    /// </summary>
    public const int DownFrames = 4;

    /// <summary>
    ///  The frames a shift is down before its key.
    /// </summary>
    public const int ShiftFrames = 1;

    /// <summary>
    ///  The frames a key is up before the next.
    /// </summary>
    public const int UpFrames = 3;

    /// <summary>
    ///  The frames after which the next key comes though the ROM doesn't want one, as while a program runs.
    /// </summary>
    public const int LongestWaitFrames = 200;

    /// <summary>
    ///  The code of the first key without a character: DELETE LINE. CAPS LOCK, INVERSE VIDEO and GRAPHICS follow it.
    /// </summary>
    public const int DeleteLine = 0x80;

    /// <summary>
    ///  The code of CAPS LOCK.
    /// </summary>
    public const int CapsLock = 0x81;

    /// <summary>
    ///  The code of INVERSE VIDEO.
    /// </summary>
    public const int InverseVideo = 0x82;

    /// <summary>
    ///  The code of GRAPHICS.
    /// </summary>
    public const int Graphics = 0x83;

    // The characters of the keys with SYMBOL SHIFT, as the ROM's table at $03C6 has them, and the copyright sign's at
    // $7F.
    private const string Symbols = "/^[&%>}?*-]'$<{`,+\x7F(#\\:.=;)@|\"_!~";

    // Places in the RAM: STATIN, whose bit 0 is set while the ROM takes keys.
    private const int InputState = 0x28;
    private const byte TakesKeys = 0x01;

    private static readonly JupiterAceKey[] s_symbolKeys =
    [
        JupiterAceKey.V, JupiterAceKey.H, JupiterAceKey.Y, JupiterAceKey.D6, JupiterAceKey.D5, JupiterAceKey.T,
        JupiterAceKey.G, JupiterAceKey.C, JupiterAceKey.B, JupiterAceKey.J, JupiterAceKey.U, JupiterAceKey.D7,
        JupiterAceKey.D4, JupiterAceKey.R, JupiterAceKey.F, JupiterAceKey.X, JupiterAceKey.N, JupiterAceKey.K,
        JupiterAceKey.I, JupiterAceKey.D8, JupiterAceKey.D3, JupiterAceKey.D, JupiterAceKey.Z, JupiterAceKey.M,
        JupiterAceKey.L, JupiterAceKey.O, JupiterAceKey.D9, JupiterAceKey.D2, JupiterAceKey.S, JupiterAceKey.P,
        JupiterAceKey.D0, JupiterAceKey.D1, JupiterAceKey.A
    ];

    private readonly JupiterAceKeyboard _keyboard;
    private readonly byte[] _ram;
    private readonly Queue<(JupiterAceKey Key, JupiterAceKey? With)> _keys = new();
    private readonly Queue<byte[]> _lines = new();
    private Func<bool>? _isReady;
    private (JupiterAceKey Key, JupiterAceKey? With)? _down;
    private bool _isShifting;
    private bool _lastReturn;
    private int _remaining;

    // Whether the next key waits for the ROM, and whether STATIN is still from before a reset.
    private bool _isBusy;
    private bool _isStale;

    /// <summary>
    ///  Creates the typist.
    /// </summary>
    /// <param name="keyboard">The keyboard.</param>
    /// <param name="ram">The RAM at <c>$3C00</c>.</param>
    internal JupiterAceTyping(JupiterAceKeyboard keyboard, byte[] ram)
    {
        _keyboard = keyboard;
        _ram = ram;
        Reset();
    }

    /// <summary>
    ///  Gets the keys typed that have not yet been let go, the one held among them.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Lines that wait for FORTH (<see cref="TypeLines"/>) don't count until they are typed.
    ///  </para>
    /// </remarks>
    public int Pending => _keys.Count + (_down is null ? 0 : 1);

    /// <summary>
    ///  Gets whether a key is held, let go or waiting, so <see cref="Tick"/> has something to do.
    /// </summary>
    public bool IsActive => _remaining > 0 || _keys.Count > 0 || _lines.Count > 0;

    /// <summary>
    ///  Queues a character's key.
    /// </summary>
    /// <param name="code">
    ///  The character: ASCII, with 8 for DELETE, 13 or 10 for ENTER, 3 for BREAK, 28 to 31 for the cursor keys, right,
    ///  left, up and down, <c>`</c> for the pound sign and <c>$7F</c> for the copyright sign; or a key without one,
    ///  <see cref="DeleteLine"/> to <see cref="Graphics"/>.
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
    public void Type(JupiterAceKey key, JupiterAceKey? with = null)
    {
        JupiterAceKeyboard.Check(key);
        if (with is { } shift) { JupiterAceKeyboard.Check(shift); }
        _lastReturn = false;
        _keys.Enqueue((key, with));
    }

    /// <summary>
    ///  Types lines, with ENTER after each, every one once FORTH waits for it, however long the line before takes.
    ///  Other keys go before the next line. A reset drops the lines that aren't typed yet.
    /// </summary>
    /// <param name="lines">Each line's characters, as <see cref="Type(int)"/> takes them.</param>
    /// <param name="isReady">Says whether FORTH waits for a line with nothing on it, while the ROM takes keys.</param>
    public void TypeLines(IEnumerable<byte[]> lines, Func<bool> isReady)
    {
        ArgumentNullException.ThrowIfNull(lines);
        _isReady = isReady;
        foreach (byte[] line in lines) { _lines.Enqueue(line); }
    }

    /// <summary>
    ///  Gets the key for a character.
    /// </summary>
    /// <param name="code">The character, as <see cref="Type(int)"/> takes it.</param>
    /// <returns>The key and its shift or null, or null for a character the keyboard has none for.</returns>
    public static (JupiterAceKey Key, JupiterAceKey? With)? Key(int code)
    {
        switch (code)
        {
            case 3: return (JupiterAceKey.Space, JupiterAceKey.Shift);
            case ' ': return (JupiterAceKey.Space, null);
            case '\b': return (JupiterAceKey.D0, JupiterAceKey.Shift);
            case '\r' or '\n': return (JupiterAceKey.Enter, null);
            case 28: return (JupiterAceKey.D8, JupiterAceKey.Shift);
            case 29: return (JupiterAceKey.D5, JupiterAceKey.Shift);
            case 30: return (JupiterAceKey.D6, JupiterAceKey.Shift);
            case 31: return (JupiterAceKey.D7, JupiterAceKey.Shift);
            case DeleteLine: return (JupiterAceKey.D1, JupiterAceKey.Shift);
            case CapsLock: return (JupiterAceKey.D2, JupiterAceKey.Shift);
            case InverseVideo: return (JupiterAceKey.D4, JupiterAceKey.Shift);
            case Graphics: return (JupiterAceKey.D9, JupiterAceKey.Shift);
            case >= '0' and <= '9': return (Digit(code - '0'), null);
            case >= 'a' and <= 'z': return (Letter(code), null);
            case >= 'A' and <= 'Z': return (Letter(code), JupiterAceKey.Shift);
        }

        int symbol = code is > ' ' and <= 0x7F ? Symbols.IndexOf((char)code) : -1;
        return symbol < 0 ? null : (s_symbolKeys[symbol], JupiterAceKey.SymbolShift);
    }

    /// <summary>
    ///  Lets go of the key held, and waits for the ROM, which starts again, before the next. The lines that waited for
    ///  FORTH are gone.
    /// </summary>
    internal void Reset()
    {
        if (_down is { } down)
        {
            if (!_isShifting) { _keyboard.Hold(down.Key, down: false); }
            if (down.With is { } with) { _keyboard.Hold(with, down: false); }
        }

        _down = null;
        _lines.Clear();
        _isShifting = false;
        _isBusy = true;
        _isStale = true;
        _remaining = LongestWaitFrames * JupiterAceVideo.FrameCycles;
    }

    /// <summary>
    ///  Lets go of the key held, as another machine's memory comes in, whose ROM may be waiting for the next already.
    /// </summary>
    internal void Resume()
    {
        Reset();
        _isBusy = false;
        _isStale = false;
        _remaining = UpFrames * JupiterAceVideo.FrameCycles;
    }

    /// <summary>
    ///  Runs one T-state: lets go of the key held when its time is up, and presses the next, its shift first, when the
    ///  last has been let go long enough and the ROM wants it.
    /// </summary>
    /// <param name="tapeMoves">
    ///  Whether the tape moves, so the ROM isn't done with the last line however long it takes, and SPACE would stop
    ///  it.
    /// </param>
    internal void Tick(bool tapeMoves)
    {
        if (_isBusy)
        {
            bool takesKeys = (_ram[InputState] & TakesKeys) != 0;
            _isStale &= takesKeys;
            if (takesKeys && !_isStale)
            {
                _isBusy = false;
                _remaining = UpFrames * JupiterAceVideo.FrameCycles;
            }
        }

        if (_isBusy && tapeMoves) { return; }
        if (_remaining > 0 && --_remaining > 0) { return; }
        _isBusy = false;
        if (_down is { } down)
        {
            if (_isShifting)
            {
                PressKey(down.Key);
                return;
            }

            _keyboard.Hold(down.Key, down: false);
            if (down.With is { } with) { _keyboard.Hold(with, down: false); }
            _down = null;

            // The ROM takes ENTER while it is down, so by now it works on the line, or has done with it.
            _isBusy = down.Key == JupiterAceKey.Enter;
            _remaining = (_isBusy ? LongestWaitFrames : UpFrames) * JupiterAceVideo.FrameCycles;
            return;
        }

        if (_keys.Count == 0
            && _lines.Count > 0
            && !_isStale
            && (_ram[InputState] & TakesKeys) != 0
            && _isReady?.Invoke() == true)
        {
            foreach (byte code in _lines.Dequeue()) { Type(code); }
            Type('\r');
        }

        if (!_keys.TryDequeue(out (JupiterAceKey Key, JupiterAceKey? With) next)) { return; }
        _down = next;
        if (next.With is not { } shift)
        {
            PressKey(next.Key);
            return;
        }

        _keyboard.Hold(shift, down: true);
        _isShifting = true;
        _remaining = ShiftFrames * JupiterAceVideo.FrameCycles;
    }

    private static JupiterAceKey Digit(int digit) => digit switch
    {
        0 => JupiterAceKey.D0,
        <= 5 => JupiterAceKey.D1 + (digit - 1),
        _ => JupiterAceKey.D9 + (9 - digit)
    };

    private static JupiterAceKey Letter(int letter) => Enum.Parse<JupiterAceKey>([(char)(letter & 0xDF)]);

    private void PressKey(JupiterAceKey key)
    {
        _keyboard.Hold(key, down: true);
        _isShifting = false;
        _remaining = DownFrames * JupiterAceVideo.FrameCycles;
    }
}
