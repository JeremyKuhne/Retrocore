// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.Printers;

public sealed partial class CommodorePrinterPort
{
    /// <summary>
    ///  Where the port is in the protocol.
    /// </summary>
    private enum Phase
    {
        /// <summary>
        ///  Nothing is for the printer until ATN is pulled.
        /// </summary>
        Idle,

        /// <summary>
        ///  ATN was pulled, and the talker hasn't pulled CLK yet.
        /// </summary>
        Attention,

        /// <summary>
        ///  DATA is held until the talker and the printer are ready.
        /// </summary>
        Hold,

        /// <summary>
        ///  Both are ready, and the first bit is to come.
        /// </summary>
        Ready,

        /// <summary>
        ///  The byte is the last one, and DATA is pulled to say that it is known.
        /// </summary>
        End,

        /// <summary>
        ///  CLK is low before a bit.
        /// </summary>
        BitLow,

        /// <summary>
        ///  CLK is high, with a bit on DATA.
        /// </summary>
        BitHigh,

        /// <summary>
        ///  Another device was called, which is acknowledged before the bus is left to it.
        /// </summary>
        Pass
    }
}
