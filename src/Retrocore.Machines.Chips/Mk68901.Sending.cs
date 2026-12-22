// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Mk68901
{
    /// <summary>
    ///  What the transmitter is sending.
    /// </summary>
    private enum Sending
    {
        /// <summary>
        ///  Nothing: the output is marking, or in its disabled state.
        /// </summary>
        Nothing,

        /// <summary>
        ///  The one bit ahead of the first character after the transmitter is enabled.
        /// </summary>
        Mark,

        /// <summary>
        ///  A character.
        /// </summary>
        Character,

        /// <summary>
        ///  A break.
        /// </summary>
        Break
    }
}
