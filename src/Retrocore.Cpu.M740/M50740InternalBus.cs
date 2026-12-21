// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M740;

/// <summary>
///  The bus an M50740's processor sees: its RAM, ROM, ports, timers and interrupts.
/// </summary>
/// <typeparam name="TPins">What the ports connect to.</typeparam>
public readonly struct M50740InternalBus<TPins> : IM740Bus where TPins : IM50740Pins
{
    private readonly M50740<TPins> _owner;

    /// <summary>
    ///  Creates the bus of a microcontroller.
    /// </summary>
    /// <param name="owner">The microcontroller.</param>
    internal M50740InternalBus(M50740<TPins> owner) => _owner = owner;

    /// <inheritdoc/>
    public bool InterruptPending => _owner.InterruptPending;

    /// <inheritdoc/>
    public byte Read(ushort address) => _owner.Read(address);

    /// <inheritdoc/>
    public void Write(ushort address, byte value) => _owner.Write(address, value);

    /// <inheritdoc/>
    public ushort AcknowledgeInterrupt() => _owner.AcknowledgeInterrupt();
}
