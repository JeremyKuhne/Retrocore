// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  A flash memory chip in a cartridge, which a program erases and writes by commands.
/// </summary>
internal interface IAtariFlashChip
{
    /// <summary>
    ///  Returns the chip to reading its contents, as power-on does. What it had begun to write or erase counts as done.
    /// </summary>
    void Reset();

    /// <summary>
    ///  Reads the chip as the bus does.
    /// </summary>
    /// <param name="offset">The offset in the chip.</param>
    /// <param name="cycle">The machine's cycle.</param>
    /// <returns>The byte, or the chip's status or identification.</returns>
    byte Read(int offset, long cycle);

    /// <summary>
    ///  Writes the chip, which takes commands.
    /// </summary>
    /// <param name="offset">The offset in the chip.</param>
    /// <param name="value">The value.</param>
    /// <param name="cycle">The machine's cycle.</param>
    void Write(int offset, byte value, long cycle);
}
