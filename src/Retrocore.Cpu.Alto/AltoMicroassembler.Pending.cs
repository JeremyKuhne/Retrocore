// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

public sealed partial class AltoMicroassembler
{
    /// <summary>
    ///  A microinstruction whose NEXT is still to be filled in.
    /// </summary>
    /// <param name="Address">The microinstruction's address.</param>
    /// <param name="Label">The goto's label, or <see langword="null"/> for the next statement.</param>
    /// <param name="File">The statement's file.</param>
    /// <param name="Line">The statement's line.</param>
    private readonly record struct Pending(int Address, string? Label, string File, int Line);
}
