// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

public sealed partial class AltoMicroassembler
{
    /// <summary>
    ///  What a microaddress holds while assembling.
    /// </summary>
    private enum Slot : byte
    {
        /// <summary>
        ///  Nothing: the next unlabeled statement may go here.
        /// </summary>
        Free,

        /// <summary>
        ///  A predefined label's place.
        /// </summary>
        Reserved,

        /// <summary>
        ///  A statement.
        /// </summary>
        Used
    }
}
