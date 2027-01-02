// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.States;

namespace Retrocore.Tests;

/// <summary>
///  A printer that is busy when a test says so, and keeps what it takes.
/// </summary>
internal sealed class SwitchedPrinter : IParallelPrinter
{
    /// <summary>
    ///  Gets the characters that it took.
    /// </summary>
    public List<byte> Taken { get; } = [];

    /// <inheritdoc/>
    public OutputDevice Device { get; } = OutputDevice.Printer("A test's printer", "a test");

    /// <inheritdoc/>
    public PrinterLines Lines { get; set; }

    /// <inheritdoc/>
    public Action? LinesChanged { get; set; }

    /// <inheritdoc/>
    public void Strobe(byte value) => Taken.Add(value);

    /// <inheritdoc/>
    public void Advance(long ticks)
    {
    }

    ulong IStateful.StateLayout => 0;

    void IStateful.WriteState(StateWriter writer) => throw new NotSupportedException();

    void IStateful.ReadState(StateReader reader) => throw new NotSupportedException();
}
