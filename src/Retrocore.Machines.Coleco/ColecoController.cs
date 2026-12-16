// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  A ColecoVision controller port: a joystick, two fire buttons and a 12-key keypad, read in two halves, with the
///  Super Action Controller's two more buttons and the spinner a Super Action, Roller or Driving Controller adds.
/// </summary>
/// <remarks>
///  <para>
///   A write to ports <c>$80</c>-<c>$9F</c> selects the keypad half of both controllers, and to <c>$C0</c>-<c>$DF</c>
///   the joystick half. Every line reads 0 while held. The joystick half: bit 0 up, 1 right, 2 down, 3 left, 6 the
///   left fire button. The keypad half: bits 0-3 the key's code, bit 6 the right fire button. Bits 4 and 5 read 1,
///   and bit 7 0, but for the spinner's pulses.
///  </para>
///  <para>
///   The spinner, as MAME's <c>coleco.cpp</c> times it: every 20 ms the port takes <see cref="Spinner"/>, the
///   spinner's speed, and while it isn't 0 pulses every <c>500 / |speed|</c> whole milliseconds. Each pulse sets
///   bit 7 in both halves for 500 µs and raises the Z80's INT for 11 µs; for those 500 µs the joystick half also shows
///   the turn's direction, bit 4 clear for a positive speed and bits 4 and 5 clear for a negative one.
///  </para>
///  <para>
///   The keypad's keys pull its four lines low in a pattern, so a key's code is the lines left high: 0 <c>$A</c>,
///   1 <c>$D</c>, 2 <c>$7</c>, 3 <c>$C</c>, 4 <c>$2</c>, 5 <c>$3</c>, 6 <c>$E</c>, 7 <c>$5</c>, 8 <c>$1</c>,
///   9 <c>$B</c>, <c>*</c> <c>$9</c> and <c>#</c> <c>$6</c>, and <c>$F</c> with none held. Two keys held together
///   read as the lines both leave high, as MAME has them. The Super Action Controller's blue and purple buttons are
///   codes <c>$4</c> and <c>$8</c> on the same lines.
///  </para>
/// </remarks>
public sealed class ColecoController
{
    // Each keypad line button's code, Key0 to Purple.
    private static readonly byte[] s_keyCodes =
        [0x0A, 0x0D, 0x07, 0x0C, 0x02, 0x03, 0x0E, 0x05, 0x01, 0x0B, 0x09, 0x06, 0x04, 0x08];

    private uint _held;
    private ColecoButton? _typed;
    private int _spinner;

    // The spinner's pulses: the speed taken at the last 20 ms sample, the T-states to the next pulse (-1 for none),
    // the direction shown and the T-states left of bit 7 and of INT.
    private int _reload;
    private int _pulseCountdown = -1;
    private int _direction;
    private int _bit7Countdown;
    private int _interruptCountdown;

    /// <summary>
    ///  Holds a button or key down.
    /// </summary>
    /// <param name="button">The button.</param>
    public void Press(ColecoButton button) => _held |= Bit(button);

    /// <summary>
    ///  Lets go of a button or key.
    /// </summary>
    /// <param name="button">The button.</param>
    public void Release(ColecoButton button) => _held &= ~Bit(button);

    /// <summary>
    ///  Lets go of everything.
    /// </summary>
    public void ReleaseAll() => _held = 0;

    /// <summary>
    ///  Gets whether a button or key is held.
    /// </summary>
    /// <param name="button">The button.</param>
    /// <returns>Whether it is held.</returns>
    public bool IsPressed(ColecoButton button) => (Held & Bit(button)) != 0 || _typed == button;

    /// <summary>
    ///  Gets or sets the buttons held, each <see cref="ColecoButton"/> its bit (<c>1 &lt;&lt; button</c>), all at once:
    ///  a host that reads its input on a thread of its own sets them in one write, which the machine's thread reads
    ///  whole.
    /// </summary>
    public uint Held
    {
        get => Volatile.Read(ref _held);
        set => Volatile.Write(ref _held, value);
    }

    /// <summary>
    ///  Gets or sets the keypad key a typed key holds, apart from <see cref="Held"/>, so that neither lets go of the
    ///  other's; or null.
    /// </summary>
    public ColecoButton? TypedKey
    {
        get => _typed;
        set => _typed = value;
    }

    /// <summary>
    ///  Reads the half the port selects.
    /// </summary>
    /// <param name="keypad">Whether the keypad half is selected, else the joystick half.</param>
    /// <returns>The byte the Z80 reads.</returns>
    public byte Read(bool keypad)
    {
        int value = 0x7F;
        int bit7 = _bit7Countdown > 0 ? 0x80 : 0;
        if (keypad)
        {
            int code = 0x0F;
            for (int key = 0; key < s_keyCodes.Length; key++)
            {
                if (IsPressed(ColecoButton.Key0 + key)) { code &= s_keyCodes[key]; }
            }

            value = 0x70 | code;
            if (IsPressed(ColecoButton.RightFire)) { value &= ~0x40; }
            return (byte)(value | bit7);
        }

        if (IsPressed(ColecoButton.Up)) { value &= ~0x01; }
        if (IsPressed(ColecoButton.Right)) { value &= ~0x02; }
        if (IsPressed(ColecoButton.Down)) { value &= ~0x04; }
        if (IsPressed(ColecoButton.Left)) { value &= ~0x08; }
        if (IsPressed(ColecoButton.LeftFire)) { value &= ~0x40; }
        if (_direction < 0)
        {
            value &= ~0x30;
        }
        else if (_direction > 0)
        {
            value &= ~0x10;
        }

        return (byte)(value | bit7);
    }

    /// <summary>
    ///  Gets or sets the spinner's speed: how far it turns in 20 ms, from -128 to 127 (MAME's dial units), 0 for still.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Set from any thread; the port takes it at its next 20 ms sample.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentOutOfRangeException">The speed is outside -128 to 127.</exception>
    public int Spinner
    {
        get => Volatile.Read(ref _spinner);
        set
        {
            ArgumentOutOfRangeException.ThrowIfLessThan(value, -128);
            ArgumentOutOfRangeException.ThrowIfGreaterThan(value, 127);
            Volatile.Write(ref _spinner, value);
        }
    }

    /// <summary>
    ///  Gets whether the spinner's pulse holds the Z80's INT.
    /// </summary>
    public bool InterruptRequest => _interruptCountdown > 0;

    /// <summary>
    ///  Gets whether the spinner has a pulse running or coming, so the port needs <see cref="Tick"/>.
    /// </summary>
    internal bool IsActive => _pulseCountdown >= 0 || _bit7Countdown > 0 || _interruptCountdown > 0;

    /// <summary>
    ///  Takes the spinner's speed, as the 20 ms sample does: a new speed sets the time between pulses, bringing the
    ///  next one in if it is sooner.
    /// </summary>
    internal void Sample()
    {
        _reload = Spinner;
        if (_reload == 0) { return; }
        int period = PulsePeriod(_reload);
        _pulseCountdown = _pulseCountdown < 0 ? period : Math.Min(period, _pulseCountdown);
    }

    /// <summary>
    ///  Runs one Z80 clock of the spinner's pulses.
    /// </summary>
    internal void Tick()
    {
        if (_bit7Countdown > 0 && --_bit7Countdown == 0) { _direction = 0; }
        if (_interruptCountdown > 0) { _interruptCountdown--; }
        if (_pulseCountdown < 0 || --_pulseCountdown > 0) { return; }

        // The pulse: with the spinner still, it stops until a sample finds it turning.
        if (_reload == 0)
        {
            _pulseCountdown = -1;
            return;
        }

        _direction = _reload;
        _bit7Countdown = ColecoTiming.SpinnerBitCycles;
        _interruptCountdown = ColecoTiming.SpinnerInterruptCycles;
        _pulseCountdown = PulsePeriod(_reload);
    }

    // MAME's time between pulses, 500 ms over the speed in whole milliseconds, in whole T-states (truncated).
    private static int PulsePeriod(int speed) =>
        (int)((long)(500 / Math.Abs(speed)) * ColecoTiming.ClockHertz / 1000);

    private static uint Bit(ColecoButton button)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)button, (uint)ColecoButton.Purple, nameof(button));
        return 1u << (int)button;
    }
}
