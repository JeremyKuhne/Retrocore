// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A change to an image, as <see cref="ImageEdit"/> keeps it.
/// </summary>
/// <param name="Name">What it does.</param>
/// <param name="Images">The images that were changed as one with this one, itself among them, or null.</param>
/// <param name="Before">The image's length before it.</param>
/// <param name="After">The image's length after it.</param>
/// <param name="Differences">What of the image it differs in.</param>
internal sealed record ImageStep(string Name, IReadOnlyCollection<ImageEdit>? Images, int Before, int After, IReadOnlyList<ImageDifference> Differences);
