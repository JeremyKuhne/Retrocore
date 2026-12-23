// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Alto's mouse, its buttons and the five-finger keyset, and UTILIN (177030B-177033B), where the program reads
///  the buttons and keys (the <i>Alto Hardware Manual</i>, May 1979, sections 5.2-5.4).
/// </summary>
/// <remarks>
///  <para>
///   The mouse's encoders turn as it moves, and the memory refresh task's <c>&lt;-MOUSE</c> reads, once a scan line,
///   how they have turned since its last read through <see cref="AltoMouseProm"/>; ROM0 adds that to MOUSEX and
///   MOUSEY (424B, 425B). The PROM can tell only a step of each axis between reads, so a move given here is taken a
///   step an axis a read, as a real mouse moved at the same speed would be.
///  </para>
///  <para>
///   UTILIN: bits 8-12 are the keyset's keys, left-most first, and bits 13-15 the mouse's buttons, red (top or left),
///   blue (bottom or right) and yellow (middle), each 0 while down. Bit 6 is the memory configuration switch, 0 in its
///   normal position, which this machine keeps. Bits 0-5 and 7 are the external device interface's inputs (the
///   printer's status, section 5.4); with nothing connected they read 1, an assumption. All four addresses read the
///   same. UTILOUT (177016B and 177017B), the interface's outputs, takes stores and drives nothing.
///  </para>
/// </remarks>
public sealed class AltoMouse
{
    /// <summary>
    ///  UTILIN, 177030B.
    /// </summary>
    public const ushort UtilityInAddress = 0xFE18;

    /// <summary>
    ///  UTILOUT, 177016B.
    /// </summary>
    public const ushort UtilityOutAddress = 0xFE0E;

    /// <summary>
    ///  The keys on the keyset.
    /// </summary>
    public const int KeysetKeys = 5;

    private const ushort MemorySwitch = 0x0200;

    private static readonly byte[] s_prom = AltoMouseProm.Build();

    private int _x;
    private int _y;
    private int _pendingX;
    private int _pendingY;
    private int _sample;
    private ushort _pressed;

    /// <summary>
    ///  Gets the buttons down.
    /// </summary>
    public AltoMouseButtons Buttons => (AltoMouseButtons)(_pressed & 0x7);

    /// <summary>
    ///  Gets UTILIN's value.
    /// </summary>
    public ushort UtilityIn => (ushort)(0xFFFF & ~MemorySwitch & ~_pressed);

    /// <summary>
    ///  Gets or sets the last value stored into UTILOUT. Reading UTILOUT gives what an I/O address no device reads
    ///  does (<see cref="AltoMemory"/>), 177777B or on the Alto I 0; the manual doesn't say it can be read back.
    /// </summary>
    public ushort UtilityOut { get; set; }

    /// <summary>
    ///  Gets the motion not yet read by <c>&lt;-MOUSE</c>, in the screen's points: x to the right and y down.
    /// </summary>
    public (int X, int Y) PendingMotion => (_pendingX, _pendingY);

    /// <summary>
    ///  Moves the mouse.
    /// </summary>
    /// <param name="x">The points to the right, or to the left if negative.</param>
    /// <param name="y">The points down, or up if negative.</param>
    public void Move(int x, int y)
    {
        _pendingX += x;
        _pendingY += y;
    }

    /// <summary>
    ///  Presses or releases buttons.
    /// </summary>
    /// <param name="buttons">The buttons.</param>
    /// <param name="down">Whether they go down.</param>
    public void SetButtons(AltoMouseButtons buttons, bool down) => Set((ushort)((int)buttons & 0x7), down);

    /// <summary>
    ///  Presses or releases a keyset key.
    /// </summary>
    /// <param name="key">The key, 0 (left-most) to 4.</param>
    /// <param name="down">Whether it goes down.</param>
    public void SetKeyset(int key, bool down)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(key);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(key, KeysetKeys);
        Set((ushort)(0x80 >> key), down);
    }

    /// <summary>
    ///  Gets whether a keyset key is down.
    /// </summary>
    /// <param name="key">The key, 0 (left-most) to 4.</param>
    /// <returns><see langword="true"/> if it is down.</returns>
    public bool IsKeysetDown(int key)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(key);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(key, KeysetKeys);
        return (_pressed & (0x80 >> key)) != 0;
    }

    /// <summary>
    ///  Reads <c>&lt;-MOUSE</c>: the encoders turn a step of each axis toward the motion given, are sampled, and the
    ///  PROM compares the sample with the last.
    /// </summary>
    /// <returns>The code for the bus's bits 12-15.</returns>
    public int Read()
    {
        // MY is the screen's x, MX its y (AltoMouseProm).
        int stepX = Math.Sign(_pendingX);
        int stepY = Math.Sign(_pendingY);
        _pendingX -= stepX;
        _pendingY -= stepY;
        _x += stepX;
        _y += stepY;

        int sample = (AltoMouseProm.Lines(_y) << 2) | AltoMouseProm.Lines(_x);
        int output = s_prom[AltoMouseProm.Address(_sample, sample)];
        _sample = sample;
        return AltoMouseProm.BusCode(output);
    }

    private void Set(ushort bits, bool down) =>
        _pressed = down ? (ushort)(_pressed | bits) : (ushort)(_pressed & ~bits);
}
