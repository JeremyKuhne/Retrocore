// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What the media library's row of a library says it has.
/// </summary>
/// <param name="Titles">How many titles it has.</param>
/// <param name="Images">How many images it has, when it has no titles.</param>
/// <param name="IsReadOnly">Whether nothing can be written into it.</param>
internal sealed record HeldLibrary(int Titles, int Images, bool IsReadOnly);
