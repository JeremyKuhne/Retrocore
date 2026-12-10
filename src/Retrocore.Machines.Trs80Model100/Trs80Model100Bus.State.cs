// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80Model100;

public sealed partial class Trs80Model100Bus
{
    /// <summary>
    ///  The bus's captured scalars: the keyboard and LCD select, the system control port, the speaker, and the modem
    ///  port's last value.
    /// </summary>
    internal struct State
    {
        /// <summary>
        ///  The keyboard column and LCD driver select: the 8155's port A, and port B's low two bits.
        /// </summary>
        internal int Select;

        /// <summary>
        ///  The system control port, $E0.
        /// </summary>
        internal byte Control;

        /// <summary>
        ///  The speaker's level.
        /// </summary>
        internal bool Speaker;

        /// <summary>
        ///  The modem port's last value.
        /// </summary>
        internal byte ModemControl;

        /// <summary>
        ///  The CPU cycles the RS-232 line has been ready to send.
        /// </summary>
        internal int SerialReady;

        /// <summary>
        ///  Whether the RS-232 line's far end holds its characters after the machine's XOFF.
        /// </summary>
        internal bool SerialStopped;
    }
}
