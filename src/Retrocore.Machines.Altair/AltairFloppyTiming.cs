// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Altair;

/// <summary>
///  The timing of the circuits MITS's two floppy controllers share, in CPU cycles.
/// </summary>
/// <param name="SectorCycles">A sector's time under the head.</param>
/// <param name="SectorTrueCycles">How long Sector True stays asserted after a sector's pulse.</param>
/// <param name="ByteCycles">A byte's time.</param>
/// <param name="DataCycles">Where a sector's first byte begins.</param>
/// <param name="WriteClearCycles">How far into a sector a write's first handshake may come.</param>
/// <param name="FirstWriteLoadCycles">When, after a write enable, the data port's byte is first taken to write.</param>
/// <param name="WriteRequestCycles">How long after each byte is taken the next is asked for.</param>
internal readonly record struct AltairFloppyTiming(
    int SectorCycles,
    int SectorTrueCycles,
    int ByteCycles,
    int DataCycles,
    int WriteClearCycles,
    int FirstWriteLoadCycles,
    int WriteRequestCycles)
{
    /// <summary>
    ///  Gets a bit's time.
    /// </summary>
    public int BitCycles => ByteCycles / 8;

    /// <summary>
    ///  Gets when a sector's first byte is ready to read, a byte time after it begins.
    /// </summary>
    public int FirstByteCycles => DataCycles + ByteCycles;
}
