// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  What the VIC-II reads: 16K of the 64's memory, the bank CIA 2 chooses, as the PLA maps it, and the colour RAM.
/// </summary>
public interface IVicIIMemory
{
    /// <summary>
    ///  Reads a byte the chip addresses.
    /// </summary>
    /// <param name="address">The chip's 14-bit address.</param>
    /// <returns>The byte.</returns>
    byte Fetch(int address);

    /// <summary>
    ///  Reads the colour RAM's nybble at an index, which the chip reads on its own four data lines.
    /// </summary>
    /// <param name="index">The 10-bit index.</param>
    /// <returns>The nybble, in the low four bits.</returns>
    byte FetchColour(int index);

    /// <summary>
    ///  Gets whether the chip reads an address from the character ROM.
    /// </summary>
    /// <param name="address">The chip's 14-bit address.</param>
    /// <returns><see langword="true"/> if the character ROM answers it.</returns>
    bool IsCharacterRom(int address) => false;

    /// <summary>
    ///  Gets the byte of RAM at the processor's program counter, as VICE takes the processor's side of the bus while BA
    ///  holds the processor: a c-access before the chip has the bus takes its colour from the low four bits.
    /// </summary>
    /// <returns>The byte, or <c>$FF</c> where no processor is known.</returns>
    byte ProcessorByte() => 0xFF;
}
