// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.Alto;

public sealed partial class AltoEngine<THost> : ICpuDebugView
{
    /// <inheritdoc/>
    InstructionSet ICpuDebugView.InstructionSet => AltoMicrocodeIsa.InstructionSet;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Microinstruction cycles, the suspended ones included, as <see cref="Cycles"/> counts them.
    ///  </para>
    /// </remarks>
    ulong ICpuDebugView.CycleCount => Cycles;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Every cycle completes within <see cref="Step"/>, so only a host's call from within a step is between
    ///   instructions.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.IsInstructionBoundary => !_inStep;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Always <see cref="ProcessorExecutionStatus.Running"/>: the processor never halts, and a cycle that waits for
    ///   memory (<see cref="Suspended"/>) holds it as a held line does.
    ///  </para>
    /// </remarks>
    ProcessorExecutionStatus ICpuDebugView.Status => ProcessorExecutionStatus.Running;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The address of the microinstruction about to run, <see cref="InstructionAddress"/>, in
    ///   <see cref="InstructionBank"/>.
    ///  </para>
    /// </remarks>
    uint ICpuDebugView.ProgramCounter => (uint)_mirAddress;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The processor has no stack: 0.
    ///  </para>
    /// </remarks>
    uint ICpuDebugView.StackAddress => 0;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The names are <c>AltoMicrocodeIsa.txt</c>'s, numbers in octal: <c>PC</c>, <c>BANK</c> and <c>TASK</c> for
    ///   the microinstruction about to run; <c>NEXTTASK</c>, the task register, whose task the next fetch is for;
    ///   <c>T</c>, <c>L</c>, <c>M</c>, <c>MAR</c>, <c>IR</c>, <c>SKIP</c>, <c>CARRY</c> and <c>ALUC0</c> (the ALU's
    ///   carry that <c>ALUCY</c> tests); <c>R0</c>-<c>R37</c>; <c>S1</c>-<c>S37</c> in the S register bank of
    ///   <c>TASK</c> (S0 is M); and <c>MPC0</c>-<c>MPC17</c>, each task's micro program counter, the address of its
    ///   next fetch before any branch is ORed in.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.TryGetRegister(string name, out uint value)
    {
        string register = name.ToUpperInvariant();
        uint? result = register switch
        {
            "PC" => (uint)_mirAddress,
            "BANK" => (uint)_mirBank,
            "TASK" => (uint)_mirTask,
            "NEXTTASK" => (uint)_task,
            "T" => _t,
            "L" => _l,
            "M" => _m,
            "MAR" => _mar,
            "IR" => _ir,
            "SKIP" => _skip ? 1u : 0,
            "CARRY" => _carry ? 1u : 0,
            "ALUC0" => _aluCarry ? 1u : 0,
            _ when NumberedRegister(register, "R", 0) is int r => _r[r],
            _ when NumberedRegister(register, "S", 1) is int s => GetS(_sBank[_mirTask], s),
            _ when NumberedRegister(register, "MPC", 0, AltoTasks.Count - 1) is int task => (uint)_mpc[task],
            _ => null,
        };

        value = result.GetValueOrDefault();
        return result.HasValue;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <c>T</c>, <c>L</c>, <c>M</c>, <c>IR</c>, <c>SKIP</c>, <c>CARRY</c>, <c>ALUC0</c>, the R registers and the S
    ///   registers can be set. The rest say where the processor is, and setting one throws
    ///   <see cref="InvalidOperationException"/>.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.TrySetRegister(string name, uint value)
    {
        string register = name.ToUpperInvariant();
        int? r = NumberedRegister(register, "R", 0);
        int? s = NumberedRegister(register, "S", 1);
        bool flag = register is "SKIP" or "CARRY" or "ALUC0";
        bool known = r is not null
            || s is not null
            || flag
            || register is "T" or "L" or "M" or "IR" or "PC" or "BANK" or "TASK" or "NEXTTASK" or "MAR"
            || NumberedRegister(register, "MPC", 0, AltoTasks.Count - 1) is not null;

        if (!known)
        {
            return false;
        }

        ArgumentOutOfRangeException.ThrowIfGreaterThan(value, flag ? 1u : ushort.MaxValue);
        if (_inStep)
        {
            throw new InvalidOperationException("Registers can only be set between microinstructions.");
        }

        switch (register)
        {
            case "T":
                _t = (ushort)value;
                break;
            case "L":
                _l = (ushort)value;
                break;
            case "M":
                _m = (ushort)value;
                break;
            case "IR":
                _ir = (ushort)value;
                break;
            case "SKIP":
                _skip = value != 0;
                break;
            case "CARRY":
                _carry = value != 0;
                break;
            case "ALUC0":
                _aluCarry = value != 0;
                break;
            default:
                if (r is int rIndex)
                {
                    _r[rIndex] = (ushort)value;
                }
                else if (s is int sIndex)
                {
                    SetS(_sBank[_mirTask], sIndex, (ushort)value);
                }
                else
                {
                    throw new InvalidOperationException($"{register} says where the processor is and can't be set.");
                }

                break;
        }

        return true;
    }

    /// <summary>
    ///  Reads a register name made of a prefix and an octal number, such as <c>R17</c>.
    /// </summary>
    /// <param name="name">The name, in upper case.</param>
    /// <param name="prefix">The prefix.</param>
    /// <param name="lowest">The lowest number the registers have.</param>
    /// <param name="highest">The highest number the registers have.</param>
    /// <returns>The number, or <see langword="null"/> if the name isn't one of these registers.</returns>
    private static int? NumberedRegister(string name, string prefix, int lowest, int highest = 0x1F)
    {
        if (!name.StartsWith(prefix, StringComparison.Ordinal)
            || name.Length == prefix.Length
            || name.Length > prefix.Length + 2
            || (name.Length == prefix.Length + 2 && name[prefix.Length] == '0'))
        {
            return null;
        }

        int number = 0;
        foreach (char digit in name.AsSpan(prefix.Length))
        {
            if (digit is < '0' or > '7')
            {
                return null;
            }

            number = (number << 3) | (digit - '0');
        }

        return number >= lowest && number <= highest ? number : null;
    }
}
