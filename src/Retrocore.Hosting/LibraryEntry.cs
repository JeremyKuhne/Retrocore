// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A file in a library's folder, as listing it gives it, without reading it.
/// </summary>
/// <param name="Path">Its path inside the library, with <c>/</c> between folders.</param>
/// <param name="Length">Its length.</param>
/// <param name="Written">When it was last written, in UTC.</param>
/// <param name="InCloud">Whether its bytes are in the cloud only.</param>
internal sealed record LibraryEntry(string Path, long Length, DateTime Written, bool InCloud);
