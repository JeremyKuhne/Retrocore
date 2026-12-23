// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal;

/// <summary>
///  A p-code of the p-System's version IV.0.
/// </summary>
/// <param name="Code">Its byte.</param>
/// <param name="Mnemonic">Its name, such as <c>LDCB</c>.</param>
/// <param name="Operands">The parameters after it.</param>
public sealed record PSystemOpcode(byte Code, string Mnemonic, IReadOnlyList<PSystemOperand> Operands);
