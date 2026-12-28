// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Zx81;

/// <summary>
///  Types on the keyboard, a T-state at a time on the machine's thread, in the order typed: each key is held for some
///  of the display's frames, then let go for some.
/// </summary>
/// <remarks>
///  <para>
///   The ROM reads the keyboard once in each frame that it shows, and takes a key when it has found the same one twice
///   after some frames without, so a key is down for <see cref="DownFrames"/> frames and up for <see cref="UpFrames"/>.
///   It loses a key that comes while it works on the last, which can take a ZX81 in <c>SLOW</c> half a second, as it
///   writes the whole line out again for each. So the next key waits, as a person would, until the ROM waits for it.
///  </para>
///  <para>
///   The ZX80's ROM, or the ZX81's in <c>FAST</c>, shows its picture only while it waits for a key, so the picture's
///   interrupts tell. In <c>SLOW</c> the ROM goes around a loop of two instructions that test a bit of its variable
///   CDFLAG. That it took the last key shows in its variable DEBOUNCE, at <c>$4027</c>, where it then puts <c>$FF</c> (I. Logan and
///   F. O'Hara, <i>The Complete Timex TS1000/Sinclair ZX81 ROM Disassembly</i>, <c>$04CF</c> and <c>$0F4B</c>). If it
///   didn't, a program reads the keyboard itself, and the next key comes without a wait.
///  </para>
///  <para>
///   The keyboard has a character or a keyword on each key that BASIC's mode chooses: this types the characters of its
///   L mode, which are the same in the others where BASIC takes characters. Letters have no case.
///  </para>
/// </remarks>
public sealed class Zx81Typing
{
    /// <summary>
    ///  The frames a key is held.
    /// </summary>
    public const int DownFrames = 4;

    /// <summary>
    ///  The frames a key is up before the next, once the ROM waits for one.
    /// </summary>
    public const int UpFrames = 7;

    /// <summary>
    ///  The frames after which the next key comes though the ROM doesn't wait for one, as while a program runs.
    /// </summary>
    public const int LongestWaitFrames = 200;

    /// <summary>
    ///  The frames after which the first key comes though the ROM doesn't wait for one yet. Its check of 16 KB of RAM
    ///  and the first picture take up to 250.
    /// </summary>
    public const int LongestStartFrames = 600;

    /// <summary>
    ///  The code of GRAPHICS on a ZX81 or HOME on a ZX80: SHIFT and 9.
    /// </summary>
    public const int Graphics = 0x80;

    /// <summary>
    ///  The code of a ZX81's FUNCTION: SHIFT and NEWLINE.
    /// </summary>
    public const int Function = 0x81;

    private const string Symbols = ":;?/)($=+-`,><\"*";

    private static readonly Zx81Key[] s_symbolKeys =
    [
        Zx81Key.Z, Zx81Key.X, Zx81Key.C, Zx81Key.V, Zx81Key.O, Zx81Key.I, Zx81Key.U, Zx81Key.L, Zx81Key.K, Zx81Key.J,
        Zx81Key.Space, Zx81Key.Period, Zx81Key.M, Zx81Key.N, Zx81Key.P, Zx81Key.B
    ];

    // Places in the RAM: DEBOUNCE, and CDFLAG, whose bit 7 is SLOW.
    private const int Debounce = 0x27;
    private const int DisplayFlags = 0x3B;
    private const byte IsSlow = 0x80;

    private readonly Zx81Keyboard _keyboard;
    private readonly byte[] _ram;
    private readonly bool _isZx80;
    private readonly int _cyclesPerFrame;
    private readonly Queue<(Zx81Key Key, bool Shift)> _keys = new();
    private (Zx81Key Key, bool Shift)? _down;
    private bool _lastReturn;
    private int _remaining;

    // Whether the ROM has taken the last key, and, once that has been let go, still has to wait for another.
    private bool _isTaken;
    private bool _isBusy;

    /// <summary>
    ///  Creates the typist.
    /// </summary>
    /// <param name="keyboard">The keyboard.</param>
    /// <param name="ram">The machine's RAM.</param>
    /// <param name="isZx80">Whether the ROM is the ZX80's, which has some characters on other keys.</param>
    /// <param name="cyclesPerFrame">The T-states of a frame.</param>
    internal Zx81Typing(Zx81Keyboard keyboard, byte[] ram, bool isZx80, int cyclesPerFrame)
    {
        _keyboard = keyboard;
        _ram = ram;
        _isZx80 = isZx80;
        _cyclesPerFrame = cyclesPerFrame;
        Reset();
    }

    /// <summary>
    ///  Gets the largest code.
    /// </summary>
    public int LastKey => _isZx80 ? Graphics : Function;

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
    ///  The character: ASCII, with 8 for RUBOUT, 13 or 10 for NEWLINE, 3 for BREAK, 27 for EDIT, 28 to 31 for the
    ///  cursor keys, right, left, up and down, and <c>`</c> for the pound sign; or <see cref="Graphics"/> or
    ///  <see cref="Function"/>.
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
    /// <param name="shift">Whether to hold SHIFT with it.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="key"/> isn't a key.</exception>
    public void Type(Zx81Key key, bool shift = false)
    {
        Zx81Keyboard.Check(key);
        _lastReturn = false;
        _keys.Enqueue((key, shift));
    }

    /// <summary>
    ///  Gets the key for a character.
    /// </summary>
    /// <param name="code">The character, as <see cref="Type(int)"/> takes it.</param>
    /// <returns>The key and whether SHIFT goes with it, or null for a character the keyboard has none for.</returns>
    public (Zx81Key Key, bool Shift)? Key(int code)
    {
        switch (code)
        {
            case 3 or ' ': return (Zx81Key.Space, false);
            case '\b': return (Zx81Key.D0, true);
            case '\r' or '\n': return (Zx81Key.NewLine, false);
            case 0x1B: return (_isZx80 ? Zx81Key.NewLine : Zx81Key.D1, true);
            case 28: return (Zx81Key.D8, true);
            case 29: return (Zx81Key.D5, true);
            case 30: return (Zx81Key.D7, true);
            case 31: return (Zx81Key.D6, true);
            case '.': return (Zx81Key.Period, false);
            case '"' when _isZx80: return (Zx81Key.Y, true);
            case '*' when _isZx80: return (Zx81Key.P, true);
            case Graphics: return (Zx81Key.D9, true);
            case Function when !_isZx80: return (Zx81Key.NewLine, true);
            case >= '0' and <= '9': return (Digit(code - '0'), false);
            case (>= 'A' and <= 'Z') or (>= 'a' and <= 'z'):
                return (Enum.Parse<Zx81Key>([(char)(code & 0xDF)]), false);
        }

        int symbol = code is > ' ' and < 0x7F ? Symbols.IndexOf((char)code) : -1;
        return symbol < 0 ? null : (s_symbolKeys[symbol], true);
    }

    /// <summary>
    ///  Lets go of the key held, and waits for the ROM, which starts again, before the next.
    /// </summary>
    internal void Reset()
    {
        if (_down is { } down) { Hold(down, down: false); }
        _down = null;
        _isTaken = false;
        _isBusy = true;
        _remaining = LongestStartFrames * _cyclesPerFrame;
    }

    /// <summary>
    ///  Runs one T-state: lets go of the key held when its time is up, and presses the next when the ROM has waited for
    ///  it long enough.
    /// </summary>
    /// <param name="waitsInLoop">Whether the Z80 is in the ZX81's ROM's loop that waits for a key.</param>
    /// <param name="interrupts">Whether it acknowledges an interrupt of the picture's.</param>
    internal void Tick(bool waitsInLoop, bool interrupts)
    {
        if (_down is not null && _ram[Debounce] == 0xFF) { _isTaken = true; }
        bool isPictureOfWait = interrupts && (_isZx80 || (_ram[DisplayFlags] & IsSlow) == 0);
        if (_isBusy && _down is null && (waitsInLoop || isPictureOfWait))
        {
            _isBusy = false;
            _remaining = UpFrames * _cyclesPerFrame;
        }

        if (_remaining > 0 && --_remaining > 0) { return; }

        // From here the ROM has had its time.
        _isBusy = false;
        if (_down is { } down)
        {
            Hold(down, down: false);
            _down = null;
            _isBusy = _isZx80 || _isTaken;
            _remaining = (_isBusy ? LongestWaitFrames : UpFrames) * _cyclesPerFrame;
            return;
        }

        if (!_keys.TryDequeue(out (Zx81Key Key, bool Shift) next)) { return; }
        _down = next;
        _isTaken = false;
        Hold(next, down: true);
        _remaining = DownFrames * _cyclesPerFrame;
    }

    private static Zx81Key Digit(int digit) => digit switch
    {
        0 => Zx81Key.D0,
        <= 5 => Zx81Key.D1 + (digit - 1),
        _ => Zx81Key.D9 + (9 - digit)
    };

    private void Hold((Zx81Key Key, bool Shift) key, bool down)
    {
        if (key.Shift) { _keyboard.Hold(Zx81Key.Shift, down); }
        _keyboard.Hold(key.Key, down);
    }
}
