// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Cpc;

/// <summary>
///  A character of the 6845's, which the gate array reads as it starts and sends out in the next.
/// </summary>
/// <param name="Address">The address of its two bytes.</param>
/// <param name="IsDisplayed">Whether it is part of the picture, and not the border.</param>
/// <param name="EndsHalfway">Whether its second byte is border all the same.</param>
internal readonly record struct CpcCharacter(int Address, bool IsDisplayed, bool EndsHalfway)
{
    /// <summary>
    ///  Creates the character that a 6845 is at.
    /// </summary>
    /// <param name="crtc">The 6845.</param>
    public CpcCharacter(Hd6845S crtc)
        : this(CpcVideo.ScreenAddress(crtc.Address, crtc.RowAddress), crtc.DisplayEnable, crtc.EndsDisplayHalfway)
    {
    }
}
