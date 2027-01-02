// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.States;

namespace Retrocore.Tests;

/// <summary>
///  Test parallel printer that asserts <see cref="PrinterLines.Busy"/> for a fixed number of ticks after each strobe.
/// </summary>
internal sealed class BusyTestPrinter : IParallelPrinter
{
    private readonly int _busyCycles;
    private long _busyRemaining;

    /// <summary>
    ///  Creates a busy-asserting test printer.
    /// </summary>
    /// <param name="busyCycles">Ticks to remain busy after each strobed byte.</param>
    public BusyTestPrinter(int busyCycles)
    {
        _busyCycles = busyCycles;
        Device = OutputDevice.Printer("Busy test printer", "parallel test");
    }

    /// <summary>
    ///  Gets or sets whether the printer asserts <see cref="PrinterLines.Selected"/>.
    /// </summary>
    public bool Selected { get; set; } = true;

    /// <inheritdoc/>
    public OutputDevice Device { get; }

    /// <inheritdoc/>
    public PrinterLines Lines => !Selected
        ? PrinterLines.None
        : _busyRemaining > 0
            ? PrinterLines.Selected | PrinterLines.Busy
            : PrinterLines.Selected;

    /// <inheritdoc/>
    public Action? LinesChanged { get; set; }

    /// <inheritdoc/>
    public void Strobe(byte value)
    {
        Device.Send(value);
        _busyRemaining = _busyCycles;
        LinesChanged?.Invoke();
    }

    /// <inheritdoc/>
    public void Advance(long ticks)
    {
        if (_busyRemaining <= 0)
        {
            return;
        }

        _busyRemaining = Math.Max(0, _busyRemaining - ticks);
        if (_busyRemaining == 0)
        {
            LinesChanged?.Invoke();
        }
    }

    ulong IStateful.StateLayout => 0;

    void IStateful.WriteState(StateWriter writer) => throw new NotSupportedException();

    void IStateful.ReadState(StateReader reader) => throw new NotSupportedException();
}
