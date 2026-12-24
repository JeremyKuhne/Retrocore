// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class ImageWriter
{
    /// <summary>
    ///  Where the characters come from.
    /// </summary>
    private enum FontKind
    {
        /// <summary>
        ///  The printer's own.
        /// </summary>
        Normal,

        /// <summary>
        ///  The custom ones, by the characters they were loaded for.
        /// </summary>
        Custom,

        /// <summary>
        ///  The custom ones that were loaded for the characters with the eighth bit, by those without it.
        /// </summary>
        CustomHigh,

        /// <summary>
        ///  The printer's own, with MouseText in place of the capital letters.
        /// </summary>
        MouseText
    }
}
