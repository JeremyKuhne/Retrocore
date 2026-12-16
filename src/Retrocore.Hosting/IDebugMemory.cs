// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A machine's memory as debug modules read it: without side effects, and with the area each address maps. An
///  address is as wide as the CPU's: a 16-bit CPU's memory is given addresses below $10000.
/// </summary>
internal interface IDebugMemory
{
    /// <summary>
    ///  Reads a byte without the side effects of a read.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <returns>The byte.</returns>
    byte Peek(uint address);

    /// <summary>
    ///  Gets the memory area an address reads under the current memory map.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <returns>The area, such as the IIe's main RAM or the Model I's ROM.</returns>
    Enum ReadArea(uint address);

    /// <summary>
    ///  Gets the memory area a write to an address reaches under the current memory map.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <returns>The area; the one a read uses unless the machine maps writes apart from reads.</returns>
    Enum WriteArea(uint address) => ReadArea(address);

    /// <summary>
    ///  Gets where modules keep what they found about memory that does not change while it is read, such as one
    ///  Retrocore Memory listing's, so a statement is checked against it once rather than at each of its bytes.
    /// </summary>
    /// <value>
    ///  The findings, by what they are about; null, the default, for memory that can change between reads.
    /// </value>
    Dictionary<object, bool>? Findings => null;
}
