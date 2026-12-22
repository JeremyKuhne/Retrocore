// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M6800;

public sealed partial class M6800Processor<TBus> : ICpuDebugView
{
    /// <inheritdoc/>
    InstructionSet ICpuDebugView.InstructionSet =>
        Model switch
        {
            M6800Model.Mc6801 => M6800Isa.M6801InstructionSet,
            M6800Model.Hd6301V1 => M6800Isa.HD6301InstructionSet,
            _ => M6800Isa.InstructionSet
        };

    /// <inheritdoc/>
    uint ICpuDebugView.ProgramCounter => _state.Registers.PC;

    /// <inheritdoc/>
    uint ICpuDebugView.StackAddress => _state.Registers.S;

    /// <inheritdoc/>
    bool ICpuDebugView.TryGetRegister(string name, out uint value)
    {
        M6800Registers r = _state.Registers;
        uint? result = name.ToUpperInvariant() switch
        {
            "A" => r.A,
            "B" => r.B,
            "X" => r.X,
            "S" => r.S,
            "PC" => r.PC,
            "CC" => r.CC,
            _ => null
        };

        value = result.GetValueOrDefault();
        return result.HasValue;
    }

    /// <inheritdoc/>
    bool ICpuDebugView.TrySetRegister(string name, uint value)
    {
        string register = name.ToUpperInvariant();
        if (register is not ("A" or "B" or "X" or "S" or "PC" or "CC")) { return false; }
        bool wide = register is "X" or "S" or "PC";
        ArgumentOutOfRangeException.ThrowIfGreaterThan(value, wide ? ushort.MaxValue : (uint)byte.MaxValue);
        M6800Registers r = _state.Registers;
        switch (register)
        {
            case "A": r.A = (byte)value; break;
            case "B": r.B = (byte)value; break;
            case "X": r.X = (ushort)value; break;
            case "S": r.S = (ushort)value; break;
            case "CC": r.CC = (byte)value; break;
            default: r.PC = (ushort)value; break;
        }

        Registers = r;
        return true;
    }
}
