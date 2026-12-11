// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  One SingleStepTests m68000 test.
/// </summary>
/// <param name="Name">The test's name, with its opcode.</param>
/// <param name="Initial">The state before.</param>
/// <param name="Final">The state after.</param>
/// <param name="Transactions">The bus transactions in order.</param>
/// <param name="Clocks">The clocks the instruction takes.</param>
internal sealed record M68000SingleStepTest(
    string Name,
    M68000SingleStepState Initial,
    M68000SingleStepState Final,
    List<M68000Transaction> Transactions,
    int Clocks);
