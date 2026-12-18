// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.Tms9900;

public sealed partial class Tms9900Processor<TBus> : ICpuDebugView
{
    /// <inheritdoc/>
    InstructionSet ICpuDebugView.InstructionSet => Tms9900Isa.InstructionSet;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The TMS 9900's clocks, as <see cref="Clocks"/> counts them.
    ///  </para>
    /// </remarks>
    ulong ICpuDebugView.CycleCount => _clocks;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Always true: each <see cref="Step"/> runs a whole instruction or sequence, or a clock of the hold state
    ///   between them.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.IsInstructionBoundary => true;

    /// <inheritdoc/>
    ProcessorExecutionStatus ICpuDebugView.Status => Status;

    /// <inheritdoc/>
    uint ICpuDebugView.ProgramCounter => _pc;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The TMS 9900 has no stack: this is the workspace pointer, the address of R0, which <c>BLWP</c> and the
    ///   interrupts switch as other processors push a stack.
    ///  </para>
    /// </remarks>
    uint ICpuDebugView.StackAddress => _wp;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The names are the instruction set's: <c>PC</c>, <c>WP</c>, <c>ST</c> and <c>STF</c> (the status
    ///   register's high byte, ST0-ST7, which holds the flags). The workspace registers
    ///   <c>R0</c>-<c>R15</c> are memory at WP + 2R, so a debugger reads them from memory rather than through the
    ///   processor, whose reads would be bus cycles.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.TryGetRegister(string name, out uint value)
    {
        uint? result = name.ToUpperInvariant() switch
        {
            "PC" => _pc,
            "WP" => _wp,
            "ST" => _st,
            "STF" => (uint)(_st >> 8),
            _ => null
        };

        value = result.GetValueOrDefault();
        return result.HasValue;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only the register changes: a pending LOAD or interrupt stays pending. <c>ST</c> keeps only the bits the
    ///   TMS 9900 implements, and <c>STF</c> replaces only the high byte. Registers can't be set while a RESET is
    ///   pending or in the idle state.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.TrySetRegister(string name, uint value)
    {
        string upper = name.ToUpperInvariant();
        if (upper is not ("PC" or "WP" or "ST" or "STF"))
        {
            return false;
        }

        ArgumentOutOfRangeException.ThrowIfGreaterThan(value, upper == "STF" ? byte.MaxValue : ushort.MaxValue);
        if (_resetPending || _idle)
        {
            throw new InvalidOperationException("Registers can only be set at a running instruction boundary.");
        }

        switch (upper)
        {
            case "PC":
                _pc = (ushort)value;
                break;
            case "WP":
                _wp = (ushort)value;
                break;
            case "ST":
                _st = (ushort)(value & Tms9900Status.Implemented);
                break;
            default:
                _st = (ushort)(((value << 8) | (uint)(_st & 0xFF)) & Tms9900Status.Implemented);
                break;
        }

        return true;
    }
}
