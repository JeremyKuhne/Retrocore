// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

/// <summary>
///  Shared classifications of disassembly flow paths.
/// </summary>
internal static class DisassemblyFlowExtensions
{
    /// <summary>
    ///  Gets whether an instruction may continue at the next sequential address.
    /// </summary>
    /// <param name="flow">The instruction's flow category.</param>
    /// <returns>Whether a fall-through path is possible.</returns>
    internal static bool CanFallThrough(this DisassemblyFlow flow) => flow is
        DisassemblyFlow.Next
            or DisassemblyFlow.ConditionalBranch
            or DisassemblyFlow.Call
            or DisassemblyFlow.Wait
            or DisassemblyFlow.Repeat;

    /// <summary>
    ///  Gets whether an instruction may continue sequentially without taking a conditional transfer.
    /// </summary>
    /// <param name="flow">The instruction's flow category.</param>
    /// <returns>Whether sequential analysis may proceed without branching.</returns>
    internal static bool CanContinueStraight(this DisassemblyFlow flow) => flow is
        DisassemblyFlow.Next
            or DisassemblyFlow.Call
            or DisassemblyFlow.Wait
            or DisassemblyFlow.Repeat;
}
