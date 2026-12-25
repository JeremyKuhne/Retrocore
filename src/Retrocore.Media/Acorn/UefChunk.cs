// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Acorn;

/// <summary>
///  A chunk of a UEF file.
/// </summary>
/// <param name="At">Its place among the chunks.</param>
/// <param name="Id">What it is.</param>
/// <param name="HalfCycle">How many half-cycles are on the tape before it.</param>
/// <param name="Baud">The rate before it.</param>
internal readonly record struct UefChunk(int At, int Id, int HalfCycle, int Baud);
