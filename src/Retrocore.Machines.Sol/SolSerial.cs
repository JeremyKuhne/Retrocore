// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Sol;

/// <summary>
///  The Sol's onboard serial interface: the <c>U51</c> UART (<c>IM6402</c> / <c>AY-5-1013</c>) at ports <c>$F8</c>
///  (status/control) and <c>$F9</c> (data), clocked from the <c>S3</c> baud-rate generator, formatted by <c>S4</c>,
///  with hardware <c>LOCAL</c> loopback and <c>BREAK</c> spacing generation (<em>Sol Systems Manual</em>, 730000,
///  4th printing, Feb 1978, §7.5.7–7.5.11 pp. VII-14..15, Tables 7-2 &amp; 7-3, §7.9.2 pp. VII-30..31,
///  §8.5.3 pp. VIII-19..22; schematic <c>102002</c>, Sheet 3, p. X-16).
/// </summary>
public sealed class SolSerial : ISerialLine
{
    // Exact master numerator for SolTiming.ClockRate (22,500,000 / 11 Hz).
    private const long MasterNumerator = 22_500_000;

    // 110-baud 16x clock numerator from U84 (CD4029 ÷11): 19,200 / 11 Hz (~1,745.45 Hz, ~109.09 baud).
    private const long Baud110ClockStep = 19_200;

    // Port $F8 status bit masks (Table 8-1, p. VIII-20; §8.5.3 p. VIII-22; SolosEquates.asm).
    private const byte CarrierDetectMask = 0x01;       // active-low SCD
    private const byte DataSetReadyMask = 0x02;        // active-low SDSR
    private const byte ParityErrorMask = 0x04;         // active-high SPE
    private const byte FramingErrorMask = 0x08;        // active-high SFE
    private const byte OverrunErrorMask = 0x10;        // active-high SOE
    private const byte ClearToSendMask = 0x20;         // active-low SCTS
    private const byte DataReadyMask = 0x40;           // active-high SDR
    private const byte TransmitBufferEmptyMask = 0x80; // active-high STBE

    // Port $F8 control bit mask for Request To Send (SRTS).
    private const byte RequestToSendControlMask = 0x10;

    private readonly SolKeyboard _keyboard;
    private readonly long _clockStep;
    private readonly int _cyclesPerCharacter;

    private long _clockAccumulator;
    private int _breakCycles;

    /// <summary>
    ///  Creates the onboard serial interface from the validated configuration and keyboard state.
    /// </summary>
    /// <param name="configuration">The Sol configuration providing <c>S3</c> and <c>S4</c> switch settings.</param>
    /// <param name="keyboard">The keyboard providing the hardware <c>LOCAL</c> and <c>BREAK</c> signals.</param>
    internal SolSerial(SolConfiguration configuration, SolKeyboard keyboard)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        ArgumentNullException.ThrowIfNull(keyboard);

        _keyboard = keyboard;
        BaudRate = configuration.SerialBaudRate;
        HalfDuplex = configuration.SerialHalfDuplex;

        int control = (configuration.SerialDataBits - 5) << 3;
        if (configuration.SerialStopBits == 2) { control |= 0x01; }
        if (configuration.SerialParity == SolSerialParity.Even) { control |= 0x02; }
        if (configuration.SerialParity == SolSerialParity.None) { control |= 0x04; }

        Uart.WriteControl((byte)control);
        Uart.Transmitted = OnUartTransmitted;

        _clockStep = BaudRate switch
        {
            0 => 0,
            110 => Baud110ClockStep,
            _ => 176L * BaudRate, // 16 * 11 * BaudRate over denominator 11.
        };

        _cyclesPerCharacter = _clockStep == 0
            ? int.MaxValue
            : (int)((((long)Uart.ClocksPerCharacter * MasterNumerator) + _clockStep - 1) / _clockStep);

        Sender = new(this);
        Device.Input = Sender;
    }

    /// <summary>
    ///  Gets the configured <c>S3</c> baud rate, or <c>0</c> when no clock switch is closed.
    /// </summary>
    public int BaudRate { get; }

    /// <summary>
    ///  Gets whether <c>S4-6</c> enables half-duplex loopback from transmitter output to receiver input while still
    ///  driving <c>J1</c>.
    /// </summary>
    public bool HalfDuplex { get; }

    /// <summary>
    ///  Gets the <c>U51</c> UART chip model.
    /// </summary>
    public Uart6402 Uart { get; } = new();

    /// <summary>
    ///  Gets the host-facing serial output device for <c>J1</c>.
    /// </summary>
    public OutputDevice Device { get; } = OutputDevice.SerialPort(
        "serial",
        "Serial port",
        "RS-232 / 20 mA serial port",
        "the serial UART, ports $F8 and $F9");

    /// <summary>
    ///  Gets the paced host sender attached to <see cref="Device"/>.
    /// </summary>
    public SerialSender Sender { get; }

    /// <summary>
    ///  Gets the attached ADM-3A serial terminal, or <see langword="null"/> when none is connected.
    /// </summary>
    public SerialTerminal? Terminal { get; private set; }

    /// <summary>
    ///  Gets or sets the RS-232 Carrier Detect line (<c>SCD</c>, reads <c>0</c> in <c>IN $F8</c> bit 0 when true).
    /// </summary>
    public bool CarrierDetect { get; set; }

    /// <summary>
    ///  Gets or sets the RS-232 Data Set Ready line (<c>SDSR</c>, reads <c>0</c> in <c>IN $F8</c> bit 1 when true).
    /// </summary>
    public bool DataSetReady { get; set; }

    /// <summary>
    ///  Gets or sets the RS-232 Clear To Send line (<c>SCTS</c>, reads <c>0</c> in <c>IN $F8</c> bit 5 when true).
    /// </summary>
    public bool ClearToSend { get; set; }

    /// <summary>
    ///  Gets the last control byte written to port <c>$F8</c>.
    /// </summary>
    public byte Control { get; private set; }

    /// <summary>
    ///  Gets whether <c>OUT $F8</c> bit 4 asserts Request To Send (<c>SRTS</c>).
    /// </summary>
    public bool RequestToSend => (Control & RequestToSendControlMask) != 0;

    /// <summary>
    ///  Gets or sets the callback invoked each character frame that <c>SolKey.Break</c> holds the external line in a
    ///  spacing break while <c>LOCAL</c> is off.
    /// </summary>
    public Action? BreakSent { get; set; }

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <inheritdoc/>
    public int CyclesPerCharacter => _cyclesPerCharacter;

    /// <inheritdoc/>
    public bool CanReceive => BaudRate > 0 && !_keyboard.Local && !Uart.HasData;

    /// <summary>
    ///  Gets the port <c>$F8</c> status byte (idle disconnected value is <c>$A3</c>).
    /// </summary>
    public byte Status
    {
        get
        {
            byte uartStatus = Uart.Status;
            int status = 0;
            if (!CarrierDetect) { status |= CarrierDetectMask; }
            if (!DataSetReady) { status |= DataSetReadyMask; }
            if ((uartStatus & Uart6402.ParityError) != 0) { status |= ParityErrorMask; }
            if ((uartStatus & Uart6402.FramingError) != 0) { status |= FramingErrorMask; }
            if ((uartStatus & Uart6402.OverrunError) != 0) { status |= OverrunErrorMask; }
            if (!ClearToSend) { status |= ClearToSendMask; }
            if ((uartStatus & Uart6402.DataReady) != 0) { status |= DataReadyMask; }
            if ((uartStatus & Uart6402.TransmitBufferEmpty) != 0) { status |= TransmitBufferEmptyMask; }
            return (byte)status;
        }
    }

    /// <summary>
    ///  Gets whether the serial interface requires per-cycle clocking (<c>docs/OnDemandDevices.md</c>).
    /// </summary>
    internal bool IsActive => Terminal is not null || (BaudRate > 0 && HasPendingClockWork);

    private bool HasPendingClockWork => IsTransmitting || !Sender.IsIdle || _keyboard.BreakHeld || _breakCycles != 0;

    private bool IsTransmitting
    {
        get
        {
            const byte TxIdleMask = Uart6402.TransmitBufferEmpty | Uart6402.TransmitterEmpty;
            return (Uart.Status & TxIdleMask) != TxIdleMask;
        }
    }

    /// <summary>
    ///  Connects a <see cref="SerialTerminal"/> to this serial port and asserts <c>CarrierDetect</c>,
    ///  <c>DataSetReady</c>, and <c>ClearToSend</c>.
    /// </summary>
    /// <returns>The connected terminal.</returns>
    public SerialTerminal ConnectTerminal()
    {
        SerialTerminal terminal = new(this, SolTiming.CyclesPerFrame);
        Terminal = terminal;
        CarrierDetect = true;
        DataSetReady = true;
        ClearToSend = true;
        return terminal;
    }

    /// <summary>
    ///  Writes the serial control latch (<c>OUT $F8</c>).
    /// </summary>
    /// <param name="value">The control byte.</param>
    public void WriteControl(byte value) => Control = value;

    /// <summary>
    ///  Writes a byte to the UART transmit holding buffer (<c>OUT $F9</c>).
    /// </summary>
    /// <param name="value">The byte to transmit.</param>
    public void WriteData(byte value) => Uart.WriteData(value);

    /// <summary>
    ///  Reads a byte from the UART receive buffer (<c>IN $F9</c>), clearing <c>SDR</c>.
    /// </summary>
    /// <returns>The received byte.</returns>
    public byte ReadData() => Uart.ReadData();

    /// <summary>
    ///  Returns the byte in the UART receive buffer without clearing <c>SDR</c>.
    /// </summary>
    /// <returns>The buffered byte.</returns>
    public byte PeekData() => Uart.ReceiveData;

    /// <inheritdoc/>
    public void Receive(byte value)
    {
        if (!_keyboard.Local)
        {
            Uart.Receive(value);
        }
    }

    /// <summary>
    ///  Delivers a character frame with optional framing and parity errors when <c>LOCAL</c> is off.
    /// </summary>
    /// <param name="value">The character byte.</param>
    /// <param name="framingError">Whether the stop bit was missing.</param>
    /// <param name="parityError">Whether parity mismatched the configured parity mode.</param>
    public void Receive(byte value, bool framingError, bool parityError = false)
    {
        if (!_keyboard.Local)
        {
            Uart.Receive(value, framingError, parityError);
        }
    }

    /// <summary>
    ///  Delivers a spacing break frame when <c>LOCAL</c> is off.
    /// </summary>
    public void ReceiveBreak()
    {
        if (!_keyboard.Local)
        {
            Uart.ReceiveBreak();
        }
    }

    /// <summary>
    ///  Sends a single spacing break pulse matching one character frame of <c>BREAK</c>.
    /// </summary>
    public void SendBreakPulse()
    {
        if (_clockStep == 0)
        {
            return;
        }

        if (!_keyboard.Local)
        {
            BreakSent?.Invoke();
        }

        if (_keyboard.Local || HalfDuplex)
        {
            Uart.ReceiveBreak();
        }
    }

    /// <summary>
    ///  Advances the serial UART, <c>BREAK</c> generator, host sender, and attached terminal by one CPU clock state.
    /// </summary>
    internal void Tick()
    {
        if (_clockStep > 0)
        {
            _clockAccumulator += _clockStep;
            if (_clockAccumulator >= MasterNumerator)
            {
                _clockAccumulator -= MasterNumerator;
                Uart.Clock();
            }

            if (_keyboard.BreakHeld)
            {
                _breakCycles++;
                if (_breakCycles >= _cyclesPerCharacter)
                {
                    _breakCycles -= _cyclesPerCharacter;
                    if (!_keyboard.Local)
                    {
                        BreakSent?.Invoke();
                    }

                    if (_keyboard.Local || HalfDuplex)
                    {
                        Uart.ReceiveBreak();
                    }
                }
            }
            else
            {
                _breakCycles = 0;
            }

            Sender.Advance(1);
        }

        Terminal?.Tick();
    }

    /// <summary>
    ///  Resets onboard serial control state (<c>POC*</c>): clears <c>SRTS</c>, resets <c>U51</c> and any attached
    ///  terminal, and clears timing accumulators.
    /// </summary>
    internal void Reset()
    {
        Control = 0;
        _clockAccumulator = 0;
        _breakCycles = 0;
        Uart.Reset();
        Terminal?.Reset();
    }

    private void OnUartTransmitted(byte sent)
    {
        if (_keyboard.BreakHeld)
        {
            return;
        }

        if (_keyboard.Local)
        {
            Uart.Receive(sent);
            return;
        }

        Device.Send(sent);
        Transmitted?.Invoke(sent);
        if (HalfDuplex)
        {
            Uart.Receive(sent);
        }
    }
}
