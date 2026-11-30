// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu;

/// <summary>
///  Supplies memory and device side effects for CPU bus accesses, including dummy accesses.
/// </summary>
/// <remarks>
///  <para>
///   A 6502 held by RDY calls <see cref="Read"/> (or, for a fetch, <see cref="IOpcodeFetchBus.ReadOpcode"/>) with
///   the same address on every held cycle and on the cycle that completes the read, as the chip repeats a held read
///   on its bus. Each call is a real access: a device's read side effects run each time, as the chip's do for
///   consecutive reads, and only the last value is used. A bus that wants a held read to have no side effects, as
///   the C64's does while its VIC-II holds the 6510, knows when it holds the CPU and reads without them then.
///  </para>
/// </remarks>
public interface IProcessorBus
{
    /// <summary>
    ///  Performs one bus read.
    /// </summary>
    /// <param name="address">The 16-bit bus address.</param>
    /// <returns>The value driven onto the data bus.</returns>
    byte Read(ushort address);

    /// <summary>
    ///  Performs one bus write.
    /// </summary>
    /// <param name="address">The 16-bit bus address.</param>
    /// <param name="value">The value driven onto the data bus.</param>
    void Write(ushort address, byte value);
}
