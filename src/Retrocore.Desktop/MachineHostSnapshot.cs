// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  One gate-consistent snapshot of everything the window and side pane show on their periodic refresh.
/// </summary>
/// <param name="Hardware">The machine's hardware rows.</param>
/// <param name="Devices">The machine's devices and media state.</param>
/// <param name="FromImageIds">Ids of devices whose mounted medium can be reverted to its source image.</param>
/// <param name="UnsavedEjected">Changed disks the machine ejected and the host still keeps.</param>
/// <param name="Basic">The BASIC dialect and line count in memory, or null when unavailable or omitted.</param>
/// <param name="OutputNotices">Successful output cleanup notices taken since the last refresh.</param>
/// <param name="TapeSpeedFellBack">Whether an active tape transfer fell back from Skip to Fast.</param>
/// <param name="TapeRecentlySkipped">Whether a tape transfer was skipped within the notice window.</param>
/// <param name="DiskSpeedFellBack">Whether an active disk transfer fell back from Skip to Fast.</param>
/// <param name="DiskRecentlySkipped">Whether a disk transfer was skipped within the notice window.</param>
internal sealed record MachineHostSnapshot(
    IReadOnlyList<HardwareRow> Hardware,
    IReadOnlyList<DeviceState> Devices,
    HashSet<string> FromImageIds,
    IReadOnlyList<(DeviceState Drive, string Ejected, string Label)> UnsavedEjected,
    (string DisplayName, int Lines)? Basic,
    List<string> OutputNotices,
    bool TapeSpeedFellBack,
    bool TapeRecentlySkipped,
    bool DiskSpeedFellBack,
    bool DiskRecentlySkipped);