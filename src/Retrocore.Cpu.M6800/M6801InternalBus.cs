// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  The bus an MC6801's processor sees: the on-chip registers, RAM and ROM by mode, and the external bus.
/// </summary>
/// <typeparam name="TBus">The external bus.</typeparam>
/// <typeparam name="TPins">What the ports' pins connect to.</typeparam>
public readonly struct M6801InternalBus<TBus, TPins> : IBus<ushort, byte>, IFetchCheckBus
    where TBus : IBus<ushort, byte>
    where TPins : IM6801Pins
{
    private readonly M6801Microcomputer<TBus, TPins> _owner;

    /// <summary>
    ///  Creates the bus of a microcomputer.
    /// </summary>
    /// <param name="owner">The microcomputer.</param>
    internal M6801InternalBus(M6801Microcomputer<TBus, TPins> owner) => _owner = owner;

    /// <inheritdoc/>
    public byte Read(ushort address) => _owner.Read(address);

    /// <inheritdoc/>
    public void Write(ushort address, byte value) => _owner.Write(address, value);

    /// <inheritdoc/>
    bool IFetchCheckBus.CanFetch(ushort address) => _owner.CanFetch(address);
}
