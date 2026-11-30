// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Bus
{
    /// <summary>
    ///  The Expansion Interface's real-time clock.
    /// </summary>
    internal struct State
    {
        /// <summary>
        ///  The cycles since the clock's last tick.
        /// </summary>
        public int Tick;

        /// <summary>
        ///  Whether the clock's interrupt is latched.
        /// </summary>
        public bool Clock;
    }
}
