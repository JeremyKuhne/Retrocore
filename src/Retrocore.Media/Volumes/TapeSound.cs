// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A file that is found in a tape's signal.
/// </summary>
/// <param name="Start">The change of level that its leader starts at.</param>
/// <param name="End">The change after its last one.</param>
/// <param name="Contents">Its bytes.</param>
/// <param name="Problem">What is wrong with it, or null.</param>
internal sealed record TapeSound(int Start, int End, byte[] Contents, string? Problem = null);
