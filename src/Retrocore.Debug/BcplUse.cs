// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  A word of BCPL's code that uses a local variable.
/// </summary>
/// <param name="Word">The word's place in the file's code, from 1.</param>
/// <param name="Name">The variable.</param>
/// <param name="Offset">Its place in the procedure's stack frame, in words.</param>
/// <param name="Stores">Whether it stores the variable.</param>
internal sealed record BcplUse(int Word, string Name, int Offset, bool Stores);
