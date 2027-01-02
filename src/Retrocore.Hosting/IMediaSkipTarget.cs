// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  A machine that can look for a Skip boundary at each instruction of an untracked run.
/// </summary>
internal interface IMediaSkipTarget
{
    /// <summary>
    ///  Runs untracked, as <see cref="IDebugTarget.RunCycles"/> does, skipping the supported transfers it comes to.
    /// </summary>
    /// <param name="cycles">The cycles to run.</param>
    /// <param name="speed">The media speeds, which try each transfer.</param>
    /// <returns>The device whose skipped transfer there is to report, the last of them, or null.</returns>
    IDevice? RunMediaCycles(int cycles, MediaSpeedPolicy speed);
}
