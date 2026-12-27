// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What an <see cref="ImageImport"/> added.
/// </summary>
/// <param name="Titles">How many titles.</param>
/// <param name="Images">How many images they have.</param>
/// <param name="Failed">How many titles could not be added, which say why.</param>
/// <param name="Left">
///  The files that were to be moved and are still where they were, though the library has them, and why.
/// </param>
/// <param name="Stopped">Whether it was stopped before every title was tried.</param>
internal sealed record ImportResult(int Titles, int Images, int Failed, IReadOnlyList<(string File, string Why)> Left, bool Stopped);
