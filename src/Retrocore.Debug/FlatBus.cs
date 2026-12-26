// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Debug;

/// <summary>
///  RAM, and ports with nothing at them, which <see cref="InstructionCycles"/> runs an instruction over.
/// </summary>
/// <typeparam name="TAddress">The address type.</typeparam>
/// <typeparam name="TData">The data type.</typeparam>
/// <param name="memory">The memory, one element for each address the CPU can reach.</param>
internal readonly struct FlatBus<TAddress, TData>(TData[] memory) : IBus<TAddress, TData>, IPortBus<TAddress, TData>
    where TAddress : unmanaged, IBinaryInteger<TAddress>
    where TData : unmanaged, IBinaryInteger<TData>
{
    /// <summary>
    ///  Gets the memory.
    /// </summary>
    public TData[] Memory { get; } = memory;

    /// <inheritdoc/>
    public TData Read(TAddress address) => Memory[int.CreateTruncating(address)];

    /// <inheritdoc/>
    public void Write(TAddress address, TData value) => Memory[int.CreateTruncating(address)] = value;

    /// <inheritdoc/>
    public TData In(TAddress port) => TData.Zero;

    /// <inheritdoc/>
    public void Out(TAddress port, TData value) { }
}
