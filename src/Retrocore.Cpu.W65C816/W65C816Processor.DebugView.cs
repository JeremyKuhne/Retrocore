// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus> : ICpuDebugView
{
    /// <inheritdoc/>
    InstructionSet ICpuDebugView.InstructionSet => W65C816Isa.Set;

    /// <inheritdoc/>
    ulong ICpuDebugView.CycleCount => CycleCount;

    /// <inheritdoc/>
    bool ICpuDebugView.IsInstructionBoundary => IsInstructionBoundary;

    /// <inheritdoc/>
    ProcessorExecutionStatus ICpuDebugView.Status => Status;

    /// <inheritdoc/>
    uint ICpuDebugView.ProgramCounter => ProgramAddress;

    /// <inheritdoc/>
    uint ICpuDebugView.StackAddress => _state.S;

    /// <inheritdoc/>
    bool ICpuDebugView.TryGetRegister(string name, out uint value)
    {
        W65C816Registers registers = Registers;
        uint? result = name.ToUpperInvariant() switch
        {
            "A" or "C" => registers.Accumulator,
            "AL" => (byte)registers.Accumulator,
            "B" => (byte)(registers.Accumulator >> 8),
            "X" => registers.X,
            "Y" => registers.Y,
            "S" => registers.StackPointer,
            "D" => registers.DirectPage,
            "DBR" => registers.DataBank,
            "PBR" => registers.ProgramBank,
            "P" => registers.Status,
            "PC" => registers.ProgramCounter,
            "E" => registers.Emulation ? 1u : 0u,
            _ => null
        };

        value = result.GetValueOrDefault();
        return result.HasValue;
    }

    /// <inheritdoc/>
    bool ICpuDebugView.TrySetRegister(string name, uint value)
    {
        string register = name.ToUpperInvariant();
        uint? maximum = register switch
        {
            "A" or "C" or "S" or "D" or "PC" => ushort.MaxValue,
            "X" or "Y" => IndexIsByte ? byte.MaxValue : (uint)ushort.MaxValue,
            "AL" or "B" or "DBR" or "PBR" or "P" => byte.MaxValue,
            "E" => 1,
            _ => null
        };

        if (!maximum.HasValue) { return false; }
        ArgumentOutOfRangeException.ThrowIfGreaterThan(value, maximum.Value);

        W65C816Registers registers = Registers;
        Registers = register switch
        {
            "A" or "C" => registers with { Accumulator = (ushort)value },
            "AL" => registers with { Accumulator = (ushort)((registers.Accumulator & 0xFF00u) | value) },
            "B" => registers with { Accumulator = (ushort)((registers.Accumulator & 0x00FFu) | (value << 8)) },
            "X" => registers with { X = (ushort)value },
            "Y" => registers with { Y = (ushort)value },
            "S" => registers with { StackPointer = (ushort)value },
            "D" => registers with { DirectPage = (ushort)value },
            "DBR" => registers with { DataBank = (byte)value },
            "PBR" => registers with { ProgramBank = (byte)value },
            "P" => registers with { Status = (byte)value },
            "PC" => registers with { ProgramCounter = (ushort)value },
            "E" => registers with { Emulation = value != 0 },
            _ => throw new InvalidOperationException($"Missing W65C816 register setter for {register}.")
        };

        return true;
    }
}
