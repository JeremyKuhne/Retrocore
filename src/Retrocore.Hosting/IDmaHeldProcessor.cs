// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A processor whose steps also run the machine cycles DMA takes from it first, as the Atari's 6502 does while ANTIC
///  reads the screen: up to most of a scan line, in which a processor beside it (<see cref="IBesideProcessor"/>) can run
///  many instructions. The Atari ST's 68000 has those of its last step to run, such as a division's or a wait's for the
///  blitter.
/// </summary>
internal interface IDmaHeldProcessor
{
    /// <summary>
    ///  Runs the machine through one cycle that DMA takes from the processor, or through the next clocks of the
    ///  processor's last step that the rest of the machine hasn't run yet.
    /// </summary>
    /// <returns>Whether it did: false, with nothing run, when the processor's next step is due.</returns>
    bool RunDmaCycle();
}
