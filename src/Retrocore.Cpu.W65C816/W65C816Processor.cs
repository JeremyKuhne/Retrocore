// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

/// <summary>
///  The W65C816 execution core under development. The caller advances it by one PHI2 clock at a time.
/// </summary>
/// <typeparam name="TBus">The byte bus with W65C816 cycle qualifiers.</typeparam>
internal sealed partial class W65C816Processor<TBus> where TBus : ISignaledBus<uint, byte, W65C816BusAccess>
{
    private const byte Negative = 0x80;
    private const byte Overflow = 0x40;
    private const byte Accumulator8 = 0x20;
    private const byte Index8 = 0x10;
    private const byte Decimal = 0x08;
    private const byte InterruptDisable = 0x04;
    private const byte Zero = 0x02;
    private const byte Carry = 0x01;
    private const uint AddressMask = 0xFF_FFFF;

    private TBus _bus;
    private ushort _a;
    private ushort _x;
    private ushort _y;
    private ushort _s = 0x01FF;
    private ushort _d;
    private ushort _pc;
    private byte _dbr;
    private byte _pbr;
    private byte _p = Accumulator8 | Index8 | InterruptDisable;
    private bool _emulation = true;

    private MicroProgram _program;
    private int _nextStep;
    private int _stepCount;
    private ushort _operand;
    private ushort _data;
    private byte _opcode;
    private ushort _vector;
    private bool _linearStack;

    private uint _busAddress;
    private W65C816BusAccess _access;
    private byte _busValue;
    private bool _rwbLow;
    private bool _stalled;
    private bool _pendingBus;
    private byte _waitClocks;
    private bool _fetchedOpcode;

    /// <summary>
    ///  Initializes the core at an instruction boundary without touching the bus.
    /// </summary>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    internal W65C816Processor(TBus bus)
    {
        ArgumentNullException.ThrowIfNull(bus);
        _bus = bus;
    }

    /// <summary>
    ///  Gets the live bus without copying it.
    /// </summary>
    internal ref readonly TBus Bus => ref _bus;

    /// <summary>
    ///  Gets or sets the externally driven RDY level sampled by the next clock.
    /// </summary>
    internal bool Ready { get; set; } = true;

    /// <summary>
    ///  Gets the elapsed PHI2 clocks, including holds.
    /// </summary>
    internal ulong CycleCount { get; private set; }

    /// <summary>
    ///  Gets whether the last clock fetched an opcode for execution, not a discarded interrupt or reset read.
    /// </summary>
    internal bool FetchedOpcode => _fetchedOpcode;

    /// <summary>
    ///  Gets whether no instruction, interrupt, reset or bus completion is in progress.
    /// </summary>
    internal bool IsInstructionBoundary => _nextStep == _stepCount && !_pendingBus && _resetClocks == 0;

    /// <summary>
    ///  Gets the last clock's bus activity, including unqualified and held cycles.
    /// </summary>
    internal ProcessorCycle LastCycle => new(CycleCount, _busAddress, _busValue, _access, _rwbLow, _stalled);

    /// <summary>
    ///  Gets the current register values or sets them at a running instruction boundary.
    /// </summary>
    internal W65C816Registers Registers
    {
        get => new(_a, _x, _y, _s, _d, _dbr, _pbr, _pc, _p, _emulation);
        set
        {
            if (!IsInstructionBoundary || Status != ProcessorExecutionStatus.Running)
            {
                throw new InvalidOperationException("Set registers at a running instruction boundary.");
            }

            _a = value.Accumulator;
            _x = value.X;
            _y = value.Y;
            _s = value.StackPointer;
            _d = value.DirectPage;
            _dbr = value.DataBank;
            _pbr = value.ProgramBank;
            _pc = value.ProgramCounter;
            _emulation = value.Emulation;
            SetStatus(value.Status);
        }
    }

    private bool AccumulatorIsByte => (_p & Accumulator8) != 0;
    private bool IndexIsByte => (_p & Index8) != 0;
    private uint ProgramAddress => ((uint)_pbr << 16) | _pc;
    private uint PriorProgramAddress => ((uint)_pbr << 16) | unchecked((ushort)(_pc - 1));
    private uint DataAddress => ((uint)_dbr << 16) | _operand;

    /// <summary>
    ///  Advances one PHI2 clock. Only VDA or VPA causes a bus call (WDC W65C816S data sheet, §§2.24, 7.5).
    /// </summary>
    internal void StepCycle()
    {
        CycleCount++;
        _fetchedOpcode = false;
        if (SampleSignals())
        {
            PrepareCycle(MicroStep.Idle);
            _stalled = PullsReadyLow;
            return;
        }

        MicroStep step = _nextStep == _stepCount ? MicroStep.Opcode : _program[_nextStep];
        if (_pendingBus)
        {
            if (_waitClocks != 0) { _waitClocks--; }
            if (_waitClocks != 0 || !Ready)
            {
                _stalled = true;
                return;
            }

            _pendingBus = false;
        }
        else
        {
            if (step == MicroStep.Opcode && Ready && CanTakeInterrupt)
            {
                StartHardwareInterrupt();
                step = MicroStep.DiscardOpcode;
            }

            PrepareCycle(step);
            if (!Ready)
            {
                _stalled = true;
                return;
            }

            if ((_access & W65C816BusAccess.OpcodeFetch) != 0)
            {
                BusResponse response = _rwbLow
                    ? _bus.Write(_busAddress, _access, _busValue)
                    : _bus.Read(_busAddress, _access, out _busValue);

                if (response.Ending != BusEnding.Acknowledged)
                {
                    throw new InvalidOperationException($"A W65C816 bus access cannot end in {response.Ending}.");
                }

                // The bus has been called once. Trace only the final clock as a transfer and defer CPU changes.
                if (response.WaitClocks != 0)
                {
                    _waitClocks = response.WaitClocks;
                    _pendingBus = _stalled = true;
                    return;
                }
            }
        }

        _stalled = false;
        CompleteCycle(step);
    }

    // WDC §7.10: entering emulation fixes the stack page and widths; selecting a byte index clears its high byte.
    private void SetStatus(byte value)
    {
        _p = value;
        if (_emulation)
        {
            _p |= Accumulator8 | Index8;
            SetStackPointer(_s);
        }

        if (IndexIsByte)
        {
            _x &= byte.MaxValue;
            _y &= byte.MaxValue;
        }
    }

    private void SetNz(ushort value, bool narrow)
    {
        _p &= unchecked((byte)~(Negative | Zero));
        if (narrow) { value &= byte.MaxValue; }
        if (value == 0) { _p |= Zero; }
        if ((value & (narrow ? 0x80 : 0x8000)) != 0) { _p |= Negative; }
    }

    private ushort AddStack(int offset) => _emulation && !_linearStack
        ? (ushort)(0x0100 | ((_s + offset) & byte.MaxValue))
        : unchecked((ushort)(_s + offset));

    private void SetStackPointer(ushort value) => _s = _emulation ? (ushort)(0x0100 | (value & byte.MaxValue)) : value;

    private void AdvanceProgram() => _pc = unchecked((ushort)(_pc + 1));
}
