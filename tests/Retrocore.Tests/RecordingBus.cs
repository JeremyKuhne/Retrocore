// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Tests;

/// <summary>
///  Flat RAM and a port space that record every access, memory and port, in order, for tests that check or compare
///  a CPU's bus traffic. Each port reads a value fixed by its number, so the registers that form a port number show
///  in the result.
/// </summary>
/// <typeparam name="TAddress">The address type, also used for ports.</typeparam>
/// <typeparam name="TData">The data type.</typeparam>
internal sealed class RecordingBus<TAddress, TData> : IBus<TAddress, TData>, IPortBus<TAddress, TData>
    where TAddress : unmanaged, IBinaryInteger<TAddress>
    where TData : unmanaged, IBinaryInteger<TData>
{
    /// <summary>
    ///  Constructs a bus whose memory covers every address <typeparamref name="TAddress"/> can hold.
    /// </summary>
    public RecordingBus() : this(int.CreateChecked(ulong.CreateTruncating(TAddress.AllBitsSet) + 1))
    {
    }

    /// <summary>
    ///  Constructs a bus with the given amount of memory.
    /// </summary>
    /// <param name="size">The number of addressable units.</param>
    public RecordingBus(int size) => Memory = new TData[size];

    /// <summary>
    ///  Gets the memory.
    /// </summary>
    public TData[] Memory { get; }

    /// <summary>
    ///  Gets the accesses performed by the CPU, memory and port, in order.
    /// </summary>
    public List<(TAddress Address, TData Value, BusOperation Operation)> Accesses { get; } = [];

    /// <summary>
    ///  Gets or sets a device callback invoked during each read.
    /// </summary>
    public Action<TAddress>? ReadCallback { get; set; }

    /// <summary>
    ///  Gets or sets a device callback invoked during each write.
    /// </summary>
    public Action<TAddress, TData>? WriteCallback { get; set; }

    /// <inheritdoc/>
    public TData Read(TAddress address)
    {
        TData value = Memory[int.CreateTruncating(address)];
        ReadCallback?.Invoke(address);
        Accesses.Add((address, value, BusOperation.Read));
        return value;
    }

    /// <inheritdoc/>
    public void Write(TAddress address, TData value)
    {
        Memory[int.CreateTruncating(address)] = value;
        WriteCallback?.Invoke(address, value);
        Accesses.Add((address, value, BusOperation.Write));
    }

    /// <inheritdoc/>
    public TData In(TAddress port)
    {
        ulong number = ulong.CreateTruncating(port);
        TData value = TData.CreateTruncating((number * 0x9E37) >> 7 ^ number);
        Accesses.Add((port, value, BusOperation.IoRead));
        return value;
    }

    /// <inheritdoc/>
    public void Out(TAddress port, TData value) => Accesses.Add((port, value, BusOperation.IoWrite));
}
