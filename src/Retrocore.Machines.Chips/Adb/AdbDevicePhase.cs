// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  What an <see cref="AdbDevice"/> is doing on the bus.
/// </summary>
internal enum AdbDevicePhase
{
    /// <summary>
    ///  Waiting for an Attention signal.
    /// </summary>
    Idle,

    /// <summary>
    ///  In the Sync signal, whose end begins the command.
    /// </summary>
    Sync,

    /// <summary>
    ///  Taking the command's eight bits.
    /// </summary>
    Command,

    /// <summary>
    ///  In the command's stop bit, which a Service Request lengthens.
    /// </summary>
    Stop,

    /// <summary>
    ///  Letting the host release the bus before it answers a Talk.
    /// </summary>
    Turnaround,

    /// <summary>
    ///  Sending its answer.
    /// </summary>
    Sending,

    /// <summary>
    ///  Taking a Listen's data.
    /// </summary>
    Listening
}
