// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  Elements that are the same in two lists, on a way through both.
/// </summary>
/// <param name="Before">Those before them on the way, or null for none.</param>
/// <param name="First">Where they start in the first list.</param>
/// <param name="Second">Where they start in the second.</param>
/// <param name="Length">How many there are.</param>
internal sealed record SameRun(SameRun? Before, int First, int Second, int Length);
