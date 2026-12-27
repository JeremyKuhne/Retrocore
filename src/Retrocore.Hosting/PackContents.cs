// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What a pack of a library would have in it (<see cref="LibraryEditor.Contents"/>).
/// </summary>
/// <param name="Titles">How many titles.</param>
/// <param name="Images">How many images, without those of another library inside it.</param>
/// <param name="Missing">How many images it describes with their hashes that are not in it.</param>
/// <param name="Length">The images' length together, in bytes, before they are compressed.</param>
/// <param name="ToReview">How many details an agent or a program filled in that nobody has accepted.</param>
/// <param name="Version">The library's version, or null when it says none.</param>
internal sealed record PackContents(int Titles, int Images, int Missing, long Length, int ToReview, string? Version);
