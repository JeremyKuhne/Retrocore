// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Media;

namespace Retrocore.Hosting;

/// <summary>
///  A drive's disk or tape in a save state.
/// </summary>
/// <param name="Json">What it is, where it came from and, once written, where it is kept.</param>
/// <param name="Snapshot">The medium as it was.</param>
/// <param name="History">The history it belongs to.</param>
/// <param name="InHistory">Whether the media history keeps it, as a hard disk, rather than the state's file.</param>
internal sealed record SavedMedium(JsonObject Json, MediumSnapshot Snapshot, Guid History, bool InHistory);
