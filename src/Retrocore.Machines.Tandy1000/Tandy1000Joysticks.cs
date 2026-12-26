// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  The Tandy 1000's two joysticks at ports <c>200h</c> to <c>207h</c>: each axis's voltage compared with a ramp.
/// </summary>
/// <remarks>
///  <para>
///   From "Joystick Interface" and sheet 7 of the schematics in the <i>Tandy 1000 SX Technical Reference Manual</i>.
///   Any write empties the ramp's capacitor, which then charges from 0 to 5 volts in 1.12 ms; an axis's bit reads 1
///   until the ramp passes its potentiometer's voltage. Bits 0 to 3 are the right stick's X and Y and the left's X
///   and Y; bits 4 to 7 are the right's two buttons and the left's, 0 while pressed. A program times how long each bit
///   stays 1, as on IBM's game adapter, though here every stick takes the same time.
///  </para>
///  <para>
///   The ramp goes on past 5 volts, to about 5.7. With no joystick plugged in, a comparator's input floats just above
///   5 volts, held there by its feedback resistor and its own input current, so the bit ends a little after a stick at
///   its far end would end it. How little is an estimate from the parts' usual values.
///  </para>
/// </remarks>
public sealed class Tandy1000Joysticks
{
    // 1.12 ms of the 14.31818 MHz dot clock.
    private const int RampDots = 16_036;

    // 5.03 volts: 25 nA, an LM339's usual input current, through 1M.
    private const int UnpluggedDots = RampDots * 503 / 500;
    private const int LastDot = UnpluggedDots + 1;
    private static readonly Tandy1000Joystick s_unplugged =
        new(UnpluggedDots, UnpluggedDots, Button1: false, Button2: false);

    private readonly Tandy1000Joystick?[] _sticks = new Tandy1000Joystick?[2];
    private int _ramp = LastDot;

    /// <summary>
    ///  Gets or sets the callback when a joystick changes.
    /// </summary>
    internal Action? Wake { get; set; }

    /// <summary>
    ///  Gets whether the ramp is still charging.
    /// </summary>
    internal bool IsActive => _ramp != LastDot;

    /// <summary>
    ///  Plugs in or moves a joystick.
    /// </summary>
    /// <param name="stick">0 the right joystick, 1 the left.</param>
    /// <param name="x">The horizontal position, from 0 (left) to 1 (right).</param>
    /// <param name="y">The vertical position, from 0 (up) to 1 (down).</param>
    /// <param name="button1">Whether the first button is pressed.</param>
    /// <param name="button2">Whether the second button is pressed.</param>
    public void Set(int stick, float x, float y, bool button1, bool button2)
    {
        _sticks[stick] = new(Voltage(x), Voltage(y), button1, button2);
        Wake?.Invoke();
    }

    /// <summary>
    ///  Unplugs a joystick.
    /// </summary>
    /// <param name="stick">0 the right joystick, 1 the left.</param>
    public void Unplug(int stick)
    {
        _sticks[stick] = null;
        Wake?.Invoke();
    }

    /// <summary>
    ///  Restarts the ramp, as a write of anything does.
    /// </summary>
    internal void Write() => _ramp = 0;

    /// <summary>
    ///  Reads the comparators and buttons.
    /// </summary>
    /// <returns>The byte.</returns>
    internal byte Read()
    {
        int value = 0xF0;
        for (int index = 0; index < 2; index++)
        {
            Tandy1000Joystick stick = _sticks[index] ?? s_unplugged;
            if (_ramp < stick.X) { value |= 1 << (index * 2); }
            if (_ramp < stick.Y) { value |= 2 << (index * 2); }
            if (stick.Button1) { value &= ~(0x10 << (index * 2)); }
            if (stick.Button2) { value &= ~(0x20 << (index * 2)); }
        }

        return (byte)value;
    }

    /// <summary>
    ///  Charges the ramp for some dots of the 14.31818 MHz clock.
    /// </summary>
    /// <param name="dots">The dots.</param>
    internal void Advance(int dots) => _ramp = Math.Min(_ramp + dots, LastDot);

    private static int Voltage(float position) => (int)(Math.Clamp(position, 0, 1) * RampDots);
}
