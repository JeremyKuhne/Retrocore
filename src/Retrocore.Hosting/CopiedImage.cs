// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  An image that is copied from one library to another (<see cref="LibraryCopyRun"/>).
/// </summary>
/// <param name="Inside">Its path inside the library that it is copied from.</param>
/// <param name="Files">
///  Its file's full path; for a disk that is kept as a file for each track, those of the others too.
/// </param>
/// <param name="Sha256">The first file's SHA-256.</param>
internal sealed record CopiedImage(string Inside, IReadOnlyList<string> Files, string Sha256);
