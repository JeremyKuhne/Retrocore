// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  A serial interface board in a printer that is made for a Centronics cable, for a computer that has only a serial
///  port: its characters wait here until the printer takes them.
/// </summary>
/// <remarks>
///  <para>
///   Epson's own boards with a 2K buffer (#8145, #8150 and #8151) hold the busy line, the plug's DTR, "to signal when
///   printer is ready to accept data" (<i>MX Printer Manual</i>, appendix K). How full the buffer is then isn't said;
///   this one is busy from when fewer than 256 characters fit until it is half empty. A computer that sends on
///   regardless loses what doesn't fit.
///  </para>
/// </remarks>
public sealed class SerialPrinterInterface
{
    private const int Size = 2048;
    private const int Reserve = 256;

    private readonly Queue<byte> _waiting = new(Size);

    /// <summary>
    ///  Creates the board, with no printer yet.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the serial I/O port</c>.</param>
    public SerialPrinterInterface(long ticksPerSecond, string controller) => Port = new(ticksPerSecond, controller);

    /// <summary>
    ///  Gets the printer's own port, which the board drives.
    /// </summary>
    public ParallelPort Port { get; }

    /// <summary>
    ///  Gets whether the board says that it can take characters.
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
        if (IsReady && _waiting.Count > Size - Reserve) { SetReady(value: false); }
    }

    /// <summary>
    ///  Runs the board and the printer for a time.
    /// </summary>
    /// <param name="ticks">The time.</param>
    public void Advance(long ticks)
    {
        Port.Advance(ticks);
        if (_waiting.Count == 0 || (Port.Lines & PrinterLines.Busy) != 0)
        {
            return;
        }

        Port.Strobe(_waiting.Dequeue());
        if (!IsReady && _waiting.Count <= Size / 2) { SetReady(value: true); }
    }

    private void SetReady(bool value)
    {
        IsReady = value;
        ReadyChanged?.Invoke();
    }
}
