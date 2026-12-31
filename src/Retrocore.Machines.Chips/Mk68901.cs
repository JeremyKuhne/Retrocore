// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A MK68901 multi-function peripheral: eight interrupt and I/O lines, an interrupt controller of 16 channels, four
///  timers and a serial port.
/// </summary>
/// <remarks>
///  <para>
///   Written from the SGS-Thomson MK68901 data sheet (December 1988). "The model's reading" marks what it leaves open.
///  </para>
///  <para>
///   Time is counted in cycles of the timer clock (XTAL1, 2.4576 MHz in the Atari ST): <see cref="Advance"/> runs any
///   number of them at once, and <see cref="ClocksToNextEvent"/> says how many may pass before an interrupt or the
///   transmitter's next step. The serial port's clocks, RC and TC, are taken to be timer D's output, as the Atari ST
///   wires them.
///  </para>
///  <para>
///   The serial port carries whole characters, as <see cref="ISerialLine"/> has it: each leaves
///   <see cref="Transmitted"/> as its last stop bit ends, and arrives through <see cref="Receive"/> without parity or
///   framing errors, so those flags and character in progress never set. The synchronous format isn't modelled: with it
///   selected the transmitter holds its characters and the receiver takes none. Two
///   delays of a clock aren't modelled either: before a read can clear an underrun, and after the transmitter's
///   enabling before it can be told to send a break.
///  </para>
///  <para>
///   The chip is taken to be alone or first on its interrupt daisy chain (IEI low). RR and TR, which would ask a DMA
///   controller for transfers, are not modelled.
///  </para>
/// </remarks>
public sealed partial class Mk68901
{
    // The registers, by the number on A5 to A1 (figure 4).
    private const int GeneralPurposeData = 0x00;
    private const int ActiveEdge = 0x01;
    private const int DataDirection = 0x02;
    private const int InterruptEnableA = 0x03;
    private const int InterruptEnableB = 0x04;
    private const int InterruptPendingA = 0x05;
    private const int InterruptPendingB = 0x06;
    private const int InterruptInServiceA = 0x07;
    private const int InterruptInServiceB = 0x08;
    private const int InterruptMaskA = 0x09;
    private const int InterruptMaskB = 0x0A;
    private const int Vector = 0x0B;
    private const int TimerAControl = 0x0C;
    private const int TimerBControl = 0x0D;
    private const int TimersCAndDControl = 0x0E;
    private const int TimerAData = 0x0F;
    private const int TimerBData = 0x10;
    private const int TimerCData = 0x11;
    private const int TimerDData = 0x12;
    private const int SyncCharacter = 0x13;
    private const int UsartControl = 0x14;
    private const int ReceiverStatus = 0x15;
    private const int TransmitterStatus = 0x16;
    private const int UsartData = 0x17;

    // The interrupt channels but the lines' (figure 9). A channel's number is also its priority, highest last.
    private const int TimerDChannel = 4;
    private const int TimerCChannel = 5;
    private const int TimerBChannel = 8;
    private const int TransmitErrorChannel = 9;
    private const int TransmitEmptyChannel = 10;
    private const int ReceiveErrorChannel = 11;
    private const int ReceiveFullChannel = 12;
    private const int TimerAChannel = 13;

    // The vector register's S bit: software, rather than automatic, end of interrupt.
    private const byte SoftwareEndOfInterrupt = 0x08;

    // The lines whose edge bits and channels the timers' inputs share.
    private const int TimerALine = 4;
    private const int TimerBLine = 3;

    private static ReadOnlySpan<byte> LineChannels => [0, 1, 2, 3, 6, 7, 14, 15];

    private byte _data;
    private byte _activeEdge;
    private byte _direction;
    private byte _inputs;
    private byte _vector;

    // The interrupt registers, a bit for each channel: A in the high byte, B in the low.
    private int _enabled;
    private int _pending;
    private int _inService;
    private int _mask;
    private int _delayed;

    // What the edge detectors last saw: a bit falls at a line's active edge.
    private int _edges;

    /// <summary>
    ///  Creates the chip, reset, with its timers' data registers and counters 0.
    /// </summary>
    public Mk68901()
    {
        _timers = [_timerA, _timerB, _timerC, _timerD];
        Reset();
    }

    /// <summary>
    ///  Gets or sets the levels on lines I7 to I0 from outside, which count for the lines the chip doesn't drive.
    /// </summary>
    public byte Inputs
    {
        get => _inputs;
        set
        {
            _inputs = value;
            DetectEdges();
        }
    }

    /// <summary>
    ///  Gets the levels on lines I7 to I0: the data register's for outputs, <see cref="Inputs"/> for the rest.
    /// </summary>
    public byte Lines => (byte)((_data & _direction) | (_inputs & ~_direction));

    /// <summary>
    ///  Gets whether INTR is asserted: an enabled channel that is pending and not masked has a higher priority than
    ///  every channel in service.
    /// </summary>
    public bool InterruptRequest => RequestingChannel >= 0;

    private int RequestingChannel
    {
        get
        {
            // The highest bit set has the highest priority; -1 is none.
            int channel = BitOperations.Log2((uint)(((_pending & _mask & ~_delayed) << 1) | 1)) - 1;
            int served = BitOperations.Log2((uint)((_inService << 1) | 1)) - 1;
            return channel > served ? channel : -1;
        }
    }

    /// <summary>
    ///  Acknowledges the interrupt (IACK): the requesting channel is no longer pending, and with the vector register's
    ///  S bit set it is in service until software clears its in-service bit.
    /// </summary>
    /// <param name="vector">The vector: the vector register's upper four bits, and the channel's number.</param>
    /// <returns>
    ///  Whether the chip answered. With nothing to acknowledge it drives neither the vector nor DTACK.
    /// </returns>
    public bool TryAcknowledge(out byte vector)
    {
        int channel = RequestingChannel;
        if (channel < 0)
        {
            vector = 0;
            return false;
        }

        _pending &= ~(1 << channel);
        if ((_vector & SoftwareEndOfInterrupt) != 0)
        {
            _inService |= 1 << channel;
        }

        vector = (byte)((_vector & 0xF0) | channel);
        return true;
    }

    /// <summary>
    ///  Reads a register, with the read's effects on the serial port's status.
    /// </summary>
    /// <param name="register">The register: the address lines A5 to A1.</param>
    /// <returns>The value.</returns>
    public byte Read(int register)
    {
        byte value = Peek(register);
        switch (register & 0x1F)
        {
            case ReceiverStatus:
                AfterReceiverStatusRead();
                break;
            case TransmitterStatus:
                _transmitterStatus &= unchecked((byte)~Underrun);
                break;
            case UsartData:
                AfterReceiveBufferRead();
                break;
        }

        return value;
    }

    /// <summary>
    ///  Reads a register without effects.
    /// </summary>
    /// <param name="register">The register: the address lines A5 to A1.</param>
    /// <returns>
    ///  The value. Bits that hold nothing read 0, and so, in the model's reading, do the timers' output reset bits. The
    ///  data sheet gives numbers above $17 no register: they read $FF, in the model's reading.
    /// </returns>
    public byte Peek(int register) => (register & 0x1F) switch
    {
        GeneralPurposeData => Lines,
        ActiveEdge => _activeEdge,
        DataDirection => _direction,
        InterruptEnableA => (byte)(_enabled >> 8),
        InterruptEnableB => (byte)_enabled,
        InterruptPendingA => (byte)(_pending >> 8),
        InterruptPendingB => (byte)_pending,
        InterruptInServiceA => (byte)(_inService >> 8),
        InterruptInServiceB => (byte)_inService,
        InterruptMaskA => (byte)(_mask >> 8),
        InterruptMaskB => (byte)_mask,
        Vector => _vector,
        TimerAControl => (byte)_timerA.Control,
        TimerBControl => (byte)_timerB.Control,
        TimersCAndDControl => (byte)((_timerC.Control << 4) | _timerD.Control),
        TimerAData => ReadTimer(_timerA),
        TimerBData => ReadTimer(_timerB),
        TimerCData => ReadTimer(_timerC),
        TimerDData => ReadTimer(_timerD),
        SyncCharacter => _syncCharacter,
        UsartControl => _usartControl,
        ReceiverStatus => _receiverStatus,
        TransmitterStatus => _transmitterStatus,
        UsartData => _receiveBuffer,
        _ => 0xFF
    };

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register: the address lines A5 to A1.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        SettleTimers();
        switch (register & 0x1F)
        {
            case GeneralPurposeData:
                _data = value;
                DetectEdges();
                break;
            case ActiveEdge:
                _activeEdge = value;
                GateTimers();
                FindNextTimeout();
                DetectEdges();
                break;
            case DataDirection:
                _direction = value;
                DetectEdges();
                break;
            case InterruptEnableA:
                _enabled = (value << 8) | (_enabled & 0xFF);
                _pending &= _enabled;
                _delayed &= _pending;
                break;
            case InterruptEnableB:
                _enabled = (_enabled & 0xFF00) | value;
                _pending &= _enabled;
                _delayed &= _pending;
                FindNextTimeout();
                break;

            // A 0 clears a pending or in-service bit, and a 1 leaves it.
            case InterruptPendingA:
                _pending &= (value << 8) | 0xFF;
                _delayed &= _pending;
                break;
            case InterruptPendingB:
                _pending &= 0xFF00 | value;
                _delayed &= _pending;
                break;
            case InterruptInServiceA:
                _inService &= (value << 8) | 0xFF;
                break;
            case InterruptInServiceB:
                _inService &= 0xFF00 | value;
                break;
            case InterruptMaskA:
                _mask = (value << 8) | (_mask & 0xFF);
                break;
            case InterruptMaskB:
                _mask = (_mask & 0xFF00) | value;
                break;
            case Vector:
                _vector = (byte)(value & 0xF8);

                // Automatic end of interrupt holds the in-service bits reset.
                if ((value & SoftwareEndOfInterrupt) == 0) { _inService = 0; }
                break;
            case TimerAControl:
                WriteTimerControl(_timerA, value);
                break;
            case TimerBControl:
                WriteTimerControl(_timerB, value);
                break;
            case TimersCAndDControl:
                _timerC.SetControl((value >> 4) & 7);
                _timerD.SetControl(value & 7);
                FindNextTimeout();
                break;
            case TimerAData:
                _timerA.SetData(value);
                break;
            case TimerBData:
                _timerB.SetData(value);
                break;
            case TimerCData:
                _timerC.SetData(value);
                break;
            case TimerDData:
                _timerD.SetData(value);
                break;
            case SyncCharacter:
                _syncCharacter = (byte)(value & SyncMask);
                break;
            case UsartControl:
                _usartControl = (byte)(value & 0xFE);
                FindNextTimeout();
                break;
            case ReceiverStatus:
                WriteReceiverStatus(value);
                break;
            case TransmitterStatus:
                WriteTransmitterStatus(value);
                FindNextTimeout();
                break;
            case UsartData:
                WriteTransmitBuffer(value);
                FindNextTimeout();
                break;
        }
    }

    /// <summary>
    ///  Resets the chip (RESET): the serial port and the timers stop, the timers' outputs go low, the lines are inputs,
    ///  and every register is cleared but the timers' and the serial port's data and the transmitter's status, which
    ///  loses only what the remarks say. The timers' counters keep their values.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The data sheet leaves the transmitter's status out of the registers a reset clears, though it turns the
    ///   transmitter off: in the model's reading enable and break go, and underrun, which turning it off clears.
    ///  </para>
    /// </remarks>
    public void Reset()
    {
        _data = _activeEdge = _direction = _vector = 0;
        _enabled = _pending = _inService = _mask = _delayed = 0;
        ResetTimers();
        ResetSerial();

        // The detectors follow the lines' levels, but no channel is enabled to latch an edge.
        DetectEdges();
    }

    /// <summary>
    ///  Gets the timer clocks that may pass before the chip does something of its own that the machine could see: a
    ///  timer whose channel is enabled times out, or the transmitter starts or ends a character. Timers' outputs and
    ///  counters change without it.
    ///  <see cref="long.MaxValue"/> when nothing is on its way.
    /// </summary>
    public long ClocksToNextEvent
    {
        get
        {
            long clocks = ClocksToTransmitterEvent;
            foreach (Timer timer in _timers)
            {
                if ((_enabled & (1 << timer.Channel)) != 0) { clocks = Math.Min(clocks, timer.ClocksToTimeout); }
            }

            return clocks == long.MaxValue ? clocks : clocks - _deferredClocks;
        }
    }

    /// <summary>
    ///  Runs cycles of the timer clock.
    /// </summary>
    /// <param name="clocks">The cycles, zero or more.</param>
    public void Advance(long clocks) => AdvanceWithDelayRequests(clocks, delayRequest: null);

    /// <summary>
    ///  Advances the timers; a board can defer a new delay-mode request from its expiry tick without delaying reload.
    /// </summary>
    /// <param name="clocks">Elapsed timer clocks.</param>
    /// <param name="delayRequest">Receives the timer channel and its expiry relative to the start.</param>
    internal void AdvanceWithDelayRequests(long clocks, Action<int, long>? delayRequest)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(clocks);
        long deferred = _deferredClocks;
        if (clocks < _nextTimeout - deferred)
        {
            _deferredClocks = deferred + clocks;
            return;
        }

        SettleTimers();
        AdvanceTimers(clocks, delayRequest);
    }

    /// <summary>
    ///  Lets a pending delay-mode timer join interrupt arbitration.
    /// </summary>
    /// <param name="channel">The timer's interrupt channel.</param>
    internal void ReleaseDelayRequest(int channel) => _delayed &= ~(1 << channel);

    private void AdvanceTimers(long clocks, Action<int, long>? delayRequest)
    {
        bool wasHigh = _timerD.Output;
        long serialTimeouts = 0;

        // The timers don't act on each other, and a channel latches a second interrupt as the first, so each runs all
        // its cycles at once.
        foreach (Timer timer in _timers)
        {
            long first = timer.ClocksToTimeout;
            long timeouts = timer.Advance(clocks);
            if (timeouts != 0)
            {
                int bit = 1 << timer.Channel;
                if (timer.Control > Timer.EventCount) { _delayed &= ~bit; }
                else if (delayRequest is not null && (_enabled & ~_pending & bit) != 0)
                {
                    _delayed |= bit;
                    delayRequest(timer.Channel, first);
                }

                Latch(timer.Channel);
            }

            if (timer == _timerD) { serialTimeouts = timeouts; }
        }

        // Every other time-out of timer D is a rising edge of RC and TC.
        AdvanceTransmitter((serialTimeouts + (wasHigh ? 0 : 1)) / 2);
        FindNextTimeout();
    }

    // Latches an interrupt in its channel's pending bit; a disabled channel ignores it.
    private void Latch(int channel) => _pending |= _enabled & (1 << channel);

    // Compares the lines with what the edge detectors last saw. A detector sees its line exclusive-ORed with its edge
    // bit and latches the channel's interrupt when that falls, so writing the edge register can too. A timer in pulse
    // width mode puts its own input in its line's place and has the opposite edge latch (figure 15 and its text).
    private void DetectEdges()
    {
        int edges = Lines ^ _activeEdge;
        if (_timerA.IsPulseWidth) { edges = WithBit(edges, TimerALine, _timerA.InputIsActive(_activeEdge)); }
        if (_timerB.IsPulseWidth) { edges = WithBit(edges, TimerBLine, _timerB.InputIsActive(_activeEdge)); }

        int falls = _edges & ~edges;
        _edges = edges;
        for (int line = 0; falls != 0; line++, falls >>= 1)
        {
            if ((falls & 1) != 0) { Latch(LineChannels[line]); }
        }

        static int WithBit(int value, int bit, bool set) => (value & ~(1 << bit)) | (set ? 1 << bit : 0);
    }
}
