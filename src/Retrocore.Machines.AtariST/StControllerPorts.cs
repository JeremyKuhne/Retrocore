// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The STE's two controller ports, which the 68000 reads itself: four joysticks, or two pairs of paddles.
/// </summary>
/// <remarks>
///  <para>
///   The buttons are at <c>$FF9201</c>, from bit 3: joysticks 3, 1, 2 and 0. The directions are at <c>$FF9202</c>, a
///   digit for each in that order: up, down, left and right from its high bit [1]. A closed switch pulls its line,
///   which a resistor holds high, to 0 [2].
///  </para>
///  <para>
///   A write to <c>$FF9203</c> drives the lines of joysticks 2 and 0 until a read of it, which still sees them driven:
///   a controller with more switches than lines needs that.
///  </para>
///  <para>
///   Joystick 0's port also has the pair of paddles 0, and joystick 1's the pair 1, whose positions are at
///   <c>$FF9211</c> to <c>$FF9217</c>, X before Y. Each is timed through the paddle's resistance, so a port without one
///   takes the longest [2]. The light gun's registers at <c>$FF9220</c> read as 0: there is none here.
///  </para>
///  <para>
///   References: [1] <em>STE Developer Addendum</em> (Atari, 25 May 1989), "Controllers"; [2] schematic C300780-001 of
///   the STE (Atari, 3 October 1989), sheet 5.
///  </para>
/// </remarks>
public sealed class StControllerPorts
{
    /// <summary>
    ///  The joysticks the ports take.
    /// </summary>
    public const int Joysticks = 4;

    /// <summary>
    ///  The paddles they take.
    /// </summary>
    public const int Paddles = 4;

    private const int LightGun = 0x20;
    private const int DrivenLines = 0xFF;

    // The digit of $FF9202, from the lowest, and the bit of $FF9201 that each joystick has.
    private static readonly int[] s_places = [0, 2, 1, 3];

    private readonly StJoystick[] _joysticks = new StJoystick[Joysticks];
    private readonly byte[] _paddles = [0xFF, 0xFF, 0xFF, 0xFF];

    // What the program drives the low byte's lines to; 1s when it doesn't.
    private byte _driven = DrivenLines;

    /// <summary>
    ///  Gets a joystick's closed switches.
    /// </summary>
    /// <param name="number">The joystick, 0 to 3.</param>
    /// <returns>The switches.</returns>
    public StJoystick Joystick(int number) => _joysticks[number];

    /// <summary>
    ///  Sets a joystick's closed switches.
    /// </summary>
    /// <param name="number">The joystick, 0 to 3.</param>
    /// <param name="switches">The switches.</param>
    public void SetJoystick(int number, StJoystick switches) => _joysticks[number] = switches;

    /// <summary>
    ///  Sets a paddle's position.
    /// </summary>
    /// <param name="number">The paddle, 0 to 3: pair 0's X and Y, then pair 1's.</param>
    /// <param name="position">The position; 255 is also what a port without paddles reads.</param>
    public void SetPaddle(int number, byte position) => _paddles[number] = position;

    /// <summary>
    ///  Lets go of the lines a program drives, as the reset line is taken to do.
    /// </summary>
    internal void Reset() => _driven = DrivenLines;

    /// <summary>
    ///  Reads a register's word.
    /// </summary>
    /// <param name="offset">Its address, less <c>$FF9200</c>.</param>
    /// <returns>The word, with 1s where nothing is.</returns>
    internal ushort Read(int offset) => offset switch
    {
        0x00 => Buttons,
        0x02 => Directions,
        >= 0x10 and < 0x18 => (ushort)(0xFF00 | _paddles[(offset - 0x10) >> 1]),
        LightGun or LightGun + 2 => 0,
        _ => 0xFFFF
    };

    /// <summary>
    ///  Ends a program's driving of the lines, after it has read their byte.
    /// </summary>
    internal void Release() => _driven = DrivenLines;

    /// <summary>
    ///  Drives the lines of joysticks 2 and 0.
    /// </summary>
    /// <param name="value">Their levels, as they read.</param>
    internal void Drive(byte value) => _driven = value;

    private ushort Buttons
    {
        get
        {
            int lines = 0xFFFF;
            for (int i = 0; i < Joysticks; i++)
            {
                if ((_joysticks[i] & StJoystick.Fire) != 0) { lines &= ~(1 << s_places[i]); }
            }

            return (ushort)lines;
        }
    }

    private ushort Directions
    {
        get
        {
            int lines = 0xFF00 | _driven;
            for (int i = 0; i < Joysticks; i++)
            {
                lines &= ~(Digit(_joysticks[i]) << (4 * s_places[i]));
            }

            return (ushort)lines;
        }
    }

    private static int Digit(StJoystick switches) =>
        (switches.HasFlag(StJoystick.Up) ? 8 : 0)
            | (switches.HasFlag(StJoystick.Down) ? 4 : 0)
            | (switches.HasFlag(StJoystick.Left) ? 2 : 0)
            | (switches.HasFlag(StJoystick.Right) ? 1 : 0);
}
