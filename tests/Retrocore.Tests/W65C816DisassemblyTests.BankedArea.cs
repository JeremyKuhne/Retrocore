// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

public sealed partial class W65C816DisassemblyTests
{
    /// <summary>
    ///  The two mapped areas of the test target's bank window.
    /// </summary>
    private enum BankedArea
    {
        /// <summary>
        ///  The bank before its final byte.
        /// </summary>
        Ram,

        /// <summary>
        ///  The bank's final byte.
        /// </summary>
        Rom
    }
}
