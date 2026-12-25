// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  When a Spectrum's ULA does what, in T-states of the Z80's undisturbed clock counted from the interrupt that starts
///  each frame. The ULA sends out two dots in a T-state.
/// </summary>
public sealed class SpectrumTiming
{
    /// <summary>
    ///  Creates a timing.
    /// </summary>
    internal SpectrumTiming()
    {
    }

    /// <summary>
    ///  Gets the timing of the 16K and 48K Spectrums.
    /// </summary>
    public static SpectrumTiming Spectrum48K { get; } = new()
    {
        ClockHertz = 3_500_000,
        CyclesPerLine = 224,
        LinesPerFrame = 312,
        PictureStart = 14336,
        InterruptLength = 32
    };

    /// <summary>
    ///  Gets the timing of the Spectrum 128 and the grey +2.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   228 T-states to a line and 311 lines, and the clock stopped as on the 48K machine but from T-state 14361
    ///   (<i>128K ZX Spectrum Technical Information</i>, comp.sys.sinclair FAQ).
    ///  </para>
    /// </remarks>
    public static SpectrumTiming Spectrum128 { get; } = new()
    {
        ClockHertz = 3_546_894,
        CyclesPerLine = 228,
        LinesPerFrame = 311,
        PictureStart = 14362,
        InterruptLength = 36
    };

    /// <summary>
    ///  Gets the Z80's clock in hertz: a quarter of the 48K machine's 14 MHz crystal, or a fifth of the 128's 17.73447
    ///  MHz one.
    /// </summary>
    public required int ClockHertz { get; init; }

    /// <summary>
    ///  Gets the T-states in a line.
    /// </summary>
    public required int CyclesPerLine { get; init; }

    /// <summary>
    ///  Gets the lines in a frame.
    /// </summary>
    public required int LinesPerFrame { get; init; }

    /// <summary>
    ///  Gets the T-state in which the picture's first two dots go out.
    /// </summary>
    public required int PictureStart { get; init; }

    /// <summary>
    ///  Gets the T-states for which the interrupt is asserted.
    /// </summary>
    public required int InterruptLength { get; init; }

    /// <summary>
    ///  Gets the T-states in a frame.
    /// </summary>
    public int CyclesPerFrame => CyclesPerLine * LinesPerFrame;
}
