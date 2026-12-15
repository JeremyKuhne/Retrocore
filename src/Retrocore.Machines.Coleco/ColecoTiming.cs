// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The ColecoVision's clocks: the Z80 and the sound chip run at 3.579545 MHz, the 7.15909 MHz crystal halved, and
///  the video display processor at 10.738635 MHz, three of its clocks to each of the Z80's.
/// </summary>
public static class ColecoTiming
{
    /// <summary>
    ///  The Z80's clock in whole hertz, as MAME has it: the 7.15909 MHz crystal halved (the NTSC colour carrier,
    ///  315/88 MHz, is 3,579,545.45 Hz).
    /// </summary>
    public const int ClockHertz = 3_579_545;

    /// <summary>
    ///  The video display processor's clocks to each of the Z80's.
    /// </summary>
    public const int VideoClocksPerCycle = 3;

    /// <summary>
    ///  The Z80's clocks to each step of the sound chip, which divides its clock by 16.
    /// </summary>
    public const int CyclesPerSoundStep = 16;

    /// <summary>
    ///  The T-states an output to the sound chip takes: its READY is busy for 32 of the Z80's clocks from the write,
    ///  and MAME's Z80 writes as the output cycle starts, so the 4-T-state cycle ends 32 T-states after it starts, 28
    ///  of them wait states.
    /// </summary>
    public const int SoundOutputCycles = 32;

    /// <summary>
    ///  The T-states between samples of the spinners' speeds: MAME's 20 ms, rounded.
    /// </summary>
    public const int SpinnerSampleCycles = 71_591;

    /// <summary>
    ///  The T-states a spinner's pulse holds its port's bit 7 and direction: MAME's 500 µs, rounded.
    /// </summary>
    public const int SpinnerBitCycles = 1_790;

    /// <summary>
    ///  The T-states a spinner's pulse holds the Z80's INT: MAME's 11 µs, rounded.
    /// </summary>
    public const int SpinnerInterruptCycles = 39;
}
