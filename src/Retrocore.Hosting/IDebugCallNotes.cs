// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A processor that knows more of the calls in its machine's programs than their instructions say, for the
///  Disassembly view: the system call a jump makes, and the parameters that follow it.
/// </summary>
internal interface IDebugCallNotes
{
    /// <summary>
    ///  Says what an instruction calls, such as <c>tool NewWindow</c>.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <param name="index">What the instruction before it loaded X with, or null.</param>
    /// <param name="stopped">Whether the CPU is stopped at it, so that its registers are the call's.</param>
    /// <returns>The note, or null when there is nothing to say.</returns>
    string? CallNote(uint address, int? index, bool stopped);

    /// <summary>
    ///  Gets the sizes of the parameters that follow a call's instruction, which it returns past.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <returns>Each parameter's size in bytes, 2 or 4, in order.</returns>
    IReadOnlyList<int> CallParameters(uint address);
}
