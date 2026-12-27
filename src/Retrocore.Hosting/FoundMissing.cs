// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What looking for a library's missing images came to (<see cref="MissingImages"/>).
/// </summary>
/// <param name="Copied">The images copied into the library, by their paths inside it.</param>
/// <param name="Missing">How many images are still missing.</param>
/// <param name="Left">The files that could not be read or copied, each with why.</param>
internal sealed record FoundMissing(IReadOnlyList<string> Copied, int Missing, IReadOnlyList<(string File, string Why)> Left);
