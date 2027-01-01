// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Mpu401
{
    /// <summary>
    ///  What the host's data bytes are.
    /// </summary>
    private enum ExpectedKind
    {
        /// <summary>
        ///  The byte that a command from <c>E0h</c> takes.
        /// </summary>
        CommandValue,

        /// <summary>
        ///  A track's time with a message or a mark.
        /// </summary>
        TrackMessage,

        /// <summary>
        ///  A voice message to send at once.
        /// </summary>
        Message,

        /// <summary>
        ///  An exclusive or common message to send at once.
        /// </summary>
        SystemMessage,

        /// <summary>
        ///  The conductor's time with a command.
        /// </summary>
        ConductorCommand
    }
}
