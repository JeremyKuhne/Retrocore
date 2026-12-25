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
///   CTS, DSR and the carrier are on.
///  </para>
/// </remarks>
public sealed class PcSerialAdapter : IPcCard
{
    private const int FirstPort = 0x3F8;

    // 1.8432 MHz against the channel's clock of 105/22 MHz.
    private const int CrystalStep = 8448;
    private const int ClockStep = 21_875;

    private int _phase;

    // An access has ended the interrupt, which the channel sees for a clock even when the chip asks again at once.
    private bool _hasEnded;
    private bool _isLow;

    /// <summary>
    ///  Creates the card.
    /// </summary>
    public PcSerialAdapter()
    {
        Uart.SetModemLines(clearToSend: true, dataSetReady: true, ring: false, carrier: true);
        Uart.Transmitted = Device.Send;
        Uart.Reset();
        Sender = new(Uart);
        Device.Input = Sender;
    }

    /// <summary>
    ///  Gets the INS8250.
    /// </summary>
    public Ins8250 Uart { get; } = new();

    /// <summary>
    ///  Gets the port's output, which the host sends to a file.
    /// </summary>
    public OutputDevice Device { get; } = OutputDevice.SerialPort(
        "serial",
        "Serial port (COM1)",
        "IBM Asynchronous Communications Adapter",
        "INS8250 at port 3F8h");

    /// <summary>
    ///  Gets the far end of the line, which sends the host's characters.
    /// </summary>
    public SerialSender Sender { get; }

    /// <inheritdoc/>
    public bool IsReady => true;

    /// <inheritdoc/>
    public int InterruptRequests => !_isLow && IsAsking ? 1 << 4 : 0;

    private bool IsAsking => Uart.Out2 && Uart.Interrupt;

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
    public bool HasPort(int port) => (port & 0x3F8) == FirstPort;

    /// <inheritdoc/>
    public byte ReadPort(int port)
    {
        byte value = Uart.Read(port);
        _hasEnded |= !IsAsking;
        return value;
    }

    /// <inheritdoc/>
    public void WritePort(int port, byte value)
    {
        Uart.Write(port, value);
        _hasEnded |= !IsAsking;
    }

    /// <inheritdoc/>
    public void Clock()
    {
        _isLow = _hasEnded;
        _hasEnded = false;
        _phase += CrystalStep;
        if (_phase < ClockStep) { return; }
        _phase -= ClockStep;
        Sender.Advance(1);
        Uart.Clock();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The far end of the line keeps what waits there.
    ///  </para>
    /// </remarks>
    public void Reset() => Uart.Reset();
}
