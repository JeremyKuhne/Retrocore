// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What changed between two snapshots of a medium.
/// </summary>
/// <param name="Unit">The unit: <c>track</c>, <c>block</c> or <c>byte</c>.</param>
/// <param name="Count">How many units changed.</param>
/// <param name="Changed">
///  The units that changed, by name, such as <c>17</c>, <c>17.25</c>, <c>3 side 1</c>, or a run of bytes.
/// </param>
/// <param name="Lock">Whether the lock changed.</param>
internal sealed record HistoryComparison(string Unit, int Count, IReadOnlyList<string> Changed, bool Lock);
