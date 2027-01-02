// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A floppy drive on an NEC µPD765's lines.
/// </summary>
public interface IUpd765Drive
{
    /// <summary>
    ///  Gets the TRACK 0 line.
    /// </summary>
    bool IsTrackZero { get; }

    /// <summary>
    ///  Gets the WRITE PROTECT line.
    /// </summary>
    bool IsWriteProtected { get; }

    /// <summary>
    ///  Gets the TWO SIDE line.
    /// </summary>
    bool IsTwoSided { get; }

    /// <summary>
    ///  Gets the FAULT line.
    /// </summary>
    bool HasFault { get; }

    /// <summary>
    ///  Gets how far the disk has turned since its index hole passed, as a fraction of a turn, or null when no index
    ///  pulses come: there is no disk, or it stands still.
    /// </summary>
    double? Position { get; }

    /// <summary>
    ///  Turns the disk to a place at once, for a controller that skips its waits. Only a disk that turns is turned.
    /// </summary>
    /// <param name="position">How far past its index hole, as a fraction of a turn.</param>
    void TurnTo(double position);

    /// <summary>
    ///  Moves the heads one cylinder; the drive stops them at its first and last.
    /// </summary>
    /// <param name="inward">Whether to move toward the spindle, to the next higher cylinder.</param>
    void Step(bool inward);

    /// <summary>
    ///  Gets the sectors under a head that a controller can make out at a data rate, in the order they pass it.
    /// </summary>
    /// <param name="head">The head, 0 or 1.</param>
    /// <param name="dataRate">The controller's data rate in MFM, in bits a second.</param>
    /// <returns>The sectors, of either density.</returns>
    IReadOnlyList<FloppySector> Sectors(int head, int dataRate);

    /// <summary>
    ///  Writes a sector's data field, unless the sector is no longer under the head.
    /// </summary>
    /// <param name="head">The head, 0 or 1.</param>
    /// <param name="sector">The sector, one <see cref="Sectors"/> gave.</param>
    /// <param name="data">The data, the sector's size.</param>
    /// <param name="dataAddressMark">The data address mark.</param>
    /// <param name="crcError">Whether the writing stopped before the CRC.</param>
    void Write(int head, FloppySector sector, ReadOnlySpan<byte> data, byte dataAddressMark, bool crcError);

    /// <summary>
    ///  Replaces the track under a head.
    /// </summary>
    /// <param name="head">The head, 0 or 1.</param>
    /// <param name="sectors">The new sectors, in the order they pass.</param>
    void Format(int head, IReadOnlyList<FloppySector> sectors);
}
