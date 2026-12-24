// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Mx80Printer
{
    /// <summary>
    ///  How a <see cref="LineItem"/> is struck.
    /// </summary>
    [Flags]
    private enum LineStyles : byte
    {
        /// <summary>
        ///  Once.
        /// </summary>
        None = 0,

        /// <summary>
        ///  Each dot twice as wide.
        /// </summary>
        Wide = 0x01,

        /// <summary>
        ///  Again half a dot to the right.
        /// </summary>
        Emphasized = 0x02,

        /// <summary>
        ///  In two passes.
        /// </summary>
        DoubleStrike = 0x04,

        /// <summary>
        ///  With a line below.
        /// </summary>
        Underlined = 0x08,

        /// <summary>
        ///  Small, with the head's upper pins.
        /// </summary>
        Superscript = 0x10,

        /// <summary>
        ///  Small, with the head's lower pins.
        /// </summary>
        Subscript = 0x20
    }
}
