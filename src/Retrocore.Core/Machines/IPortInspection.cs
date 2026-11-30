// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  Reading a CPU's separate I/O space for a debugger, as an 8080 or Z80 machine's <c>IN</c> would, without the side
///  effects a read has.
/// </summary>
public interface IPortInspection
{
    /// <summary>
    ///  Reads what an <c>IN</c> from a port would, without side effects: no status flag clears and no byte is taken.
    /// </summary>
    /// <param name="port">The port, as the CPU puts it on the address bus.</param>
    /// <returns>The byte.</returns>
    byte PeekPort(ushort port);
}
