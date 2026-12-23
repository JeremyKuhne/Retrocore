// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  One thing that <see cref="VolumeCheck"/> found wrong.
/// </summary>
/// <param name="Text">What is wrong, in a sentence or two.</param>
/// <param name="Repair">What repairs it, or null when nothing here does.</param>
public sealed record VolumeFault(string Text, VolumeRepair? Repair = null);
