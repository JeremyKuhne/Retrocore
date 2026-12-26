// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore;

/// <summary>
///  Commodore's 1351 mouse of 1986, in a control port of the 64 or the 128.
/// </summary>
/// <remarks>
///  <para>
///   From the "Proportional Mouse Developer's Guide" in Commodore's <i>1351 Mouse User's Manual</i>. In proportional mode
///   the mouse counts its own movement and gives its place, modulo 64, as a pair of paddles would: bits 6 to 1 of the
///   SID's POTX and POTY are the place, bit 7 is anything and bit 0 is noise. The left button is the joystick's fire button,
///   and the right its up.
///  </para>
///  <para>
///   In joystick mode, for programs that know no mouse, a movement pushes the joystick that way for 20 ms, the left button
///   is fire and the right makes POTX less than <c>$80</c>. A real 1351 is in this mode when its right button is down as the
///   computer is turned on.
///  </para>
///  <para>
///   The manual says that one count of noise can take a still mouse from <c>$80</c> to <c>$7F</c>, places 0 and 63, so the
///   values run on through <c>$80</c>. Here they are <c>$40</c> to <c>$BE</c>, and the noise bit is always 0. It doesn't
///   say which way each axis counts: as the driver on Commodore's demonstration disk takes them, POTX rises to the right
///   and POTY away from the user. What POTY reads in joystick mode is not said either, and is <c>$FF</c> here, as with
///   nothing connected.
///  </para>
///  <para>
///   A program that looks once a frame can't tell a movement of 32 or more from one the other way, so a host's leap of
///   the pointer is spread out: a count at every second reading of the SID's, 16 to 20 a frame.
///  </para>
/// </remarks>
/// <param name="isJoystick">Whether it is in joystick mode.</param>
/// <param name="cyclesPerSecond">The SID's clock.</param>
internal sealed class Commodore1351Mouse(bool isJoystick, double cyclesPerSecond)
{
    /// <summary>
    ///  The SID's cycles between its readings of the paddles.
    /// </summary>
    internal const int ReadingCycles = 512;

    private const double PushSeconds = 0.020;
    private const byte LowestReading = 0x40;
    private const byte Unconnected = 0xFF;

    private readonly int _pushReadings = (int)Math.Round(PushSeconds * cyclesPerSecond / ReadingCycles);
    private int _pendingRight;
    private int _pendingAway;
    private int _right;
    private int _away;
    private bool _isSecondReading;
    private CommodoreJoystick _across;
    private CommodoreJoystick _along;
    private int _acrossReadings;
    private int _alongReadings;

    /// <summary>
    ///  Gets whether the mouse is in joystick mode.
    /// </summary>
    internal bool IsJoystick { get; } = isJoystick;

    /// <summary>
    ///  Gets or sets whether the left button is down.
    /// </summary>
    internal bool Left { get; set; }

    /// <summary>
    ///  Gets or sets whether the right button is down.
    /// </summary>
    internal bool Right { get; set; }

    /// <summary>
    ///  Moves the mouse.
    /// </summary>
    /// <param name="right">The counts to the right; negative to the left.</param>
    /// <param name="down">The counts toward the user; negative away.</param>
    internal void Move(int right, int down)
    {
        if (!IsJoystick)
        {
            _pendingRight += right;
            _pendingAway -= down;
            return;
        }

        if (right != 0)
        {
            _across = right > 0 ? CommodoreJoystick.Right : CommodoreJoystick.Left;
            _acrossReadings = _pushReadings;
        }

        if (down != 0)
        {
            _along = down > 0 ? CommodoreJoystick.Down : CommodoreJoystick.Up;
            _alongReadings = _pushReadings;
        }
    }

    /// <summary>
    ///  Runs the mouse to the SID's next reading of the paddles, which comes every <see cref="ReadingCycles"/>.
    /// </summary>
    /// <param name="paddles">The control ports' paddles, whose first two, port 1's, it sets.</param>
    /// <returns>The joystick switches it closes.</returns>
    internal CommodoreJoystick Read(Span<byte> paddles)
    {
        CommodoreJoystick switches = Left ? CommodoreJoystick.Fire : CommodoreJoystick.None;
        if (IsJoystick)
        {
            paddles[0] = Right ? (byte)0 : Unconnected;
            paddles[1] = Unconnected;
            return switches | Push(ref _acrossReadings, _across) | Push(ref _alongReadings, _along);
        }

        _isSecondReading = !_isSecondReading;
        if (_isSecondReading)
        {
            Count(ref _pendingRight, ref _right);
            Count(ref _pendingAway, ref _away);
        }

        paddles[0] = Reading(_right);
        paddles[1] = Reading(_away);
        return Right ? switches | CommodoreJoystick.Up : switches;
    }

    private static CommodoreJoystick Push(ref int readings, CommodoreJoystick direction)
    {
        if (readings == 0) { return CommodoreJoystick.None; }
        readings--;
        return direction;
    }

    private static void Count(ref int pending, ref int place)
    {
        int count = Math.Sign(pending);
        pending -= count;
        place = (place + count) & 0x3F;
    }

    // The place in bits 6 to 1, from $40 up through $80, where it is 0 again.
    private static byte Reading(int place) => (byte)(LowestReading + (((place + 0x20) & 0x3F) << 1));
}
