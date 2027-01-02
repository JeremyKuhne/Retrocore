// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  One of the Apple IIc's two serial ports: a 6551 ACIA and the line drivers to a five-pin connector, or an eight-pin one on the
///  IIc Plus.
/// </summary>
/// <remarks>
///  <para>
///   From the schematic, 050-0093-A, sheet 4. The 6551's Request To Send drives the connector's Data Terminal Ready, as
///   its own Data Terminal Ready goes nowhere, and the connector's Data Set Ready comes in at Data Carrier Detect, held
///   true with nothing connected. Clear To Send is always true. Data Set Ready has nothing to do with the line: port 1's
///   is the external interrupt line of the disk connector, held high, which the IIc Plus's connector has not, and port 2's the keyboard's strobe.
///  </para>
///  <para>
///   The first IIc's 6551s have an eighth of the 14.318 MHz clock, 1.79 MHz, not the 1.8432 MHz of the later boards'
///   crystal, so that its characters are 3% slow.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Apple2cSerialPort
{
    // The 6551 counts time by its usual crystal, so a slower clock is a faster count of cycles: 1,020,484 × 1.8432 MHz /
    // 1.789773 MHz.
    private const int SlowClockHertz = 1_050_947;

    private SerialSender? _sender;

    /// <summary>
    ///  Creates a port with a serial line on it.
    /// </summary>
    /// <param name="port">The port, 1 or 2.</param>
    /// <param name="hasCrystal">Whether the 6551s have their own crystal.</param>
    internal Apple2cSerialPort(int port, bool hasCrystal)
    {
        Port = port;
        Acia = new(ClockRate.FromHertz(hasCrystal ? Apple2Machine.ReferenceHertz : SlowClockHertz))
        {
            DataSetReady = port == 1
        };


        Acia.Reset();
        Connect(printer: null);
    }

    /// <summary>
    ///  Gets the port's number, 1 or 2.
    /// </summary>
    public int Port { get; }

    /// <summary>
    ///  Gets the 6551.
    /// </summary>
    public Acia6551 Acia { get; }

    /// <summary>
    ///  Gets the printer on the port, or null when what it sends goes straight to the host's file.
    /// </summary>
    public ISerialPrinter? Printer { get; private set; }

    /// <summary>
    ///  Gets what the port sends to: the printer, or a serial line, which also takes characters from the host.
    /// </summary>
    public OutputDevice Device { get; private set; }

    /// <summary>
    ///  Puts a printer or a serial line on the port, in place of what is there.
    /// </summary>
    /// <param name="printer">
    ///  The printer, or the serial interface of one, made for the machine's
    ///  <see cref="IMachineClock.ReferenceHertz"/>, or null for a serial line.
    /// </param>
    [MemberNotNull(nameof(Device))]
    internal void Connect(ISerialPrinter? printer)
    {
        string controller = $"Serial port {Port}";
        Acia.DataCarrierDetect = false;
        Printer = printer;
        if (printer is not null)
        {
            printer.ReadyChanged = () => Acia.DataCarrierDetect = !printer.IsReady;
            Acia.DataCarrierDetect = !printer.IsReady;
            Acia.Transmitted = printer.Receive;

            // What a printer answers, such as an ImageWriter II what it is, comes at the line's speed.
            _sender = new(Acia);
            printer.AnswerTo(_sender.Send);
            Device = printer.Device;
            return;
        }

        Device = OutputDevice.SerialPort($"serial{Port}", $"Serial port {Port}", "Apple IIc serial port", controller);
        _sender = new(Acia);
        Device.Input = _sender;
        Device.TextHasHighBit = true;
        Acia.Transmitted = Device.Send;
    }

    /// <summary>
    ///  Advances the port by a cycle.
    /// </summary>
    internal void Tick()
    {
        _sender?.Advance(1);
        Acia.Advance(1);
        Printer?.Advance(1);
    }
}
