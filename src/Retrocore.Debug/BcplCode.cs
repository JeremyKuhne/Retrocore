// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  What the BCPL compiler's or the assembler's listing tells of a source's code.
/// </summary>
/// <param name="Places">Which source line the code is for, in order, each up to the next.</param>
/// <param name="Procedures">BCPL's procedures, with the local variables each uses.</param>
internal sealed record BcplCode(IReadOnlyList<BcplPlace> Places, IReadOnlyList<BcplProcedure> Procedures);
