// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.I80286;

public sealed partial class I80286Processor<TBus> : ICpuDebugView
{
    /// <inheritdoc/>
    InstructionSet ICpuDebugView.InstructionSet => I80286Isa.InstructionSet;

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
    ///   <see cref="ProcessorExecutionStatus.Waiting"/> after <c>HLT</c>, and <see cref="ProcessorExecutionStatus.Stopped"/>
    ///   after a shutdown, which NMI can end too, and not only RESET.
    ///  </para>
    /// </remarks>
    ProcessorExecutionStatus ICpuDebugView.Status =>
        _state.Operation switch
        {
            I80286Operation.ShutDown => ProcessorExecutionStatus.Stopped,
            I80286Operation.Halted => ProcessorExecutionStatus.Waiting,
            _ => ProcessorExecutionStatus.Running
        };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 24-bit address that CS's base and IP make.
    ///  </para>
    /// </remarks>
    uint ICpuDebugView.ProgramCounter => Linear(CS, _state.Registers.IP);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 24-bit address that SS's base and SP make.
    ///  </para>
    /// </remarks>
    uint ICpuDebugView.StackAddress => Linear(SS, _state.Registers.Words[SP]);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The names are the instruction set's: the word registers, the bytes of the first four, the segment registers,
    ///   <c>IP</c>, <c>FLAGS</c> and <c>MSW</c>, the machine status word. Bits that the last two don't have read as 0.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.TryGetRegister(string name, out uint value)
    {
        I80286Registers r = Registers;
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
            "MSW" => (uint)MachineStatus,
            _ => null
        };

        value = result.GetValueOrDefault();
        return result.HasValue;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only the register changes, as when setting <see cref="Registers"/>: another CS or IP empties the instruction
    ///   queue and fetches from there, and an interrupt that is pending stays so. Giving a segment register another
    ///   selector in protected mode throws <see cref="InvalidOperationException"/>, since its descriptor would be wrong.
    ///   <c>MSW</c> changes as <c>LMSW</c> changes it, so only a reset leaves protected mode.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.TrySetRegister(string name, uint value)
    {
        if (!((ICpuDebugView)this).TryGetRegister(name, out _)) { return false; }

        // AL to DH are the only two-letter names that end so.
        string register = name.ToUpperInvariant();
        bool isByte = register is [_, 'L' or 'H'];
        ArgumentOutOfRangeException.ThrowIfGreaterThan(value, isByte ? byte.MaxValue : ushort.MaxValue);
        I80286Registers r = Registers;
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
            case "FLAGS":
                r.Flags = (I80286Flags)word;
                break;
        }

        // Before the status, since setting the registers says whether they can be set now.
        Registers = r;
        if (register == "MSW") { SetMachineStatus(word); }
        return true;
    }

    private uint Linear(int segment, ushort offset) => (_state.Registers.Segments[segment].Base + offset) & 0xFF_FFFF;

    private static ushort WithLow(ushort register, ushort value) => (ushort)((register & 0xFF00) | value);

    private static ushort WithHigh(ushort register, ushort value) => (ushort)((register & 0xFF) | (value << 8));
}
