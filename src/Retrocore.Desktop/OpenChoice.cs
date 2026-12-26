// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  What to do with a file opened while a machine is on show: put it in one of the machine's drives, start a machine
///  with it, or, with neither, choose a machine for it.
/// </summary>
/// <param name="Drive">The drive to put it in, or null.</param>
/// <param name="Start">The machine to start with it, or null.</param>
internal sealed record OpenChoice(DeviceState? Drive, StartFileChoice? Start);
