// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  What a ROM is published as.
/// </summary>
internal enum RomPublishKind
{
    /// <summary>
    ///  Only what differs from the original.
    /// </summary>
    Patch,

    /// <summary>
    ///  All of its bytes.
    /// </summary>
    Built,

    /// <summary>
    ///  The sources it is built from.
    /// </summary>
    Source
}
