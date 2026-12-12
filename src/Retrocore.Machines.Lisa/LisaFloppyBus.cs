// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The floppy disk controller's 6504 bus: 13 address lines, the shared RAM at <c>$0000</c>-<c>$03FF</c>, the
///  control latches at <c>$0400</c>-<c>$041F</c> and the program ROM at <c>$1000</c>-<c>$1FFF</c>.
/// </summary>
/// <remarks>
///  <para>
///   An access to <c>$0400</c>-<c>$041F</c>, read or write, sets latch (address bits 1-4) to address bit 0: all 16,
///   as the two LS259s decode them, where MAME's <c>lisafdc.cpp</c> maps only those it emulates. A read of an even
///   address with bit 4 clear (<c>$0400</c>-<c>$040E</c>, MAME's notes) returns the disk state machine's shift
///   register, which is how the program reads disk bytes and the sense line; a write leaves its byte on the bus for
///   the state machine to load. Nothing else answers; a read elsewhere returns 0, as in MAME.
///  </para>
/// </remarks>
public sealed class LisaFloppyBus : IBus<ushort, byte>
{
    private const int AddressMask = 0x1FFF;
    private const int LatchesStart = 0x0400;
    private const int LatchesEnd = 0x0420;
    private const int RomStart = 0x1000;

    private readonly LisaFloppyController _controller;

    /// <summary>
    ///  Wires the bus to its controller.
    /// </summary>
    /// <param name="controller">The controller.</param>
    internal LisaFloppyBus(LisaFloppyController controller) => _controller = controller;

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        int a = address & AddressMask;
        if (a < LisaFloppyController.RamSize)
        {
            return _controller.Ram[a];
        }

        if (a >= RomStart)
        {
            return _controller.Rom[a - RomStart];
        }

        if (a is >= LatchesStart and < LatchesEnd)
        {
            _controller.SetLatch((a >> 1) & 0xF, (a & 1) != 0);
            return (a & 0x11) == 0 ? _controller.DataLatch : (byte)0;
        }

        return 0;
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        int a = address & AddressMask;
        if (a < LisaFloppyController.RamSize)
        {
            _controller.Ram[a] = value;
        }
        else if (a is >= LatchesStart and < LatchesEnd)
        {
            _controller.BusValue = value;
            _controller.SetLatch((a >> 1) & 0xF, (a & 1) != 0);
        }
    }
}
