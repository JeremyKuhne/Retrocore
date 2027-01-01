// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  What tells a ROM from every other: its size and the SHA-256 of its bytes.
/// </summary>
/// <param name="Size">Its size in bytes.</param>
/// <param name="Sha256">Its SHA-256, in upper-case hexadecimal.</param>
internal readonly record struct RomKey(int Size, string Sha256)
{
    /// <summary>
    ///  Gets the key of some bytes.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>Their key.</returns>
    internal static RomKey Of(ReadOnlySpan<byte> bytes) => new(bytes.Length, Convert.ToHexString(SHA256.HashData(bytes)));
}
