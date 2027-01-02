// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Devices;

/// <summary>
///  A printer that goes at the end of a computer's Centronics cable (<see cref="ParallelPort.Connect"/>).
/// </summary>
public interface IParallelPrinter : IStateful
{
    /// <summary>
    ///  Gets the printer as a device, whose file takes what it prints.
    /// </summary>
    OutputDevice Device { get; }

    /// <summary>
    ///  Gets the lines that it answers on.
    /// </summary>
    PrinterLines Lines { get; }

    /// <summary>
    ///  Gets or sets what to call at each change of <see cref="Lines"/>, those in the middle of an
    ///  <see cref="Advance"/> among them.
    /// </summary>
    Action? LinesChanged { get; set; }

    /// <summary>
    ///  Takes the character on the data lines, as <c>STROBE</c> goes low.
    /// </summary>
    /// <param name="value">The character.</param>
    void Strobe(byte value);

    /// <summary>
    ///  Runs the printer for a time.
    /// </summary>
    /// <param name="ticks">The time, in the <see cref="ParallelPort.TicksPerSecond"/> of its port.</param>
    void Advance(long ticks);
}
