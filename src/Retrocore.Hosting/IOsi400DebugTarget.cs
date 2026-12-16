// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Osi;

namespace Retrocore.Hosting;

/// <summary>
///  What every Model 400 target has, whichever its CPU.
/// </summary>
internal interface IOsi400DebugTarget
{
    /// <summary>
    ///  Gets the machine.
    /// </summary>
    Osi400Machine Machine { get; }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the monitor sets up the ACIA for the program's
    ///  calls to it.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    void Boot(double seconds);
}
