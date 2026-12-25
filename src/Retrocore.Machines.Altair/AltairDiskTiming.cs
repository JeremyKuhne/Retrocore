// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Altair;

namespace Retrocore.Machines.Altair;

/// <summary>
///  The 88-DCDD's and the Pertec FD-400's timing, in CPU cycles at 2 MHz (two cycles a microsecond).
/// </summary>
/// <remarks>
///  <para>
///   The figures are MITS's. The disk turns at 360 RPM and passes a bit every 4 µs, and its 32 hard sectors are 5.2 ms
///   each (<i>Altair Floppy Disk Documentation</i>, controller I/O information, pp. 133-136, and its read/write timing
///   chart). The controller's one-shots have their last values, those of MITS's notes "8" Altair Floppy Disk Controller
///   Timing": the 1977 timing modification's read clear and write clear, 214 and 389 µs rather than 140 and 280, and the
///   later step and head settle times, 1, 32 and 50 ms rather than 0.8, 22 and 45. The board's one-shots are within
///   10% of these. How they work together is from the schematics of its two boards.
///  </para>
/// </remarks>
public static class AltairDiskTiming
{
    /// <summary>
    ///  The cycles one sector takes to pass the head: 5.2085 ms, so 32 make a revolution of 166.67 ms.
    /// </summary>
    public const int SectorCycles = 10_417;

    /// <summary>
    ///  The cycles a revolution takes.
    /// </summary>
    public const int RevolutionCycles = SectorCycles * AltairDisk.SectorsPerTrack;

    /// <summary>
    ///  How long Sector True stays asserted after a sector's pulse: 30 µs.
    /// </summary>
    public const int SectorTrueCycles = 60;

    /// <summary>
    ///  How far into a sector a write's first handshake may come: 389 µs, the write clear time. The write circuit is
    ///  ready for a byte every <see cref="ByteCycles"/> from the write enable, and asks for none before this.
    /// </summary>
    public const int WriteClearCycles = 778;

    /// <summary>
    ///  When, after a write enable, the write circuit first takes the data port's byte to write, as its counters start
    ///  from zero then: 127 cycles, and every <see cref="ByteCycles"/> after.
    /// </summary>
    public const int FirstWriteLoadCycles = 127;

    /// <summary>
    ///  How long after taking a byte to write the controller asks for the next, with ENWD: a bit time, 4 µs.
    /// </summary>
    public const int WriteRequestCycles = 8;

    /// <summary>
    ///  Where a sector's first byte begins under the head: the first taken after a handshake at
    ///  <see cref="WriteClearCycles"/>. A real one is up to 31 µs later, by when its write was enabled, which an image
    ///  does not keep.
    /// </summary>
    public const int DataCycles = WriteClearCycles + ByteCycles - WriteRequestCycles;

    /// <summary>
    ///  When a sector's first byte is ready to read, a byte time after it begins: 449 µs into the sector.
    /// </summary>
    public const int FirstByteCycles = DataCycles + ByteCycles;

    /// <summary>
    ///  The cycles a byte takes: 32 µs.
    /// </summary>
    public const int ByteCycles = 64;

    /// <summary>
    ///  The cycles a bit takes: 4 µs.
    /// </summary>
    public const int BitCycles = ByteCycles / 8;

    /// <summary>
    ///  How long after a write enable the drive's trim erase starts: 200 µs. A write that ends sooner has none.
    /// </summary>
    public const int TrimEraseStartCycles = 400;

    /// <summary>
    ///  How long after a write's sector ends the drive's trim erase does, when head movement is allowed again and the
    ///  head may unload: 475 µs.
    /// </summary>
    public const int TrimEraseCycles = 950;

    /// <summary>
    ///  How long after a step the controller holds off head movement: 10.5 ms.
    /// </summary>
    public const int StepCycles = 21_000;

    /// <summary>
    ///  How long, after <see cref="StepCycles"/>, a further step is allowed before the head settles: 1 ms.
    /// </summary>
    public const int StepWindowCycles = 2_000;

    /// <summary>
    ///  How long after that window movement is held off again, while the head settles: 32 ms.
    /// </summary>
    public const int SettleStepCycles = 64_000;

    /// <summary>
    ///  How long after a head load, or a step, the head is loaded and settled for reading and writing: 50 ms.
    /// </summary>
    public const int HeadLoadCycles = 100_000;

    /// <summary>
    ///  Gets what the circuits both of MITS's controllers have run at.
    /// </summary>
    internal static AltairFloppyTiming Controller { get; } = new(
        SectorCycles,
        SectorTrueCycles,
        ByteCycles,
        DataCycles,
        WriteClearCycles,
        FirstWriteLoadCycles,
        WriteRequestCycles);
}
