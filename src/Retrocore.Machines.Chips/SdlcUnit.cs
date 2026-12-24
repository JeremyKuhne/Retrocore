// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  What a line with SDLC frames carries in about a byte's time.
/// </summary>
public enum SdlcUnit
{
    /// <summary>
    ///  A flag, <c>01111110</c>, which starts and ends a frame, or fills the time between two.
    /// </summary>
    Flag,

    /// <summary>
    ///  A byte of a frame, one of its two checksum bytes included.
    /// </summary>
    Data,

    /// <summary>
    ///  At least seven ones in a row, which break a frame off.
    /// </summary>
    Mark
}
