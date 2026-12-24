// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  A printer's serial port, for a computer that has only a serial port: an interface board in a printer that is made for
///  a Centronics cable, whose characters wait here until the printer takes them, or the printer's own.
/// </summary>
/// <remarks>
///  <para>
///   Epson's own boards with a 2K buffer (#8145, #8150 and #8151) hold the busy line, the plug's DTR, "to signal when
///   printer is ready to accept data" (<i>MX Printer Manual</i>, appendix K). How full the buffer is then isn't said;
///   this one is busy from when fewer than 256 characters fit until it is half empty. A computer that sends on
///   regardless loses what doesn't fit.
///  </para>
///  <para>
///   A printer's own port has no buffer, and is busy whenever the printer is: Radio Shack's DMP-100 (<i>Operation
///   Manual</i>, "Time Chart of Serial Input"). A computer that sends on a little, as one whose serial chip has a
///   character waiting does, loses nothing here all the same.
///  </para>
/// </remarks>
public sealed class SerialPrinterInterface
{
    private const int Size = 2048;
    private const int Reserve = 256;

    private readonly Queue<byte> _waiting = new(Size);

    /// <summary>
    ///  Creates the port, with no printer yet.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the serial I/O port</c>.</param>
    /// <param name="isBuiltIn">Whether it is the printer's own port, and not a board with a buffer.</param>
    public SerialPrinterInterface(long ticksPerSecond, string controller, bool isBuiltIn = false)
    {
        Port = new(ticksPerSecond, controller);
        IsBuiltIn = isBuiltIn;
    }

    /// <summary>
    ///  Gets whether it is the printer's own port, and not a board with a buffer.
    /// </summary>
    public bool IsBuiltIn { get; }

    /// <summary>
    ///  Gets the printer's parallel port, which this drives.
    /// </summary>
    public ParallelPort Port { get; }

    /// <summary>
    ///  Gets whether it says that it can take characters.
    /// </summary>
    public bool IsReady { get; private set; } = true;

    /// <summary>
    ///  Gets or sets what to call at each change of <see cref="IsReady"/>.
    /// </summary>
    public Action? ReadyChanged { get; set; }

    /// <summary>
    ///  Takes a character from the line.
    /// </summary>
    /// <param name="value">The character.</param>
    public void Receive(byte value)
    {
        if (_waiting.Count < Size) { _waiting.Enqueue(value); }
        if (IsReady && _waiting.Count > (IsBuiltIn ? 0 : Size - Reserve)) { SetReady(value: false); }
    }

    /// <summary>
    ///  Runs the port and the printer for a time.
    /// </summary>
    /// <param name="ticks">The time.</param>
    public void Advance(long ticks)
    {
        Port.Advance(ticks);
        if ((Port.Lines & PrinterLines.Busy) != 0)
        {
            return;
        }

        if (_waiting.TryDequeue(out byte value))
        {
            Port.Strobe(value);
            if (!IsReady && !IsBuiltIn && _waiting.Count <= Size / 2) { SetReady(value: true); }
        }
        else if (!IsReady)
        {
            SetReady(value: true);
        }
    }

    private void SetReady(bool value)
    {
        IsReady = value;
        ReadyChanged?.Invoke();
    }
}
