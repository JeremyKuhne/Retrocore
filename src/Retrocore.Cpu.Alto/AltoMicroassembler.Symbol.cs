// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

public sealed partial class AltoMicroassembler
{
    /// <summary>
    ///  A symbol as appendix I gives it.
    /// </summary>
    /// <param name="Word1">The type (top six bits) and value used except as an assignment's source.</param>
    /// <param name="Word2">The type and value used as an assignment's source; 0 if it can't be one.</param>
    /// <param name="Attributes">The destination's requirements and the source's attributes.</param>
    private readonly record struct Symbol(int Word1, int Word2, int Attributes);
}
