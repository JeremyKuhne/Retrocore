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
    private SpectrumTiming()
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
    ///  Gets the Z80's clock in hertz: a quarter of the 48K machine's 14 MHz crystal.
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
