// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  What a build of a BCPL program gave (<see cref="EmulatedBcplTools"/>).
/// </summary>
/// <param name="Files">
///  The files the loader wrote, by name: the program (<c>.RUN</c>), its load map (<c>.BS</c>) and its symbols for the
///  Swat debugger (<c>.SYMS</c>); none when there are errors.
/// </param>
/// <param name="Errors">The errors.</param>
internal sealed record BcplProgram(IReadOnlyDictionary<string, byte[]> Files, IReadOnlyList<BcplError> Errors);
