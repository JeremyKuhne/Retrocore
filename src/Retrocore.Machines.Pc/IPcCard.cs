// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  An adapter in one of the IBM PC's slots, as the I/O channel reaches it.
/// </summary>
/// <remarks>
///  <para>
///   The board asks each card in turn whether an address or a port is its own. A memory cycle starts with
///   <see cref="SelectMemory"/>, when the channel's command goes active in T2; the card then holds the cycle for as
///   long as <see cref="IsReady"/> is false, which is the channel's I/O CH RDY line, and the read or write comes last.
///  </para>
///  <para>
///   A card can count its clocks and do their work later, as the display cards do, as long as nothing can tell: see
///   "Display cards run on demand" in <c>docs/IbmPc.md</c>.
///  </para>
/// </remarks>
public interface IPcCard
{
    /// <summary>
    ///  Gets whether the card lets the cycle in progress end: I/O CH RDY.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The board sees it in the next clock, and the processor in the one after.
    ///  </para>
    /// </remarks>
    bool IsReady { get; }

    /// <summary>
    ///  Gets the channel's interrupt lines that the card asks on, a bit to a line: bit 2 for IRQ 2, bit 4 for IRQ 4,
    ///  or bit 7 for IRQ 7.
    /// </summary>
    int InterruptRequests => 0;

    /// <summary>
    ///  Gets what the card has at a memory address.
    /// </summary>
    /// <param name="address">The address, 20 bits.</param>
    /// <returns>The area, or <see cref="PcMemoryArea.Empty"/> when the address isn't the card's.</returns>
    PcMemoryArea AreaAt(uint address);

    /// <summary>
    ///  Takes the start of a memory cycle at one of the card's addresses.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">
    ///  The byte that the processor writes, or null when it reads. A DMA cycle gives null either way, because a device's
    ///  byte comes later.
    /// </param>
    void SelectMemory(uint address, byte? value);

    /// <summary>
    ///  Reads the card's memory.
    /// </summary>
    /// <param name="address">One of the card's addresses.</param>
    /// <returns>The byte.</returns>
    byte ReadMemory(uint address);

    /// <summary>
    ///  Reads the card's memory with no side effect.
    /// </summary>
    /// <param name="address">One of the card's addresses.</param>
    /// <returns>The byte.</returns>
    byte PeekMemory(uint address);

    /// <summary>
    ///  Writes the card's memory.
    /// </summary>
    /// <param name="address">One of the card's addresses.</param>
    /// <param name="value">The byte.</param>
    void WriteMemory(uint address, byte value);

    /// <summary>
    ///  Gets whether a port is the card's.
    /// </summary>
    /// <param name="port">The port, all 16 bits, of which most of IBM's cards see ten.</param>
    /// <returns>Whether it is.</returns>
    bool HasPort(int port);

    /// <summary>
    ///  Takes the start of a cycle at one of the card's ports.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns>Whether the card holds the cycle, for as long as <see cref="IsReady"/> is false.</returns>
    bool SelectPort(int port) => false;

    /// <summary>
    ///  Reads one of the card's ports.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns>The byte.</returns>
    byte ReadPort(int port);

    /// <summary>
    ///  Writes one of the card's ports.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="value">The byte.</param>
    void WritePort(int port, byte value);

    /// <summary>
    ///  Runs one clock of the processor.
    /// </summary>
    void Clock();

    /// <summary>
    ///  Takes the channel's RESET DRV line.
    /// </summary>
    void Reset();
}
