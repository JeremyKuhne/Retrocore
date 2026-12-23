// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  What the board around an <see cref="Hdc9234"/> gives it: the drives its select and user outputs reach, and the
///  memory its DMA goes to.
/// </summary>
public interface IHdc9234Board
{
    /// <summary>
    ///  Gets the drive the outputs select.
    /// </summary>
    /// <param name="select">The drive select output that is active, 0-3.</param>
    /// <param name="userOutputs">The four user outputs, bits 0-3.</param>
    /// <returns>The drive, or null when nothing is there.</returns>
    IHdc9234Drive? Drive(int select, int userOutputs);

    /// <summary>
    ///  Reads a byte by DMA.
    /// </summary>
    /// <param name="address">The 24-bit address.</param>
    /// <returns>The byte.</returns>
    byte ReadDma(int address);

    /// <summary>
    ///  Writes a byte by DMA.
    /// </summary>
    /// <param name="address">The 24-bit address.</param>
    /// <param name="value">The byte.</param>
    void WriteDma(int address, byte value);
}
