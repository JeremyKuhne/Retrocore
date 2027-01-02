// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Devices;

/// <summary>
///  A computer's Centronics port and what is at the end of its cable: a printer that the host connects, or, until it
///  does, one that is always ready and sends each character to its device's file as it comes.
/// </summary>
/// <remarks>
///  <para>
///   The machine calls <see cref="Strobe"/> as its strobe reaches the printer, reads <see cref="Lines"/> and calls
///   <see cref="Advance"/> as time passes. A machine that must see an edge, as a card whose interrupt the acknowledge
///   pulse makes, gets each change from <see cref="LinesChanged"/>. The one that is always ready acknowledges a
///   character at once, until the next <see cref="Advance"/>.
///  </para>
///  <para>
///   What the computer can drive besides, <c>INIT</c>, <c>AUTO FEED XT</c> and <c>SLCT IN</c>, isn't here.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class ParallelPort
{
    [NotState("What was printed stays printed")]
    private readonly OutputDevice _capture;
    private bool _acknowledges;

    /// <summary>
    ///  Gets or sets the callback when an idle connector starts needing clocks.
    /// </summary>
    [NotState("Set as the machine is built")]
    internal Action? Wake { get; set; }

    /// <summary>
    ///  Creates the port, with nothing but a file at its end.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the PIO's port B</c>.</param>
    /// <param name="id">The device's identifier, for a machine that can have more than one port.</param>
    /// <param name="name">The device's name.</param>
    /// <param name="description">What the device is, where the port isn't known to be a plain Centronics one.</param>
    public ParallelPort(
        long ticksPerSecond,
        string controller,
        string id = "printer",
        string name = "Printer",
        string description = "Centronics parallel printer")
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(ticksPerSecond, 1);
        TicksPerSecond = ticksPerSecond;
        _capture = OutputDevice.Printer(description, controller, id, name);
    }

    /// <summary>
    ///  Gets how many of <see cref="Advance"/>'s ticks a second has.
    /// </summary>
    public long TicksPerSecond { get; }

    /// <summary>
    ///  Gets the printer that the host connected, or null without one.
    /// </summary>
    [NotStateYet]
    public IParallelPrinter? Printer { get; private set; }

    /// <summary>
    ///  Gets whether advancing time would do nothing: no connected printer and no pending acknowledge pulse.
    /// </summary>
    public bool IsIdle => Printer is null && !_acknowledges;

    /// <summary>
    ///  Gets whether anything takes what is printed: a connected printer, or for the port's own device a file or a host
    ///  that watches it. A machine whose lines read differently with nothing on its connector asks this.
    /// </summary>
    public bool IsAttached => Printer is not null || _capture.Media is not null || _capture.Watched;

    /// <summary>
    ///  Gets the device whose file takes what is printed: the connected printer's, or the port's own.
    /// </summary>
    public OutputDevice Device => Printer?.Device ?? _capture;

    /// <summary>
    ///  Gets the lines that the printer answers on.
    /// </summary>
    public PrinterLines Lines => Printer?.Lines
        ?? (_acknowledges ? PrinterLines.Selected | PrinterLines.Acknowledge : PrinterLines.Selected);

    /// <summary>
    ///  Gets or sets what to call at each change of <see cref="Lines"/>.
    /// </summary>
    [NotState("Set as the machine is built")]
    public Action? LinesChanged { get; set; }

    /// <summary>
    ///  Connects a printer, before the computer uses the port.
    /// </summary>
    /// <param name="printer">The printer, made for <see cref="TicksPerSecond"/>.</param>
    /// <exception cref="InvalidOperationException">There is one already.</exception>
    public void Connect(IParallelPrinter printer)
    {
        ArgumentNullException.ThrowIfNull(printer);
        if (Printer is not null) { throw new InvalidOperationException($"The port has the {Device.Info.Name}."); }
        Printer = printer;
        printer.LinesChanged = () => LinesChanged?.Invoke();
        Wake?.Invoke();
        LinesChanged?.Invoke();
    }

    /// <summary>
    ///  Has the printer take a character, as <c>STROBE</c> goes low.
    /// </summary>
    /// <param name="value">The character on the data lines.</param>
    public void Strobe(byte value)
    {
        if (Printer is { } printer)
        {
            printer.Strobe(value);
            return;
        }

        _capture.Send(value);
        if (!_acknowledges)
        {
            _acknowledges = true;
            Wake?.Invoke();
            LinesChanged?.Invoke();
        }
    }

    /// <summary>
    ///  Runs the printer for a time.
    /// </summary>
    /// <param name="ticks">The time.</param>
    public void Advance(long ticks)
    {
        if (Printer is { } printer)
        {
            printer.Advance(ticks);
        }
        else if (_acknowledges)
        {
            _acknowledges = false;
            LinesChanged?.Invoke();
        }
    }
}
