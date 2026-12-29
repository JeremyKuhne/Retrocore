// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  An image as it was compared with another, or why it can't be.
/// </summary>
/// <param name="First">The place of the image compared against, or null while it isn't read.</param>
/// <param name="Second">The other's, or null likewise.</param>
/// <param name="Result">What differs, or null likewise.</param>
/// <param name="FirstSummary">What the first holds, for a person to read.</param>
/// <param name="SecondSummary">What the second holds.</param>
/// <param name="Problem">Why they can't be compared, or null.</param>
internal sealed record ComparedPair(
    ImageLocation? First = null,
    ImageLocation? Second = null,
    ImageComparison? Result = null,
    string FirstSummary = "",
    string SecondSummary = "",
    string? Problem = null);
