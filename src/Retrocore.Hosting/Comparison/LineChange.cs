// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  Lines of a text that differ from those of another. The lines between two changes are the same.
/// </summary>
/// <param name="First">The lines in the first text, or the place between two for none.</param>
/// <param name="Second">The lines in the second.</param>
/// <param name="Parts">What changed in them, in order.</param>
internal sealed record LineChange(DiffRange First, DiffRange Second, IReadOnlyList<TextChange> Parts);
