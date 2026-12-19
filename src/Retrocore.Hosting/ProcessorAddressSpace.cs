// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A processor's view of its machine's memory as an address space: what it reads at each address under the memory
///  map now.
/// </summary>
/// <param name="Processor">The processor, which peeks and pokes its memory.</param>
/// <param name="Name">The space's name, such as <c>cpu</c>.</param>
/// <param name="Label">What the space is.</param>
internal sealed record ProcessorAddressSpace(DebugProcessorBase Processor, string Name, string Label) : IAddressSpace
{
    /// <inheritdoc/>
    public int UnitBits => 8;

    /// <inheritdoc/>
    public int AddressBits => Processor.InstructionSet.AddressBits;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The processor's <see cref="DebugProcessorBase.Regions"/>, asked each time, as some follow the machine's
    ///   configuration, such as the Apple II's Mockingboard.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<DebugRegion> Regions => Processor.Regions;

    /// <inheritdoc/>
    public uint? Read(uint address) =>
        address <= Processor.InstructionSet.AddressMask ? Processor.Peek(address) : null;

    /// <inheritdoc/>
    public bool Write(uint address, uint value)
    {
        DebugProcessorBase cpu = Processor;
        if (address > cpu.InstructionSet.AddressMask || value > byte.MaxValue || !cpu.CanPoke(address))
        {
            return false;
        }

        cpu.Poke(address, (byte)value);
        return true;
    }
}
