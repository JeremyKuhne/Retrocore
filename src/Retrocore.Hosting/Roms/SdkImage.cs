// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  What one of the SDK's sources assembles to, which can be all of a ROM, a part of one or the whole of several.
/// </summary>
/// <param name="Sources">Gets the files it needs, with the launch's <c>sdkRoms</c> or null.</param>
/// <param name="Build">Assembles it, with the same.</param>
internal sealed record SdkImage(Func<string?, IEnumerable<string>> Sources, Func<string?, byte[]> Build);
