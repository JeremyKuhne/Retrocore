// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  An image with changes that its file does not have, as <see cref="UnsavedImages"/> keeps it.
/// </summary>
/// <param name="Path">The file's full path.</param>
/// <param name="Revision">The file as it was last read or written.</param>
/// <param name="Bytes">The whole image, with its changes.</param>
internal sealed record UnsavedImage(string Path, FileRevision Revision, byte[] Bytes);
