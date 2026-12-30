// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M740;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The keyboard microcontroller running Apple's firmware, with a keyboard and a mouse on its Apple Desktop Bus.
/// </summary>
/// <remarks>
///  <para>
///   The M50740 (the M50741 with ROM 03) is clocked by the 3.58 MHz color reference (logic board schematic, sheet 5),
///   so its cycle is sixteen periods of the machine's clock. Its INT pin is the vertical blanking, whose interrupt
///   the firmware never enables.
///  </para>
///  <para>
///   Text is typed on the keyboard, in the layout of the United States: each key is pressed until the firmware has
///   given it to the 65C816, and the next waits until a program has taken it.
///  </para>
/// </remarks>
internal sealed class AdbMicrocontroller : IAdbController
{
    /// <summary>
    ///  The clock periods in one of the microcontroller's cycles.
    /// </summary>
    public const int CyclePeriods = 16;

    // How long a typed key is held if the firmware makes nothing of it, before it would repeat, and how long is left
    // for its release to be read: a poll or two of the bus.
    private const int LongestPress = 100_000 * 14;
    private const int ReleaseTime = 20_000 * 14;

    // The keys by code from $00, without and with Shift; "\0" is a code with no key here.
    private const string PlainKeys = "asdfhgzxcv\0bqweryt123465=97-80]ou[ip\rlj'k;\\,/nm.\t `\x7F";
    private const string ShiftedKeys = "ASDFHGZXCV\0BQWERYT!@#$^%+(&_*)}OU{IP\rLJ\"K:|<?NM>\t ~\x7F";

    // How many cycles it runs ahead at most. It goes further each time that nothing brings it back.
    private const int ShortestRun = 32;
    private const int LongestRun = 1024;

    // More than the clock can pass a time by before the devices run.
    private const int LongestStep = 128;
    private const double TicksPerMicrosecond = 157.5 / 11;
    private readonly AdbGlu _glu;
    private readonly Apple2gsClock _clock;
    private readonly AdbBus _bus = new(TicksPerMicrosecond);
    private readonly M50740<AdbMicrocontrollerPins> _chip;
    private readonly Queue<byte> _typed = [];

    // Where it was when it began to run ahead.
    private readonly AdbBus _savedBus = new(TicksPerMicrosecond);
    private readonly M50740<AdbMicrocontrollerPins> _savedChip;
    private ulong _savedNext;
    private bool _isAhead;
    private int _longest = ShortestRun;
    private ulong _next;
    private ulong _typeAt;
    private byte _typedKey;
    private byte _typedModifiers;
    private bool _typing;
    private int _keysSent;

    /// <summary>
    ///  Creates the microcontroller at power-up.
    /// </summary>
    /// <param name="megaII">The Mega II, with the registers it shares with the 65C816.</param>
    /// <param name="clock">The machine's time.</param>
    /// <param name="firmware">Its ROM, 3K or the M50741's 4K.</param>
    public AdbMicrocontroller(MegaII megaII, Apple2gsClock clock, ReadOnlySpan<byte> firmware)
    {
        _glu = megaII.Adb;
        _clock = clock;
        _bus.Connect(Keyboard);
        _bus.Connect(Mouse);
        _chip = new(firmware, new AdbMicrocontrollerPins(megaII, _bus));
        _savedBus.Connect(new AdbKeyboard());
        _savedBus.Connect(new AdbMouse());
        _savedChip = new(firmware, new AdbMicrocontrollerPins(megaII, _savedBus) { IsAhead = true });
    }

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public AdbKeyboard Keyboard { get; } = new();

    /// <summary>
    ///  Gets the mouse.
    /// </summary>
    public AdbMouse Mouse { get; } = new();

    /// <summary>
    ///  Gets the chip, which may have run ahead of the machine.
    /// </summary>
    public M50740<AdbMicrocontrollerPins> Chip => _chip;

    /// <inheritdoc/>
    public int KeysWaiting => _typed.Count + (IsPressing || _glu.KeyWaiting ? 1 : 0);

    /// <inheritdoc/>
    public bool HoldsReset => _chip.Pins.HoldsReset;

    /// <inheritdoc/>
    public ulong Next => _isAhead && _chip.Pins.IsHolding ? _next - CyclePeriods : _next;

    /// <inheritdoc/>
    public void Type(byte code) => _typed.Enqueue(code);

    /// <inheritdoc/>
    public void Reset()
    {
        // The machine's reset line is one of its outputs, and does not reset it (logic board schematic, sheet 5).
    }

    /// <inheritdoc/>
    public void Run(ulong now)
    {
        if (_isAhead)
        {
            if (now < Next) { return; }
            _isAhead = false;
            _longest = Math.Min(_longest * 2, LongestRun);
            if (_chip.Pins.IsHolding) { _chip.Pins.Show(); }
        }

        while (_next <= now)
        {
            StepCycle();
            if (_typing || _typed.Count != 0) { RunTyping(); }
            _next += CyclePeriods;
        }

        if (!_typing && _typed.Count == 0 && Keyboard.IsQuiet) { RunAhead(); }
    }

    /// <inheritdoc/>
    public void Settle(ulong now)
    {
        if (!_isAhead) { return; }
        _isAhead = false;
        _longest = Math.Max(_longest / 2, ShortestRun);
        Copy(_savedChip, _savedBus, _chip, _bus);
        for (_next = _savedNext; _next <= now; _next += CyclePeriods) { StepCycle(); }
    }

    private void StepCycle()
    {
        _bus.Run(_next);
        _chip.CounterPin = _bus.Line;
        _chip.InterruptPin = !_clock.IsVerticalBlanking;
        _chip.StepCycle();
    }

    // Runs until just after something the machine can see, which waits for its time. Until then nothing but a call of
    // Settle first can change what the firmware sees: the scan is the only input that moves by itself.
    private void RunAhead()
    {
        ulong end = Math.Min(_next + (ulong)(_longest * CyclePeriods), _clock.NextBlankingChange - LongestStep);
        if (_next + (ShortestRun * CyclePeriods) > end) { return; }

        Copy(_chip, _bus, _savedChip, _savedBus);
        _savedNext = _next;
        _isAhead = true;
        AdbMicrocontrollerPins pins = _chip.Pins;
        pins.IsAhead = true;
        for (; _next < end && !pins.IsHolding; _next += CyclePeriods) { StepCycle(); }
        pins.IsAhead = false;
    }

    private static void Copy(
        M50740<AdbMicrocontrollerPins> chip,
        AdbBus bus,
        M50740<AdbMicrocontrollerPins> toChip,
        AdbBus toBus)
    {
        toChip.CopyFrom(chip);
        toChip.Pins.CopyFrom(chip.Pins);
        toBus.CopyFrom(bus);
    }

    // Whether a typed key is down that the firmware has not yet given the 65C816.
    private bool IsPressing => _typing && _chip.Pins.KeysSent == _keysSent;

    private void RunTyping()
    {
        if (_typing)
        {
            if (IsPressing && _next < _typeAt) { return; }

            _typing = false;
            _typeAt = _next + ReleaseTime;
            Press(down: false);
        }
        else if (_next >= _typeAt && !_glu.KeyWaiting)
        {
            FindKey(_typed.Dequeue());
            _typing = true;
            _typeAt = _next + LongestPress;
            _keysSent = _chip.Pins.KeysSent;
            Press(down: true);
        }
    }

    private void Press(bool down)
    {
        if (down) { PressModifiers(down); }
        Keyboard.SetKey(_typedKey, down);
        if (!down) { PressModifiers(down); }
    }

    private void PressModifiers(bool down)
    {
        if (_typedModifiers != 0) { Keyboard.SetKey(_typedModifiers, down); }
    }

    // Finds the key and modifier that give a character: the arrows, Return, Tab and Escape by their own keys, and the
    // other control characters with Control.
    private void FindKey(byte code)
    {
        char character = (char)(code & 0x7F);
        _typedModifiers = 0;
        switch (character)
        {
            case '\x1B': _typedKey = AdbKeyboard.Escape; return;
            case '\b': _typedKey = AdbKeyboard.LeftArrow; return;
            case '\x15': _typedKey = AdbKeyboard.RightArrow; return;
            case '\n': _typedKey = AdbKeyboard.DownArrow; return;
            case '\v': _typedKey = AdbKeyboard.UpArrow; return;
        }

        int key = PlainKeys.IndexOf(character);
        if (key < 0 || character == '\0')
        {
            key = ShiftedKeys.IndexOf(character);
            _typedModifiers = AdbKeyboard.Shift;
        }

        if (key < 0 || character == '\0')
        {
            // Control with the key whose code is 64 or 96 above.
            _typedModifiers = AdbKeyboard.Control;
            key = character switch
            {
                '\0' => PlainKeys.IndexOf('2'),
                '\x1E' => PlainKeys.IndexOf('6'),
                '\x1F' => PlainKeys.IndexOf('-'),
                < '\x1B' => PlainKeys.IndexOf((char)(character + 0x60)),
                _ => PlainKeys.IndexOf((char)(character + 0x40))
            };
        }

        _typedKey = (byte)key;
    }
}
