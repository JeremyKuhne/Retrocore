// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  An image that changed while its backup was opened or written.
/// </summary>
/// <param name="revision">The revision found at the destination, or null when it is gone.</param>
internal sealed class ImageBackupConflictException(FileRevision? revision)
    : IOException("The image changed while its backup was written.")
{
    /// <summary>
    ///  Gets the revision found at the destination, or null when it is gone.
    /// </summary>
    internal FileRevision? Revision { get; } = revision;
}
