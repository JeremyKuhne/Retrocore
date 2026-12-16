// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu;

/// <summary>
///  A separate port address space, as the Z80's and 8080's <c>IN</c> and <c>OUT</c> reach; CPUs with
///  memory-mapped I/O only, such as the 6502, have none.
/// </summary>
/// <typeparam name="TPort">The port address type: <see cref="ushort"/> for the Z80 and 8080.</typeparam>
/// <typeparam name="TData">The data type.</typeparam>
public interface IPortBus<TPort, TData>
    where TPort : unmanaged, IBinaryInteger<TPort>
    where TData : unmanaged, IBinaryInteger<TData>
{
    /// <summary>
    ///  Reads a port.
    /// </summary>
    /// <param name="port">The full port address the CPU drives, such as <c>BC</c> for <c>IN A,[C]</c>.</param>
    /// <returns>The value.</returns>
    TData In(TPort port);

    /// <summary>
    ///  Writes a port.
    /// </summary>
    /// <param name="port">The full port address the CPU drives.</param>
    /// <param name="value">The value.</param>
    void Out(TPort port, TData value);
}
