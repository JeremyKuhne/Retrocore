// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;
using static Retrocore.Cpu.M68000.M68000StatusBits;

namespace Retrocore.Cpu.M68000;

public sealed partial class M68000Processor<TBus> : ICpuDebugView
{
    /// <inheritdoc/>
    InstructionSet ICpuDebugView.InstructionSet => M68000Isa.InstructionSet;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 68000's clocks, as <see cref="Clocks"/> counts them.
    ///  </para>
    /// </remarks>
    ulong ICpuDebugView.CycleCount => _clocks;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <see cref="ProcessorExecutionStatus.Waiting"/> after a <c>STOP</c>, and
    ///   <see cref="ProcessorExecutionStatus.Stopped"/> once a double bus fault has halted it.
    ///  </para>
    /// </remarks>
    ProcessorExecutionStatus ICpuDebugView.Status => _halted
        ? ProcessorExecutionStatus.Stopped
        : _stopped ? ProcessorExecutionStatus.Waiting : ProcessorExecutionStatus.Running;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Within an instruction, the address of that instruction, and within the prefetch refill a new program counter
    ///   needs, that address; within an exception's sequence, the address of the instruction before it.
    ///  </para>
    /// </remarks>
    uint ICpuDebugView.ProgramCounter => ViewProgramCounter;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A7: the supervisor stack pointer in supervisor mode, the user stack pointer otherwise.
    ///  </para>
    /// </remarks>
    uint ICpuDebugView.StackAddress => _registers[15];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The names are the instruction set's: <c>D0</c>-<c>D7</c>, <c>A0</c>-<c>A7</c> (A7 the active stack
    ///   pointer), <c>USP</c>, <c>SSP</c>, <c>PC</c>, <c>SR</c> and <c>CCR</c> (the status register's low byte).
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.TryGetRegister(string name, out uint value)
    {
        M68000Registers r = Registers;
        uint? result = name.ToUpperInvariant() switch
        {
            "D0" => r.D0,
            "D1" => r.D1,
            "D2" => r.D2,
            "D3" => r.D3,
            "D4" => r.D4,
            "D5" => r.D5,
            "D6" => r.D6,
            "D7" => r.D7,
            "A0" => r.A0,
            "A1" => r.A1,
            "A2" => r.A2,
            "A3" => r.A3,
            "A4" => r.A4,
            "A5" => r.A5,
            "A6" => r.A6,
            "A7" => r.A7,
            "USP" => r.UserStackPointer,
            "SSP" => r.SupervisorStackPointer,
            "PC" => ViewProgramCounter,
            "SR" => r.StatusRegister,
            "CCR" => (uint)(r.StatusRegister & 0xFF),
            _ => null
        };

        value = result.GetValueOrDefault();
        return result.HasValue;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only the register changes: a pending trace, interrupt or rise to level 7 stays pending. Setting A7 sets the
    ///   active stack pointer, and setting <c>SR</c> to change the supervisor bit swaps the stack pointers as the
    ///   68000 does; <c>SR</c> and <c>CCR</c> keep only the bits the 68000 implements. Setting <c>PC</c> refills the
    ///   prefetch from the new address, in two prefetch cycles on the next steps, and ends a group 0 exception's
    ///   sequence as setting <see cref="Registers"/> does, so a fault in that refill is not a double bus fault.
    ///  </para>
    ///  <para>
    ///   Registers can't be set before they are first set through <see cref="Registers"/> or a reset has run, while
    ///   a reset is pending, or after a <c>STOP</c> or a double bus fault.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.TrySetRegister(string name, uint value)
    {
        int index = RegisterIndex(name);
        if (index < 0)
        {
            return false;
        }

        if (index == 19)
        {
            ArgumentOutOfRangeException.ThrowIfGreaterThan(value, ushort.MaxValue);
        }
        else if (index == 20)
        {
            ArgumentOutOfRangeException.ThrowIfGreaterThan(value, byte.MaxValue);
        }

        if (!IsInstructionBoundary || !_ready || _halted || _stopped || _resetPending)
        {
            throw new InvalidOperationException("Registers can only be set at a running instruction boundary.");
        }

        bool supervisor = (_status & Supervisor) != 0;
        switch (index)
        {
            case <= 15:
                _registers[index] = value;
                break;
            case 16 when supervisor:
            case 17 when !supervisor:
                _otherStackPointer = value;
                break;
            case 16:
            case 17:
                _registers[15] = value;
                break;
            case 18:
                _pc = value;
                _count = 0;
                _index = 0;
                _refill = true;
                _exceptionInProgress = false;
                break;
            case 19:
                _status = (ushort)(value & Implemented);
                if (supervisor != ((_status & Supervisor) != 0))
                {
                    (_registers[15], _otherStackPointer) = (_otherStackPointer, _registers[15]);
                }

                break;
            default:
                _status = (ushort)((uint)(_status & 0xFF00) | (value & ConditionCodes));
                break;
        }

        return true;
    }

    // Before the registers are first set the prefetch counter means nothing; within an instruction, the
    // instruction's own address.
    private uint ViewProgramCounter => !_ready ? _pc : IsInstructionBoundary ? Registers.ProgramCounter : _irdAddress;

    private static int RegisterIndex(string name) => name.ToUpperInvariant() switch
    {
        "D0" => 0,
        "D1" => 1,
        "D2" => 2,
        "D3" => 3,
        "D4" => 4,
        "D5" => 5,
        "D6" => 6,
        "D7" => 7,
        "A0" => 8,
        "A1" => 9,
        "A2" => 10,
        "A3" => 11,
        "A4" => 12,
        "A5" => 13,
        "A6" => 14,
        "A7" => 15,
        "USP" => 16,
        "SSP" => 17,
        "PC" => 18,
        "SR" => 19,
        "CCR" => 20,
        _ => -1
    };
}
