// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class MacRealTimeClock
{
    /// <summary>
    ///  What the next bits of a transfer are.
    /// </summary>
    private enum Phase
    {
        /// <summary>
        ///  The command byte.
        /// </summary>
        Command,

        /// <summary>
        ///  The rest of an address in the 256 bytes.
        /// </summary>
        Address,

        /// <summary>
        ///  The byte read or written.
        /// </summary>
        Data,

        /// <summary>
        ///  Nothing, until the chip is disabled.
        /// </summary>
        Done
    }
}
