// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  How large the media history is against the size it aims to stay within.
/// </summary>
/// <param name="Bytes">Its size, in bytes: the chunks its versions name, each once.</param>
/// <param name="Target">The size it aims to stay within, in bytes.</param>
/// <param name="Over">
///  How far over the target it is, in bytes, as what it must keep is larger; 0 when it is not.
/// </param>
/// <param name="Dropped">How many versions thinning dropped.</param>
internal sealed record HistorySize(long Bytes, long Target, long Over, int Dropped)
{
    /// <summary>
    ///  Writes it as the protocol gives it.
    /// </summary>
    /// <returns><c>{ bytes, target, over }</c>.</returns>
    internal JsonObject ToJson() => new() { ["bytes"] = Bytes, ["target"] = Target, ["over"] = Over };
}
