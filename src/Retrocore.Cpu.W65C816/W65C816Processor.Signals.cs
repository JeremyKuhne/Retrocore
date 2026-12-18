// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    /// <summary>
    ///  Gets or sets whether IRQB is low. IRQ is level-sensitive at the next instruction or block-byte boundary.
    /// </summary>
    internal bool IrqAsserted
    {
        get => _state.IrqAsserted;
        set => _state.IrqAsserted = value;
    }

    /// <summary>
    ///  Gets or sets whether NMIB is low. A falling edge sampled on a clock latches an NMI.
    /// </summary>
    internal bool NmiAsserted
    {
        get => _state.NmiAsserted;
        set => _state.NmiAsserted = value;
    }

    /// <summary>
    ///  Gets or sets whether RESB is low. Reset must be asserted for at least two clocks before release.
    /// </summary>
    internal bool ResetAsserted
    {
        get => _state.ResetAsserted;
        set => _state.ResetAsserted = value;
    }

    /// <summary>
    ///  Gets the execution status. External RDY or a bus wait does not change it.
    /// </summary>
    internal ProcessorExecutionStatus Status => _state.Status;

    /// <summary>
    ///  Gets whether the processor is pulling RDY low during WAI, separately from the external RDY input.
    /// </summary>
    internal bool PullsReadyLow => Status == ProcessorExecutionStatus.Waiting;

    private bool InterruptRequested => _state.NmiPending || IrqAsserted;
    private bool IrqEligible => IrqAsserted && (_state.P & InterruptDisable) == 0;
    private bool CanTakeInterrupt => _state.NmiPending || _state.WakeIrqPending || IrqEligible;

    // Sample at PHI2 clock granularity. True means the sequencer remains idle on this clock.
    private bool SampleSignals()
    {
        if (ResetAsserted)
        {
            if (_state.ResetClocks == 0)
            {
                _state.Sequence = W65C816Sequence.Reset;
                _state.NextStep = _state.StepCount = 0;
                _state.PendingBus = false;
                _state.WaitClocks = 0;
                _state.LinearStack = false;
                _state.NmiPending = false;
                _state.WakeIrqPending = false;
                _state.WakeClocks = 0;
                _state.Status = ProcessorExecutionStatus.Running;
                _state.Emulation = true;
                _state.D = 0;
                _state.Dbr = _state.Pbr = 0;
                SetStatus((byte)((_state.P | InterruptDisable) & ~Decimal));
            }

            if (_state.ResetClocks < 2) { _state.ResetClocks++; }
            _state.PreviousNmi = NmiAsserted;
            return true;
        }

        if (_state.ResetClocks != 0)
        {
            if (_state.ResetClocks < 2)
            {
                throw new InvalidOperationException("RESB must be asserted for at least two clocks.");
            }

            _state.ResetClocks = 0;
            _state.Vector = 0xFFFC;
            AddSteps(
                MicroStep.DiscardOpcode, MicroStep.Idle,
                MicroStep.ResetStackRead, MicroStep.ResetStackRead, MicroStep.ResetStackRead,
                MicroStep.VectorLow, MicroStep.VectorHigh);
        }

        _state.NmiPending |= NmiAsserted && !_state.PreviousNmi;
        _state.PreviousNmi = NmiAsserted;
        if (Status == ProcessorExecutionStatus.Waiting)
        {
            // WDC Table 5-7, 19d and note 9: hold cycle 2 for two wake clocks before internal cycle 3.
            if (_state.WakeClocks < 2)
            {
                if (_state.WakeClocks != 0) { _state.WakeClocks++; }
                else if (InterruptRequested) { BeginWakeDelay(); }

                return true;
            }

            _state.WakeClocks = 0;
            _state.Status = ProcessorExecutionStatus.Running;
            _state.Sequence = W65C816Sequence.Wake;
            _state.NextStep = _state.StepCount = 0;
            AddSteps(MicroStep.Idle);
        }

        return Status != ProcessorExecutionStatus.Running;
    }

    private void BeginWakeDelay()
    {
        _state.WakeIrqPending = IrqEligible;
        _state.WakeClocks = 1;
    }

    private void StartHardwareInterrupt()
    {
        _state.Sequence = W65C816Sequence.Interrupt;
        _state.Vector = (_state.NmiPending, _state.Emulation) switch
        {
            (true, true) => 0xFFFA,
            (true, false) => 0xFFEA,
            (false, true) => 0xFFFE,
            _ => 0xFFEE
        };

        _state.NmiPending = false;
        _state.WakeIrqPending = false;
        _state.LinearStack = false;
        _state.NextStep = _state.StepCount = 0;
        AddSteps(MicroStep.DiscardOpcode, MicroStep.Idle);
        if (!_state.Emulation) { AddSteps(MicroStep.PushProgramBank); }
        AddSteps(
            MicroStep.PushProgramHigh, MicroStep.PushProgramLow, MicroStep.PushHardwareStatus,
            MicroStep.VectorLow, MicroStep.VectorHigh);
    }
}
