// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  Where the CoCo 3's video is in a field: whether in the body, and the row's address, the line within it, and
///  the last body line's lines per row and pitch, which the next line's advance takes.
/// </summary>
internal struct Coco3Scan
{
    /// <summary>
    ///  Whether the field shows the compatible mode, INIT0 bit 7 as the field started.
    /// </summary>
    public bool Legacy;

    /// <summary>
    ///  Whether the body has started this field.
    /// </summary>
    public bool Started;

    /// <summary>
    ///  Whether the line is in the body.
    /// </summary>
    public bool InBody;

    /// <summary>
    ///  Whether the body ended as this line started, which raises the vertical border interrupt.
    /// </summary>
    public bool BodyEnded;

    /// <summary>
    ///  The physical address of the row.
    /// </summary>
    public int Position;

    /// <summary>
    ///  The line within the row.
    /// </summary>
    public int LineInRow;

    /// <summary>
    ///  The last body line's lines per row.
    /// </summary>
    public int LinesPerRow;

    /// <summary>
    ///  The last body line's pitch, the bytes the row advances by; zero before the first.
    /// </summary>
    public int Pitch;
}
