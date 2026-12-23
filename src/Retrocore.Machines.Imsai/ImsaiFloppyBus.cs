// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  The IFM board's bus: 2 KB of firmware at $0000, 512 bytes of RAM at $0800, the command port at $1400 and its status
///  at $1800, the FIB's registers at $4000, and the window onto the computer's memory at $8000.
/// </summary>
/// <remarks>
///  <para>
///   The board decodes address bits 10-12 below $2000, so the command port and its status answer in all of their 1 KB,
///   and the FIB decodes bits 0-2 of $4000-$7FFF. Nothing drives the bus elsewhere; it reads $FF.
///  </para>
/// </remarks>
public sealed class ImsaiFloppyBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    private const ushort RamStart = 0x0800;
    private const ushort RamEnd = 0x0A00;

    private readonly ImsaiFloppyController _controller;
    private readonly byte[] _firmware;
    private readonly byte[] _ram = new byte[RamEnd - RamStart];

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="controller">The controller.</param>
    /// <param name="firmware">The firmware.</param>
    internal ImsaiFloppyBus(ImsaiFloppyController controller, ReadOnlySpan<byte> firmware)
    {
        _controller = controller;
        _firmware = firmware.ToArray();
    }

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        if (address >= 0x8000) { return _controller.ReadComputer(address); }
        if (address >= 0x4000) { return _controller.Interface.Read(address); }
        return (address & 0xFC00) == 0x1400 ? _controller.Take() : Peek(address);
    }

    /// <summary>
    ///  Reads a byte without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address)
    {
        if (address < _firmware.Length) { return _firmware[address]; }
        if (address is >= RamStart and < RamEnd) { return _ram[address - RamStart]; }
        if (address >= 0x8000) { return _controller.PeekComputer(address); }
        if (address >= 0x4000) { return _controller.Interface.Peek(address); }
        return (address & 0xFC00) switch
        {
            0x1400 => _controller.Command,
            0x1800 => (byte)(_controller.CommandPending ? 0xFF : 0xFE),
            _ => 0xFF
        };
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (address is >= RamStart and < RamEnd)
        {
            _ram[address - RamStart] = value;
        }
        else if (address >= 0x8000)
        {
            _controller.WriteComputer(address, value);
        }
        else if (address >= 0x4000)
        {
            _controller.Interface.Write(address, value);
        }
    }

    /// <inheritdoc/>
    public byte In(ushort port) => 0xFF;

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
    }
}
