// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What a <see cref="FilePreview"/> shows a file as.
/// </summary>
public enum FilePreviewKind
{
    /// <summary>
    ///  Text, in the machine's character set.
    /// </summary>
    Text,

    /// <summary>
    ///  A BASIC program's listing.
    /// </summary>
    Listing,

    /// <summary>
    ///  Bytes, in hex and characters.
    /// </summary>
    Bytes,

    /// <summary>
    ///  The machine's instructions, with their addresses and bytes.
    /// </summary>
    Code
}
