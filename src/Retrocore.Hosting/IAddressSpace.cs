// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Memory the debugger can read and write by address, in units of one width: a processor's view of its machine, or
///  storage a memory reference names directly, such as the IIe's auxiliary RAM.
/// </summary>
/// <remarks>
///  <para>
///   A processor runs in one space, its <see cref="IDebugProcessor.Memory"/>: for the machine's CPU, memory as the
///   memory map shows it now; for the SoftCard Z80, its bank, the memory it sees through the card's translation.
///   Storage a memory reference names apart from them, such as a bank of RAM, is a space of its own. A unit is a byte
///   on the machines so far; a word-addressed machine, such as the Xerox Alto, has 16-bit units.
///  </para>
/// </remarks>
internal interface IAddressSpace
{
    /// <summary>
    ///  Gets the name that prefixes the space's addresses in memory references and expressions, such as <c>cpu</c>
    ///  for a machine's own CPU or <c>aux</c> for the IIe's auxiliary RAM.
    /// </summary>
    string Name { get; }

    /// <summary>
    ///  Gets what the space is, such as "Auxiliary RAM".
    /// </summary>
    string Label { get; }

    /// <summary>
    ///  Gets the width of one addressed unit, in bits: 8 for byte-addressed memory.
    /// </summary>
    int UnitBits { get; }

    /// <summary>
    ///  Gets the width of an address, in bits.
    /// </summary>
    int AddressBits { get; }

    /// <summary>
    ///  Gets the named parts of the space, such as the zero page, the text pages and the I/O space, which Retrocore
    ///  Memory's inspector names; none where the space names none.
    /// </summary>
    IReadOnlyList<DebugRegion> Regions { get; }

    /// <summary>
    ///  Reads a unit without the side effects of a read.
    /// </summary>
    /// <param name="address">The address, below 2 to the <see cref="AddressBits"/>.</param>
    /// <returns>The unit, or null where the space has none or the address is out of range.</returns>
    uint? Read(uint address);

    /// <summary>
    ///  Writes a unit for the debugger.
    /// </summary>
    /// <param name="address">The address, below 2 to the <see cref="AddressBits"/>.</param>
    /// <param name="value">The unit.</param>
    /// <returns>
    ///  Whether the write reached a unit the space can change; false for an address out of range or a value wider
    ///  than <see cref="UnitBits"/>.
    /// </returns>
    bool Write(uint address, uint value);
}
