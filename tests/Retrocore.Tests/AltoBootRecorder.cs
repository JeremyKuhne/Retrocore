// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Records what an Alto runs of ROM0 the way the plans repository's <c>contralto-oracle</c> runner records ContrAlto
///  2, in a form that doesn't depend on when the devices ask for their tasks.
/// </summary>
internal sealed class AltoBootRecorder
{
    /// <summary>
    ///  The microinstructions in a run: long enough that a memory reference started before it can't delay its last
    ///  <see cref="CostedInstructions"/>.
    /// </summary>
    public const int RunLength = 8;

    /// <summary>
    ///  How many of a run's instructions, its last ones, have their cycles recorded.
    /// </summary>
    public const int CostedInstructions = 3;

    private const int AddressBits = 10;
    private const int CostBits = 8;
    private const uint CostsMask = (1u << (CostedInstructions * CostBits)) - 1;

    // ROM0's KsecStartWords and KsecStrobe, which start a disk command's transfer and its seek, and the registers they
    // find: the command with its seal removed (R31B), the disk address (R33B) and the command block (R34B). The disk
    // word task uses R31B and R33B for its own words once a transfer has started.
    private readonly int _startWords;
    private readonly int _strobe;
    private const int Command = 0x19;
    private const int DiskAddress = 0x1B;
    private const int CommandBlock = 0x1C;

    private static readonly UInt128 s_runMask = (UInt128.One << (RunLength * AddressBits)) - UInt128.One;

    private readonly AltoEngine<AltoMachine> _engine;
    private readonly int[] _last = [.. Enumerable.Repeat(-1, AltoTasks.Count)];
    private UInt128 _addresses;
    private uint _costs;
    private int _length;
    private int _task = -1;
    private int _address = -1;
    private int _cycles;

    /// <summary>
    ///  Records a machine.
    /// </summary>
    /// <param name="alto">The machine, before the first cycle to record.</param>
    /// <param name="labels">Its ROM0 source's labels.</param>
    public AltoBootRecorder(AltoMachine alto, IReadOnlyDictionary<string, int> labels)
    {
        _engine = alto.Engine;
        _startWords = labels["KsecStartWords"];
        _strobe = labels["KsecStrobe"];
    }

    /// <summary>
    ///  Each run of consecutive ROM0 microinstructions of one task (see <see cref="RunOf"/>), with the cycles its last
    ///  instructions took (see <see cref="CostsOf"/>).
    /// </summary>
    public Dictionary<UInt128, HashSet<uint>> Runs { get; } = [];

    /// <summary>
    ///  Each pair of ROM0 microinstructions a task ran one after the other: the task and their addresses.
    /// </summary>
    public HashSet<(int Task, int From, int To)> Branches { get; } = [];

    /// <summary>
    ///  Each transfer and seek as the disk sector task starts it, in order: the command, the disk address and the
    ///  command block.
    /// </summary>
    public List<(int Command, int DiskAddress, int CommandBlock)> Commands { get; } = [];

    /// <summary>
    ///  The key of a run in <see cref="Runs"/>.
    /// </summary>
    /// <param name="task">The task.</param>
    /// <param name="addresses">The run's addresses in order.</param>
    /// <returns>The key.</returns>
    public static UInt128 RunOf(int task, ReadOnlySpan<int> addresses)
    {
        UInt128 run = (UInt128)task;
        foreach (int address in addresses)
        {
            run = (run << AddressBits) | (UInt128)address;
        }

        return run;
    }

    /// <summary>
    ///  The cycles a run's last instructions took, as <see cref="Runs"/> holds them.
    /// </summary>
    /// <param name="cycles">Each instruction's cycles in order.</param>
    /// <returns>The value.</returns>
    public static uint CostsOf(ReadOnlySpan<int> cycles)
    {
        uint costs = 0;
        foreach (int count in cycles)
        {
            costs = (costs << CostBits) | (uint)count;
        }

        return costs;
    }

    /// <summary>
    ///  Records the microinstruction about to run. One that memory makes wait is seen again each cycle. The cycle in which
    ///  <c>RDRAM</c> or <c>WRTRAM</c> stops the clock is left out, as ContrAlto 2 has none: this engine, before it had it,
    ///  took ContrAlto's cycles throughout these boots, which use both functions.
    /// </summary>
    public void Cycle()
    {
        if (_engine.IsClockStopped) { return; }
        int task = _engine.InstructionTask;
        int address = _engine.InstructionBank == AltoMicrocodeBank.Rom0 ? _engine.InstructionAddress : -1;
        if (task == _task && address == _address)
        {
            _cycles++;
            return;
        }

        Finish();
        if (task != _task)
        {
            _length = 0;
        }

        _task = task;
        _address = address;
        _cycles = 1;
        if (task == AltoTasks.DiskSector && (address == _startWords || address == _strobe))
        {
            Commands.Add((_engine.R[Command], _engine.R[DiskAddress], _engine.R[CommandBlock]));
        }
    }

    private void Finish()
    {
        if (_address < 0)
        {
            _length = 0;
            if (_task >= 0)
            {
                _last[_task] = -1;
            }

            return;
        }

        if (_last[_task] >= 0)
        {
            Branches.Add((_task, _last[_task], _address));
        }

        _last[_task] = _address;
        _addresses = ((_addresses << AddressBits) | (UInt128)_address) & s_runMask;
        _costs = ((_costs << CostBits) | (uint)_cycles) & CostsMask;
        if (++_length >= RunLength)
        {
            UInt128 run = ((UInt128)_task << (RunLength * AddressBits)) | _addresses;
            if (!Runs.TryGetValue(run, out HashSet<uint>? costs))
            {
                Runs[run] = costs = [];
            }

            costs.Add(_costs);
        }
    }
}
