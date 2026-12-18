// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A processor's view of its machine's memory as an address space: what it reads at each address under the memory
///  map now.
/// </summary>
/// <param name="View">The processor's view, which peeks and pokes its memory.</param>
/// <param name="Name">The space's name, such as <c>cpu</c>.</param>
/// <param name="Label">What the space is.</param>
internal sealed record ProcessorAddressSpace(IDebugTarget View, string Name, string Label) : IAddressSpace
{
    /// <inheritdoc/>
    public int UnitBits => 8;

    /// <inheritdoc/>
    public int AddressBits => View.Processor.InstructionSet.AddressBits;

    /// <inheritdoc/>
    public uint? Read(uint address) =>
        address <= View.Processor.InstructionSet.AddressMask ? View.Processor.Peek(address) : null;

    /// <inheritdoc/>
    public bool Write(uint address, uint value)
    {
        IDebugProcessor cpu = View.Processor;
        if (address > cpu.InstructionSet.AddressMask || value > byte.MaxValue || !cpu.CanPoke(address))
        {
            return false;
        }

        cpu.Poke(address, (byte)value);
        return true;
    }
}
