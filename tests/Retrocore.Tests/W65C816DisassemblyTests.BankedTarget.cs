// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using System.Reflection;

namespace Retrocore.Tests;

public sealed partial class W65C816DisassemblyTests
{
    /// <summary>
    ///  Exposes only the mapped memory and frame that the disassembly request needs from a target.
    /// </summary>
    private class BankedTarget : DispatchProxy
    {
        private readonly DebugRegisters _registers = new(W65C816Isa.Set.Description);

        /// <summary>
        ///  Creates the test target's proxy.
        /// </summary>
        public BankedTarget() { }

        /// <summary>
        ///  Gets the supplied memory locations.
        /// </summary>
        internal Dictionary<uint, byte> Bytes { get; } = [];

        /// <summary>
        ///  Gets or sets the fill byte when the test makes the whole mapped CPU space readable.
        /// </summary>
        internal byte? Fill { get; set; }

        /// <summary>
        ///  Gets the observed debugger reads, in order.
        /// </summary>
        internal List<uint> Reads { get; } = [];

        /// <summary>
        ///  Gets the bus addresses queried for their mapping, in order.
        /// </summary>
        internal List<uint> MappingReads { get; } = [];

        /// <summary>
        ///  Gets or sets the live register values.
        /// </summary>
        internal W65C816Registers State { get; set; }

        /// <summary>
        ///  Gets or sets whether the CPU has retired the current instruction.
        /// </summary>
        internal bool AtBoundary { get; set; } = true;

        /// <inheritdoc/>
        protected override object? Invoke(MethodInfo? targetMethod, object?[]? args) =>
            targetMethod?.Name switch
            {
                "get_Processor" => this,
                "get_InstructionSet" => W65C816Isa.Set,
                "get_Registers" => _registers,
                "get_Frame" => W65C816Frames.Of(State),
                "get_ProgramCounter" => ((uint)State.ProgramBank << 16) | State.ProgramCounter,
                "get_IsInstructionBoundary" => AtBoundary,
                "get_Findings" => null,
                "get_Memory" => Create<IAddressSpace, BankedTarget>(),
                "get_Regions" => Array.Empty<DebugRegion>(),
                "get_Banks" => Array.Empty<DebugMemoryBank>(),
                "get_AddressSpaces" => Array.Empty<IAddressSpace>(),
                "get_Runtimes" => Array.Empty<ILanguageRuntime>(),
                "get_Devices" => Create<IDeviceService, BankedTarget>(),
                "get_Installed" => Array.Empty<IDevice>(),
                nameof(IDeviceService.Hardware) => Array.Empty<HardwareRow>(),
                nameof(IDeviceService.Cards) => null,
                nameof(IDebugMemory.ReadArea) when args is [uint address] => ReadArea(address),
                nameof(IDebugProcessor.KindAt) when args is [uint address] => (address & 0xFFFF) == 0xFFFF ? "rom" : "ram",
                nameof(IDebugMemory.Peek) when args is [uint address] => Peek(address),
                _ => throw new NotSupportedException($"The test target does not implement {targetMethod?.Name}.")
            };

        private BankedArea ReadArea(uint address)
        {
            MappingReads.Add(address);
            return (address & 0xFFFF) == 0xFFFF ? BankedArea.Rom : BankedArea.Ram;
        }

        private byte Peek(uint address)
        {
            Reads.Add(address);
            return Bytes.TryGetValue(address, out byte value)
                ? value
                : Fill ?? throw new AssertFailedException($"Unexpected disassembly read at ${address:X6}.");
        }
    }
}
