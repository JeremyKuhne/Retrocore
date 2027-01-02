// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The 68030's external bus, as a machine sees it: 32-bit physical addresses, 32 bits of data, and devices that say
///  how many of them they use.
/// </summary>
/// <remarks>
///  <para>
///   The data bus's value is as its pins have it. The byte at an address divisible by four is in bits 31-24 for a
///   32-bit device, and the next ones follow. A 16-bit device has its even bytes in bits 31-24 and its odd ones in
///   bits 23-16, and an 8-bit device every byte in bits 31-24. A device whose data may be cached answers a read with
///   its whole port, whatever size the processor asks for (MC68030UM 6.1.3.1).
///  </para>
///  <para>
///   On a write the processor repeats the bytes on the bus so that a device of each size finds them where its port is
///   (table 7-5). An implementation that is a struct lets the processor's code for it be compiled into one piece.
///  </para>
/// </remarks>
public interface IM68030Bus
{
    /// <summary>
    ///  Performs one read cycle.
    /// </summary>
    /// <param name="address">The address of the first byte that the processor wants.</param>
    /// <param name="access">The cycle's sideband.</param>
    /// <param name="value">Receives the data bus; not used when the cycle ends in a bus error.</param>
    /// <returns>How the device ended the cycle.</returns>
    M68030BusResponse Read(uint address, M68030BusAccess access, out uint value);

    /// <summary>
    ///  Performs one write cycle.
    /// </summary>
    /// <param name="address">The address of the first byte.</param>
    /// <param name="access">The cycle's sideband.</param>
    /// <param name="value">The data bus.</param>
    /// <returns>How the device ended the cycle.</returns>
    M68030BusResponse Write(uint address, M68030BusAccess access, uint value);
}
