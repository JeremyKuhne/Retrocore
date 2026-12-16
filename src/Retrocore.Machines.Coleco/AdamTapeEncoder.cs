// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  Lays bytes on a track as bi-phase mark flux changes, as MAME's <c>adam_cas.cpp</c> does: a change at every cell's
///  start but the tape's first, and another at <see cref="AdamTapeTrack.OneChange"/> into a 1's cell.
/// </summary>
/// <param name="negative">Whether the flux is negative at the first cell's start.</param>
internal sealed class AdamTapeEncoder(bool negative)
{
    private int _position;

    /// <summary>
    ///  Gets the places the flux changes so far.
    /// </summary>
    public List<int> Changes { get; } = [];

    /// <summary>
    ///  Gets whether the flux is negative at the next cell's start: each 0 turns it over, and a 1, which changes it
    ///  twice, leaves it.
    /// </summary>
    public bool Negative { get; private set; } = negative;

    /// <summary>
    ///  Lays a byte, high bit first.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void Byte(int value)
    {
        for (int bit = 0x80; bit != 0; bit >>= 1)
        {
            if (_position != 0) { Changes.Add(_position); }
            if ((value & bit) != 0)
            {
                Changes.Add(_position + AdamTapeTrack.OneChange);
            }
            else
            {
                Negative = !Negative;
            }

            _position += AdamTapeTrack.CellLength;
        }
    }
}
