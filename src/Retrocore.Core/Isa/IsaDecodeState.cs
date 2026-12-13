// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  The mode bits known at an instruction boundary. Emulation forces both effective widths to eight bits.
/// </summary>
/// <param name="E">Whether emulation mode is active, or null if unknown.</param>
/// <param name="M">Whether the accumulator is eight bits wide, or null if unknown.</param>
/// <param name="X">Whether the index registers are eight bits wide, or null if unknown.</param>
public readonly record struct IsaDecodeState(bool? E, bool? M, bool? X)
{
    /// <summary>
    ///  Resolves a state-dependent byte count.
    /// </summary>
    /// <param name="width">The kind of count.</param>
    /// <returns>The count, or null when the required mode bit is unknown.</returns>
    internal int? ByteCount(IsaStateWidth width) => width switch
    {
        IsaStateWidth.Accumulator => RegisterBytes(M),
        IsaStateWidth.Index => RegisterBytes(X),
        IsaStateWidth.InterruptFrame => E is bool emulation ? emulation ? 3 : 4 : null,
        _ => throw new ArgumentOutOfRangeException(nameof(width))
    };

    private int? RegisterBytes(bool? narrow) => (E, narrow) switch
    {
        (true, _) or (_, true) => 1,
        (false, false) => 2,
        _ => null
    };
}
