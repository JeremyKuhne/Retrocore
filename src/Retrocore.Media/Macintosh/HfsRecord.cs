// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Macintosh;

/// <summary>
///  A record of an HFS volume's tree.
/// </summary>
/// <param name="Key">Its key, without the byte with its length.</param>
/// <param name="Data">What follows the key.</param>
/// <param name="Place">Where the data is in the tree's file, or 0 for a record that is not there yet.</param>
internal sealed record HfsRecord(byte[] Key, byte[] Data, int Place = 0);
