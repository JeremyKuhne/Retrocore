// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  Lines that are in another place in the second text. The changes between the texts have them too, but for lines at the
///  ends of a move that are also the same where they were.
/// </summary>
/// <param name="First">Where they were.</param>
/// <param name="Second">Where they are.</param>
/// <param name="Changes">What changed in them.</param>
internal sealed record LineMove(DiffRange First, DiffRange Second, IReadOnlyList<LineChange> Changes);
