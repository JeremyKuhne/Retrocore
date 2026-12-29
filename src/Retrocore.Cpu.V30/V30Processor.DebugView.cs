// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus> : ICpuDebugView
{
    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The native instruction set, also while the processor runs 8080 code.
    ///  </para>
    /// </remarks>
    InstructionSet ICpuDebugView.InstructionSet => V30Isa.InstructionSet;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The processor's clocks, as <see cref="ClockCount"/> counts them.
    ///  </para>
    /// </remarks>
    ulong ICpuDebugView.CycleCount => ClockCount;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <see cref="ProcessorExecutionStatus.Waiting"/> after <c>HLT</c>. The processor never stops.
    ///  </para>
    /// </remarks>
    ProcessorExecutionStatus ICpuDebugView.Status =>
        IsHalted ? ProcessorExecutionStatus.Waiting : ProcessorExecutionStatus.Running;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 20-bit address that CS and IP make. Within an instruction IP is where the execution unit has got to.
    ///  </para>
    /// </remarks>
    uint ICpuDebugView.ProgramCounter
    {
        get
        {
            I8086Registers registers = Registers;
            return Physical(registers.CS, registers.IP);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 20-bit address that SS and SP make.
    ///  </para>
    /// </remarks>
    uint ICpuDebugView.StackAddress
    {
        get
        {
            I8086Registers registers = Registers;
            return Physical(registers.SS, registers.SP);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The names are the instruction set's: the word registers, the bytes of the first four, the segment registers,
    ///   <c>IP</c> and <c>FLAGS</c>, whose unused bits read as 0.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.TryGetRegister(string name, out uint value)
    {
        I8086Registers r = Registers;
        uint? result = name.ToUpperInvariant() switch
        {
            "AX" => r.AX,
            "BX" => r.BX,
            "CX" => r.CX,
            "DX" => r.DX,
            "AL" => (byte)r.AX,
            "AH" => (uint)(r.AX >> 8),
            "BL" => (byte)r.BX,
            "BH" => (uint)(r.BX >> 8),
            "CL" => (byte)r.CX,
            "CH" => (uint)(r.CX >> 8),
            "DL" => (byte)r.DX,
            "DH" => (uint)(r.DX >> 8),
            "SI" => r.SI,
            "DI" => r.DI,
            "BP" => r.BP,
            "SP" => r.SP,
            "CS" => r.CS,
            "DS" => r.DS,
            "SS" => r.SS,
            "ES" => r.ES,
            "IP" => r.IP,
            "FLAGS" => (uint)r.Flags,
            _ => null
        };

        value = result.GetValueOrDefault();
        return result.HasValue;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only the register changes, as when setting <see cref="Registers"/>: another CS or IP empties the instruction
    ///   queue and fetches from there, and so does another mode in <c>FLAGS</c>. An interrupt that is pending or being
    ///   taken stays so, and one being taken returns to the new address.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.TrySetRegister(string name, uint value)
    {
        if (!((ICpuDebugView)this).TryGetRegister(name, out _)) { return false; }

        // AL to DH are the only two-letter names that end so.
        string register = name.ToUpperInvariant();
        bool isByte = register is [_, 'L' or 'H'];
        ArgumentOutOfRangeException.ThrowIfGreaterThan(value, isByte ? byte.MaxValue : ushort.MaxValue);
        I8086Registers r = Registers;
        ushort word = (ushort)value;
        switch (register)
        {
            case "AX":
                r.AX = word;
                break;
            case "BX":
                r.BX = word;
                break;
            case "CX":
                r.CX = word;
                break;
            case "DX":
                r.DX = word;
                break;
            case "AL":
                r.AX = WithLow(r.AX, word);
                break;
            case "AH":
                r.AX = WithHigh(r.AX, word);
                break;
            case "BL":
                r.BX = WithLow(r.BX, word);
                break;
            case "BH":
                r.BX = WithHigh(r.BX, word);
                break;
            case "CL":
                r.CX = WithLow(r.CX, word);
                break;
            case "CH":
                r.CX = WithHigh(r.CX, word);
                break;
            case "DL":
                r.DX = WithLow(r.DX, word);
                break;
            case "DH":
                r.DX = WithHigh(r.DX, word);
                break;
            case "SI":
                r.SI = word;
                break;
            case "DI":
                r.DI = word;
                break;
            case "BP":
                r.BP = word;
                break;
            case "SP":
                r.SP = word;
                break;
            case "CS":
                r.CS = word;
                break;
            case "DS":
                r.DS = word;
                break;
            case "SS":
                r.SS = word;
                break;
            case "ES":
                r.ES = word;
                break;
            case "IP":
                r.IP = word;
                break;
            default:
                r.Flags = (I8086Flags)word;
                break;
        }

        Registers = r;
        return true;
    }

    private static ushort WithLow(ushort register, ushort value) => (ushort)((register & 0xFF00) | value);

    private static ushort WithHigh(ushort register, ushort value) => (ushort)((register & 0xFF) | (value << 8));
}
