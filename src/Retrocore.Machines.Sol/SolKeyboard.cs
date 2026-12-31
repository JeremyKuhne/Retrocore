// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  The Sol capacitive keyboard and its <c>U18</c> encoder PROM, read at port <c>$FC</c> with its active-low ready flag
///  at bit 0 of port <c>$FA</c> (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, Table 7-4 pp. VII-18..21,
///  §8.5.3 p. VIII-19, §8.6.2 pp. VIII-38..45; schematic <c>104002</c>, p. X-22).
/// </summary>
public sealed class SolKeyboard
{
    /// <summary>
    ///  The highest byte value accepted by <see cref="CanTypeCode"/> and <see cref="Type"/>.
    /// </summary>
    public const int MaximumTypedCode = 0xFF;

    // ~1 ms gap at 2.045 MHz so firmware polling loops reliably observe the ready transition between queued bytes.
    private const int DeliveryGapCycles = 2048;

    private readonly bool _initialUpperCase;
    private readonly Queue<byte> _typed = new();

    private bool _leftShiftHeld;
    private bool _rightShiftHeld;
    private bool _leftControlHeld;
    private bool _rightControlHeld;
    private bool _upperCaseHeld;
    private bool _repeatHeld;
    private bool _localHeld;
    private ulong _heldLow;
    private ulong _heldHigh;

    private SolKey? _repeatingKey;
    private int _repeatRemaining;
    private int _deliveryGap;
    private bool _latchedFromTyped;

    /// <summary>
    ///  Creates a Sol keyboard for the specified model.
    /// </summary>
    /// <param name="model">The Sol model (the Sol-10 omits the 15-key arithmetic keypad).</param>
    /// <param name="upperCase">Whether the <c>UPPER CASE</c> latch starts engaged.</param>
    public SolKeyboard(SolModel model, bool upperCase = false)
    {
        Model = model;
        _initialUpperCase = upperCase;
        UpperCase = upperCase;
    }

    /// <summary>
    ///  Gets the Sol model whose keyboard layout is emulated.
    /// </summary>
    public SolModel Model { get; }

    /// <summary>
    ///  Gets whether a key code is latched and waiting to be read from port <c>$FC</c>.
    /// </summary>
    public bool KeyReady { get; private set; }

    /// <summary>
    ///  Gets the last key code latched by the encoder (read by <c>IN $FC</c>).
    /// </summary>
    public byte Data { get; private set; }

    /// <summary>
    ///  Gets whether the <c>SHIFT LOCK</c> latch is engaged (set by <c>SHIFT LOCK</c>, cleared by either <c>SHIFT</c>).
    /// </summary>
    public bool ShiftLock { get; private set; }

    /// <summary>
    ///  Gets or sets whether the <c>UPPER CASE</c> latch is engaged (forces <c>A</c>–<c>Z</c> to <c>$41</c>–<c>$5A</c>
    ///  without affecting digits or symbols).
    /// </summary>
    public bool UpperCase { get; set; }

    /// <summary>
    ///  Gets whether the <c>LOCAL</c> latch is engaged.
    /// </summary>
    public bool Local { get; private set; }

    /// <summary>
    ///  Gets whether the <c>BREAK</c> key is currently held down.
    /// </summary>
    public bool BreakHeld { get; private set; }

    /// <summary>
    ///  Gets the number of typed bytes still waiting to be read, including the currently latched byte if ready.
    /// </summary>
    public int Pending => _typed.Count + (KeyReady ? 1 : 0);

    /// <summary>
    ///  Gets or sets the callback raised when both <c>UPPER CASE</c> and <c>REPEAT</c> are held simultaneously
    ///  (<c>104002</c> <c>U27</c> hardware restart).
    /// </summary>
    internal Action? RestartRequested { get; set; }

    /// <summary>
    ///  Gets whether the keyboard has pending timed work (queued characters, delivery gap, or active repeat).
    /// </summary>
    internal bool IsActive => _typed.Count > 0 || _deliveryGap > 0 || (_repeatHeld && _repeatingKey.HasValue);

    /// <summary>
    ///  Reports whether the specified physical key is currently held down.
    /// </summary>
    /// <param name="key">The key to test.</param>
    /// <returns><see langword="true"/> if the key is currently held down.</returns>
    public bool IsHeld(SolKey key) => key switch
    {
        SolKey.Shift => _leftShiftHeld,
        SolKey.RightShift => _rightShiftHeld,
        SolKey.Control => _leftControlHeld,
        SolKey.RightControl => _rightControlHeld,
        SolKey.Local => _localHeld,
        SolKey.Break => BreakHeld,
        SolKey.UpperCase => _upperCaseHeld,
        SolKey.Repeat => _repeatHeld,
        _ => IsKeyHeld(key),
    };

    /// <summary>
    ///  Reports whether the specified physical key exists on this model's keyboard.
    /// </summary>
    /// <param name="key">The key to test.</param>
    /// <returns><see langword="true"/> if the key is defined and present on this model.</returns>
    public bool HasKey(SolKey key) =>
        Enum.IsDefined(key) && (Model != SolModel.Sol10 || key < SolKey.KeypadMinus);

    /// <summary>
    ///  Reports whether the Sol keyboard encoder (Table 7-4 / <c>U18</c> PROM) can produce <paramref name="code"/>.
    /// </summary>
    /// <param name="code">The character code to check.</param>
    /// <returns><see langword="true"/> for <c>$00</c>–<c>$7F</c> and the eight high-bit special keys.</returns>
    public static bool CanTypeCode(int code) => code switch
    {
        >= 0x00 and <= 0x7F => true,
        0x80 or 0x81 or 0x8B or 0x8C or 0x8E or 0x93 or 0x97 or 0x9A => true,
        _ => false,
    };

    /// <summary>
    ///  Queues a character code to be delivered through port <c>$FC</c> if the Sol keyboard can produce it.
    /// </summary>
    /// <param name="code">The character code to type.</param>
    /// <returns><see langword="true"/> if the code was accepted and queued.</returns>
    public bool Type(int code)
    {
        if (!CanTypeCode(code))
        {
            return false;
        }

        QueueKey((byte)code);
        return true;
    }

    /// <summary>
    ///  Queues a raw key byte for delivery through port <c>$FC</c>. If the latch is idle and no gap is running, it is
    ///  delivered immediately.
    /// </summary>
    /// <param name="code">The byte to deliver.</param>
    public void QueueKey(byte code)
    {
        if (!KeyReady && _typed.Count == 0 && _deliveryGap == 0)
        {
            Data = code;
            KeyReady = true;
            _latchedFromTyped = true;
        }
        else
        {
            _typed.Enqueue(code);
        }
    }

    /// <summary>
    ///  Presses a physical key on the Sol keyboard.
    /// </summary>
    /// <param name="key">The key to press.</param>
    /// <returns><see langword="true"/> if the key exists on this model.</returns>
    public bool Press(SolKey key)
    {
        if (!HasKey(key))
        {
            return false;
        }

        switch (key)
        {
            case SolKey.Shift:
                _leftShiftHeld = true;
                ShiftLock = false;
                return true;

            case SolKey.RightShift:
                _rightShiftHeld = true;
                ShiftLock = false;
                return true;

            case SolKey.ShiftLock:
                ShiftLock = true;
                SetKeyHeld(SolKey.ShiftLock, held: true);
                return true;

            case SolKey.Control:
                _leftControlHeld = true;
                return true;

            case SolKey.RightControl:
                _rightControlHeld = true;
                return true;

            case SolKey.Local:
                if (!_localHeld)
                {
                    _localHeld = true;
                    Local = !Local;
                }

                return true;

            case SolKey.Break:
                BreakHeld = true;
                return true;

            case SolKey.UpperCase:
                if (!_upperCaseHeld)
                {
                    _upperCaseHeld = true;
                    UpperCase = !UpperCase;
                    if (_repeatHeld)
                    {
                        RestartRequested?.Invoke();
                    }
                }

                return true;

            case SolKey.Repeat:
                if (!_repeatHeld)
                {
                    _repeatHeld = true;
                    _repeatRemaining = SolTiming.RepeatIntervalCycles;
                    if (_upperCaseHeld)
                    {
                        RestartRequested?.Invoke();
                    }
                }

                return true;
        }

        if (IsKeyHeld(key))
        {
            return true;
        }

        SetKeyHeld(key, held: true);
        if (TryEncode(key, out byte code))
        {
            if (_latchedFromTyped || _typed.Count > 0 || _deliveryGap > 0)
            {
                _typed.Enqueue(code);
            }
            else
            {
                Data = code;
                KeyReady = true;
                _latchedFromTyped = false;
            }

            _repeatingKey = key;
            _repeatRemaining = SolTiming.RepeatIntervalCycles;
        }

        return true;
    }

    /// <summary>
    ///  Presses a physical key using its <see cref="IKeyMatrix"/> integer code.
    /// </summary>
    /// <param name="key">The integer value of a <see cref="SolKey"/>.</param>
    /// <returns><see langword="true"/> if the key exists on this model.</returns>
    public bool Press(int key) => Enum.IsDefined((SolKey)key) && Press((SolKey)key);

    /// <summary>
    ///  Releases a physical key on the Sol keyboard.
    /// </summary>
    /// <param name="key">The key to release.</param>
    public void Release(SolKey key)
    {
        switch (key)
        {
            case SolKey.Shift:
                _leftShiftHeld = false;
                return;

            case SolKey.RightShift:
                _rightShiftHeld = false;
                return;

            case SolKey.Control:
                _leftControlHeld = false;
                return;

            case SolKey.RightControl:
                _rightControlHeld = false;
                return;

            case SolKey.Local:
                _localHeld = false;
                return;

            case SolKey.Break:
                BreakHeld = false;
                return;

            case SolKey.UpperCase:
                _upperCaseHeld = false;
                return;

            case SolKey.Repeat:
                _repeatHeld = false;
                return;
        }

        SetKeyHeld(key, held: false);
        if (_repeatingKey == key)
        {
            _repeatingKey = null;
        }
    }

    /// <summary>
    ///  Releases a physical key using its <see cref="IKeyMatrix"/> integer code.
    /// </summary>
    /// <param name="key">The integer value of a <see cref="SolKey"/>.</param>
    public void Release(int key)
    {
        if (Enum.IsDefined((SolKey)key))
        {
            Release((SolKey)key);
        }
    }

    /// <summary>
    ///  Reads the latched key code (<c>IN $FC</c>), clearing <see cref="KeyReady"/> and starting the inter-key gap if
    ///  more typed bytes are queued.
    /// </summary>
    /// <returns>The latched key code.</returns>
    public byte ReadData()
    {
        bool wasReady = KeyReady;
        KeyReady = false;
        _latchedFromTyped = false;
        if (wasReady && _typed.Count > 0)
        {
            _deliveryGap = DeliveryGapCycles;
        }

        return Data;
    }

    /// <summary>
    ///  Returns the latched key code without clearing <see cref="KeyReady"/>.
    /// </summary>
    /// <returns>The latched key code.</returns>
    public byte PeekData() => Data;

    /// <summary>
    ///  Advances the inter-key delivery gap and <c>REPEAT</c> timer by one CPU clock state.
    /// </summary>
    internal void Tick()
    {
        if (!KeyReady && _deliveryGap > 0)
        {
            _deliveryGap--;
            if (_deliveryGap == 0 && _typed.TryDequeue(out byte next))
            {
                Data = next;
                KeyReady = true;
                _latchedFromTyped = true;
            }
        }

        if (_repeatHeld && _repeatingKey is SolKey repeatKey)
        {
            _repeatRemaining--;
            if (_repeatRemaining <= 0)
            {
                _repeatRemaining = SolTiming.RepeatIntervalCycles;
                // Do not clobber an unread or newly dequeued software-typed byte while a paste queue is draining.
                if (!_latchedFromTyped && _typed.Count == 0 && _deliveryGap == 0 && TryEncode(repeatKey, out byte code))
                {
                    Data = code;
                    KeyReady = true;
                }
            }
        }
    }

    /// <summary>
    ///  Handles a mainboard warm reset (<c>POC*</c> / <c>KBD RESTART*</c>): clears the Sol-PC keyboard-data-ready
    ///  flip-flop (<c>U70</c> on <c>102002</c> Sheet 3, p. X-16) and drops queued software typing while preserving the
    ///  keyboard board's own power-on latches (<c>R32</c>/<c>C14</c> on <c>104002</c>, §8.6.2 p. VIII-45) and any
    ///  physically held keys.
    /// </summary>
    public void Reset()
    {
        KeyReady = false;
        _latchedFromTyped = false;
        _deliveryGap = 0;
        _typed.Clear();
    }

    /// <summary>
    ///  Initializes the keyboard board's power-on reset circuit (<c>R32</c> and <c>C14</c> on <c>104002</c>, §8.6.2
    ///  p. VIII-45), clearing output latches <c>U1</c>/<c>U2</c>, <c>SHIFT LOCK</c>, <c>UPPER CASE</c>, <c>LOCAL</c>,
    ///  held keys, and <see cref="KeyReady"/>.
    /// </summary>
    public void PowerOnReset()
    {
        Data = 0;
        ShiftLock = false;
        Local = false;
        BreakHeld = false;
        UpperCase = _initialUpperCase;

        _leftShiftHeld = false;
        _rightShiftHeld = false;
        _leftControlHeld = false;
        _rightControlHeld = false;
        _upperCaseHeld = false;
        _repeatHeld = false;
        _localHeld = false;
        _heldLow = 0;
        _heldHigh = 0;

        _repeatingKey = null;
        _repeatRemaining = 0;
        Reset();
    }

    private bool IsKeyHeld(SolKey key)
    {
        int bit = key - SolKey.Escape;
        if ((uint)bit >= 128)
        {
            return false;
        }

        return bit < 64 ? (_heldLow & (1UL << bit)) != 0 : (_heldHigh & (1UL << (bit - 64))) != 0;
    }

    private void SetKeyHeld(SolKey key, bool held)
    {
        int bit = key - SolKey.Escape;
        if ((uint)bit >= 128)
        {
            return;
        }

        if (bit < 64)
        {
            _heldLow = held ? (_heldLow | (1UL << bit)) : (_heldLow & ~(1UL << bit));
        }
        else
        {
            _heldHigh = held ? (_heldHigh | (1UL << (bit - 64))) : (_heldHigh & ~(1UL << (bit - 64)));
        }
    }

    // Implements Table 7-4 (pp. VII-18..21) and U18 PROM encoding. Control overrides Shift/ShiftLock and UpperCase.
    // M is $6D/$4D/$0D (correcting Table 7-4's printed typo 60/40 per U18).
    private bool TryEncode(SolKey key, out byte code)
    {
        bool control = _leftControlHeld || _rightControlHeld;
        bool shift = _leftShiftHeld || _rightShiftHeld || ShiftLock;

        // Invariant keys produce the same code regardless of Control, Shift, or UpperCase.
        switch (key)
        {
            case SolKey.Escape: code = 0x1B; return true;
            case SolKey.Tab: code = 0x09; return true;
            case SolKey.Return: code = 0x0D; return true;
            case SolKey.LineFeed: code = 0x0A; return true;
            case SolKey.Space: code = 0x20; return true;
            case SolKey.ModeSelect: code = 0x80; return true;
            case SolKey.Left: code = 0x81; return true;
            case SolKey.Clear: code = 0x8B; return true;
            case SolKey.Load: code = 0x8C; return true;
            case SolKey.Home: code = 0x8E; return true;
            case SolKey.Right: code = 0x93; return true;
            case SolKey.Up: code = 0x97; return true;
            case SolKey.Down: code = 0x9A; return true;
            case SolKey.KeypadMinus: code = 0x2D; return true;
            case SolKey.KeypadAsterisk: code = 0x2A; return true;
            case SolKey.KeypadSlash: code = 0x2F; return true;
            case SolKey.Keypad7: code = 0x37; return true;
            case SolKey.Keypad8: code = 0x38; return true;
            case SolKey.Keypad9: code = 0x39; return true;
            case SolKey.Keypad4: code = 0x34; return true;
            case SolKey.Keypad5: code = 0x35; return true;
            case SolKey.Keypad6: code = 0x36; return true;
            case SolKey.Keypad1: code = 0x31; return true;
            case SolKey.Keypad2: code = 0x32; return true;
            case SolKey.Keypad3: code = 0x33; return true;
            case SolKey.Keypad0: code = 0x30; return true;
            case SolKey.KeypadPeriod: code = 0x2E; return true;
            case SolKey.KeypadPlus: code = 0x2B; return true;
        }

        // Letters A-Z: Control -> $01-$1A; Shift/ShiftLock/UpperCase -> $41-$5A; otherwise $61-$7A.
        if (TryGetLetterOffset(key, out int letter))
        {
            code = control
                ? (byte)(letter + 1)
                : shift || UpperCase
                    ? (byte)(0x41 + letter)
                    : (byte)(0x61 + letter);

            return true;
        }

        // Digits and symbol keys: respond to Control and Shift, unaffected by UpperCase.
        (byte normal, byte shifted, byte controlled)? entry = key switch
        {
            SolKey.D1 => (0x31, 0x21, 0x01),
            SolKey.D2 => (0x32, 0x22, 0x02),
            SolKey.D3 => (0x33, 0x23, 0x03),
            SolKey.D4 => (0x34, 0x24, 0x04),
            SolKey.D5 => (0x35, 0x25, 0x05),
            SolKey.D6 => (0x36, 0x26, 0x06),
            SolKey.D7 => (0x37, 0x27, 0x07),
            SolKey.D8 => (0x38, 0x28, 0x08),
            SolKey.D9 => (0x39, 0x29, 0x09),
            SolKey.D0 => (0x30, 0x20, 0x00), // 0 shifted produces $20 per Table 7-4 and U18.
            SolKey.Minus => (0x2D, 0x3D, 0x0D),
            SolKey.Caret => (0x5E, 0x7E, 0x1E),
            SolKey.Backslash => (0x5C, 0x7C, 0x1C),
            SolKey.Delete => (0x7F, 0x5F, 0x1F),
            SolKey.At => (0x40, 0x60, 0x00),
            SolKey.LeftBracket => (0x5B, 0x7B, 0x1B),
            SolKey.Semicolon => (0x3B, 0x2B, 0x0B),
            SolKey.Colon => (0x3A, 0x2A, 0x0A),
            SolKey.RightBracket => (0x5D, 0x7D, 0x1D),
            SolKey.Comma => (0x2C, 0x3C, 0x0C),
            SolKey.Period => (0x2E, 0x3E, 0x0E),
            SolKey.Slash => (0x2F, 0x3F, 0x0F),
            _ => null,
        };

        if (entry is not null)
        {
            (byte normal, byte shifted, byte controlled) = entry.Value;
            code = control ? controlled : shift ? shifted : normal;
            return true;
        }

        code = 0;
        return false;
    }

    private static bool TryGetLetterOffset(SolKey key, out int offset)
    {
        offset = key switch
        {
            SolKey.A => 0,
            SolKey.B => 1,
            SolKey.C => 2,
            SolKey.D => 3,
            SolKey.E => 4,
            SolKey.F => 5,
            SolKey.G => 6,
            SolKey.H => 7,
            SolKey.I => 8,
            SolKey.J => 9,
            SolKey.K => 10,
            SolKey.L => 11,
            SolKey.M => 12,
            SolKey.N => 13,
            SolKey.O => 14,
            SolKey.P => 15,
            SolKey.Q => 16,
            SolKey.R => 17,
            SolKey.S => 18,
            SolKey.T => 19,
            SolKey.U => 20,
            SolKey.V => 21,
            SolKey.W => 22,
            SolKey.X => 23,
            SolKey.Y => 24,
            SolKey.Z => 25,
            _ => -1,
        };

        return offset >= 0;
    }
}
