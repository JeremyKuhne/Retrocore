// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6800;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The Digital Data Pack drive's 6801's external bus: 1K of RAM (2114s) at <c>$0400</c>-<c>$07FF</c>, where the
///  firmware buffers a block; MAME's <c>ddp.cpp</c> maps nothing else.
/// </summary>
public sealed class AdamDataPackBus : IBus<ushort, byte>, IM6801PeekBus
{
    private const ushort RamStart = 0x0400;
    private readonly byte[] _ram = new byte[0x400];
    private M6801Microcomputer<AdamDataPackBus, AdamDataPackPins>? _processor;

    /// <summary>
    ///  Gets the RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <inheritdoc/>
    public byte Read(ushort address) =>
        address is >= RamStart and < RamStart + 0x400 ? _ram[address - RamStart] : (byte)0xFF;

    /// <inheritdoc/>
    public byte Peek(ushort address) => Read(address);

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (address is < RamStart or >= RamStart + 0x400 || _ram[address - RamStart] == value) { return; }
        _processor?.ForgetLoop();
        _ram[address - RamStart] = value;
    }

    /// <summary>
    ///  Connects the controller's 6801, which can sleep.
    /// </summary>
    /// <param name="processor">The 6801.</param>
    internal void Connect(M6801Microcomputer<AdamDataPackBus, AdamDataPackPins> processor) => _processor = processor;
}
