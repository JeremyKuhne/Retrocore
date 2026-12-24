// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  A word of BCPL's code that uses a place in the procedure's stack frame.
/// </summary>
/// <param name="Word">The word's place in the file's code, from 1.</param>
/// <param name="Name">The local variable there, or null for one without a name, such as the compiler's own.</param>
/// <param name="Offset">The place in the stack frame, in words.</param>
internal readonly record struct BcplUse(int Word, string? Name, int Offset);
