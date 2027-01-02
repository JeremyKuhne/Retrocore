// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68030;

namespace Retrocore.Tests;

/// <summary>
///  A megabyte of flat RAM on the 68030's bus, which mirrors through the address space and records every cycle.
/// </summary>
internal sealed class M68030TestBus : IM68030Bus
{
    private const uint Mask = 0xFFFFF;

    /// <summary>
    ///  Gets the memory.
    /// </summary>
    public byte[] Memory { get; } = new byte[Mask + 1];

    /// <summary>
    ///  Gets the cycles performed, in order.
    /// </summary>
    public List<M68030TestCycle> Cycles { get; } = [];

    /// <summary>
    ///  Gets or sets the clocks of every cycle beyond two.
    /// </summary>
    public int WaitClocks { get; set; }

    /// <summary>
    ///  Gets or sets the width of the memory's port.
    /// </summary>
    public M68030PortSize Port { get; set; }

    /// <summary>
    ///  Gets or sets whether the memory answers a burst.
    /// </summary>
    public bool Bursts { get; set; }

    /// <summary>
    ///  Gets or sets what answers a cycle in place of the memory, or null to let the memory answer.
    /// </summary>
    public Func<M68030TestCycle, M68030BusResponse?>? Respond { get; set; }

    /// <summary>
    ///  Gets the operand cycles, without those for instructions.
    /// </summary>
    public IEnumerable<M68030TestCycle> DataCycles =>
        Cycles.Where(cycle => ((int)cycle.Access.FunctionCode & 3) != 2);

    /// <inheritdoc/>
    public M68030BusResponse Read(uint address, M68030BusAccess access, out uint value)
    {
        value = 0;
        int width = 4 >> (int)Port;
        uint start = address & Mask & ~(uint)(width - 1);
        for (int i = 0; i < width; i++) { value |= (uint)Memory[start + i] << (24 - (i * 8)); }

        return Answer(new(address, access, value, IsWrite: false));
    }

    /// <inheritdoc/>
    public M68030BusResponse Write(uint address, M68030BusAccess access, uint value)
    {
        M68030BusResponse response = Answer(new(address, access, value, IsWrite: true));
        if (response.Ending == BusEnding.BusError) { return response; }

        int width = 4 >> (int)Port;
        int lane = (int)address & (width - 1);
        for (int i = 0; i < access.Size && lane < width; i++, lane++)
        {
            Memory[(address + i) & Mask] = (byte)(value >> (24 - (lane * 8)));
        }

        return response;
    }

    private M68030BusResponse Answer(M68030TestCycle cycle)
    {
        Cycles.Add(cycle);
        return Respond?.Invoke(cycle)
            ?? new M68030BusResponse(WaitClocks, Port) { IsBurst = Bursts && cycle.Access.IsBurstRequest };
    }
}
