// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The serial keyboard of the 128K and 512K, with an optional numeric keypad between it and the computer, or the
///  Plus's with the keypad and the arrow keys built in, by the protocol they talk on the VIA's CB1 and CB2.
/// </summary>
/// <remarks>
///  <para>
///   The keyboard drives the clock, CB1, whichever way the data on CB2 goes, high bit first [1]. It waits for the
///   computer to pull the data low, clocks in a command in eight 400 µs cycles, waits for the data to go high, and
///   sends its answer in eight 330 µs cycles [1]. Inquiry (<c>$10</c>) is answered with the next key transition, or Null
///   (<c>$7B</c>) once a quarter of a second has passed without one; Instant (<c>$14</c>) with one or Null at once;
///   Model Number (<c>$16</c>) resets the keyboard and gives its number; and Test (<c>$36</c>) gives ACK (<c>$7D</c>).
///  </para>
///  <para>
///   With a keypad, an Inquiry finds the keypad's own transition first: its answer is <c>$79</c>, and the Instant the
///   computer then sends gets the transition [1]. The keypad's talk with the keyboard behind it is not modeled, nor the
///   time it takes.
///  </para>
///  <para>
///   The Plus's keyboard says <c>$79</c> before the code of a key of its keypad or an arrow key, and gives the rest of
///   its transitions in the same order [3]. Shift with an arrow key is the keypad's <c>+</c>, <c>*</c>, <c>/</c> or
///   <c>=</c> [4], so before one of those the Plus's says that Shift is down [4]. The documents don't say when it takes
///   that back: Apple's firmware says that Shift is up before the next transition, unless that is another such key
///   going down or Shift is held, and says so again before each such key that comes up without it, as MAME runs it.
///  </para>
///  <para>
///   The answer to Model Number has bit 0 set, the keyboard's model in bits 1-3 and a device between it and the
///   computer in bits 4-6 [2]. The documents don't give the numbers: with the U.S. keyboard Apple's firmware answers
///   <c>$03</c>, with the keypad too <c>$13</c>, and the Plus's <c>$0B</c>, as MAME runs them.
///  </para>
///  <para>
///   A command the keyboard doesn't know gets no answer: after a time it clocks in another if the data is low, as it
///   does if the data stays low after a command [2]. The time isn't given; it is a quarter of a second here. Nor is it
///   given how long the keyboard takes to see the data go low, and to start an answer once it goes high; both are a
///   bit's 330 µs here. The keyboard's two-key rollover, which ignores a third key, isn't modeled. Transitions wait in
///   order until the computer asks. Model Number forgets those waiting and has the keys that are down reported again,
///   as the clearing of the keyboard's memory does for Caps Lock [2].
///  </para>
///  <para>
///   The Macintosh SE's keyboard is on the Apple Desktop Bus (<see cref="AdbTransceiver"/>), and none of this
///   protocol is used: it has the Plus's keys at codes of its own, with Control and Escape [5].
///  </para>
///  <para>
///   References: [1] <em>Inside Macintosh</em>, "The Macintosh Hardware", second draft (Apple, February 1985), "The
///   Keyboard and Keypad"; [2] <em>Macintosh Keyboard Specification</em> (Apple, revision B, November 1983);
///   [3] <em>Guide to the Macintosh Family Hardware</em>, second edition (Apple, 1990), chapter 7;
///   [4] <em>Inside Macintosh</em>, volume IV (Apple, 1986), "The User Interface Guidelines" and
///   "The Macintosh Plus Hardware"; [5] the Guide's chapter 8, figure 8-9.
///  </para>
/// </remarks>
public sealed class MacKeyboard
{
    /// <summary>
    ///  Marks a <see cref="MacKey"/> of the keypad.
    /// </summary>
    internal const int KeypadKey = 0x100;

    /// <summary>
    ///  Marks a <see cref="MacKey"/> of the Plus's keypad that is an arrow key's with Shift on the separate one.
    /// </summary>
    internal const int ShiftedKey = 0x200;

    /// <summary>
    ///  Marks a <see cref="MacKey"/> that only the Apple Desktop Bus keyboard has.
    /// </summary>
    internal const int AdbKey = 0x400;

    /// <summary>
    ///  The 68000 clocks a typed key is held down for, and then left up for: 50 ms.
    /// </summary>
    public const ulong HoldClocks = MacintoshMachine.ClocksPerSecond / 20;

    private const byte InquiryCommand = 0x10;
    private const byte InstantCommand = 0x14;
    private const byte ModelCommand = 0x16;
    private const byte TestCommand = 0x36;
    private const byte KeypadResponse = 0x79;
    private const byte NullResponse = 0x7B;
    private const byte Acknowledge = 0x7D;
    private const byte KeyboardModel = 0x03;
    private const byte KeypadModel = 0x13;
    private const byte PlusModel = 0x0B;
    private const byte KeyUp = 0x80;

    /// <summary>
    ///  The code <see cref="Type"/> takes for Command and A; those for the other letters follow it.
    /// </summary>
    public const int CommandA = 0x81;

    /// <summary>
    ///  The code <see cref="Type"/> takes for Command and Z.
    /// </summary>
    public const int CommandZ = CommandA + ('Z' - 'A');

    // The keyboard's times, in 68000 clocks.
    private static readonly ulong s_bit = Microseconds(330);
    private static readonly ulong s_sendSetup = Microseconds(40);
    private static readonly ulong s_sendLow = Microseconds(160);
    private static readonly ulong s_sendHigh = Microseconds(170);
    private static readonly ulong s_receiveLow = Microseconds(180);
    private static readonly ulong s_receiveHigh = Microseconds(220);
    private const ulong TimeoutClocks = MacintoshMachine.ClocksPerSecond / 4;

    // The U.S. keyboard's symbols, unshifted and shifted, in the order of their keys.
    private const string Plain = "1234567890-=[]\\;',./`";
    private const string Shifted = "!@#$%^&*()_+{}|:\"<>?~";

    private static readonly MacKey[] s_symbolKeys =
    [
        MacKey.D1, MacKey.D2, MacKey.D3, MacKey.D4, MacKey.D5, MacKey.D6, MacKey.D7, MacKey.D8, MacKey.D9, MacKey.D0,
        MacKey.Minus, MacKey.Equals, MacKey.LeftBracket, MacKey.RightBracket, MacKey.Backslash, MacKey.Semicolon,
        MacKey.Quote, MacKey.Comma, MacKey.Period, MacKey.Slash, MacKey.Grave
    ];

    private static readonly MacKey[] s_letterKeys =
    [
        MacKey.A, MacKey.B, MacKey.C, MacKey.D, MacKey.E, MacKey.F, MacKey.G, MacKey.H, MacKey.I, MacKey.J, MacKey.K,
        MacKey.L, MacKey.M, MacKey.N, MacKey.O, MacKey.P, MacKey.Q, MacKey.R, MacKey.S, MacKey.T, MacKey.U, MacKey.V,
        MacKey.W, MacKey.X, MacKey.Y, MacKey.Z
    ];

    private readonly Via6522 _via;
    private readonly AdbKeyboard? _adb;
    private readonly Queue<byte> _transitions = new();
    private readonly Queue<byte> _keypadTransitions = new();
    private readonly List<MacKey> _down = [];

    // Keys held down that typing has let up until its key is.
    private readonly List<MacKey> _lifted = [];
    private readonly Queue<byte> _typed = new();
    private MacKey? _typing;
    private bool _hasKeypad;
    private bool _addsShift;
    private bool _pressedKey;
    private MacKey? _typingModifier;
    private ulong _nextTyping = ulong.MaxValue;
    private MacKeyboardState _state;
    private ulong _next = ulong.MaxValue;
    private ulong _inquiryEnds;
    private bool _isPulledLow;
    private byte _shift;
    private int _bits;
    private bool _wakes;

    /// <summary>
    ///  Creates the keyboard, with nothing pressed.
    /// </summary>
    /// <param name="via">The VIA whose CB1 and CB2 it is on.</param>
    /// <param name="hasBuiltInKeypad">Whether it is the Plus's, with the keypad and the arrow keys.</param>
    internal MacKeyboard(Via6522 via, bool hasBuiltInKeypad = false)
    {
        _via = via;
        HasBuiltInKeypad = hasBuiltInKeypad;
    }

    /// <summary>
    ///  Creates the Macintosh SE's keyboard, with nothing pressed: its keys go to the one on the Apple Desktop Bus.
    /// </summary>
    /// <param name="via">The VIA.</param>
    /// <param name="adb">The keyboard on the bus.</param>
    internal MacKeyboard(Via6522 via, AdbKeyboard adb)
        : this(via, hasBuiltInKeypad: true)
    {
        _adb = adb;
    }

    /// <summary>
    ///  Gets whether the keypad and the arrow keys are built in, as on the Plus's and the Macintosh SE's keyboards.
    /// </summary>
    public bool HasBuiltInKeypad { get; }

    /// <summary>
    ///  Gets or sets whether the separate keypad is plugged in between the keyboard and the computer. Its keys can be
    ///  pressed only while it is; unplugging it lets go of them, unreported.
    /// </summary>
    /// <exception cref="InvalidOperationException">The keyboard has a keypad built in.</exception>
    public bool HasKeypad
    {
        get => _hasKeypad;
        set
        {
            if (HasBuiltInKeypad) { throw new InvalidOperationException("The keypad is built in."); }
            _hasKeypad = value;
            if (value) { return; }
            _down.RemoveAll(IsKeypad);
            _keypadTransitions.Clear();
        }
    }

    /// <summary>
    ///  Gets how many typed characters are queued or held down.
    /// </summary>
    public int Pending => _typed.Count + (_typing is not null ? 1 : 0);

    /// <summary>
    ///  Gets the 68000 clock of the next thing the keyboard does by itself, or <see cref="ulong.MaxValue"/> for none.
    /// </summary>
    internal ulong NextEvent => _wakes ? 0 : Math.Min(_next, _nextTyping);

    /// <summary>
    ///  Presses a key; one already down stays so, also after typing that holds it down is done with it.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether there is such a key.</returns>
    public bool Press(MacKey key)
    {
        if (!Enum.IsDefined(key) || !HasKey(key)) { return false; }

        // A key that typing holds down is no longer typing's to release.
        if (key == _typing) { _pressedKey = false; }
        if (key == _typingModifier) { _typingModifier = null; }
        _lifted.Remove(key);
        Down(key);
        return true;
    }

    /// <summary>
    ///  Releases a key; one already up stays so.
    /// </summary>
    /// <param name="key">The key.</param>
    public void Release(MacKey key)
    {
        _lifted.Remove(key);
        Up(key);
    }

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is down.</returns>
    public bool IsDown(MacKey key) => _down.Contains(key);

    /// <summary>
    ///  Releases every key and forgets what was typed.
    /// </summary>
    public void ReleaseAll()
    {
        while (_down.Count > 0) { Release(_down[^1]); }
        _lifted.Clear();
        _typed.Clear();
        _typing = null;
        _nextTyping = ulong.MaxValue;
    }

    /// <summary>
    ///  Forgets what was typed, letting go of the keys that typing holds down. The other keys stay down.
    /// </summary>
    internal void StopTyping()
    {
        _typed.Clear();
        EndTyping();
        _nextTyping = ulong.MaxValue;
    }

    /// <summary>
    ///  Queues a character to type, its key held for <see cref="HoldClocks"/> with Shift or Command if it needs it. A
    ///  key that is down when its turn comes types nothing and stays down.
    /// </summary>
    /// <param name="code">
    ///  An ASCII character the U.S. keyboard has, carriage return for Return, 3 for Enter (the keypad's
    ///  where it is built in), 8 or 127 for Backspace, 9 for Tab, 27 for Escape on the Macintosh SE's, 28 to 31 for the
    ///  arrow keys left, right, up and down where there is a keypad, or <see cref="CommandA"/> to
    ///  <see cref="CommandZ"/> for Command with a letter.
    /// </param>
    /// <returns>Whether the keyboard has a key for it; one it has none for is left out.</returns>
    public bool Type(int code)
    {
        if (!IsCommand(code) && !(TryMap(code, out MacKey key, out _) && HasKey(OwnKey(key)))) { return false; }
        _typed.Enqueue((byte)code);
        if (_nextTyping == ulong.MaxValue) { _nextTyping = 0; }
        return true;
    }

    /// <summary>
    ///  Gets the key with an Apple Desktop Bus code [5], which names a key here on any of the models' keyboards.
    /// </summary>
    /// <param name="code">The code.</param>
    /// <returns>The key, or null when no Macintosh keyboard here has one with it.</returns>
    public static MacKey? FromAdbCode(int code)
    {
        foreach (MacKey key in Enum.GetValues<MacKey>())
        {
            if (AdbCode(key) == code) { return key; }
        }

        return null;
    }

    /// <summary>
    ///  Gets the key, and whether Shift, that type a character.
    /// </summary>
    /// <param name="code">The character, as <see cref="Type"/> takes it, but for Command with a letter.</param>
    /// <param name="key">Receives the key.</param>
    /// <param name="shift">Receives whether Shift is held with it.</param>
    /// <returns>Whether there is a key for it, on the keyboard or, for an arrow, on the keypad.</returns>
    public static bool TryMap(int code, out MacKey key, out bool shift)
    {
        shift = false;
        key = MacKey.Space;
        switch (code)
        {
            case ' ':
                return true;
            case '\r':
                key = MacKey.Return;
                return true;
            case 3:
                key = MacKey.Enter;
                return true;
            case 8 or 127:
                key = MacKey.Backspace;
                return true;
            case '\t':
                key = MacKey.Tab;
                return true;
            case 0x1B:
                key = MacKey.Escape;
                return true;
            case 0x1C:
                key = MacKey.KeypadLeft;
                return true;
            case 0x1D:
                key = MacKey.KeypadRight;
                return true;
            case 0x1E:
                key = MacKey.KeypadUp;
                return true;
            case 0x1F:
                key = MacKey.KeypadDown;
                return true;
            case >= 'a' and <= 'z':
                key = s_letterKeys[code - 'a'];
                return true;
            case >= 'A' and <= 'Z':
                key = s_letterKeys[code - 'A'];
                shift = true;
                return true;
            case > ' ' and < 127:
                int index = Plain.IndexOf((char)code, StringComparison.Ordinal);
                if (index < 0)
                {
                    index = Shifted.IndexOf((char)code, StringComparison.Ordinal);
                    shift = true;
                }

                key = s_symbolKeys[index];
                return true;
            default:
                return false;
        }
    }

    /// <summary>
    ///  Tells the keyboard whether the computer is pulling the data line low.
    /// </summary>
    /// <param name="isPulledLow">Whether it is.</param>
    /// <param name="clock">The 68000 clock.</param>
    internal void DataChanged(bool isPulledLow, ulong clock)
    {
        if (isPulledLow == _isPulledLow) { return; }
        _isPulledLow = isPulledLow;
        switch (_state)
        {
            case MacKeyboardState.Idle or MacKeyboardState.Answering when isPulledLow:
                Go(MacKeyboardState.Attention, clock + s_bit);
                break;
            case MacKeyboardState.Attention when !isPulledLow:
                Go(MacKeyboardState.Idle, ulong.MaxValue);
                break;
            case MacKeyboardState.Ready when !isPulledLow:
                Answer(clock);
                break;
        }
    }

    /// <summary>
    ///  Does what is due by a clock.
    /// </summary>
    /// <param name="clock">The 68000 clock.</param>
    internal void Advance(ulong clock)
    {
        if (clock >= _nextTyping) { AdvanceTyping(clock); }
        if (_wakes)
        {
            _wakes = false;
            _next = Math.Min(_inquiryEnds, clock + s_bit);
        }

        while (clock >= _next) { AdvanceLine(_next); }
    }

    private void AdvanceLine(ulong clock)
    {
        switch (_state)
        {
            case MacKeyboardState.Attention:
                _shift = 0;
                _bits = 0;
                StartCommandBit(clock);
                break;
            case MacKeyboardState.CommandLow:
                _via.CB1 = true;
                Go(MacKeyboardState.CommandHigh, clock + s_receiveHigh);
                break;
            case MacKeyboardState.CommandHigh:
                if (++_bits < 8) { StartCommandBit(clock); }
                else if (_shift is not (InquiryCommand or InstantCommand or ModelCommand or TestCommand))
                {
                    Go(MacKeyboardState.Unanswered, clock + TimeoutClocks);
                }
                else if (_isPulledLow) { Go(MacKeyboardState.Ready, clock + TimeoutClocks); }
                else { Answer(clock); }
                break;
            case MacKeyboardState.Answering:
                _shift = Response();
                _bits = 0;
                StartAnswerBit(clock);
                break;
            case MacKeyboardState.Ready:
            case MacKeyboardState.Unanswered:
                Listen(clock);
                break;
            case MacKeyboardState.AnswerData:
                _via.CB1 = false;
                Go(MacKeyboardState.AnswerLow, clock + s_sendLow);
                break;
            case MacKeyboardState.AnswerLow:
                _via.CB1 = true;
                Go(MacKeyboardState.AnswerHigh, clock + s_sendHigh - s_sendSetup);
                break;
            case MacKeyboardState.AnswerHigh:
                if (++_bits < 8)
                {
                    StartAnswerBit(clock);
                    break;
                }

                _via.CB2 = true;
                Listen(clock);
                break;
            default:
                _next = ulong.MaxValue;
                break;
        }
    }

    // Waits for a command, which the computer may already be ready to send.
    private void Listen(ulong clock)
    {
        if (_isPulledLow) { Go(MacKeyboardState.Attention, clock + s_bit); }
        else { Go(MacKeyboardState.Idle, ulong.MaxValue); }
    }

    // The computer puts a bit on the data as the clock falls and the keyboard reads it after the clock has risen; the
    // VIA here has the bit it will put there before the fall.
    private void StartCommandBit(ulong clock)
    {
        _shift = (byte)((_shift << 1) | (_via.CB2Output ? 1 : 0));
        _via.CB1 = false;
        Go(MacKeyboardState.CommandLow, clock + s_receiveLow);
    }

    private void StartAnswerBit(ulong clock)
    {
        _via.CB2 = (_shift & 0x80) != 0;
        _shift <<= 1;
        Go(MacKeyboardState.AnswerData, clock + s_sendSetup);
    }

    // The computer is ready for the answer to the command in _shift.
    private void Answer(ulong clock)
    {
        _inquiryEnds = clock + TimeoutClocks;
        if (_shift == ModelCommand) { ResetKeys(); }
        bool isWaiting = _shift == InquiryCommand && _transitions.Count == 0 && _keypadTransitions.Count == 0;
        Go(MacKeyboardState.Answering, isWaiting ? _inquiryEnds : clock + s_bit);
    }

    private byte Response()
    {
        switch (_shift)
        {
            case InquiryCommand when _keypadTransitions.Count > 0:
                return KeypadResponse;
            case InstantCommand when _keypadTransitions.TryDequeue(out byte keypad):
                return keypad;
            case InquiryCommand or InstantCommand when _transitions.TryDequeue(out byte transition):
                return transition;
            case ModelCommand:
                return HasBuiltInKeypad ? PlusModel : HasKeypad ? KeypadModel : KeyboardModel;
            case TestCommand:
                return Acknowledge;
            default:
                return NullResponse;
        }
    }

    private void Down(MacKey key)
    {
        if (_down.Contains(key)) { return; }
        _down.Add(key);
        Report(key, isUp: false);
    }

    private void Up(MacKey key)
    {
        if (_down.Remove(key)) { Report(key, isUp: true); }
    }

    private void Report(MacKey key, bool isUp)
    {
        if (_adb is not null)
        {
            _adb.SetKey(AdbCode(key), !isUp);
            return;
        }

        byte transition = (byte)((int)key | (isUp ? KeyUp : 0));
        if (HasBuiltInKeypad)
        {
            ReportShift(key, isUp);
            if (IsKeypad(key)) { _transitions.Enqueue(KeypadResponse); }
            _transitions.Enqueue(transition);
        }
        else { (IsKeypad(key) ? _keypadTransitions : _transitions).Enqueue(transition); }

        // An Inquiry waiting for a key is answered now.
        if (_state == MacKeyboardState.Answering && _shift == InquiryCommand && _next == _inquiryEnds)
        {
            _wakes = true;
        }
    }

    // The Shift that the Plus's keyboard adds for the keys that are arrows without it on the separate keypad.
    private void ReportShift(MacKey key, bool isUp)
    {
        bool isShifted = ((int)key & ShiftedKey) != 0;
        if (isShifted && !isUp)
        {
            _transitions.Enqueue((byte)MacKey.Shift);
            _addsShift = !IsDown(MacKey.Shift);
        }
        else if (_addsShift || (isShifted && !IsDown(MacKey.Shift)))
        {
            _transitions.Enqueue((byte)MacKey.Shift | KeyUp);
            _addsShift = false;
        }
    }

    private void ResetKeys()
    {
        _addsShift = false;
        _transitions.Clear();
        _keypadTransitions.Clear();
        foreach (MacKey key in _down) { Report(key, isUp: false); }
    }

    private void AdvanceTyping(ulong clock)
    {
        _nextTyping = clock + HoldClocks;
        if (_typing is not null)
        {
            EndTyping();
            return;
        }

        if (!_typed.TryDequeue(out byte code))
        {
            _nextTyping = ulong.MaxValue;
            return;
        }

        MacKey? needed = null;
        if (IsCommand(code)) { needed = MacKey.Command; }
        TryMap(needed is null ? code : code - CommandA + 'a', out MacKey key, out bool shift);
        key = OwnKey(key);

        // The keypad may have been unplugged since.
        if (!HasKey(key)) { return; }
        if (shift) { needed = MacKey.Shift; }
        _typingModifier = needed is { } wanted && !IsDown(wanted) ? needed : null;
        if (_typingModifier is { } pressed) { Down(pressed); }

        // A small letter needs Caps Lock up while it is typed, and a character without Shift needs Shift up.
        if (code is >= (byte)'a' and <= (byte)'z') { Lift(MacKey.CapsLock); }
        if (!shift && code is > (byte)' ' and < 0x7F) { Lift(MacKey.Shift); }

        // A key that is down already isn't typing's to press or to release.
        _pressedKey = !IsDown(key);
        Down(key);
        _typing = key;
    }

    private void Lift(MacKey key)
    {
        if (!IsDown(key)) { return; }
        Up(key);
        _lifted.Add(key);
    }

    private void EndTyping()
    {
        if (_typing is not { } held) { return; }
        if (_pressedKey) { Up(held); }
        if (_typingModifier is { } modifier) { Up(modifier); }
        foreach (MacKey lifted in _lifted) { Down(lifted); }
        _lifted.Clear();
        _typing = null;
    }

    private static bool IsCommand(int code) => code is >= CommandA and <= CommandZ;

    private void Go(MacKeyboardState state, ulong next)
    {
        _state = state;
        _next = next;
        _wakes = false;
    }

    private bool HasKey(MacKey key)
    {
        if (((int)key & AdbKey) != 0) { return _adb is not null; }
        return HasBuiltInKeypad
            ? key != MacKey.Enter
            : !IsKeypad(key) || (HasKeypad && ((int)key & ShiftedKey) == 0);
    }

    // The Apple Standard Keyboard's code [5]: the older keyboard's without its low 1, and with $40 for the keypad,
    // whose arrows and shifted keys have codes of their own.
    private static byte AdbCode(MacKey key) => key switch
    {
        MacKey.KeypadLeft => AdbKeyboard.LeftArrow,
        MacKey.KeypadRight => AdbKeyboard.RightArrow,
        MacKey.KeypadDown => AdbKeyboard.DownArrow,
        MacKey.KeypadUp => AdbKeyboard.UpArrow,
        MacKey.KeypadMultiply => 0x43,
        MacKey.KeypadPlus => 0x45,
        MacKey.KeypadDivide => 0x4B,
        MacKey.KeypadEquals => 0x51,
        _ => (byte)((((int)key & 0x7F) >> 1) | (IsKeypad(key) ? 0x40 : 0))
    };

    // The Plus's one Enter is the keypad's.
    private MacKey OwnKey(MacKey key) => HasBuiltInKeypad && key == MacKey.Enter ? MacKey.KeypadEnter : key;

    private static bool IsKeypad(MacKey key) => ((int)key & KeypadKey) != 0;

    private static ulong Microseconds(ulong time) => ((time * MacintoshMachine.ClocksPerSecond) + 500_000) / 1_000_000;
}
