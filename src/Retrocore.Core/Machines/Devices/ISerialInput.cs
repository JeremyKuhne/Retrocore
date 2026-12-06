// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  The far end of a serial port's line, which the host sends characters into: typed, pasted or from a file.
/// </summary>
/// <remarks>
///  <para>
///   Characters queue and go to the port at its line's rate, as the machine runs. Nothing here is thread-safe: the
///   host calls it only while the machine is not running a step.
///  </para>
/// </remarks>
public interface ISerialInput
{
    /// <summary>
    ///  Gets the number of characters queued but not yet sent to the port.
    /// </summary>
    int Pending { get; }

    /// <summary>
    ///  Gets why the port cannot take characters as it is set up, such as a cable that carries no data to it, or
    ///  null when it can.
    /// </summary>
    string? Refusal { get; }

    /// <summary>
    ///  Queues characters to send after those already queued.
    /// </summary>
    /// <param name="values">The characters.</param>
    /// <exception cref="InvalidOperationException">The port cannot take characters (<see cref="Refusal"/>).</exception>
    void Send(ReadOnlySpan<byte> values);

    /// <summary>
    ///  Forgets the characters not yet sent.
    /// </summary>
    void Clear();
}
