// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  How a pack is to be made.
/// </summary>
/// <param name="DetailsOnly">Whether the images are left out.</param>
/// <param name="Name">The name of the library in it.</param>
/// <param name="Version">Its version, or an empty text for none.</param>
internal sealed record PackChoice(bool DetailsOnly, string Name, string Version);
