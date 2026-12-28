// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  What to make, as the New Image form gives it.
/// </summary>
/// <param name="Path">The image's path.</param>
/// <param name="Kind">The kind of disk or tape.</param>
/// <param name="Name">The volume's name, or null for a kind without one.</param>
/// <param name="Kilobytes">What it holds, in K, or null for a kind of one size.</param>
/// <param name="System">The image of a disk whose system it takes, or null for none.</param>
/// <param name="Partitions">
///  A hard disk's partitions' sizes, empty for the usual ones, or null for a kind without any.
/// </param>
internal sealed record NewImageChoice(string Path, NewImageKind Kind, string? Name, int? Kilobytes, string? System, string? Partitions);
