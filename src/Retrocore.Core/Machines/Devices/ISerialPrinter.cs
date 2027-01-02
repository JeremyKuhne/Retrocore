// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Devices;

/// <summary>
///  A printer at the end of a computer's serial line, as the line sees it.
/// </summary>
public interface ISerialPrinter : IStateful
{
    /// <summary>
    ///  Gets the printer as a device, whose file takes the pages.
    /// </summary>
    OutputDevice Device { get; }

    /// <summary>
    ///  Gets whether the printer says that it can take characters: its DTR output.
    /// </summary>
    bool IsReady { get; }

    /// <summary>
    ///  Gets or sets what to call at each change of <see cref="IsReady"/>.
    /// </summary>
    Action? ReadyChanged { get; set; }

    /// <summary>
    ///  Sets what takes the characters that the printer sends to the computer. Most printers send none.
    /// </summary>
    /// <param name="take">What takes them.</param>
    void AnswerTo(Action<byte> take)
    {
    }

    /// <summary>
    ///  Takes a character from the line.
    /// </summary>
    /// <param name="value">The character.</param>
    void Receive(byte value);

    /// <summary>
    ///  Runs the printer for a time.
    /// </summary>
    /// <param name="ticks">The time, in the ticks that it was made for.</param>
    void Advance(long ticks);
}
