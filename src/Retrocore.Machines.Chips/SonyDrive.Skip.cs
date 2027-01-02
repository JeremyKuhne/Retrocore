// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Chips;

/// <content>
///  What takes a drive's waits out of a transfer: the disk turns on, or the drive is ready, with no time gone by.
/// </content>
public sealed partial class SonyDrive
{
    // How far before an address's marks the disk is turned to, for the controller to find where bytes start, and the
    // program some bytes to see that the disk isn't a blank one: 10 self-sync bytes of 10 cells in GCR, and in MFM the
    // 12 zeros and 16 bytes of the gap before them. A formatted disk has more.
    private const int LeadCells = 100;
    private const int MfmLeadCells = (12 + 16) * 16;

    // Whether the controller has written since the last wait, or since the last look for an address.
    private bool _hasWritten;

    /// <summary>
    ///  Ends what the drive still has to wait for: the head's steps and its settling, and the motor's start.
    /// </summary>
    internal void Settle()
    {
        _stepped = Math.Min(_stepped, _now);
        _moved = Math.Min(_moved, _now);
        _ready = Math.Min(_ready, _now);
        _hasWritten = false;
    }

    /// <summary>
    ///  Turns the disk to just before the next sector's address, if it isn't there yet.
    /// </summary>
    /// <param name="isMfm">Whether the controller reads MFM, or GCR.</param>
    /// <returns>Whether the disk turned.</returns>
    /// <remarks>
    ///  <para>
    ///   It doesn't right after a write: a program that formats a track measures the gap from there to the first address.
    ///  </para>
    /// </remarks>
    internal bool TurnToAddress(bool isMfm)
    {
        bool hasWritten = _hasWritten;
        _hasWritten = false;
        if (hasWritten || LoadCells(isMfm) is not { } bits) { return false; }
        int cells = isMfm
            ? Mfm35Track.FindAddress(bits, _bitCount, _position) - MfmLeadCells
            : SonyGcrTrack.FindAddress(bits, _bitCount, _position) - LeadCells;

        return Turn(cells);
    }

    /// <summary>
    ///  Turns the disk to just before the address of a GCR sector on this track, if it isn't there yet.
    /// </summary>
    /// <param name="sector">The sector's number.</param>
    /// <returns>Whether the disk turned.</returns>
    internal bool TurnToSector(int sector) => LoadCells(isMfm: false) is { } bits
        && Turn(SonyGcrTrack.FindAddress(bits, _bitCount, _position, sector) - LeadCells);

    /// <summary>
    ///  Reads the GCR data field that comes next, and turns the disk past it.
    /// </summary>
    /// <param name="limit">How many bytes may go by before the field's first mark.</param>
    /// <param name="field">Receives the sector's number, its 12 tag bytes and its 512 data bytes.</param>
    /// <returns>Whether there was one without an error. If not, the disk hasn't turned.</returns>
    internal bool TryReadGcr(int limit, Span<byte> field) =>
        LoadCells(isMfm: false) is { } bits && Turn(SonyGcrTrack.ReadData(bits, _bitCount, _position, limit * 8, field));

    /// <summary>
    ///  Reads the MFM data field that comes next, and turns the disk past it.
    /// </summary>
    /// <param name="field">Receives the field: its mark, the 512 data bytes and the CRC.</param>
    /// <returns>Whether there was one without an error. If not, the disk hasn't turned.</returns>
    internal bool TryReadMfm(Span<byte> field) =>
        LoadCells(isMfm: true) is { } bits && Turn(Mfm35Track.ReadData(bits, _bitCount, _position, field));

    private bool Turn(int cells)
    {
        if (cells <= 0) { return false; }
        _position = (_position + cells) % _bitCount;
        return true;
    }

    // The track, if the drive gives its bits now and a controller can read them: not when the computer has the 400K
    // drive turn too fast or too slowly, and not a track of times, which has no cells.
    private byte[]? LoadCells(bool isMfm)
    {
        if (!IsTurning || IsMfm != isMfm || (_lines & 7) != DataLines || (Side != 0 && IsSingleSided)) { return null; }
        EndWrite();
        byte[] bits = LoadTrack();
        int nominal = isMfm ? MfmCellsPerSecond : GcrCells;
        bool isInTime = Math.Abs(CellsPerSecond - nominal) < nominal / 20;
        return isInTime && _bitTicks == NominalTicks(isMfm) ? bits : null;
    }
}
