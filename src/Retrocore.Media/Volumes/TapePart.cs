// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A file's part of a tape, from its leader to the next file's, as it plays at the speed that its machine records at.
/// </summary>
/// <param name="Path">The file's path.</param>
/// <param name="Start">When it starts.</param>
/// <param name="Length">How long it takes.</param>
public sealed record TapePart(string Path, TimeSpan Start, TimeSpan Length);
