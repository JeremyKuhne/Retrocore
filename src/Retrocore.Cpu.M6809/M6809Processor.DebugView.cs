// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M6809;

public sealed partial class M6809Processor<TBus> : ICpuDebugView
{
    /// <inheritdoc/>
    InstructionSet ICpuDebugView.InstructionSet => IsHD6309 ? HD6309Isa.InstructionSet : M6809Isa.InstructionSet;

    /// <inheritdoc/>
    uint ICpuDebugView.ProgramCounter => _state.Registers.PC;

    /// <inheritdoc/>
    uint ICpuDebugView.StackAddress => _state.Registers.S;

    /// <inheritdoc/>
    bool ICpuDebugView.TryGetRegister(string name, out uint value)
    {
        M6809Registers r = _state.Registers;
        uint? result = name.ToUpperInvariant() switch
        {
            "A" => r.A,
            "B" => r.B,
            "D" => r.D,
            "X" => r.X,
            "Y" => r.Y,
            "U" => r.U,
            "S" => r.S,
            "DP" => r.DP,
            "CC" => r.CC,
            "PC" => r.PC,
            "E" when IsHD6309 => r.E,
            "F" when IsHD6309 => r.F,
            "W" when IsHD6309 => r.W,
            "Q" when IsHD6309 => r.Q,
            "V" when IsHD6309 => r.V,
            "MD" when IsHD6309 => r.MD,
            _ => null
        };

        value = result.GetValueOrDefault();
        return result.HasValue;
    }

    /// <inheritdoc/>
    bool ICpuDebugView.TrySetRegister(string name, uint value)
    {
        string register = name.ToUpperInvariant();
        uint maximum = register switch
        {
            "A" or "B" or "DP" or "CC" => byte.MaxValue,
            "D" or "X" or "Y" or "U" or "S" or "PC" => ushort.MaxValue,
            "E" or "F" or "MD" when IsHD6309 => byte.MaxValue,
            "W" or "V" when IsHD6309 => ushort.MaxValue,
            "Q" when IsHD6309 => uint.MaxValue,
            _ => 0
        };

        if (maximum == 0) { return false; }
        ArgumentOutOfRangeException.ThrowIfGreaterThan(value, maximum);

        M6809Registers r = _state.Registers;
        switch (register)
        {
            case "A":
                r.A = (byte)value;
                break;
            case "B":
                r.B = (byte)value;
                break;
            case "D":
                r.D = (ushort)value;
                break;
            case "X":
                r.X = (ushort)value;
                break;
            case "Y":
                r.Y = (ushort)value;
                break;
            case "U":
                r.U = (ushort)value;
                break;
            case "S":
                r.S = (ushort)value;
                break;
            case "DP":
                r.DP = (byte)value;
                break;
            case "CC":
                r.CC = (byte)value;
                break;
            case "E":
                r.E = (byte)value;
                break;
            case "F":
                r.F = (byte)value;
                break;
            case "W":
                r.W = (ushort)value;
                break;
            case "Q":
                r.Q = value;
                break;
            case "V":
                r.V = (ushort)value;
                break;
            case "MD":
                r.MD = (byte)value;
                break;
            default:
                r.PC = (ushort)value;
                break;
        }

        Registers = r;

        // Loading S arms NMI, as an instruction that loads it does.
        if (register == "S") { _state.NmiArmed = true; }
        return true;
    }
}
