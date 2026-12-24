// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.Printers;

internal sealed partial class Mps802Format
{
    /// <summary>
    ///  What a part of a format is.
    /// </summary>
    private enum Kind
    {
        /// <summary>
        ///  Characters that are printed as they are.
        /// </summary>
        Literal,

        /// <summary>
        ///  A field for text.
        /// </summary>
        Text,

        /// <summary>
        ///  A field for a number.
        /// </summary>
        Number
    }
}
