// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  One instruction of a trace: the T-states before it, the registers, and its address.
/// </summary>
/// <param name="Clocks">The T-states run before it.</param>
/// <param name="AF">AF.</param>
/// <param name="BC">BC.</param>
/// <param name="DE">DE.</param>
/// <param name="HL">HL.</param>
/// <param name="IX">IX.</param>
/// <param name="IY">IY.</param>
/// <param name="SP">SP.</param>
/// <param name="PC">The instruction's address.</param>
internal readonly record struct ColecoTraceRow(
    ulong Clocks, ushort AF, ushort BC, ushort DE, ushort HL, ushort IX, ushort IY, ushort SP, ushort PC)
{
    /// <inheritdoc/>
    public override string ToString() =>
        $"{Clocks,10} {AF:x4} {BC:x4} {DE:x4} {HL:x4} {IX:x4} {IY:x4} {SP:x4} {PC:X4}";
}
