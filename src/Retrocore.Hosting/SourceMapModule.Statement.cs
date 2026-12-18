// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

internal sealed partial class SourceMapModule
{
    /// <summary>
    ///  One emitted statement.
    /// </summary>
    /// <param name="Address">The CPU address of its first byte.</param>
    /// <param name="Bytes">The bytes it assembled to, which memory must hold for its source to apply.</param>
    /// <param name="Chain">Its source levels, innermost first.</param>
    /// <param name="EntryDepth">How many innermost levels' invocations begin with it.</param>
    /// <param name="Data">Whether it is data, such as <c>.byte</c>, rather than an instruction.</param>
    /// <param name="Mask">Its CPU's address bus mask.</param>
    /// <param name="FirstLength">The byte count in the first contiguous run.</param>
    /// <param name="SecondAddress">Where the remaining bytes run if the statement wraps.</param>
    private sealed record Statement(
        uint Address,
        byte[] Bytes,
        SourceLine[] Chain,
        int EntryDepth,
        bool Data,
        uint Mask,
        int FirstLength,
        uint SecondAddress)
    {
        /// <summary>
        ///  Gets the mapped CPU address of a byte by its offset in the emitted statement.
        /// </summary>
        /// <param name="offset">The emitted byte offset.</param>
        /// <returns>The address as the CPU sees it.</returns>
        internal uint AddressOf(int offset) => offset < FirstLength
            ? (Address + (uint)offset) & Mask
            : (SecondAddress + (uint)(offset - FirstLength)) & Mask;
    }
}
