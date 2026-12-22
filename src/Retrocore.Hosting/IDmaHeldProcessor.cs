// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A processor whose steps also run the machine cycles DMA takes from it first, as the Atari's 6502 does while ANTIC
///  reads the screen: up to most of a scan line, in which a processor beside it (<see cref="IBesideProcessor"/>) can run
///  many instructions.
/// </summary>
internal interface IDmaHeldProcessor
{
    /// <summary>
    ///  Runs one machine cycle if DMA takes it from the processor.
    /// </summary>
    /// <returns>Whether it did: false, with nothing run, when the next cycle is the processor's.</returns>
    bool RunDmaCycle();
}
