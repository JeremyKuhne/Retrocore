// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu;

/// <summary>
///  Supplies memory and device side effects for a CPU whose bus cycle carries more than an address and data, and
///  can end in more than one way.
/// </summary>
/// <typeparam name="TAddress">The address type, wide enough for the CPU's address bus.</typeparam>
/// <typeparam name="TData">The data type, as wide as the CPU's data bus.</typeparam>
/// <typeparam name="TAccess">
///  The CPU's own sideband for the cycle, such as the 68000's function code and data strobes.
/// </typeparam>
/// <remarks>
///  <para>
///   The 68000 takes an <c>ISignaledBus&lt;uint, ushort, M68000BusAccess&gt;</c>; a 68010 or 68008 would bring its
///   own sideband type, since its function codes or strobes differ. Chips whose cycle is only an address and data use
///   <see cref="IBus{TAddress, TData}"/>, which keeps their hot path free of parameters they don't use.
///  </para>
///  <para>
///   Each call is one whole bus cycle. The <see cref="BusResponse"/> says how the bus ended it (acknowledged, a
///   6800-family peripheral, or a bus error) and how many clocks it held the cycle first, so a machine charges a
///   late acknowledge, shared video memory or a stretched clock at the access, from what it knows then.
///  </para>
///  <para>
///   Who owns the bus stays with the CPU's signals, not the bus: another bus master taking it between cycles (the
///   68000's BR, BG and BGACK, the C128 handing it between its 8502 and Z80) is arbitration, which the machine
///   signals and the core samples, as it does a 6502's RDY, which holds a read cycle the chip repeats.
///  </para>
/// </remarks>
public interface ISignaledBus<TAddress, TData, TAccess>
    where TAddress : unmanaged, IBinaryInteger<TAddress>
    where TData : unmanaged, IBinaryInteger<TData>
    where TAccess : unmanaged
{
    /// <summary>
    ///  Performs one bus read cycle.
    /// </summary>
    /// <param name="address">The bus address.</param>
    /// <param name="access">The cycle's sideband.</param>
    /// <param name="value">
    ///  Receives the value driven onto the data bus; not used when the cycle ends in <see cref="BusEnding.BusError"/>.
    /// </param>
    /// <returns>How the bus ended the cycle.</returns>
    BusResponse Read(TAddress address, TAccess access, out TData value);

    /// <summary>
    ///  Performs one bus write cycle.
    /// </summary>
    /// <param name="address">The bus address.</param>
    /// <param name="access">The cycle's sideband.</param>
    /// <param name="value">The value driven onto the data bus.</param>
    /// <returns>How the bus ended the cycle.</returns>
    BusResponse Write(TAddress address, TAccess access, TData value);
}
