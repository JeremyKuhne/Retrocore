// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.S100;

/// <summary>
///  An S-100 bus as a front panel sees it: memory and ports that can also be looked at without side effects.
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
    ///  Writes memory by the bus's MWRITE line without the CPU, as the front panel's DEPOSIT does. A board that watches
    ///  the CPU's own write strobe does not see it.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    void Deposit(ushort address, byte value) => Write(address, value);
}
