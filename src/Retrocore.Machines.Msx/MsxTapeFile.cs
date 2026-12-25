// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  The files that MSX-BASIC writes on a cassette (MSX2 Technical Handbook, chapter 5, section 2.5).
/// </summary>
public enum MsxTapeFile
{
    /// <summary>
    ///  A program that <c>CSAVE</c> wrote, in BASIC's tokens, which <c>CLOAD</c> reads.
    /// </summary>
    Basic,

    /// <summary>
    ///  Text that <c>SAVE</c> or <c>OPEN</c> wrote, which <c>RUN "CAS:"</c> runs when it is a program.
    /// </summary>
    Text,

    /// <summary>
    ///  Memory that <c>BSAVE</c> wrote, which <c>BLOAD</c> reads, and starts with <c>,R</c>.
    /// </summary>
    Memory
}
