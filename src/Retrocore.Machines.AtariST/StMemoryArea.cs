// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  What answers an address on the Atari ST's bus.
/// </summary>
public enum StMemoryArea
{
    /// <summary>
    ///  Nothing: a cycle here ends in a bus error.
    /// </summary>
    None,

    /// <summary>
    ///  Main memory's 4 MB, with chips or without.
    /// </summary>
    Ram,

    /// <summary>
    ///  The ROM at <c>$FC0000</c>, or <c>$E00000</c> on the STE, whose first 8 bytes are also at 0.
    /// </summary>
    Rom,

    /// <summary>
    ///  The cartridge port's 128 KB at <c>$FA0000</c>.
    /// </summary>
    Cartridge,

    /// <summary>
    ///  The memory controller's registers, the video's and the disk DMA's address among them.
    /// </summary>
    MemoryController,

    /// <summary>
    ///  The Shifter's palette and mode at <c>$FF8240</c>.
    /// </summary>
    Shifter,

    /// <summary>
    ///  The disk DMA chip at <c>$FF8604</c>.
    /// </summary>
    Dma,

    /// <summary>
    ///  The sound chip at <c>$FF8800</c>.
    /// </summary>
    Sound,

    /// <summary>
    ///  The 68901 at <c>$FFFA00</c>.
    /// </summary>
    Mfp,

    /// <summary>
    ///  The keyboard's and the MIDI ports' 6850s at <c>$FFFC00</c>.
    /// </summary>
    Acia,

    /// <summary>
    ///  The blitter at <c>$FF8A00</c>, on models with one.
    /// </summary>
    Blitter,

    /// <summary>
    ///  The clock at <c>$FFFC20</c>, on models with one.
    /// </summary>
    Clock,

    /// <summary>
    ///  The STE's sampled sound and Microwire port at <c>$FF8900</c>.
    /// </summary>
    SampledSound,

    /// <summary>
    ///  The STE's controller ports at <c>$FF9200</c>, or the Mega STE's configuration switches.
    /// </summary>
    Controllers,

    /// <summary>
    ///  The Mega STE's serial controller at <c>$FF8C80</c>.
    /// </summary>
    SerialController,

    /// <summary>
    ///  The Mega STE's system control unit at <c>$FF8E00</c>.
    /// </summary>
    ControlUnit,

    /// <summary>
    ///  The Mega STE's clock switch at <c>$FF8E20</c>.
    /// </summary>
    Accelerator
}
