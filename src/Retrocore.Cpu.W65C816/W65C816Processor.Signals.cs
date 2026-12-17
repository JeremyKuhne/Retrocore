// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    private bool _previousNmi;
    private bool _nmiPending;
    private bool _wakeIrqPending;
    private byte _wakeClocks;
    private byte _resetClocks;

    /// <summary>
    ///  Gets or sets whether IRQB is low. IRQ is level-sensitive at the next instruction or block-byte boundary.
    /// </summary>
    internal bool IrqAsserted { get; set; }

    /// <summary>
    ///  Gets or sets whether NMIB is low. A falling edge sampled on a clock latches an NMI.
    /// </summary>
    internal bool NmiAsserted { get; set; }

    /// <summary>
    ///  Gets or sets whether RESB is low. Reset must be asserted for at least two clocks before release.
    /// </summary>
    internal bool ResetAsserted { get; set; }

    /// <summary>
    ///  Gets the execution status. External RDY or a bus wait does not change it.
    /// </summary>
    internal ProcessorExecutionStatus Status { get; private set; }

    /// <summary>
    ///  Gets whether the processor is pulling RDY low during WAI, separately from the external RDY input.
    /// </summary>
    internal bool PullsReadyLow => Status == ProcessorExecutionStatus.Waiting;

    private bool InterruptRequested => _nmiPending || IrqAsserted;
    private bool IrqEligible => IrqAsserted && (_p & InterruptDisable) == 0;
    private bool CanTakeInterrupt => _nmiPending || _wakeIrqPending || IrqEligible;

    // Sample at PHI2 clock granularity. True means the sequencer remains idle on this clock.
    private bool SampleSignals()
    {
        if (ResetAsserted)
        {
            if (_resetClocks == 0)
            {
                _nextStep = _stepCount = 0;
                _pendingBus = false;
                _waitClocks = 0;
                _linearStack = false;
                _nmiPending = false;
                _wakeIrqPending = false;
                _wakeClocks = 0;
                Status = ProcessorExecutionStatus.Running;
                _emulation = true;
                _d = 0;
                _dbr = _pbr = 0;
                SetStatus((byte)((_p | InterruptDisable) & ~Decimal));
            }

            if (_resetClocks < 2) { _resetClocks++; }
            _previousNmi = NmiAsserted;
            return true;
        }

        if (_resetClocks != 0)
        {
            if (_resetClocks < 2)
            {
                throw new InvalidOperationException("RESB must be asserted for at least two clocks.");
            }

            _resetClocks = 0;
            _vector = 0xFFFC;
            AddSteps(
                MicroStep.DiscardOpcode, MicroStep.Idle,
                MicroStep.ResetStackRead, MicroStep.ResetStackRead, MicroStep.ResetStackRead,
                MicroStep.VectorLow, MicroStep.VectorHigh);
        }

        _nmiPending |= NmiAsserted && !_previousNmi;
        _previousNmi = NmiAsserted;
        if (Status == ProcessorExecutionStatus.Waiting)
        {
            // WDC Table 5-7, 19d and note 9: hold cycle 2 for two wake clocks before internal cycle 3.
            if (_wakeClocks < 2)
            {
                if (_wakeClocks != 0) { _wakeClocks++; }
                else if (InterruptRequested) { BeginWakeDelay(); }

                return true;
            }

            _wakeClocks = 0;
            Status = ProcessorExecutionStatus.Running;
            _nextStep = _stepCount = 0;
            AddSteps(MicroStep.Idle);
        }

        return Status != ProcessorExecutionStatus.Running;
    }

    private void BeginWakeDelay()
    {
        _wakeIrqPending = IrqEligible;
        _wakeClocks = 1;
    }

    private void StartHardwareInterrupt()
    {
        _vector = (_nmiPending, _emulation) switch
        {
            (true, true) => 0xFFFA,
            (true, false) => 0xFFEA,
            (false, true) => 0xFFFE,
            _ => 0xFFEE
        };

        _nmiPending = false;
        _wakeIrqPending = false;
        _linearStack = false;
        _nextStep = _stepCount = 0;
        AddSteps(MicroStep.DiscardOpcode, MicroStep.Idle);
        if (!_emulation) { AddSteps(MicroStep.PushProgramBank); }
        AddSteps(
            MicroStep.PushProgramHigh, MicroStep.PushProgramLow, MicroStep.PushHardwareStatus,
            MicroStep.VectorLow, MicroStep.VectorHigh);
    }
}
