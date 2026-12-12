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
///   as the two LS259s decode them, where MAME's <c>lisafdc.cpp</c> maps only those it emulates. A read there returns
///   the disk state machine's data latch; which of those addresses read it on the board (MAME's notes say the even
///   ones with bits 4-5 clear) is to settle with the state machine. Nothing else answers; a read elsewhere returns 0,
///   as in MAME.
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
            return _controller.DataLatch;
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
            _controller.SetLatch((a >> 1) & 0xF, (a & 1) != 0);
        }
    }
}
