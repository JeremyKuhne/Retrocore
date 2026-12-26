// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  One of the Apple IIc's two serial ports: a 6551 ACIA and the line drivers to a five-pin connector.
/// </summary>
/// <remarks>
///  <para>
///   From the schematic, 050-0093-A, sheet 4. The 6551's Request To Send drives the connector's Data Terminal Ready, as
///   its own Data Terminal Ready goes nowhere, and the connector's Data Set Ready comes in at Data Carrier Detect, held
///   true with nothing connected. Clear To Send is always true. Data Set Ready has nothing to do with the line: port 1's
///   is the external interrupt line of the disk connector, held high, and port 2's the keyboard's strobe.
///  </para>
///  <para>
///   The first IIc's 6551s have an eighth of the 14.318 MHz clock, 1.79 MHz, not the 1.8432 MHz of the later boards'
///   crystal, so that its characters are 3% slow.
///  </para>
/// </remarks>
public sealed class Apple2cSerialPort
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
        Connect(imageWriter: false);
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
    ///  Gets the ImageWriter on the port, or null when what it sends goes straight to the host's file.
    /// </summary>
    public ImageWriter? ImageWriter { get; private set; }

    /// <summary>
    ///  Gets what the port sends to: the ImageWriter, or a serial line, which also takes characters from the host.
    /// </summary>
    public OutputDevice Device { get; private set; }

    /// <summary>
    ///  Puts an ImageWriter or a serial line on the port, in place of what is there.
    /// </summary>
    /// <param name="imageWriter">Whether it is an ImageWriter.</param>
    [MemberNotNull(nameof(Device))]
    internal void Connect(bool imageWriter)
    {
        string controller = $"Serial port {Port}";
        Acia.DataCarrierDetect = false;
        ImageWriter = null;
        _sender = null;
        if (imageWriter)
        {
            ImageWriter printer = new(
                Apple2Machine.ReferenceHertz,
                ImageWriterModel.ImageWriter,
                $"serial{Port}printer",
                $"ImageWriter (port {Port})",
                controller);

            printer.ReadyChanged = () => Acia.DataCarrierDetect = !printer.IsReady;
            Acia.Transmitted = printer.Receive;
            ImageWriter = printer;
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
        ImageWriter?.Advance(1);
    }
}
