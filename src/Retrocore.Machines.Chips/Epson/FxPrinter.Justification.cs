// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class FxPrinter
{
    /// <summary>
    ///  Where the FX-850 has its lines, by the numbers of <c>ESC a</c>.
    /// </summary>
    private enum Justification
    {
        /// <summary>
        ///  At the left margin.
        /// </summary>
        Left,

        /// <summary>
        ///  Between the margins.
        /// </summary>
        Centered,

        /// <summary>
        ///  At the right margin.
        /// </summary>
        Right,

        /// <summary>
        ///  At both margins, with wider blanks.
        /// </summary>
        Full
    }
}
