// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  One of the RS232 card's two serial ports: a TMS 9902 and the device at the other end of its line.
/// </summary>
/// <remarks>
///  <para>
///   The 9902's φ is the bus clock, CLKOUT, 3 MHz on the 99/4A (the card's sheet 1; Peripheral Expansion System Theory
///   of Operation, §5.3), so <see cref="Advance"/> takes processor clocks. What the 9902 sends goes to
///   <see cref="Device"/>, whose file the host names with Record, and the host's characters go to its receiver through
///   <see cref="Sender"/>, each once the last has been read, as a line with flow control would. The far end is taken as
///   ready: the 9902's CTS, which the line's DTR drives (the card's sheets 1 and 2), and its DSR are active (the
///   model's reading, as no cable or device is described).
///  </para>
/// </remarks>
public sealed class Ti99SerialPort : ISerialLine
{
    /// <summary>
    ///  Creates a port with its 9902 and its device.
    /// </summary>
    /// <param name="id">The device's id.</param>
    /// <param name="name">The device's name, as the DSR knows the port.</param>
    /// <param name="controller">Where the 9902 is, for the device's description.</param>
    internal Ti99SerialPort(string id, string name, string controller)
    {
        Uart = new()
        {
            ClearToSend = true,
            DataSetReady = true
        };

        Uart.Transmitted = Send;
        Device = OutputDevice.SerialPort(id, name, "TI RS232 card (PHP1220)", controller);
        Sender = new(this);
        Device.Input = Sender;
        PowerOn();
    }

    /// <summary>
    ///  Gets the port's TMS 9902.
    /// </summary>
    public Tms9902 Uart { get; }

    /// <summary>
    ///  Gets the port's output, which the host sends to a file.
    /// </summary>
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets the far end of the line, which sends the host's characters to the 9902 at its rate.
    /// </summary>
    public SerialSender Sender { get; }

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets the processor clocks one character takes at the 9902's receive rate and format.
    /// </summary>
    public int CyclesPerCharacter => (int)Math.Min(Uart.ClocksPerCharacter, int.MaxValue);

    /// <inheritdoc/>
    public bool CanReceive => Uart.CanReceive;

    /// <inheritdoc/>
    public void Receive(byte value) => Uart.Receive(value);

    /// <summary>
    ///  Runs the 9902 and the far end of its line.
    /// </summary>
    /// <param name="clocks">The processor clocks, the 9902's φ.</param>
    public void Advance(long clocks)
    {
        Sender.Advance((int)Math.Min(clocks, int.MaxValue));
        Uart.Advance(clocks);
    }

    /// <summary>
    ///  Resets the 9902 as power-up leaves it here, with DSCH clear (the model's reading). The far end of the line
    ///  keeps what waits there.
    /// </summary>
    internal void PowerOn()
    {
        Uart.Reset();

        // A write to DSCENB clears DSCH, which setting CTS and DSR in the constructor left set.
        Uart.WriteBit(21, value: false);
    }

    private void Send(byte value)
    {
        Device.Send(value);
        Transmitted?.Invoke(value);
    }
}
