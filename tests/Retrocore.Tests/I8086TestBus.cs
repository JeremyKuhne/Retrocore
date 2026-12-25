// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;

namespace Retrocore.Tests;

/// <summary>
///  A megabyte of RAM for the 8086's tests, whose ports read all ones and which can record its bus cycles.
/// </summary>
internal sealed class I8086TestBus : ISignaledBus<uint, ushort, I8086BusAccess>
{
    private const uint AddressMask = 0xF_FFFF;

    private bool _acknowledging;

    /// <summary>
    ///  Gets the memory.
    /// </summary>
    public byte[] Memory { get; } = new byte[AddressMask + 1];

    /// <summary>
    ///  Gets the bus cycles, in order.
    /// </summary>
    public List<(uint Address, I8086BusAccess Access, ushort Value)> Cycles { get; } = [];

    /// <summary>
    ///  Gets or sets the type the second of an interrupt's two acknowledge cycles reads. The first reads all ones.
    /// </summary>
    public byte InterruptType { get; set; } = 0x20;

    /// <summary>
    ///  Gets or sets the wait states each cycle asks for.
    /// </summary>
    public int WaitClocks { get; set; }

    /// <summary>
    ///  Forgets the cycles recorded and any acknowledge half done.
    /// </summary>
    public void ClearCycles()
    {
        Cycles.Clear();
        _acknowledging = false;
    }

    /// <inheritdoc/>
    public BusResponse Read(uint address, I8086BusAccess access, out ushort value)
    {
        if (access.Cycle == I8086BusCycle.InterruptAcknowledge)
        {
            value = _acknowledging ? InterruptType : (ushort)0xFF;
            _acknowledging = !_acknowledging;
        }
        else if (access.IsPort)
        {
            value = 0xFFFF;
        }
        else
        {
            value = Memory[address];
            if (access.IsWord) { value |= (ushort)(Memory[(address + 1) & AddressMask] << 8); }
        }

        Cycles.Add((address, access, value));
        return BusResponse.AcknowledgedAfter(WaitClocks);
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, I8086BusAccess access, ushort value)
    {
        if (!access.IsPort)
        {
            Memory[address] = (byte)value;
            if (access.IsWord) { Memory[(address + 1) & AddressMask] = (byte)(value >> 8); }
        }

        Cycles.Add((address, access, value));
        return BusResponse.AcknowledgedAfter(WaitClocks);
    }
}
