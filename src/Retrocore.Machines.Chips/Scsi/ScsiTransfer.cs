// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips.Scsi;

/// <summary>
///  What a <see cref="ScsiTarget"/>'s command does next.
/// </summary>
public enum ScsiTransfer
{
    /// <summary>
    ///  Nothing more: the command ends with its status.
    /// </summary>
    None,

    /// <summary>
    ///  The target sends its buffer to the initiator.
    /// </summary>
    In,

    /// <summary>
    ///  The initiator sends the buffer's bytes to the target.
    /// </summary>
    Out
}
