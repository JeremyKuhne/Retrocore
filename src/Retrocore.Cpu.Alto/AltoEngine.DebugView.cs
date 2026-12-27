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
    ///   Every cycle completes within <see cref="Step"/>, so the processor is between instructions except within a
    ///   step, where only the host can ask.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.IsInstructionBoundary => !_inStep;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Always <see cref="ProcessorExecutionStatus.Running"/>: the processor never halts, and a cycle that waits for
    ///   memory or in which the clock is stopped (<see cref="Suspended"/>) holds it as a held line does.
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
    ///   <c>AltoMicrocodeIsa.txt</c> lists the twelve registers a debug frame shows: <c>PC</c>, <c>BANK</c> (an
    ///   <see cref="AltoMicrocodeBank"/>) and <c>TASK</c> for the microinstruction about to run; <c>NEXTTASK</c>, the
    ///   task register, whose task the next fetch is for; <c>T</c>, <c>L</c>, <c>M</c>, <c>MAR</c>, <c>IR</c>,
    ///   <c>SKIP</c>, <c>CARRY</c> and <c>ALUC0</c> (the ALU's carry that <c>ALUCY</c> tests). The view also reads,
    ///   by name with an octal number, <c>R0</c>-<c>R37</c>; <c>S1</c>-<c>S37</c> in the S register bank of
    ///   <c>TASK</c> (S0 is M); and <c>MPC0</c>-<c>MPC17</c>, each task's micro program counter, the address of the
    ///   instruction it fetches next.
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
    ///   Every register <see cref="ICpuDebugView.TryGetRegister"/> reads can be set. Setting <c>PC</c> or
    ///   <c>BANK</c> fetches the microinstruction there to run next, as <c>TASK</c>; as a fetch with no branch
    ///   would, it leaves that task to fetch the instruction's NEXT, in that bank. <c>BANK</c> must be one the
    ///   control store has. Setting <c>TASK</c> changes only the task the microinstruction runs as, and <c>MPCn</c>
    ///   only the address that task fetches next, in its bank. Setting <c>MAR</c> while a memory reference is under
    ///   way moves the rest of it: its stores, and its reads in the I/O page, go by MAR; a reference that started in
    ///   main memory read both its words then.
    ///  </para>
    /// </remarks>
    bool ICpuDebugView.TrySetRegister(string name, uint value)
    {
        string register = name.ToUpperInvariant();
        int? r = NumberedRegister(register, "R", 0);
        int? s = NumberedRegister(register, "S", 1);
        int? mpc = NumberedRegister(register, "MPC", 0, AltoTasks.Count - 1);
        uint? highest = register switch
        {
            "PC" => BankSize - 1,
            "BANK" => (uint)AltoMicrocodeBank.Ram2,
            "TASK" or "NEXTTASK" => AltoTasks.Count - 1,
            "SKIP" or "CARRY" or "ALUC0" => 1,
            "T" or "L" or "M" or "MAR" or "IR" => ushort.MaxValue,
            _ when r is not null || s is not null => ushort.MaxValue,
            _ when mpc is not null => BankSize - 1,
            _ => null,
        };

        if (highest is not uint limit)
        {
            return false;
        }

        ArgumentOutOfRangeException.ThrowIfGreaterThan(value, limit);
        if (register == "BANK" && !HasBank((AltoMicrocodeBank)value))
        {
            throw new ArgumentOutOfRangeException(nameof(value), value, "The control store has no such bank.");
        }

        if (_inStep)
        {
            throw new InvalidOperationException("Registers can only be set between microinstructions.");
        }

        switch (register)
        {
            case "PC":
                RunFrom(_mirBank, (int)value);
                break;
            case "BANK":
                RunFrom((AltoMicrocodeBank)value, _mirAddress);
                break;
            case "TASK":
                _mirTask = (int)value;
                break;
            case "NEXTTASK":
                _task = (int)value;
                break;
            case "T":
                _t = (ushort)value;
                break;
            case "L":
                _l = (ushort)value;
                break;
            case "M":
                _m = (ushort)value;
                break;
            case "MAR":
                _mar = (ushort)value;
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
                else if (mpc is int task)
                {
                    _mpc[task] = (int)value;
                }

                break;
        }

        return true;
    }

    /// <summary>
    ///  Whether the control store's configuration has a bank.
    /// </summary>
    private bool HasBank(AltoMicrocodeBank bank) => bank switch
    {
        AltoMicrocodeBank.Rom0 or AltoMicrocodeBank.Ram0 => true,
        AltoMicrocodeBank.Rom1 => _configuration == AltoControlStoreConfiguration.TwoKRom,
        AltoMicrocodeBank.Ram1 or AltoMicrocodeBank.Ram2 => _configuration == AltoControlStoreConfiguration.ThreeKRam,
        _ => false,
    };

    /// <summary>
    ///  Fetches the microinstruction at an address to run next, as a fetch with no branch would.
    /// </summary>
    private void RunFrom(AltoMicrocodeBank bank, int address)
    {
        _mirBank = bank;
        _mirAddress = address;
        _mir = Fetch(bank, address);
        _mpc[_mirTask] = _mir.Next;
        _mpcBank[_mirTask] = bank;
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
