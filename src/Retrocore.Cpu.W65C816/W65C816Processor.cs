// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;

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
    private ExecutionState _state = new()
    {
        S = 0x01FF,
        P = Accumulator8 | Index8 | InterruptDisable,
        Emulation = true,
        Ready = true
    };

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
    ///  Captures the CPU state, including in-flight clocks, ready and interrupt latches, and the last cycle.
    ///  The caller must capture bus memory and device state separately.
    /// </summary>
    /// <returns>The CPU state at the current clock boundary.</returns>
    internal Snapshot CaptureState() => new(this);

    /// <summary>
    ///  Restores CPU state without accessing the bus. Restore any associated bus state before advancing again.
    /// </summary>
    /// <param name="snapshot">A previously captured snapshot.</param>
    /// <exception cref="ArgumentException">The snapshot was not captured from a processor.</exception>
    internal void RestoreState(in Snapshot snapshot) => Snapshot.Restore(in snapshot, this);

    /// <summary>
    ///  Gets or sets the externally driven RDY level sampled by the next clock.
    /// </summary>
    internal bool Ready
    {
        get => _state.Ready;
        set => _state.Ready = value;
    }

    /// <summary>
    ///  Gets the elapsed PHI2 clocks, including holds.
    /// </summary>
    internal ulong CycleCount => _state.CycleCount;

    /// <summary>
    ///  Gets whether the last clock fetched an opcode for execution, not a discarded interrupt or reset read.
    /// </summary>
    internal bool FetchedOpcode => _state.FetchedOpcode;

    /// <summary>
    ///  Gets whether the last clock started an instruction rather than refetching the same block move opcode.
    /// </summary>
    internal bool StartedInstruction => _state.StartedInstruction;

    /// <summary>
    ///  Gets the sequence currently running or most recently completed.
    /// </summary>
    internal W65C816Sequence Sequence => _state.Sequence;

    /// <summary>
    ///  Gets whether a fetched instruction has clocks left, excluding a held initial fetch or a WAI wake clock.
    /// </summary>
    internal bool InInstruction => Sequence == W65C816Sequence.Instruction && _state.NextStep < _state.StepCount;

    /// <summary>
    ///  Gets whether hardware interrupt entry still has clocks to complete.
    /// </summary>
    internal bool IsTakingInterrupt => Sequence == W65C816Sequence.Interrupt && _state.NextStep < _state.StepCount;

    /// <summary>
    ///  Gets whether no instruction, interrupt, reset or bus completion is in progress.
    /// </summary>
    internal bool IsInstructionBoundary => _state.NextStep == _state.StepCount && !_state.PendingBus && _state.ResetClocks == 0;

    /// <summary>
    ///  Gets the last clock's bus activity. Only a clock that VDA or VPA qualifies, and that neither RDY nor a wait
    ///  clock held, moves memory; the others report <see cref="BusOperation.None"/> with the address they drove.
    /// </summary>
    internal ProcessorCycle LastCycle =>
        Cycle(CycleCount, _state.BusAddress, _state.BusValue, _state.Access, _state.RwbLow, _state.Stalled);

    /// <summary>
    ///  Gets the address the last clock drove, qualified or not.
    /// </summary>
    internal uint LastAddress => _state.BusAddress;

    /// <summary>
    ///  Gets the byte the last clock moved or drove, 0 if it did neither.
    /// </summary>
    internal byte LastValue => _state.BusValue;

    /// <summary>
    ///  Gets whether the last clock was one of an instruction's or an interrupt's or reset's sequence, held by nothing.
    /// </summary>
    internal bool LastClockRan => !_state.Stalled && _state.HeldClock != _state.CycleCount;

    /// <summary>
    ///  Gets the sideband the last clock drove, qualified or not.
    /// </summary>
    internal W65C816BusAccess LastAccess => _state.Access;

    /// <summary>
    ///  Gets whether the last clock drove RWB low (the write level), even if it moved nothing.
    /// </summary>
    internal bool LastRwbLow => _state.RwbLow;

    /// <summary>
    ///  Gets the current register values or sets them at a running instruction boundary.
    /// </summary>
    internal W65C816Registers Registers
    {
        get => new(_state.A, _state.X, _state.Y, _state.S, _state.D, _state.Dbr, _state.Pbr, _state.Pc, _state.P, _state.Emulation);
        set
        {
            if (!IsInstructionBoundary || Status != ProcessorExecutionStatus.Running)
            {
                throw new InvalidOperationException("Set registers at a running instruction boundary.");
            }

            _state.A = value.Accumulator;
            _state.X = value.X;
            _state.Y = value.Y;
            _state.S = value.StackPointer;
            _state.D = value.DirectPage;
            _state.Dbr = value.DataBank;
            _state.Pbr = value.ProgramBank;
            _state.Pc = value.ProgramCounter;
            _state.Emulation = value.Emulation;
            SetStatus(value.Status);
        }
    }

    /// <summary>
    ///  Describes a clock from its pins: VDA or VPA qualifies a transfer, RWB gives its direction, and a held clock
    ///  moves nothing (WDC W65C816S data sheet, §§2.24, 7.5).
    /// </summary>
    /// <param name="number">The one-based clock number.</param>
    /// <param name="address">The 24-bit address driven, qualified or not.</param>
    /// <param name="value">The data bus value.</param>
    /// <param name="access">The asserted sideband.</param>
    /// <param name="rwbLow">Whether RWB is low.</param>
    /// <param name="stalled">Whether RDY or a wait clock held the clock.</param>
    /// <returns>The cycle.</returns>
    internal static ProcessorCycle Cycle(
        ulong number, uint address, byte value, W65C816BusAccess access, bool rwbLow, bool stalled)
    {
        W65C816BusAccess qualifier = access & W65C816BusAccess.OpcodeFetch;
        bool moved = !stalled && qualifier != W65C816BusAccess.None;
        return new()
        {
            Number = number,
            Address = address,
            Value = value,
            Operation = !moved ? BusOperation.None : rwbLow ? BusOperation.Write : BusOperation.Read,
            IsOpcodeFetch = moved && !rwbLow && qualifier == W65C816BusAccess.OpcodeFetch,
            IsStalled = stalled
        };
    }

    private bool AccumulatorIsByte => (_state.P & Accumulator8) != 0;
    private bool IndexIsByte => (_state.P & Index8) != 0;
    private uint ProgramAddress => ((uint)_state.Pbr << 16) | _state.Pc;
    private uint PriorProgramAddress => ((uint)_state.Pbr << 16) | unchecked((ushort)(_state.Pc - 1));
    private uint DataAddress => ((uint)_state.Dbr << 16) | _state.Operand;

    /// <summary>
    ///  Advances one PHI2 clock. Only VDA or VPA causes a bus call (WDC W65C816S data sheet, §§2.24, 7.5).
    /// </summary>
    internal void StepCycle()
    {
        _state.CycleCount++;
        _state.FetchedOpcode = false;
        _state.StartedInstruction = false;
        if (!_state.ResetAsserted && _state.ResetClocks == 0 && _state.Status == ProcessorExecutionStatus.Running)
        {
            if (_state.NmiAsserted != _state.PreviousNmi)
            {
                _state.NmiPending |= _state.NmiAsserted;
                _state.PreviousNmi = _state.NmiAsserted;
            }
        }
        else if (SampleSignals())
        {
            PrepareCycle(MicroStep.Idle);
            _state.Stalled = PullsReadyLow;
            _state.HeldClock = _state.CycleCount;
            return;
        }

        MicroStep step = _state.NextStep == _state.StepCount ? MicroStep.Opcode : _state.Program[_state.NextStep];
        if (_state.PendingBus)
        {
            if (_state.WaitClocks != 0) { _state.WaitClocks--; }
            if (_state.WaitClocks != 0 || !Ready)
            {
                _state.Stalled = true;
                return;
            }

            _state.PendingBus = false;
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
                _state.Stalled = true;
                return;
            }

            if ((_state.Access & W65C816BusAccess.OpcodeFetch) != 0)
            {
                BusResponse response = _state.RwbLow
                    ? _bus.Write(_state.BusAddress, _state.Access, _state.BusValue)
                    : _bus.Read(_state.BusAddress, _state.Access, out _state.BusValue);

                if (response.Ending != BusEnding.Acknowledged)
                {
                    ThrowInvalidBusEnding(response.Ending);
                }

                // The bus has been called once. Trace only the final clock as a transfer and defer CPU changes.
                if (response.WaitClocks != 0)
                {
                    _state.WaitClocks = response.WaitClocks;
                    _state.PendingBus = _state.Stalled = true;
                    return;
                }
            }
        }

        _state.Stalled = false;
        CompleteCycle(step);
    }

    // WDC §7.10: entering emulation fixes the stack page and widths; selecting a byte index clears its high byte.
    private void SetStatus(byte value)
    {
        _state.P = value;
        if (_state.Emulation)
        {
            _state.P |= Accumulator8 | Index8;
            SetStackPointer(_state.S);
        }

        if (IndexIsByte)
        {
            _state.X &= byte.MaxValue;
            _state.Y &= byte.MaxValue;
        }
    }

    private void SetNz(ushort value, bool narrow)
    {
        _state.P &= unchecked((byte)~(Negative | Zero));
        if (narrow) { value &= byte.MaxValue; }
        if (value == 0) { _state.P |= Zero; }
        if ((value & (narrow ? 0x80 : 0x8000)) != 0) { _state.P |= Negative; }
    }

    private ushort AddStack(int offset) => _state.Emulation && !_state.LinearStack
        ? (ushort)(0x0100 | ((_state.S + offset) & byte.MaxValue))
        : unchecked((ushort)(_state.S + offset));

    private void SetStackPointer(ushort value) => _state.S = _state.Emulation ? (ushort)(0x0100 | (value & byte.MaxValue)) : value;

    private void AdvanceProgram() => _state.Pc = unchecked((ushort)(_state.Pc + 1));

    [DoesNotReturn]
    private static void ThrowInvalidBusEnding(BusEnding ending) =>
        throw new InvalidOperationException($"A W65C816 bus access cannot end in {ending}.");
}
