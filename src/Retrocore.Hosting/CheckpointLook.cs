// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  Runs a checkpoint's look at a machine under the machine's lock, as <see cref="JournalCheckpoints"/> asks its host.
/// </summary>
/// <param name="take">
///  What to run, given the machine's devices and whether it is running (so a drive that is writing can be waited
///  for), which returns the disks to commit.
/// </param>
/// <returns>
///  The disks <paramref name="take"/> returned; or null when the machine is gone, and nothing is kept.
/// </returns>
/// <exception cref="ObjectDisposedException">The machine is going; nothing is kept.</exception>
/// <exception cref="InvalidOperationException">The machine is changing; nothing is kept.</exception>
internal delegate List<JournalDisk>? CheckpointLook(Func<IReadOnlyList<IDevice>, bool, List<JournalDisk>> take);
