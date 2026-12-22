// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  An image a machine file has in a drive that is not where the file says, so its drive is empty.
/// </summary>
/// <param name="Device">The drive's id.</param>
/// <param name="Name">The drive's name.</param>
/// <param name="Path">Where the image was, as fully as the file says it.</param>
internal sealed record MissingMedium(string Device, string Name, string Path);
