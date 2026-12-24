// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Macintosh;

/// <summary>
///  A level of an <see cref="HfsTree"/> that is to be written.
/// </summary>
/// <param name="Nodes">Its nodes from the first, each its records.</param>
/// <param name="Kind">The nodes' kind.</param>
internal sealed record HfsTreeLevel(List<List<HfsRecord>> Nodes, byte Kind);
