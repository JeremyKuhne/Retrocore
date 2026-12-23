// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A disk drive on an <see cref="Hdc9234"/>, a floppy or a hard disk drive: its status lines, its stepper and the
///  track under its heads.
/// </summary>
public interface IHdc9234Drive
{
    /// <summary>
    ///  Gets the drive's READY line.
    /// </summary>
    bool IsReady { get; }

    /// <summary>
    ///  Gets the drive's TRACK 00 line.
    /// </summary>
    bool IsTrackZero { get; }

    /// <summary>
    ///  Gets the drive's WRITE PROTECT line.
    /// </summary>
    bool IsWriteProtected { get; }

    /// <summary>
    ///  Gets the drive's SEEK COMPLETE line: whether its heads have settled.
    /// </summary>
    bool IsSeekComplete { get; }

    /// <summary>
    ///  Gets the disk's revolutions a minute.
    /// </summary>
    int RotationsPerMinute { get; }

    /// <summary>
    ///  Moves the heads one cylinder; the drive stops them at its first and last.
    /// </summary>
    /// <param name="inward">Whether to move toward the spindle, to the next higher cylinder.</param>
    void Step(bool inward);

    /// <summary>
    ///  Gets the sectors a head can read on its track, in the order they pass it after the index.
    /// </summary>
    /// <param name="head">The head.</param>
    /// <param name="singleDensity">Whether the controller reads FM rather than MFM.</param>
    /// <returns>
    ///  The sectors, spread evenly over the revolution; none on an unformatted track or without a disk.
    /// </returns>
    IReadOnlyList<Hdc9234Sector> Sectors(int head, bool singleDensity);

    /// <summary>
    ///  Reads a sector's data field.
    /// </summary>
    /// <param name="head">The head.</param>
    /// <param name="sector">The sector, one <see cref="Sectors"/> gave.</param>
    /// <returns>The bytes.</returns>
    ReadOnlySpan<byte> Read(int head, Hdc9234Sector sector);

    /// <summary>
    ///  Writes a sector's data field.
    /// </summary>
    /// <param name="head">The head.</param>
    /// <param name="sector">The sector, one <see cref="Sectors"/> gave.</param>
    /// <param name="data">The bytes, as many as the sector has.</param>
    /// <param name="deleted">Whether to write the deleted data mark.</param>
    void Write(int head, Hdc9234Sector sector, ReadOnlySpan<byte> data, bool deleted);

    /// <summary>
    ///  Formats a track.
    /// </summary>
    /// <param name="head">The head.</param>
    /// <param name="singleDensity">Whether to write FM rather than MFM.</param>
    /// <param name="sectors">The ID fields to write, in order from the index.</param>
    /// <param name="fill">The byte the data fields are filled with.</param>
    void Format(int head, bool singleDensity, IReadOnlyList<Hdc9234Sector> sectors, byte fill);
}
