// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The IBM Personal Computer AT's keyboard, of 84 keys: it sends a code when a key goes down and two when it comes up,
///  and takes commands from the machine.
/// </summary>
/// <remarks>
///  <para>
///   From IBM's <i>Personal Computer AT Technical Reference</i> (1502494, March 1984), section 4. Its times are those,
///   the middle one where the manual gives a tolerance; it begins its test half a second after the power, of the
///   manual's 300 ms to 9 seconds. A code takes a millisecond here, as the manual gives no rate for the keyboard's
///   clock.
///  </para>
/// </remarks>
public sealed class AtKeyboard
{
    /// <summary>
    ///  The codes the keyboard holds, before one that says it had no room.
    /// </summary>
    public const int BufferSize = 16;

    /// <summary>
    ///  The code that goes before a key's own when the key comes up.
    /// </summary>
    public const byte BreakPrefix = 0xF0;

    private const byte Overrun = 0x00;
    private const byte Acknowledge = 0xFA;
    private const byte Passed = 0xAA;
    private const byte ResendRequest = 0xFE;

    private const byte SetIndicators = 0xED;
    private const byte Echo = 0xEE;
    private const byte SetRepeat = 0xF3;
    private const byte Enable = 0xF4;
    private const byte DefaultDisable = 0xF5;
    private const byte SetDefault = 0xF6;
    private const byte Resend = 0xFE;
    private const byte Reset = 0xFF;

    // 10 a second after half a second.
    private const byte DefaultRepeat = 0x2C;

    private const int TestMilliseconds = 750;
    private const int PowerOnMilliseconds = 500;

    // The keys' codes by the ones that the machine's controller makes of them, those of the first PC's keyboard.
    private static readonly byte[] s_codes = MakeCodes();

    private readonly Queue<byte> _codes = [];
    private readonly Queue<byte> _answers = [];
    private readonly bool[] _down = new bool[128];
    private readonly int _clocksPerMillisecond;
    private bool _isScanning = true;
    private bool _isOverrun;
    private byte _parameterOf;
    private byte _last;
    private bool _testsNext;
    private int _testing;
    private int _delay;
    private int _period;
    private int _repeating;
    private PcKey? _repeat;

    /// <summary>
    ///  Creates the keyboard with its power just on.
    /// </summary>
    /// <param name="clocksPerMillisecond">How many <see cref="Clock"/>s make a millisecond.</param>
    public AtKeyboard(int clocksPerMillisecond)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(clocksPerMillisecond);
        _clocksPerMillisecond = clocksPerMillisecond;
        SetRate(DefaultRepeat);
        _testing = (PowerOnMilliseconds + TestMilliseconds) * clocksPerMillisecond;
    }

    /// <summary>
    ///  Gets the lights: bit 0 Scroll Lock, 1 Num Lock and 2 Caps Lock.
    /// </summary>
    public byte Indicators { get; private set; }

    /// <summary>
    ///  Gets how many codes and answers the keyboard has still to send.
    /// </summary>
    public int Pending => _codes.Count + _answers.Count;

    /// <summary>
    ///  Gets whether a key that is pressed now would be sent.
    /// </summary>
    public bool TakesKeys => _testing == 0 && !_testsNext && IsScanning;

    /// <summary>
    ///  Gets whether a key's code waits to be sent.
    /// </summary>
    internal bool HasKeys => _codes.Count != 0;

    /// <summary>
    ///  Gets whether the keyboard is timing a self-test or a repeat.
    /// </summary>
    internal bool IsTiming => _testing != 0 || _repeat is not null;

    /// <summary>
    ///  Gets or sets the callback when a key gives the keyboard work.
    /// </summary>
    internal Action? Wake { get; set; }

    // A command that waits for its parameter stops the scanning.
    private bool IsScanning => _isScanning && _parameterOf == 0;

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is down.</returns>
    public bool IsDown(PcKey key) => (int)key < _down.Length && _down[(int)key];

    /// <summary>
    ///  Presses or lets go of a key. One that the keyboard doesn't have does nothing.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    public void SetKey(PcKey key, bool down)
    {
        int index = (int)key;
        if (index >= s_codes.Length) { return; }
        byte code = s_codes[index];
        if (code == 0 || _down[index] == down) { return; }
        _down[index] = down;
        if (_repeat == key) { _repeat = null; }
        if (!TakesKeys) { return; }
        if (down)
        {
            _repeat = key;
            _repeating = _delay;
        }

        if (!down) { Add(BreakPrefix); }
        Add(code);
        Wake?.Invoke();
    }

    /// <summary>
    ///  Lets go of every key.
    /// </summary>
    public void ReleaseAll()
    {
        for (int code = 1; code < _down.Length; code++)
        {
            if (_down[code]) { SetKey((PcKey)code, down: false); }
        }
    }

    /// <summary>
    ///  Ends the keyboard's start and its test, as if it had had its power for a while. Ctrl+Alt+Del finds it so, and the
    ///  BIOS, which leaves its memory test out then, looks for the keyboard before one just turned on would answer.
    /// </summary>
    public void EndPowerOn() => _testing = 0;

    /// <summary>
    ///  Runs one clock.
    /// </summary>
    /// <param name="isInhibited">Whether the machine holds the interface's clock line low.</param>
    internal void Clock(bool isInhibited)
    {
        if (_testing != 0)
        {
            if (--_testing == 0) { _answers.Enqueue(Passed); }
            return;
        }

        if (_repeat is not { } key || --_repeating > 0) { return; }
        _repeating = _period;

        // Only the first code of a key that is held goes in the buffer.
        if (IsScanning && !isInhibited && _codes.Count == 0) { Add(s_codes[(int)key]); }
    }

    /// <summary>
    ///  Takes the next byte that the keyboard sends.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <param name="isKey">Whether it comes from a key, and is not an answer.</param>
    /// <returns>Whether there was one.</returns>
    internal bool TrySend(out byte value, out bool isKey)
    {
        isKey = false;
        if (_answers.TryDequeue(out value))
        {
            if (value != ResendRequest) { _last = value; }
            if (_testsNext && _answers.Count == 0)
            {
                _testsNext = false;
                _testing = TestMilliseconds * _clocksPerMillisecond;
            }

            return true;
        }

        if (_testing != 0 || !_codes.TryDequeue(out value)) { return false; }
        isKey = true;
        _last = value;
        _isOverrun &= _codes.Count >= BufferSize;
        return true;
    }

    /// <summary>
    ///  Takes a byte from the machine: a command, or the parameter of the one before.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <returns>Whether the keyboard took it, which it doesn't while it tests itself.</returns>
    internal bool Receive(byte value)
    {
        if (_testing != 0) { return false; }
        byte command = _parameterOf;
        _parameterOf = 0;
        _testsNext = false;

        // A command in a parameter's place ends the first one. After the rate's, only Enable or Reset starts the
        // scanning again.
        if (command != 0 && value < SetIndicators)
        {
            if (command == SetIndicators)
            {
                Indicators = (byte)(value & 7);
            }
            else
            {
                SetRate((byte)(value & 0x7F));
            }

            Answer(Acknowledge);
            return true;
        }

        if (command == SetRepeat) { _isScanning = false; }
        switch (value)
        {
            case SetIndicators or SetRepeat:
                _parameterOf = value;
                break;
            case Echo:
                Answer(Echo);
                return true;
            case Enable:
                Clear();
                _isScanning = true;
                break;
            case DefaultDisable:
                Default();
                _isScanning = false;
                break;
            case SetDefault:
                Default();
                break;
            case Resend:
                Answer(_last);
                return true;
            case Reset:
                Default();
                Indicators = 0;
                _isScanning = true;
                _testsNext = true;
                break;
            case < SetIndicators:
                Answer(ResendRequest);
                return true;
        }

        Answer(Acknowledge);
        return true;
    }

    private void Answer(byte value)
    {
        _answers.Clear();
        _answers.Enqueue(value);
    }

    private void Default()
    {
        Clear();
        SetRate(DefaultRepeat);
    }

    private void Clear()
    {
        _codes.Clear();
        _isOverrun = false;
        _repeat = null;
    }

    // Bits 5 and 6 are the delay, in quarters of a second from the first; the rate is (8 + bits 0 to 2) * 2^(bits 3 and
    // 4) * 4.17 ms.
    private void SetRate(byte value)
    {
        _delay = ((value >> 5) + 1) * 250 * _clocksPerMillisecond;
        _period = (int)((long)(8 + (value & 7)) * (1 << (value >> 3 & 3)) * 417 * _clocksPerMillisecond / 100);
    }

    // The code after the sixteenth is the overrun code, and the rest are lost.
    private void Add(byte code)
    {
        if (_codes.Count < BufferSize)
        {
            _codes.Enqueue(code);
        }
        else if (!_isOverrun)
        {
            _isOverrun = true;
            _codes.Enqueue(Overrun);
        }
    }

    private static byte[] MakeCodes()
    {
        byte[] codes = new byte[128];
        for (int code = 1; code < AtKeyboardController.Translation.Length; code++)
        {
            // F7 and SysReq each have two; the keyboard's are 83h and 84h.
            byte key = AtKeyboardController.Translation[code];
            if (key <= (byte)AtKeyboardController.SystemRequest) { codes[key] = (byte)code; }
        }

        return codes;
    }
}
