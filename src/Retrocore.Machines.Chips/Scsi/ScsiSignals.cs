// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips.Scsi;

/// <summary>
///  The SCSI bus's control signals, set where the signal is true: its line is low.
/// </summary>
[Flags]
public enum ScsiSignals
{
    /// <summary>
    ///  None of them.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Input/Output: with <see cref="Control"/> and <see cref="Message"/> gives the phase; true moves data to the
    ///  initiator.
    /// </summary>
    Input = 1 << 0,

    /// <summary>
    ///  Control/Data: true for commands, status and messages.
    /// </summary>
    Control = 1 << 1,

    /// <summary>
    ///  Message: true for messages.
    /// </summary>
    Message = 1 << 2,

    /// <summary>
    ///  Request, the target's half of the handshake that moves a byte.
    /// </summary>
    Request = 1 << 3,

    /// <summary>
    ///  Acknowledge, the initiator's half of the handshake.
    /// </summary>
    Acknowledge = 1 << 4,

    /// <summary>
    ///  Attention: the initiator has a message for the target.
    /// </summary>
    Attention = 1 << 5,

    /// <summary>
    ///  Select, which an initiator picks a target with, or a target an initiator.
    /// </summary>
    Select = 1 << 6,

    /// <summary>
    ///  Busy: the bus is in use.
    /// </summary>
    Busy = 1 << 7,

    /// <summary>
    ///  Reset, which clears the bus.
    /// </summary>
    Reset = 1 << 8,

    /// <summary>
    ///  The three signals that give the phase.
    /// </summary>
    Phase = Input | Control | Message
}
