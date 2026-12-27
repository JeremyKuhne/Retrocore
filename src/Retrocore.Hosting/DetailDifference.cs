// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A detail that two libraries have of one title, release or image, and give differently.
/// </summary>
/// <param name="Key">The detail's key.</param>
/// <param name="There">What the library that the title is copied from says.</param>
/// <param name="Here">What the library that it is copied to says.</param>
internal sealed record DetailDifference(string Key, string There, string Here);
