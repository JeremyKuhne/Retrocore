// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Tests;

/// <summary>
///  One SingleStepTests m68000 transaction: a bus cycle or idle clocks.
/// </summary>
/// <param name="Kind">The kind.</param>
/// <param name="Clocks">The clocks it takes.</param>
/// <param name="FunctionCode">A cycle's function code.</param>
/// <param name="Address">A cycle's address.</param>
/// <param name="Data">The data bus.</param>
/// <param name="Strobes">The data strobes.</param>
internal readonly record struct M68000Transaction(
    M68000TransactionKind Kind,
    int Clocks,
    int FunctionCode,
    uint Address,
    ushort Data,
    M68000DataStrobes Strobes)
{
    /// <inheritdoc/>
    public override string ToString() => Kind == M68000TransactionKind.Idle
        ? $"n {Clocks}"
        : $"{Kind} {Clocks} fc{FunctionCode} ${Address:X6} ${Data:X4} {Strobes}";
}
