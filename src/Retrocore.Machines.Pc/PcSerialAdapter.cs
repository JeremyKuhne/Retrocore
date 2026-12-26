// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  IBM's Asynchronous Communications Adapter: a serial port at <c>3F8h</c> to <c>3FFh</c> on IRQ 4, which DOS calls
///  COM1.
/// </summary>
/// <remarks>
///  <para>
///   From "IBM Asynchronous Communications Adapter" and its diagram in the <i>IBM Options and Adapters Technical
///   Reference</i>, volume 2 (April 1984). An INS8250 runs from a crystal of 1.8432 MHz. Its OUT 2 lets its interrupt
///   onto the channel. The address jumper stays as it ships, which leaves <c>2F8h</c> and IRQ 3 to others, and the
///   interface is RS-232C.
///  </para>
///  <para>
///   What the port sends goes to <see cref="Device"/>, whose file the host names, and the host's characters go to the
///   receiver at its rate, each once the last has been read. The far end is taken as a modem or terminal that is ready:
///   CTS, DSR and the carrier are on. A <see cref="PcSerialMouse"/> can be there in place of it.
///  </para>
///  <para>
///   <see cref="ForPcjr"/> gives the port on the PCjr's system board, which differs in its address, interrupt and clock,
///   and <see cref="ForTandy1000"/> Tandy's board for its 1000, which is this one on another machine's clock.
///  </para>
/// </remarks>
public sealed class PcSerialAdapter : IPcCard
{
    // 1.8432 MHz against the channel's clock of 105/22 MHz.
    private const int CrystalStep = 8448;
    private const int ClockStep = 21_875;

    private readonly int _firstPort;
    private readonly int _interruptBit;
    private readonly bool _isGated;
    private readonly int _crystalStep;
    private readonly int _clockStep;

    private int _phase;
    private Action? _wake;

    // An access has ended the interrupt, which the channel sees for a clock even when the chip asks again at once.
    private bool _hasEnded;
    private bool _isLow;

    /// <summary>
    ///  Creates the card.
    /// </summary>
    /// <param name="mouse">A mouse at the other end of the line, or null for the host's files.</param>
    public PcSerialAdapter(PcSerialMouse? mouse = null)
        : this(
            mouse,
            firstPort: 0x3F8,
            interruptLine: 4,
            isGated: true,
            CrystalStep,
            ClockStep,
            "IBM Asynchronous Communications Adapter",
            "INS8250 at port 3F8h")
    {
    }

    private PcSerialAdapter(
        PcSerialMouse? mouse,
        int firstPort,
        int interruptLine,
        bool isGated,
        int crystalStep,
        int clockStep,
        string description,
        string controller)
    {
        _firstPort = firstPort;
        _interruptBit = 1 << interruptLine;
        _isGated = isGated;
        _crystalStep = crystalStep;
        _clockStep = clockStep;
        Device = OutputDevice.SerialPort("serial", "Serial port (COM1)", description, controller);
        Mouse = mouse;
        if (mouse is null)
        {
            Uart.SetModemLines(clearToSend: true, dataSetReady: true, ring: false, carrier: true);
            Uart.Transmitted = Device.Send;
        }

        Sender = new(Uart);
        Device.Input = Sender;
        Reset();
    }

    /// <summary>
    ///  Creates the serial port of the PCjr's system board, at <c>2F8h</c> to <c>2FFh</c> on IRQ 3.
    /// </summary>
    /// <returns>The port.</returns>
    /// <remarks>
    ///  <para>
    ///   From "Serial Port (RS232)" and the system board's diagrams in the <i>IBM PCjr Technical Reference</i> (November
    ///   1983). Its clock is an eighth of the 14.31818 MHz one, so its divisors aren't the PC's, and the diagram has the
    ///   chip's interrupt go straight to the controller, and nothing on OUT 2. The manual's text agrees where it
    ///   describes the output, though it asks for that bit where it describes the interrupt. DOS calls it COM1, as the BIOS finds no
    ///   modem before it.
    ///  </para>
    /// </remarks>
    internal static PcSerialAdapter ForPcjr() => new(
        mouse: null,
        firstPort: 0x2F8,
        interruptLine: 3,
        isGated: false,

        // An eighth of the dots, of which a clock has three.
        crystalStep: PcTiming.DotsPerClock,
        clockStep: 8,
        "PCjr serial port",
        "INS8250 at port 2F8h");

    /// <summary>
    ///  Creates the Tandy 1000's RS-232 board, at <c>3F8h</c> to <c>3FFh</c> on IRQ 4, for <see cref="Advance"/> to run
    ///  by the machine's dots.
    /// </summary>
    /// <param name="mouse">A mouse at the other end of the line, or null for the host's files.</param>
    /// <returns>The board.</returns>
    /// <remarks>
    ///  <para>
    ///   From "Tandy 1000 PLUS RS-232 Interface Board" in the <i>Tandy 1000 SX Technical Reference Manual</i>. It is the
    ///   domestic board as it is jumpered for the primary address, with a WD8250 on the same crystal as IBM's, whose OUT 2
    ///   lets the interrupt onto the bus. Like IBM's it looks at address lines A3 to A9 alone.
    ///  </para>
    /// </remarks>
    internal static PcSerialAdapter ForTandy1000(PcSerialMouse? mouse) => new(
        mouse,
        firstPort: 0x3F8,
        interruptLine: 4,
        isGated: true,
        CrystalStep,

        // Three dots to a clock of the PC's.
        clockStep: ClockStep * PcTiming.DotsPerClock,
        "Tandy 1000 RS-232 board",
        "WD8250 at port 3F8h");

    /// <summary>
    ///  Gets the INS8250.
    /// </summary>
    public Ins8250 Uart { get; } = new();

    /// <summary>
    ///  Gets the mouse at the other end of the line, or null.
    /// </summary>
    public PcSerialMouse? Mouse { get; }

    /// <summary>
    ///  Gets the port's output, which the host sends to a file, and which a mouse leaves without use.
    /// </summary>
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets the far end of the line, which sends the host's characters.
    /// </summary>
    public SerialSender Sender { get; }

    /// <inheritdoc/>
    public bool IsReady => true;

    /// <inheritdoc/>
    public int InterruptRequests => !_isLow && IsAsking ? _interruptBit : 0;

    private bool IsAsking => (!_isGated || Uart.Out2) && Uart.Interrupt;

    /// <summary>
    ///  Gets whether a clock can advance data or an interrupt pulse.
    /// </summary>
    internal bool IsActive => _hasEnded
        || _isLow
        || Uart.IsTransmitting
        || (Mouse is { } mouse ? mouse.IsActive : !Sender.IsIdle);

    /// <summary>
    ///  Sets the callback for port accesses, host input and direct UART changes.
    /// </summary>
    /// <param name="wake">The bus's wake callback.</param>
    internal void SetWake(Action wake)
    {
        _wake = Sender.Wake = Uart.Wake = wake;
        if (Mouse is { } mouse) { mouse.Wake = wake; }
    }

    /// <summary>
    ///  Advances the crystal divider without clocking the idle devices.
    /// </summary>
    /// <param name="ticks">The skipped CPU clocks on the PC, or dots on the Tandy.</param>
    internal void CatchUpIdle(ulong ticks) =>
        _phase = (_phase + (int)(ticks % (uint)_clockStep) * _crystalStep) % _clockStep;

    /// <inheritdoc/>
    public PcMemoryArea AreaAt(uint address) => PcMemoryArea.Empty;

    /// <inheritdoc/>
    public void SelectMemory(uint address, byte? value)
    {
    }

    /// <inheritdoc/>
    public byte ReadMemory(uint address) => 0xFF;

    /// <inheritdoc/>
    public byte PeekMemory(uint address) => 0xFF;

    /// <inheritdoc/>
    public void WriteMemory(uint address, byte value)
    {
    }

    /// <inheritdoc/>
    public bool HasPort(int port) => (port & 0x3F8) == _firstPort;

    /// <inheritdoc/>
    public byte ReadPort(int port)
    {
        byte value = Uart.Read(port);
        _hasEnded |= !IsAsking;
        _wake?.Invoke();
        return value;
    }

    /// <inheritdoc/>
    public void WritePort(int port, byte value)
    {
        Uart.Write(port, value);
        SetMouseLines();
        _hasEnded |= !IsAsking;
        _wake?.Invoke();
    }

    /// <inheritdoc/>
    public void Clock() => Advance(1);

    /// <summary>
    ///  Runs the port, whose <see cref="InterruptRequests"/> hold until the next call.
    /// </summary>
    /// <param name="ticks">
    ///  The ticks, no more than one cycle of the crystal lasts: the CPU's clocks, or for the Tandy 1000's board dots.
    /// </param>
    internal void Advance(int ticks)
    {
        if (_hasEnded || _isLow)
        {
            _isLow = _hasEnded;
            _hasEnded = false;
        }

        _phase += _crystalStep * ticks;
        if (_phase < _clockStep) { return; }
        _phase -= _clockStep;
        if (Mouse is { } mouse)
        {
            // The mouse sends whether or not the last character was read. A port at another rate would get errors, and
            // here it gets nothing. Where the port expects an eighth bit it finds the stop bit.
            if (mouse.IsPowered && mouse.Clock(out byte character) && Uart.Divisor == PcSerialMouse.BaudDivisor)
            {
                Uart.Receive((byte)(character | 0x80));
            }
        }
        else if (!Sender.IsIdle)
        {
            Sender.Advance(1);
        }

        if (Uart.IsTransmitting) { Uart.Clock(); }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   What the host sends keeps waiting at the far end. A mouse loses its power, and what it had to say.
    ///  </para>
    /// </remarks>
    public void Reset()
    {
        Uart.Reset();
        SetMouseLines();
    }

    // The mouse has power while RTS or DTR is on, and returns them as CTS and DSR.
    private void SetMouseLines()
    {
        if (Mouse is not { } mouse) { return; }
        bool terminal = (Uart.ModemControl & 0x01) != 0;
        bool request = (Uart.ModemControl & 0x02) != 0;
        mouse.SetLines(request, terminal);
        Uart.SetModemLines(clearToSend: request, dataSetReady: terminal, ring: false, carrier: false);
    }
}
