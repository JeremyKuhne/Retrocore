// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips.Scsi;

/// <summary>
///  The NCR 5380 SCSI interface: eight registers through which a computer drives and reads a <see cref="ScsiBus"/>,
///  with the arbitration, the handshake of a DMA transfer and the interrupts done by the chip.
/// </summary>
/// <remarks>
///  <para>
///   Written: 0 output data, 1 initiator command, 2 mode, 3 target command, 4 select enable, and 5, 6 and 7, whose
///   writes start a DMA send, target receive and initiator receive. Read: 0 the bus's data, 1-3 as written with the
///   arbitration's state in register 1, 4 the bus's signals, 5 the rest of them and the chip's status, 6 the input
///   data, and 7, whose read clears the interrupt and the two errors [1].
///  </para>
///  <para>
///   In a DMA transfer as an initiator the chip acknowledges each byte itself. Receiving, it latches a byte as REQ
///   goes true, asserts ACK and requests a DMA cycle, and drops ACK once REQ is false and the byte is read with DACK.
///   Sending, it requests a cycle for each byte, asserts ACK once REQ is true and the byte is written, and drops it
///   with the next byte's cycle. So the last byte's ACK stays until the DMA mode bit is cleared or another byte is
///   written, and the target can't change the phase until then [1, section 10.5.2]. A computer that reads and writes
///   with DACK itself, as the Macintosh does, uses the same mode [1, section 10.4].
///  </para>
///  <para>
///   The chip has no clock, and its delays take no time here. BSY is false for a moment in every selection, between
///   the initiator's and the target's, which isn't the unexpected loss that the monitor busy bit looks for [1,
///   sections 6.3 and 6.7]; so it doesn't look while the chip asserts SEL. Not modeled: a DMA
///   transfer as a target, the block mode's READY and the EOP pin, as nothing here has a use for them; the end of DMA
///   bit is always 0. What the unused bits of register 3 read isn't documented; they read 0.
///  </para>
///  <para>
///   Reference: [1] <em>NCR 5380-53C80 SCSI Interface Chip Design Manual</em> (NCR, March 1986).
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Ncr5380 : IScsiDevice
{
    // The initiator command register, and its two bits that read as the arbitration's state.
    private const byte AssertReset = 0x80;
    private const byte TestMode = 0x40;
    private const byte ArbitrationInProgress = 0x40;
    private const byte LostArbitration = 0x20;
    private const byte AssertAcknowledge = 0x10;
    private const byte AssertBusy = 0x08;
    private const byte AssertSelect = 0x04;
    private const byte AssertAttention = 0x02;
    private const byte AssertData = 0x01;
    private const byte InitiatorReadable = 0x9F;

    // The mode register.
    private const byte TargetMode = 0x40;
    private const byte CheckParity = 0x20;
    private const byte InterruptParity = 0x10;
    private const byte MonitorBusy = 0x04;
    private const byte DmaMode = 0x02;
    private const byte Arbitrate = 0x01;

    // The target command register.
    private const byte TargetReadable = 0x0F;

    // The bus and status register.
    private const byte DmaRequestStatus = 0x40;
    private const byte ParityErrorStatus = 0x20;
    private const byte InterruptStatus = 0x10;
    private const byte PhaseMatchStatus = 0x08;
    private const byte BusyErrorStatus = 0x04;
    private const byte AttentionStatus = 0x02;
    private const byte AcknowledgeStatus = 0x01;

    private readonly ScsiBus _bus;
    private ScsiSignals _seen;
    private bool _wasSelected;
    private byte _initiatorCommand;
    private byte _mode;
    private byte _targetCommand;
    private byte _selectEnable;
    private byte _output;
    private byte _input;
    private bool _isArbitrating;
    private bool _hasLost;
    private bool _hasParityError;
    private bool _hasBusyError;
    private bool _isSending;
    private bool _isReceiving;
    private bool _acknowledges;

    // Sending, the output register has a byte the target hasn't taken; receiving, the input register has one the
    // computer hasn't read.
    private bool _isFull;

    /// <summary>
    ///  Creates the chip, reset, on a bus.
    /// </summary>
    /// <param name="bus">The bus.</param>
    public Ncr5380(ScsiBus bus)
    {
        ArgumentNullException.ThrowIfNull(bus);
        _bus = bus;
        bus.Add(this);
    }

    /// <summary>
    ///  Gets whether the IRQ pin is asserted.
    /// </summary>
    public bool InterruptRequest { get; private set; }

    /// <summary>
    ///  Gets whether the DRQ pin is asserted: a byte is ready to be read, or wanted, with DACK.
    /// </summary>
    public bool DmaRequest =>
        (_isReceiving && _isFull)
            || (_isSending && !_isFull && !(_acknowledges && (_bus.Signals & ScsiSignals.Request) != 0));

    /// <inheritdoc/>
    public ScsiSignals Signals
    {
        get
        {
            if ((_initiatorCommand & TestMode) != 0) { return ScsiSignals.None; }
            ScsiSignals signals = ScsiSignals.None;
            if ((_initiatorCommand & AssertReset) != 0) { signals |= ScsiSignals.Reset; }
            if ((_initiatorCommand & AssertBusy) != 0 || HoldsArbitration) { signals |= ScsiSignals.Busy; }
            if ((_initiatorCommand & AssertSelect) != 0) { signals |= ScsiSignals.Select; }

            // The target command register's bits are the signals' own. An error of BSY takes them off the bus.
            if (IsTarget)
            {
                return _hasBusyError ? signals : signals | (ScsiSignals)(_targetCommand & TargetReadable);
            }

            if ((_initiatorCommand & AssertAttention) != 0) { signals |= ScsiSignals.Attention; }
            if ((_initiatorCommand & AssertAcknowledge) != 0 || _acknowledges) { signals |= ScsiSignals.Acknowledge; }
            return signals;
        }
    }

    /// <inheritdoc/>
    public byte? Data
    {
        get
        {
            if ((_initiatorCommand & TestMode) != 0) { return null; }
            if (HoldsArbitration) { return _output; }
            bool drives = (_initiatorCommand & AssertData) != 0
                && (IsTarget || (IsPhaseMatched && (_bus.Signals & ScsiSignals.Input) == 0));

            return drives ? _output : null;
        }
    }

    private bool IsTarget => (_mode & TargetMode) != 0;

    private bool HoldsArbitration => _isArbitrating && !_hasLost;

    private bool IsPhaseMatched =>
        (_bus.Signals & ScsiSignals.Phase) == ((ScsiSignals)_targetCommand & ScsiSignals.Phase);

    // Whether the data lines have even parity, as undriven ones do.
    private bool HasBadParity => !_bus.IsDataDriven;

    /// <summary>
    ///  Resets the chip, as its RESET pin does, which clears its registers and lets go of the bus.
    /// </summary>
    public void Reset()
    {
        ClearRegisters();
        _initiatorCommand = 0;
        InterruptRequest = false;
        _bus.Update();
    }

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">The register, 0-7.</param>
    /// <returns>Its value.</returns>
    public byte Read(int register)
    {
        byte value = Peek(register);
        switch (register & 7)
        {
            case 0:
                LatchParity();
                break;
            case 7:
                _hasParityError = false;
                _hasBusyError = false;
                InterruptRequest = false;

                // A monitored BSY that is still false sets its latch again.
                CheckBusy();
                _bus.Update();
                break;
        }

        return value;
    }

    /// <summary>
    ///  Gets what a register would read, without the read's effects.
    /// </summary>
    /// <param name="register">The register, 0-7.</param>
    /// <returns>Its value.</returns>
    public byte Peek(int register)
    {
        ScsiSignals signals = _bus.Signals;
        return (register & 7) switch
        {
            0 => _bus.Data,
            1 => (byte)((_initiatorCommand & InitiatorReadable)
                    | (_isArbitrating ? ArbitrationInProgress : 0)
                    | (_hasLost ? LostArbitration : 0)),
            2 => _mode,
            3 => _targetCommand,
            4 => BusStatus,
            5 => (byte)((DmaRequest ? DmaRequestStatus : 0)
                    | (_hasParityError ? ParityErrorStatus : 0)
                    | (InterruptRequest ? InterruptStatus : 0)
                    | (IsPhaseMatched ? PhaseMatchStatus : 0)
                    | (_hasBusyError ? BusyErrorStatus : 0)
                    | ((signals & ScsiSignals.Attention) != 0 ? AttentionStatus : 0)
                    | ((signals & ScsiSignals.Acknowledge) != 0 ? AcknowledgeStatus : 0)),
            6 => _input,

            // Reading 7 has only effects, and the documents don't say what it gives.
            _ => 0
        };
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register, 0-7.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        switch (register & 7)
        {
            case 0:
                _output = value;
                break;
            case 1:
                _initiatorCommand = value;
                break;
            case 2:
                WriteMode(value);
                break;
            case 3:
                _targetCommand = (byte)(value & TargetReadable);
                break;
            case 4:
                _selectEnable = value;
                break;
            case 5:
                StartDma(sends: true, receives: false);
                break;
            case 7:
                StartDma(sends: false, receives: !IsTarget);
                break;
        }

        // The chip answers what the bus is with the new value on it.
        _bus.Update();
        Answer();
        _bus.Update();
    }

    /// <summary>
    ///  Reads the input data register with DACK, as a DMA cycle does.
    /// </summary>
    /// <returns>The byte.</returns>
    public byte ReadDma()
    {
        byte value = _input;
        if (_isReceiving)
        {
            _isFull = false;
            Answer();
            _bus.Update();
        }

        return value;
    }

    /// <summary>
    ///  Writes the output data register with DACK, as a DMA cycle does.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void WriteDma(byte value)
    {
        _output = value;
        if (_isSending)
        {
            // The cycle ends the last byte's ACK, which the target must see before this byte's.
            _acknowledges = false;
            _bus.Update();
            _isFull = true;
            Answer();
        }

        _bus.Update();
    }

    /// <inheritdoc/>
    public void BusChanged(ScsiBus bus)
    {
        ScsiSignals signals = _bus.Signals;
        ScsiSignals risen = signals & ~_seen;
        _seen = signals;
        if ((risen & ScsiSignals.Reset) != 0)
        {
            // The interrupt and the ASSERT RST bit are what a bus reset leaves.
            byte asserted = (byte)(_initiatorCommand & AssertReset);
            ClearRegisters();
            _initiatorCommand = asserted;
            InterruptRequest = true;
            return;
        }

        if ((_mode & DmaMode) != 0 && (risen & ScsiSignals.Request) != 0 && !IsPhaseMatched)
        {
            InterruptRequest = true;
        }

        Answer();
    }

    private byte BusStatus
    {
        get
        {
            ScsiSignals signals = _bus.Signals;
            int status = 0;
            if ((signals & ScsiSignals.Reset) != 0) { status |= 0x80; }
            if ((signals & ScsiSignals.Busy) != 0) { status |= 0x40; }
            if ((signals & ScsiSignals.Request) != 0) { status |= 0x20; }
            if ((signals & ScsiSignals.Message) != 0) { status |= 0x10; }
            if ((signals & ScsiSignals.Control) != 0) { status |= 0x08; }
            if ((signals & ScsiSignals.Input) != 0) { status |= 0x04; }
            if ((signals & ScsiSignals.Select) != 0) { status |= 0x02; }

            // Odd parity: the parity line is true where an even number of the data lines are.
            if (_bus.IsDataDriven && (BitOperations.PopCount(_bus.Data) & 1) == 0) { status |= 0x01; }
            return (byte)status;
        }
    }

    // Clears what a bus reset clears besides the initiator command register.
    private void ClearRegisters()
    {
        _mode = 0;
        _targetCommand = 0;
        _selectEnable = 0;
        _output = 0;
        _input = 0;
        _isArbitrating = false;
        _hasLost = false;
        _hasParityError = false;
        _hasBusyError = false;
        StopDma();
    }

    private void WriteMode(byte value)
    {
        // BSY must be true for the DMA mode bit to be set.
        if ((_mode & DmaMode) == 0 && (_bus.Signals & ScsiSignals.Busy) == 0) { value &= unchecked((byte)~DmaMode); }
        _mode = value;
        if ((value & DmaMode) == 0) { StopDma(); }
        if ((value & Arbitrate) == 0)
        {
            _isArbitrating = false;
            _hasLost = false;
        }
    }

    private void StartDma(bool sends, bool receives)
    {
        if ((_mode & DmaMode) == 0 || IsTarget) { return; }
        _isSending = sends;
        _isReceiving = receives;
        _isFull = false;
    }

    private void StopDma()
    {
        _isSending = false;
        _isReceiving = false;
        _isFull = false;
        _acknowledges = false;
    }

    private void LatchParity()
    {
        if ((_mode & CheckParity) == 0 || !HasBadParity) { return; }
        _hasParityError = true;
        if ((_mode & InterruptParity) != 0) { InterruptRequest = true; }
    }

    private void CheckBusy()
    {
        if ((_mode & MonitorBusy) == 0
            || (_bus.Signals & ScsiSignals.Busy) != 0
            || (_initiatorCommand & AssertSelect) != 0)
        {
            return;
        }

        // The initiator command register's low six bits and the DMA mode go with BSY.
        _hasBusyError = true;
        InterruptRequest = true;
        _initiatorCommand &= AssertReset | TestMode;
        _mode &= unchecked((byte)~DmaMode);
        StopDma();
    }

    // Interrupts as a selection of an enabled ID begins.
    private void CheckSelection()
    {
        bool isSelected = (_bus.Signals & (ScsiSignals.Select | ScsiSignals.Busy)) == ScsiSignals.Select
            && (_bus.Data & _selectEnable) != 0;

        if (isSelected && !_wasSelected)
        {
            InterruptRequest = true;
            LatchParity();
        }

        _wasSelected = isSelected;
    }

    // Takes the arbitration and the DMA transfer as far as the bus lets them go.
    private void Answer()
    {
        ScsiSignals signals = _bus.Signals;
        CheckBusy();
        CheckSelection();
        if ((_mode & Arbitrate) != 0)
        {
            if (!_isArbitrating)
            {
                _isArbitrating = (signals & (ScsiSignals.Busy | ScsiSignals.Select)) == 0;
            }
            else if ((signals & ScsiSignals.Select) != 0 && (_initiatorCommand & AssertSelect) == 0)
            {
                _hasLost = true;
            }
        }

        if (!_isSending && !_isReceiving) { return; }
        bool requested = (signals & ScsiSignals.Request) != 0;
        if (!requested)
        {
            if (_isReceiving && !_isFull) { _acknowledges = false; }
            return;
        }

        // A request in another phase isn't answered, and one that is answered is over only once it falls.
        if (_acknowledges || !IsPhaseMatched || _isFull == _isReceiving) { return; }
        if (_isReceiving)
        {
            _input = _bus.Data;
            LatchParity();
        }

        _isFull = _isReceiving;
        _acknowledges = true;
    }
}
