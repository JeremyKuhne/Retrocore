// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu;

/// <summary>
///  A 6502 bus that needs to know which reads are opcode fetches, the cycles the 6502 marks with SYNC.
/// </summary>
/// <typeparam name="TAddress">The address type.</typeparam>
/// <typeparam name="TData">The data type.</typeparam>
/// <remarks>
///  <para>
///   Most buses do not care, and a processor reads every byte through
///   <see cref="IBus{TAddress, TData}.Read"/>. A bus whose decoding follows the fetch, such as the Apple III's
///   extended addressing, which ends at each SYNC, implements this interface and the 6502 calls
///   <see cref="ReadOpcode"/> for each fetch instead.
///  </para>
///  <para>
///   Only the 6502 calls it, and only on a class bus: the 6502 rejects a struct bus that implements it, and the Z80,
///   8080 and 6809 reject any bus that does, rather than silently reading its fetches through
///   <see cref="IBus{TAddress, TData}.Read"/>. They mark each fetch, M1 on the Z80 and 8080, with
///   <see cref="ProcessorCycle.IsOpcodeFetch"/> in their <c>LastCycle</c>, which a machine can read after the cycle.
///  </para>
/// </remarks>
public interface IOpcodeFetchBus<TAddress, TData> : IBus<TAddress, TData>
    where TAddress : unmanaged, IBinaryInteger<TAddress>
    where TData : unmanaged, IBinaryInteger<TData>
{
    /// <summary>
    ///  Performs an opcode fetch, including the fetch that an interrupt discards, which still raises SYNC.
    /// </summary>
    /// <param name="address">The bus address.</param>
    /// <returns>The value driven onto the data bus.</returns>
    TData ReadOpcode(TAddress address);
}
