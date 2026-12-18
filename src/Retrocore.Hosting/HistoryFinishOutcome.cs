// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The immutable result captured when a session finishes its history keeper.
/// </summary>
/// <param name="Completed">Whether all queued work completed in time.</param>
/// <param name="Failure">The unresolved failure at the finish boundary, if any.</param>
internal readonly record struct HistoryFinishOutcome(bool Completed, string? Failure);
