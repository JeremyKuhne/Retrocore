// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;

namespace Retrocore.Tests;

/// <summary>
///  Two megabytes of RAM for the 80286's tests, repeated up to the top of its 16, whose ports read all ones and which
///  can record its bus cycles.
/// </summary>
internal sealed class I80286TestBus : ISignaledBus<uint, ushort, I80286BusAccess>
{
    private const uint AddressMask = 0x1F_FFFF;

    private bool _acknowledging;

    /// <summary>
    ///  Gets the memory.
    /// </summary>
    public byte[] Memory { get; } = new byte[AddressMask + 1];

    /// <summary>
    ///  Gets the bus cycles, in order.
    /// </summary>
    public List<(uint Address, I80286BusAccess Access, ushort Value)> Cycles { get; } = [];

    /// <summary>
    ///  Gets or sets the vector the second of an interrupt's two acknowledge cycles reads. The first reads all ones.
    /// </summary>
    public byte InterruptVector { get; set; } = 0x20;

    /// <summary>
    ///  Gets or sets the wait states each cycle asks for.
    /// </summary>
    public int WaitClocks { get; set; }

    /// <summary>
    ///  Reads a word of memory.
    /// </summary>
    /// <param name="address">Its address.</param>
    /// <returns>The word.</returns>
    public ushort GetWord(uint address) =>
        (ushort)(Memory[address & AddressMask] | Memory[address + 1 & AddressMask] << 8);

    /// <summary>
    ///  Writes a word of memory.
    /// </summary>
    /// <param name="address">Its address.</param>
    /// <param name="value">The word.</param>
    public void SetWord(uint address, ushort value)
    {
        Memory[address & AddressMask] = (byte)value;
        Memory[address + 1 & AddressMask] = (byte)(value >> 8);
    }

    /// <inheritdoc/>
    public BusResponse Read(uint address, I80286BusAccess access, out ushort value)
    {
        if (access.Cycle == I80286BusCycle.InterruptAcknowledge)
        {
            value = _acknowledging ? InterruptVector : (ushort)0xFF;
            _acknowledging = !_acknowledging;
        }
        else if (access.IsPort)
        {
            value = 0xFFFF;
        }
        else
        {
            value = access.IsWord ? GetWord(address) : Memory[address & AddressMask];
        }

        Cycles.Add((address, access, value));
        return BusResponse.AcknowledgedAfter(WaitClocks);
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, I80286BusAccess access, ushort value)
    {
        if (!access.IsPort)
        {
            if (access.IsWord)
            {
                SetWord(address, value);
            }
            else
            {
                Memory[address & AddressMask] = (byte)value;
            }
        }

        Cycles.Add((address, access, value));
        return BusResponse.AcknowledgedAfter(WaitClocks);
    }
}
