// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Sol;

/// <summary>
///  The Sol's onboard CUTS cassette interface (<c>U69</c> UART at ports <c>$FA</c>/<c>$FB</c>, phase-continuous
///  1200/300-baud FSK modulator, <c>U113</c>/<c>U112</c>/<c>U100</c> two-stage zero-crossing demodulator, and
///  Recorders 1 and 2) (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, §8.5.5 pp. VIII-33..37, schematic
///  <c>102002</c> Sheet 5, p. X-18; <em>CUTS Assembly and Test Manual</em>, 1977, §5.3.3–5.3.4 pp. V-6..9, schematic
///  <c>VI-2</c> p. 47 and timing diagram p. 48).
/// </summary>
public sealed class SolCassette
{
    // Exact master numerator for SolTiming.ClockRate (22,500,000 / 11 Hz).
    private const long MasterNumerator = 22_500_000;

    // Exact clock steps over denominator 11:
    //   4,800 Hz  ->  4,800 * 11 =  52,800  (TX sub-slot clock, and RX 16x UART clock at 300 baud)
    //  19,200 Hz  -> 19,200 * 11 = 211,200  (U112 & RX 16x UART clock at 1200 baud)
    //  38,400 Hz  -> 38,400 * 11 = 422,400  (U112 clock at 300 baud)
    private const long Rate4800Step = 52_800;
    private const long Rate19200Step = 211_200;
    private const long Rate38400Step = 422_400;

    // Port $FA control bit masks (SolosEquates.asm).
    private const byte SlowSpeedMask = 0x20;
    private const byte Tape2MotorMask = 0x40;
    private const byte Tape1MotorMask = 0x80;

    // U69 UART control word: 8 data bits (0x18), no parity (0x04), 2 stop bits (0x01) -> 8N2 (11 bits/character).
    private const byte Uart8N2Control = 0x1D;

    // U112 one-shot timeout: 12 ticks (625 µs at 19.2 kHz / 1200 baud, 312.5 µs at 38.4 kHz / 300 baud).
    private const int U112TimeoutTicks = 12;

    // U69 receiver state machine constants.
    private const int RxWaitForMark = 0;
    private const int RxIdle = 1;
    private const int RxStartBit = 2;
    private const int RxDataBits = 3;

    private readonly Uart6402 _rxUart = new();

    // Modulator (TX) state.
    private byte _txHolding;
    private bool _txHoldingFull;
    private int _txShift;
    private int _txBitsRemaining;
    private bool _txCurrentBit = true;
    private int _txSubSlot;
    private bool _modulatorOutput;
    private long _txSubSlotAccumulator;

    // Demodulator (RX) U113/U112/U100 two-stage state and U69 receiver state.
    private bool _lastInputLevel = true;
    private bool _demodulatedRi = true;
    private bool _u113Armed;
    private bool _u113SecondEdge;
    private int _u112Ticks;
    private long _u112Accumulator;
    private long _rxUartAccumulator;
    private int _rxState = RxWaitForMark;
    private int _rxTimer;
    private int _rxBitIndex;
    private int _rxShift;

    /// <summary>
    ///  Creates the CUTS cassette interface with Recorders 1 and 2.
    /// </summary>
    internal SolCassette()
    {
        _rxUart.WriteControl(Uart8N2Control);
        Cassette1 = new(this, second: false);
        Cassette2 = new(this, second: true);
    }

    /// <summary>
    ///  Gets Recorder 1 (<c>TAPE 1</c>).
    /// </summary>
    public SolCassetteDrive Cassette1 { get; }

    /// <summary>
    ///  Gets Recorder 2 (<c>TAPE 2</c>).
    /// </summary>
    public SolCassetteDrive Cassette2 { get; }

    /// <summary>
    ///  Gets whether Recorder 1's motor relay is energized (<c>OUT $FA</c> bit 7).
    /// </summary>
    public bool Tape1Motor { get; private set; }

    /// <summary>
    ///  Gets whether Recorder 2's motor relay is energized (<c>OUT $FA</c> bit 6).
    /// </summary>
    public bool Tape2Motor { get; private set; }

    /// <summary>
    ///  Gets whether 300-baud Kansas City mode is selected (<c>OUT $FA</c> bit 5); <see langword="false"/> selects
    ///  1200-baud Byte mode.
    /// </summary>
    public bool SlowSpeed { get; private set; }

    /// <summary>
    ///  Gets whether the tape receiver detected a missing stop bit (<c>IN $FA</c> bit 3 <c>TFE</c>).
    /// </summary>
    public bool FramingError => (_rxUart.Status & Uart6402.FramingError) != 0;

    /// <summary>
    ///  Gets whether a received tape byte overwrote an unread byte (<c>IN $FA</c> bit 4 <c>TOE</c>).
    /// </summary>
    public bool OverrunError => (_rxUart.Status & Uart6402.OverrunError) != 0;

    /// <summary>
    ///  Gets whether a received tape byte is waiting at port <c>$FB</c> (<c>IN $FA</c> bit 6 <c>TDR</c>).
    /// </summary>
    public bool DataReady => (_rxUart.Status & Uart6402.DataReady) != 0;

    /// <summary>
    ///  Gets whether the tape transmit holding buffer can accept a byte (<c>IN $FA</c> bit 7 <c>TTBE</c>).
    /// </summary>
    public bool TransmitBufferEmpty => !_txHoldingFull;

    /// <summary>
    ///  Gets the current phase-continuous FSK modulator output level.
    /// </summary>
    internal bool ModulatorOutput => _modulatorOutput;

    /// <summary>
    ///  Gets whether the cassette interface requires per-cycle clocking (<c>docs/OnDemandDevices.md</c>).
    /// </summary>
    internal bool IsActive => Tape1Motor || Tape2Motor || HasPendingTx || HasPendingRx;

    private bool HasPendingTx => _txHoldingFull || _txBitsRemaining > 0 || _txSubSlot != 0;

    private bool HasPendingRx => _u113Armed || _rxState is RxStartBit or RxDataBits;

    /// <summary>
    ///  Updates recorder motor relays and baud rate selection from port <c>$FA</c>.
    /// </summary>
    /// <param name="value">The control byte written to port <c>$FA</c>.</param>
    internal void WriteControl(byte value)
    {
        bool newSlow = (value & SlowSpeedMask) != 0;
        if (newSlow != SlowSpeed)
        {
            SlowSpeed = newSlow;
            _txSubSlot = 0;
        }

        Tape2Motor = (value & Tape2MotorMask) != 0;
        Tape1Motor = (value & Tape1MotorMask) != 0;
    }

    /// <summary>
    ///  Writes a byte to the tape transmit holding buffer (<c>OUT $FB</c>).
    /// </summary>
    /// <param name="value">The byte to record.</param>
    public void WriteData(byte value)
    {
        _txHolding = value;
        _txHoldingFull = true;
    }

    /// <summary>
    ///  Reads a received byte from <c>U69</c> (<c>IN $FB</c>), clearing <see cref="DataReady"/>.
    /// </summary>
    /// <returns>The received byte.</returns>
    public byte ReadData() => _rxUart.ReadData();

    /// <summary>
    ///  Returns the buffered byte from <c>U69</c> without clearing <see cref="DataReady"/>.
    /// </summary>
    /// <returns>The buffered byte.</returns>
    public byte PeekData() => _rxUart.ReceiveData;

    /// <summary>
    ///  Advances the CUTS modulator, tape transports, zero-crossing demodulator, and <c>U69</c> receiver by one CPU
    ///  clock state.
    /// </summary>
    internal void Tick()
    {
        // Advance the 4,800 Hz TX sub-slot modulator.
        _txSubSlotAccumulator += Rate4800Step;
        if (_txSubSlotAccumulator >= MasterNumerator)
        {
            _txSubSlotAccumulator -= MasterNumerator;
            ClockModulatorSubSlot();
        }

        // Advance active transports.
        if (Tape1Motor)
        {
            Cassette1.Tick(_modulatorOutput);
        }

        if (Tape2Motor)
        {
            Cassette2.Tick(_modulatorOutput);
        }

        // Shared audio input selects Recorder 1 if playing with motor on, else Recorder 2, else resting mark (high).
        bool inputLevel = true;
        if (Tape1Motor && Cassette1.IsPlayingActive)
        {
            inputLevel = Cassette1.Input;
        }
        else if (Tape2Motor && Cassette2.IsPlayingActive)
        {
            inputLevel = Cassette2.Input;
        }

        // U113 (4013) arms on the first transition of a bit cell and latches whether a second transition arrives
        // before U112 (4520) reaches 12 ticks, so U100 (4013) outputs full-width bit cells (CUTS VI-2, pp. 47-48).
        if (inputLevel != _lastInputLevel)
        {
            _lastInputLevel = inputLevel;
            if (!_u113Armed)
            {
                _u113Armed = true;
                _u113SecondEdge = false;
                _u112Ticks = 0;
            }
            else
            {
                _u113SecondEdge = true;
            }
        }

        // Clock U112 (19.2 kHz at 1200 baud, 38.4 kHz at 300 baud).
        _u112Accumulator += SlowSpeed ? Rate38400Step : Rate19200Step;
        if (_u112Accumulator >= MasterNumerator)
        {
            _u112Accumulator -= MasterNumerator;
            if (_u113Armed && ++_u112Ticks >= U112TimeoutTicks)
            {
                _demodulatedRi = _u113SecondEdge;
                _u113Armed = false;
                _u113SecondEdge = false;
                _u112Ticks = 0;
            }
        }

        // When both motors stop and no bit cell is still timing out, rest RI at mark so any active RX frame drains.
        if (!Tape1Motor && !Tape2Motor && !_u113Armed)
        {
            _demodulatedRi = true;
        }

        // Clock U69 16x receiver (19.2 kHz at 1200 baud, 4.8 kHz at 300 baud).
        _rxUartAccumulator += SlowSpeed ? Rate4800Step : Rate19200Step;
        if (_rxUartAccumulator >= MasterNumerator)
        {
            _rxUartAccumulator -= MasterNumerator;
            ClockReceiver();
        }
    }

    /// <summary>
    ///  Resets the cassette control relays, modulator, demodulator, and <c>U69</c> receiver (<c>POC*</c>).
    /// </summary>
    internal void Reset()
    {
        Tape1Motor = false;
        Tape2Motor = false;
        SlowSpeed = false;

        _txHolding = 0;
        _txHoldingFull = false;
        _txShift = 0;
        _txBitsRemaining = 0;
        _txCurrentBit = true;
        _txSubSlot = 0;
        _modulatorOutput = false;
        _txSubSlotAccumulator = 0;

        _rxUart.Reset();
        _lastInputLevel = true;
        _demodulatedRi = true;
        _u113Armed = false;
        _u113SecondEdge = false;
        _u112Ticks = 0;
        _u112Accumulator = 0;
        _rxUartAccumulator = 0;
        _rxState = RxWaitForMark;
        _rxTimer = 0;
        _rxBitIndex = 0;
        _rxShift = 0;
    }

    private void ClockModulatorSubSlot()
    {
        if (_txSubSlot == 0)
        {
            ShiftNextTxBit();
        }

        if (SlowSpeed)
        {
            // 300 baud: 16 sub-slots/bit. 1 toggles every sub-slot (2400 Hz); 0 toggles even sub-slots (1200 Hz).
            if (_txCurrentBit || (_txSubSlot & 1) == 0)
            {
                _modulatorOutput = !_modulatorOutput;
            }

            _txSubSlot = (_txSubSlot + 1) & 15;
        }
        else
        {
            // 1200 baud: 4 sub-slots/bit. Always toggle at slot 0; toggle at slot 2 when bit is 1 (1200 Hz vs 600 Hz).
            if (_txSubSlot == 0 || (_txSubSlot == 2 && _txCurrentBit))
            {
                _modulatorOutput = !_modulatorOutput;
            }

            _txSubSlot = (_txSubSlot + 1) & 3;
        }
    }

    private void ShiftNextTxBit()
    {
        if (_txBitsRemaining == 0)
        {
            if (_txHoldingFull)
            {
                // 8N2 frame: start (0) at bit 0, 8 data bits at bits 1..8, two stop bits (1) at bits 9..10.
                _txShift = 0x600 | (_txHolding << 1);
                _txBitsRemaining = 11;
                _txHoldingFull = false;
            }
            else
            {
                _txCurrentBit = true;
                return;
            }
        }

        _txCurrentBit = (_txShift & 1) != 0;
        _txShift >>= 1;
        _txBitsRemaining--;
    }

    private void ClockReceiver()
    {
        switch (_rxState)
        {
            case RxWaitForMark:
                if (_demodulatedRi)
                {
                    _rxState = RxIdle;
                }

                break;

            case RxIdle:
                if (!_demodulatedRi)
                {
                    _rxState = RxStartBit;
                    _rxTimer = 7;
                }

                break;

            case RxStartBit:
                if (--_rxTimer == 0)
                {
                    if (!_demodulatedRi)
                    {
                        _rxState = RxDataBits;
                        _rxTimer = 16;
                        _rxBitIndex = 0;
                        _rxShift = 0;
                    }
                    else
                    {
                        _rxState = RxIdle;
                    }
                }

                break;

            case RxDataBits:
                if (--_rxTimer == 0)
                {
                    if (_rxBitIndex < 8)
                    {
                        if (_demodulatedRi)
                        {
                            _rxShift |= 1 << _rxBitIndex;
                        }

                        _rxBitIndex++;
                        _rxTimer = 16;
                    }
                    else
                    {
                        _rxUart.Receive((byte)_rxShift, framingError: !_demodulatedRi);
                        _rxState = _demodulatedRi ? RxIdle : RxWaitForMark;
                    }
                }

                break;
        }
    }
}
