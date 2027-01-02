// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  Where each of some pages was last found in the 68030's address translation cache.
/// </summary>
[InlineArray(M68030TranslationCache.HintCount)]
internal struct M68030TranslationHints
{
    private byte _hint;
}
