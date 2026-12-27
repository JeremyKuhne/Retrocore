// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  Titles that were copied or moved between libraries, as a step to take back or do again.
/// </summary>
/// <param name="Copier">What copies between the two libraries.</param>
/// <param name="Titles">The titles, with what was chosen for each.</param>
/// <param name="Move">Whether they were moved.</param>
/// <param name="Copy">What was done, the last time.</param>
internal sealed record CopiedTitles(LibraryCopier Copier, IReadOnlyList<TitleCopy> Titles, bool Move, LibraryCopy Copy);
