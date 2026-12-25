// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Altair;

/// <summary>
///  The 88-MDS's and its Minidisk drives' timing, in CPU cycles at 2 MHz (two cycles a microsecond).
/// </summary>
/// <remarks>
///  <para>
///   The figures are those of MITS's <i>88-MDS Minidisk</i> manual (July 1977): the disk turns at 300 RPM and passes a bit
///   every 8 µs, and its 16 hard sectors are 12.5 ms each. How the board's one-shots and counters work together is from
///   its schematics, figures 4-14 to 4-16.
///  </para>
/// </remarks>
public static class AltairMinidiskTiming
{
    /// <summary>
    ///  The cycles one sector takes to pass the head: 12.5 ms, so 16 make a revolution of 200 ms.
    /// </summary>
    public const int SectorCycles = 25_000;

    /// <summary>
    ///  The cycles a revolution takes.
    /// </summary>
    public const int RevolutionCycles = SectorCycles * 16;

    /// <summary>
    ///  How long Sector True stays asserted after a sector's pulse: 30 µs.
    /// </summary>
    public const int SectorTrueCycles = 60;

    /// <summary>
    ///  How far into a sector a write's first handshake may come: 1 ms, the write clear time.
    /// </summary>
    public const int WriteClearCycles = 2_000;

    /// <summary>
    ///  Where a sector's first byte begins under the head: a byte time after the first handshake of a write enabled at the
    ///  sector's start, whose byte counter gives its 16th pulse at 1.024 ms.
    /// </summary>
    public const int DataCycles = 17 * ByteCycles;

    /// <summary>
    ///  When a sector's first byte is ready to read, a byte time after it begins: 1.152 ms into the sector.
    /// </summary>
    public const int FirstByteCycles = DataCycles + ByteCycles;

    /// <summary>
    ///  The cycles a byte takes: 64 µs. From a write enable, each such time the controller takes the data port's byte to
    ///  write and asks for the next.
    /// </summary>
    public const int ByteCycles = 128;

    /// <summary>
    ///  How long after a drive is enabled its motor is up to speed: 1 second.
    /// </summary>
    public const int MotorCycles = 2_000_000;

    /// <summary>
    ///  How long after a step the head is moving or settling: 50 ms.
    /// </summary>
    public const int StepCycles = 100_000;

    /// <summary>
    ///  How long the step pulse is, at whose end the head moves: 0.3 ms.
    /// </summary>
    public const int StepPulseCycles = 600;

    /// <summary>
    ///  The sectors that pass, with no step or timer reset, before the controller turns the drive off: 512, or 6.4 seconds.
    /// </summary>
    public const int DisableSectors = 512;

    /// <summary>
    ///  Gets what the circuits both of MITS's controllers have run at.
    /// </summary>
    internal static AltairFloppyTiming Controller { get; } = new(
        SectorCycles,
        SectorTrueCycles,
        ByteCycles,
        DataCycles,
        WriteClearCycles,
        FirstWriteLoadCycles: ByteCycles,
        WriteRequestCycles: 0);
}
