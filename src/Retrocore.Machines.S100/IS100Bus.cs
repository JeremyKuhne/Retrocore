// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.S100;

/// <summary>
///  An S-100 bus as a front panel or a DMA card sees it: memory and ports that can also be looked at without side
///  effects, and bus-master memory transfers.
/// </summary>
public interface IS100Bus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    /// <summary>
    ///  Reads memory without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The value a read would give.</returns>
    byte Peek(ushort address);

    /// <summary>
    ///  Reads a port without side effects.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns>The value an <c>IN</c> would read.</returns>
    byte PeekPort(byte port);

    /// <summary>
    ///  Reads memory by <c>SMEMR</c> without the CPU while a DMA master owns the bus (<c>pHLDA</c>).
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   An S-100 DMA master asserts <c>SMEMR</c> with <c>pHLDA</c> high and does not pulse the 8080's <c>DBIN</c>
    ///   pin. Buses whose <see cref="IBus{TAddress, TData}.Read"/> clocks CPU <c>DBIN</c> state (such as the Sol-20's
    ///   four-read <c>PHANTOM</c> startup counter) override this so DMA reads do not advance CPU-only logic; buses
    ///   without <c>DBIN</c>-coupled state fall back to <see cref="IBus{TAddress, TData}.Read"/>.
    ///  </para>
    /// </remarks>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    byte ReadDma(ushort address) => Read(address);

    /// <summary>
    ///  Writes memory by the bus's MWRITE line without the CPU, as the front panel's DEPOSIT does. A board that watches
    ///  the CPU's own write strobe does not see it.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    void Deposit(ushort address, byte value) => Write(address, value);
}
