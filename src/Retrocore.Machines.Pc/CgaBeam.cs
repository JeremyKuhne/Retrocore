// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  Where the color/graphics adapter's beam is, and the part of the frame that it draws.
/// </summary>
internal struct CgaBeam
{
    /// <summary>
    ///  The frame's first line, counted from the vertical sync's start.
    /// </summary>
    public const int FirstLine = 20;

    /// <summary>
    ///  The frame's first dot, counted from the horizontal sync's start.
    /// </summary>
    public const int FirstDot = 160;

    // Past the frame's right edge, where the beam waits when no sync comes.
    private const int LastDot = 1 << 20;

    // The low clocks after the sync between which a monitor looks for the burst.
    private const int BurstStart = 7;
    private const int BurstEnd = 9;

    /// <summary>
    ///  The dots since the horizontal sync started.
    /// </summary>
    public int Dot;

    /// <summary>
    ///  The frame's line, counted from 0 at the first one drawn; negative above the frame.
    /// </summary>
    public int Line;

    /// <summary>
    ///  The 6845's horizontal sync, as last seen.
    /// </summary>
    public bool HorizontalSync;

    /// <summary>
    ///  The 6845's vertical sync, as last seen.
    /// </summary>
    public bool VerticalSync;

    // The low clocks since the horizontal sync came through its latch.
    private int _lowClocks;
    private bool _isGateOpen;

    /// <summary>
    ///  Gets whether the beam is on a line of the frame.
    /// </summary>
    public readonly bool IsInFrame => Line is >= 0 and < CgaFrame.Lines;

    /// <summary>
    ///  Gets whether a monitor takes its burst now.
    /// </summary>
    public readonly bool IsBurst => _lowClocks is >= BurstStart and < BurstEnd;

    /// <summary>
    ///  Whether the burst has passed and the beam has seen the controller's current syncs, so only dots advance.
    /// </summary>
    /// <param name="horizontal">The horizontal sync.</param>
    /// <param name="vertical">The vertical sync.</param>
    /// <returns>Whether a run can start.</returns>
    public readonly bool CanRun(bool horizontal, bool vertical) =>
        _lowClocks >= BurstEnd && HorizontalSync == horizontal && VerticalSync == vertical;

    /// <summary>
    ///  Gets whether this is the first character of <see cref="IsBurst"/>.
    /// </summary>
    public bool IsBurstStart { get; private set; }

    /// <summary>
    ///  Gets whether the adapter makes a burst now, which it does only until the 6845's sync has gone through its
    ///  latch.
    /// </summary>
    public readonly bool HasBurst => IsBurst && _isGateOpen;

    /// <summary>
    ///  Goes on by dots.
    /// </summary>
    /// <param name="dots">The dots.</param>
    public void Move(int dots) => Dot = Math.Min(Dot + dots, LastDot);

    /// <summary>
    ///  Goes on by a character.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <param name="width">The character's width in dots.</param>
    /// <param name="isLowClock">
    ///  Whether the character starts with the low clock, the adapter's clock for characters of 16 dots.
    /// </param>
    /// <param name="horizontal">The 6845's horizontal sync.</param>
    /// <param name="vertical">The 6845's vertical sync.</param>
    /// <returns>The character's dots, or none when it is outside the frame.</returns>
    public Span<byte> Advance(CgaFrame frame, int width, bool isLowClock, bool horizontal, bool vertical)
    {
        Move(width);
        if (horizontal && !HorizontalSync)
        {
            Dot = 0;
            Line++;
            _lowClocks = 0;
        }

        // A latch passes the sync on 8 dots later.
        bool wasBurst = IsBurst;
        if (isLowClock && Dot > 8 && _lowClocks < BurstEnd) { _lowClocks++; }
        IsBurstStart = IsBurst && !wasBurst;
        _isGateOpen = horizontal || (HorizontalSync && width == 8);

        if (vertical && !VerticalSync) { Line = -FirstLine; }
        HorizontalSync = horizontal;
        VerticalSync = vertical;

        int x = Dot - FirstDot;
        return !IsInFrame || x < 0 || x + width > Cga.FrameWidth
            ? []
            : frame.Dots.AsSpan((Line * Cga.FrameWidth) + x, width);
    }
}
