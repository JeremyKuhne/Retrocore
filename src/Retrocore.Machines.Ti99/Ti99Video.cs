// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The console's picture: the video display processor's, with a frame's length counted in the processor's clocks.
/// </summary>
/// <remarks>
///  <para>
///   The video display processor runs from its own crystal, not the processor's, so its
///   <see cref="Tms9918.CyclesPerFrame"/>, which counts whole master clocks per processor cycle, cannot give the
///   console's frame; this gives a frame's master clocks over <see cref="Ti99Console.VideoHz"/>, times
///   <see cref="Ti99Console.ProcessorHz"/>, rounded: 50,064 clocks for the 9918A's 262 lines.
///  </para>
/// </remarks>
public sealed class Ti99Video : IVideoSource
{
    private readonly Tms9918 _chip;

    /// <summary>
    ///  Creates the picture.
    /// </summary>
    /// <param name="chip">The video display processor.</param>
    public Ti99Video(Tms9918 chip)
    {
        ArgumentNullException.ThrowIfNull(chip);
        _chip = chip;
        CyclesPerFrame = (int)Math.Round(
            (double)chip.ClocksPerFrame * Ti99Console.ProcessorHz / Ti99Console.VideoHz,
            MidpointRounding.AwayFromZero);
    }

    /// <inheritdoc/>
    public int Width => _chip.Width;

    /// <inheritdoc/>
    public int Height => _chip.Height;

    /// <inheritdoc/>
    public int CyclesPerFrame { get; }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned) => _chip.Render(pixels, scanned);
}
