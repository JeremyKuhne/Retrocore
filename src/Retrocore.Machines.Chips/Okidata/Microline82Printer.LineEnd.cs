// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Microline82Printer
{
    /// <summary>
    ///  How the last line ended, for as long as nothing is gathered after it.
    /// </summary>
    private enum LineEnd
    {
        /// <summary>
        ///  With all that belongs to it.
        /// </summary>
        Done,

        /// <summary>
        ///  It was full and is printed, and the paper hasn't moved on.
        /// </summary>
        Full,

        /// <summary>
        ///  It was full, and its graphics have fed the paper.
        /// </summary>
        FullAndFed,

        /// <summary>
        ///  A carriage return ended it, and its graphics have fed the paper for the line feed to come.
        /// </summary>
        Fed
    }
}
