// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What <see cref="LibraryCompression.Store"/> changed.
/// </summary>
/// <param name="Images">How many images it compressed or unpacked.</param>
/// <param name="Before">The bytes that their files had.</param>
/// <param name="After">The bytes that they have now.</param>
/// <param name="Left">The images that it left as they were, or whose older file is still there, and why.</param>
internal sealed record LibraryCompressed(int Images, long Before, long After, IReadOnlyList<(string Image, string Why)> Left);
