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
///   A card may answer memory addresses (holding READY low when a read must wait and seeing the address bus on every
///   cycle), decode I/O ports, reset on <c>POC*</c> / <c>RESET*</c>, and assert <c>HOLD*</c> (<c>pHOLD*</c>) to take
///   the bus for DMA transfers. Members for ports, reset and DMA have defaults for cards, such as the North Star disk
///   controller, that do not use those lines.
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

    /// <summary>
    ///  Gets whether the card decodes an I/O port, as fixed by its address jumpers.
    /// </summary>
    /// <param name="port">The 8-bit I/O port.</param>
    /// <returns>Whether the card answers <paramref name="port"/>.</returns>
    bool AnswersPort(byte port) => false;

    /// <summary>
    ///  Answers the CPU's <c>IN</c> on a port the card decodes, with any side effects of the read.
    /// </summary>
    /// <param name="port">The 8-bit I/O port.</param>
    /// <returns>The byte put on <c>DI</c>.</returns>
    byte ReadPort(byte port) => 0xFF;

    /// <summary>
    ///  Gets what <see cref="ReadPort"/> would return without side effects, for debugger inspection.
    /// </summary>
    /// <param name="port">The 8-bit I/O port.</param>
    /// <returns>The byte a port read would give.</returns>
    byte PeekPort(byte port) => 0xFF;

    /// <summary>
    ///  Handles the CPU's <c>OUT</c> to a port the card decodes.
    /// </summary>
    /// <param name="port">The 8-bit I/O port.</param>
    /// <param name="value">The byte on <c>DO</c>.</param>
    void WritePort(byte port, byte value)
    {
    }

    /// <summary>
    ///  Resets the card on power-on clear (<c>POC*</c>) or system reset (<c>RESET*</c>).
    /// </summary>
    void Reset()
    {
    }

    /// <summary>
    ///  Gets whether the card currently asserts S-100 <c>HOLD*</c> (<c>pHOLD*</c>) to request the bus for DMA.
    /// </summary>
    bool RequestsHold => false;

    /// <summary>
    ///  Advances the card's DMA logic by one CPU clock state while <see cref="RequestsHold"/> is active or a transfer
    ///  is completing.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   When <paramref name="busReleased"/> (<c>HLDA</c> / <c>pHLDA</c>) is <see langword="true"/>, the card owns the
    ///   bus and may read memory with <see cref="IS100Bus.ReadDma"/> and write memory with
    ///   <see cref="IS100Bus.Deposit"/>.
    ///  </para>
    /// </remarks>
    /// <param name="busReleased">Whether the processor has acknowledged <c>HOLD</c> and released the bus.</param>
    /// <param name="bus">The S-100 bus.</param>
    void StepDma(bool busReleased, IS100Bus bus)
    {
    }
}
