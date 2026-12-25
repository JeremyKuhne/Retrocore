// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.S100;

/// <summary>
///  A card in an S-100 bus slot, as the machine that has the bus sees it.
/// </summary>
/// <remarks>
///  <para>
///   It has what the North Star disk controller needs of the bus: the addresses the card answers, its READY line, and
///   the address bus on every cycle. A card that answers ports, interrupts, asks for the bus or takes writes adds those
///   lines here when there is one.
///  </para>
/// </remarks>
public interface IS100Card
{
    /// <summary>
    ///  Gets the devices on the card, such as its drives.
    /// </summary>
    IReadOnlyList<IDevice> Devices { get; }

    /// <summary>
    ///  Gets whether the card holds READY low, so that the CPU's memory read waits, by the cycle last given to
    ///  <see cref="Tick"/>.
    /// </summary>
    /// <remarks>A card lets go in time, whatever the CPU does.</remarks>
    bool Holds { get; }

    /// <summary>
    ///  Gets how the card answers an address. The answer is the same for all of a 256-byte page, and never changes.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>ROM or I/O, or <see cref="MemoryKind.None"/> where the card does not answer.</returns>
    MemoryKind Answers(ushort address);

    /// <summary>
    ///  Answers the CPU's read, with what the read does to the card.
    /// </summary>
    /// <param name="address">An address the card answers.</param>
    /// <returns>The byte.</returns>
    byte Read(ushort address);

    /// <summary>
    ///  Gets what a read would give, without what it does.
    /// </summary>
    /// <param name="address">An address the card answers.</param>
    /// <returns>The byte.</returns>
    byte Peek(ushort address);

    /// <summary>
    ///  Advances the card one CPU cycle.
    /// </summary>
    /// <param name="address">The address on the bus.</param>
    /// <param name="reading">
    ///  Whether a memory read has its address out and its data still to come, so that the CPU samples READY next.
    /// </param>
    void Tick(ushort address, bool reading);
}
