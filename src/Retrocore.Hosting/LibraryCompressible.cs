// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What compressing a library's images, or decompressing them, would do.
/// </summary>
/// <param name="Images">How many images would change.</param>
/// <param name="Kept">How many would but for being in use.</param>
/// <param name="Large">How many are too large to be compressed.</param>
/// <param name="InCloud">How many would but for being in the cloud only.</param>
/// <param name="Formats">How many are compressed already, by format.</param>
internal sealed record LibraryCompressible(int Images, int Kept, int Large, int InCloud, IReadOnlyDictionary<string, int> Formats);
