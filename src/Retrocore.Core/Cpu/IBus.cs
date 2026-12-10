// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu;

/// <summary>
///  Supplies memory and device side effects for CPU bus accesses, including dummy accesses, on a bus that carries
///  only an address and data.
/// </summary>
/// <typeparam name="TAddress">
///  The address type, wide enough for the CPU's address bus, such as <see cref="ushort"/> for a 16-bit bus.
/// </typeparam>
/// <typeparam name="TData">The data type, as wide as the CPU's data bus, such as <see cref="byte"/>.</typeparam>
/// <remarks>
///  <para>
///   Each core constrains its bus to the closed type it uses: the 6502, 6800, 6809, Z80 and 8080 all take an
///   <c>IBus&lt;ushort, byte&gt;</c>.
///  </para>
///  <para>
///   A 6502 held by RDY calls <see cref="Read"/> (or, for a fetch,
///   <see cref="IOpcodeFetchBus{TAddress, TData}.ReadOpcode"/>) with the same address on every held cycle and on
///   the cycle that completes the read, as the chip repeats a held read on its bus. Each call is a real access: a
///   device's read side effects run each time, as the chip's do for consecutive reads, and only the last value is
///   used. A bus that wants a held read to have no side effects, as the C64's does while its VIC-II holds the 6510,
///   knows when it holds the CPU and reads without them then.
///  </para>
/// </remarks>
public interface IBus<TAddress, TData>
    where TAddress : unmanaged, IBinaryInteger<TAddress>
    where TData : unmanaged, IBinaryInteger<TData>
{
    /// <summary>
    ///  Performs one bus read.
    /// </summary>
    /// <param name="address">The bus address.</param>
    /// <returns>The value driven onto the data bus.</returns>
    TData Read(TAddress address);

    /// <summary>
    ///  Performs one bus write.
    /// </summary>
    /// <param name="address">The bus address.</param>
    /// <param name="value">The value driven onto the data bus.</param>
    void Write(TAddress address, TData value);
}
