// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Atari ST's intelligent keyboard: an HD6301V1 with Atari's firmware that scans the keys, watches the mouse and
///  the joysticks, keeps a clock, and talks to the computer over a serial line.
/// </summary>
/// <remarks>
///  <para>
///   It runs its own 4 KB ROM at 1 MHz, so a program that loads code into it works as on the machine. The wiring is
///   read from the firmware: its scan drives 15 columns low in turn, on port 3's bits 1 to 7 and port 4, and reads
///   the rows on port 1; its tables, at <c>$F1FE</c> and <c>$F311</c>, give the scan code of each column and row. A
///   key that is down pulls its row low while its column is low; the diodes that keep other keys from doing so, if the
///   board has them, aren't in the firmware, and a shadow key can't appear here.
///  </para>
///  <para>
///   While port 4 is an input it has the directions of the two ports, active low: the mouse port's, joystick 0, on bits
///   0 to 3 and joystick 1's on bits 4 to 7, each up, down, left and right. Port 2 has the fire buttons, active low:
///   joystick 0's, the mouse's left button, on bit 1 and joystick 1's, the mouse's right button, on bit 2; and the
///   serial line on bits 3 and 4. Schematic C070112 (Atari, 1985) has the same signals on the keyboard's connector,
///   with the mouse's as XB and XA on up and down, and YA and YB on left and right.
///  </para>
///  <para>
///   The mouse turns two wheels, each of which opens and closes two switches a quarter of a turn apart; a step here is
///   one change of one switch, which the firmware counts as one, but for the first after a wheel turns back. The steps
///   of a movement are spread out, as the firmware looks at the switches only so often.
///  </para>
/// </remarks>
public sealed class StKeyboard
{
    /// <summary>
    ///  The size of the firmware.
    /// </summary>
    public const int RomSize = 0x1000;

    /// <summary>
    ///  The largest code <see cref="Type"/> takes.
    /// </summary>
    public const int MaximumCode = 127;

    /// <summary>
    ///  The keyboard's columns.
    /// </summary>
    internal const int Columns = 15;

    /// <summary>
    ///  The microcomputer's cycles in a second.
    /// </summary>
    internal const int CyclesPerSecond = 1_000_000;

    // The cycles a typed key is held for, and after it until the next.
    private const int HoldCycles = 40_000;

    // The cycles between two steps of the mouse. Measured with TOS 1.02 and 1.04, the
    // firmware counts all but a turn's first at 900, and misses some at 800.
    private const int CyclesPerStep = 1_000;

    /// <summary>
    ///  The mouse's steps in a second.
    /// </summary>
    public const int MouseStepsPerSecond = CyclesPerSecond / CyclesPerStep;

    // The firmware's scan codes, by column and row, 0 where it has no key.
    private static readonly byte[] s_codes =
    [
        0, 0, 0, 0, 0x1D, 0, 0, 0,
        0x3B, 0, 0, 0, 0, 0x2A, 0, 0,
        0x3C, 0, 0, 0, 0, 0, 0x38, 0,
        0x3D, 0, 0, 0, 0, 0, 0, 0x36,
        0x3E, 0x01, 0x02, 0x0F, 0x10, 0x1E, 0x60, 0x2C,
        0x3F, 0x03, 0x04, 0x11, 0x12, 0x1F, 0x20, 0x2D,
        0x40, 0x05, 0x06, 0x13, 0x14, 0x21, 0x2E, 0x2F,
        0x41, 0x07, 0x08, 0x15, 0x22, 0x23, 0x30, 0x31,
        0x42, 0x09, 0x0A, 0x16, 0x17, 0x24, 0x25, 0x32,
        0x43, 0x0B, 0x0C, 0x18, 0x19, 0x26, 0x33, 0x39,
        0x44, 0x0D, 0x29, 0x1A, 0x1B, 0x27, 0x34, 0x3A,
        0x62, 0x0E, 0x53, 0x52, 0x2B, 0x1C, 0x28, 0x35,
        0x61, 0x48, 0x47, 0x4B, 0x50, 0x4D, 0x6D, 0x70,
        0x63, 0x64, 0x67, 0x68, 0x6A, 0x6B, 0x6E, 0x71,
        0x65, 0x66, 0x69, 0x4A, 0x6C, 0x4E, 0x6F, 0x72
    ];

    // The characters of a United States keyboard, in the order of their scan codes from 1, without and with Shift.
    private const string Plain = "\u001b1234567890-=\b\tqwertyuiop[]\r\0asdfghjkl;'`\0\\zxcvbnm,./";
    private const string Shifted = "\0!@#$%^&*()_+\0\0QWERTYUIOP{}\0\0ASDFGHJKL:\"~\0|ZXCVBNM<>?";

    private readonly StKeyboardPins _pins;
    private readonly Queue<byte> _typed = new();
    private StKey? _held;
    private bool _heldShift;
    private int _typingCycles;
    private int _mouseX;
    private int _mouseY;
    private int _mouseCycles;

    // The mouse and the joysticks share pins, and are moved by the machine's thread, the display's and the one that reads
    // game controllers. Each change is made under the lock; reads take the values as they stand.
    private readonly Lock _switches = new();

    // Where each wheel of the mouse is, in quarters of a turn.
    private int _wheelX;
    private int _wheelY;
    private StJoystick _joystick0;
    private bool _leftButton;
    private bool _rightButton;
    private StJoystick _joystick1;

    /// <summary>
    ///  Creates the keyboard at power-up.
    /// </summary>
    /// <param name="rom">Its firmware, 4 KB, copied.</param>
    /// <param name="computer">The computer's end of the serial line.</param>
    /// <exception cref="ArgumentException"><paramref name="rom"/> is not 4 KB.</exception>
    internal StKeyboard(ReadOnlySpan<byte> rom, Acia6850 computer)
    {
        if (rom.Length != RomSize) { throw new ArgumentException("The keyboard's ROM is 4K.", nameof(rom)); }
        _pins = new(computer);
        Processor = new(bus: default, _pins, rom, M6800Model.Hd6301V1);
        MovePins();
        Processor.Reset();
    }

    /// <summary>
    ///  Gets the microcomputer.
    /// </summary>
    /// <remarks>
    ///  The pins report changes to the serial input at the start of <see cref="Run"/>, not synchronously when the
    ///  computer's ACIA changes its output. Use the keyboard to advance the microcomputer with its serial input.
    /// </remarks>
    public M6801Microcomputer<StNoBus, StKeyboardPins> Processor { get; }

    /// <summary>
    ///  Gets the characters typed that haven't been pressed yet, and the one that is.
    /// </summary>
    public int Pending => _typed.Count + (_held is null ? 0 : 1);

    /// <summary>
    ///  Gets the level the keyboard sends on the serial line.
    /// </summary>
    internal bool Sends => _pins.Sends;

    /// <summary>
    ///  Gets or sets the switches of a joystick in the mouse's port. The mouse's switches close there too.
    /// </summary>
    public StJoystick Joystick0
    {
        get => _joystick0;
        set
        {
            lock (_switches)
            {
                _joystick0 = value;
                MovePins();
            }
        }
    }

    /// <summary>
    ///  Gets or sets the switches of the joystick in the other port. The mouse's right button closes its fire button.
    /// </summary>
    public StJoystick Joystick1
    {
        get => _joystick1;
        set
        {
            lock (_switches)
            {
                _joystick1 = value;
                MovePins();
            }
        }
    }

    /// <summary>
    ///  Presses or releases a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether it is down.</param>
    /// <exception cref="ArgumentOutOfRangeException">The keyboard has no such key.</exception>
    public void SetKey(StKey key, bool down)
    {
        int index = Array.IndexOf(s_codes, (byte)key);
        if (index < 0 || key == 0) { throw new ArgumentOutOfRangeException(nameof(key)); }
        _pins.SetKey(index >> 3, index & 7, down);
    }

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is.</returns>
    public bool IsDown(StKey key)
    {
        int index = Array.IndexOf(s_codes, (byte)key);
        return index >= 0 && key != 0 && _pins.IsDown(index >> 3, index & 7);
    }

    /// <summary>
    ///  Releases every key and forgets the characters still to type.
    /// </summary>
    public void ReleaseAll()
    {
        _typed.Clear();
        _held = null;
        _pins.ReleaseAll();
    }

    /// <summary>
    ///  Types a character: queues its key to press and release, with Shift if it needs it.
    /// </summary>
    /// <param name="code">The character, ASCII.</param>
    /// <returns>Whether the keyboard has a key for it; one it has none for is left out.</returns>
    public bool Type(int code)
    {
        if (!TryMap(code, out _, out _)) { return false; }
        _typed.Enqueue((byte)code);
        return true;
    }

    /// <summary>
    ///  Gets the key, and whether Shift, that type a character on a United States keyboard.
    /// </summary>
    /// <param name="code">The character, ASCII.</param>
    /// <param name="key">Receives the key.</param>
    /// <param name="shift">Receives whether Shift is held with it.</param>
    /// <returns>Whether there is a key for it.</returns>
    public static bool TryMap(int code, out StKey key, out bool shift)
    {
        shift = false;
        key = code switch
        {
            ' ' => StKey.Space,
            127 => StKey.Delete,
            _ => 0
        };

        if (key != 0) { return true; }
        if (code is <= 0 or > MaximumCode) { return false; }
        int index = Plain.IndexOf((char)code, StringComparison.Ordinal);
        if (index < 0)
        {
            index = Shifted.IndexOf((char)code, StringComparison.Ordinal);
            shift = true;
        }

        key = (StKey)(index + 1);
        return index >= 0;
    }

    /// <summary>
    ///  Moves the mouse, over as much time as its steps take.
    /// </summary>
    /// <param name="x">The steps to the right, or the left if negative.</param>
    /// <param name="y">The steps down, or up if negative.</param>
    public void MoveMouse(int x, int y)
    {
        lock (_switches)
        {
            _mouseX += x;
            _mouseY += y;
        }
    }

    /// <summary>
    ///  Gets the steps to the right the mouse has yet to move, or to the left if negative.
    /// </summary>
    public int PendingRight => _mouseX;

    /// <summary>
    ///  Gets the steps down the mouse has yet to move, or up if negative.
    /// </summary>
    public int PendingDown => _mouseY;

    /// <summary>
    ///  Gets whether the mouse's left button is down, and its right.
    /// </summary>
    internal (bool Left, bool Right) MouseButtons => (_leftButton, _rightButton);

    /// <summary>
    ///  Presses or releases the mouse's buttons.
    /// </summary>
    /// <param name="left">Whether the left one is down.</param>
    /// <param name="right">Whether the right one is.</param>
    public void SetMouseButtons(bool left, bool right)
    {
        lock (_switches)
        {
            _leftButton = left;
            _rightButton = right;
            MovePins();
        }
    }

    /// <summary>
    ///  Resets the microcomputer. The keys and the mouse stay as they are.
    /// </summary>
    internal void Reset() => Processor.Reset();

    /// <summary>
    ///  Runs a cycle of the microcomputer.
    /// </summary>
    internal void StepCycle() => Run(1);

    /// <summary>
    ///  Runs keyboard cycles at the current ACIA transmit level. End the run before clocking the ACIA or writing its
    ///  registers, so the two ends of the line see each other in time.
    /// </summary>
    /// <param name="cycles">The number of keyboard E cycles.</param>
    internal void Run(int cycles)
    {
        _pins.FollowSerialInput();
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            if ((_mouseX | _mouseY) != 0 && ++_mouseCycles >= CyclesPerStep) { StepMouse(); }
            if (_held is not null || _typed.Count > 0 || _typingCycles > 0) { StepTyping(); }
            Processor.StepCycle();
        }
    }

    private void StepMouse()
    {
        _mouseCycles = 0;
        lock (_switches)
        {
            int x = Math.Sign(_mouseX);
            int y = Math.Sign(_mouseY);
            _mouseX -= x;
            _mouseY -= y;
            _wheelX = (_wheelX + x) & 3;
            _wheelY = (_wheelY + y) & 3;
            MovePins();
        }
    }

    private void StepTyping()
    {
        if (--_typingCycles > 0) { return; }
        if (_held is { } held)
        {
            SetKey(held, down: false);
            if (_heldShift) { SetKey(StKey.LeftShift, down: false); }
            _held = null;
            _typingCycles = HoldCycles;
            return;
        }

        _typingCycles = 0;
        if (!_typed.TryDequeue(out byte code)) { return; }
        TryMap(code, out StKey key, out bool shift);
        _heldShift = shift && !IsDown(StKey.LeftShift) && !IsDown(StKey.RightShift);
        if (_heldShift) { SetKey(StKey.LeftShift, down: true); }
        SetKey(key, down: true);
        _held = key;
        _typingCycles = HoldCycles;
    }

    // Sets the pins from the switches, inside _switches' lock but for the constructor's call.
    private void MovePins()
    {
        _pins.MousePort = _joystick0
            | Wheel(_wheelX, StJoystick.Down, StJoystick.Up)
            | Wheel(_wheelY, StJoystick.Right, StJoystick.Left)
            | (_leftButton ? StJoystick.Fire : StJoystick.None);

        _pins.JoystickPort = _joystick1 | (_rightButton ? StJoystick.Fire : StJoystick.None);
    }

    // A wheel's two switches, the second a quarter of a turn behind the first as it turns right or down, the way the
    // firmware counts them.
    private static StJoystick Wheel(int quarter, StJoystick first, StJoystick second) =>
        (quarter is 1 or 2 ? first : StJoystick.None) | (quarter is 2 or 3 ? second : StJoystick.None);
}
