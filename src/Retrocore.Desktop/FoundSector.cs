// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  A sector that a search found.
/// </summary>
/// <param name="On">The volume it is on, or the image when none reads.</param>
/// <param name="Index">Its place in the volume's map.</param>
/// <param name="Match">What was found in it.</param>
internal sealed record FoundSector(ImageLocation On, int Index, SectorMatch Match);
