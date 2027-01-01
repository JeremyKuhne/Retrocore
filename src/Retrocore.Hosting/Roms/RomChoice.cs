// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  What a set has in a socket.
/// </summary>
/// <param name="Id">The ROM's id, or a live ROM's, such as <c>my-iie-fixes/firmware</c>.</param>
/// <param name="IsLive">Whether an SDK folder builds it from its sources as they are.</param>
internal sealed record RomChoice(string Id, bool IsLive);
