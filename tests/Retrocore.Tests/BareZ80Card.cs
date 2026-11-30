// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  A Z80 card on 64K of its own, with no host, which a test gives the bus and takes it back from.
/// </summary>
internal sealed class BareZ80Card() : Z80Card(slot: 4, refreshesHost: false)
{
    /// <summary>
    ///  Gets the Z80's memory.
    /// </summary>
    internal byte[] Memory { get; } = new byte[0x10000];

    /// <summary>
    ///  Gives the Z80 the bus, as a switch does, without a reset.
    /// </summary>
    internal void Give() => Start(reset: false);

    /// <summary>
    ///  Takes the bus back, as a supervision timer does, wherever the Z80 is.
    /// </summary>
    internal void Take() => Stop();

    /// <inheritdoc/>
    public override ushort Translate(ushort address) => address;

    /// <inheritdoc/>
    public override byte Peek(ushort address) => Memory[address];

    /// <inheritdoc/>
    protected internal override byte HostRead(ushort address) => Memory[address];

    /// <inheritdoc/>
    protected internal override void HostWrite(ushort address, byte value) => Memory[address] = value;
}
