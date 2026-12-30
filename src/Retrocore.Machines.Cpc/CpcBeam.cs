// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Cpc;

/// <summary>
///  Where the beam of a CPC's monitor is, from the 6845's syncs.
/// </summary>
internal struct CpcBeam
{
    private bool _horizontalSync;
    private bool _verticalSync;

    /// <summary>
    ///  Gets the characters since the horizontal sync started.
    /// </summary>
    public int Character { get; private set; }

    /// <summary>
    ///  Gets the lines since the vertical sync started.
    /// </summary>
    public int Line { get; private set; }

    /// <summary>
    ///  Gets or sets the address of the two bytes read in the last character, whose dots go out in this one.
    /// </summary>
    public int Address { get; set; }

    /// <summary>
    ///  Gets or sets whether they are part of the picture, and not the border.
    /// </summary>
    public bool IsDisplayed { get; set; }

    /// <summary>
    ///  Gets whether the beam has seen the 6845's last character, and all it shows, so that characters in which nothing
    ///  changes but the address can be drawn together.
    /// </summary>
    /// <param name="crtc">The 6845.</param>
    /// <returns><see langword="true"/> if they can.</returns>
    public readonly bool CanRun(Crtc6845 crtc) => _horizontalSync == crtc.HorizontalSync
        && _verticalSync == crtc.VerticalSync
        && IsDisplayed == crtc.DisplayEnable
        && Address == CpcVideo.ScreenAddress(crtc.Address, crtc.RowAddress);

    /// <summary>
    ///  Moves the beam on by characters in which no sync changes.
    /// </summary>
    /// <param name="characters">The characters.</param>
    public void Skip(int characters) => Character += characters;

    /// <summary>
    ///  Moves the beam on by a character, and starts a line and a frame with the syncs.
    /// </summary>
    /// <param name="crtc">The 6845, which has started the character.</param>
    /// <returns>Whether the character starts or ends a horizontal sync, or starts a vertical one.</returns>
    public (bool HorizontalStarts, bool HorizontalEnds, bool VerticalStarts) Move(Crtc6845 crtc)
    {
        bool horizontal = crtc.HorizontalSync;
        bool vertical = crtc.VerticalSync;
        bool horizontalStarts = horizontal && !_horizontalSync;
        bool horizontalEnds = !horizontal && _horizontalSync;
        bool verticalStarts = vertical && !_verticalSync;
        Character++;
        if (horizontalStarts)
        {
            Character = 0;
            Line++;
        }

        if (verticalStarts) { Line = 0; }
        _horizontalSync = horizontal;
        _verticalSync = vertical;
        return (horizontalStarts, horizontalEnds, verticalStarts);
    }
}
