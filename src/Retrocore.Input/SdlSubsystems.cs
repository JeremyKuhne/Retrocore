// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using SDL3;

namespace Retrocore.Input;

/// <summary>
///  Coordinates SDL subsystem initialization and teardown across the hosts' audio and controller threads.
/// </summary>
internal static class SdlSubsystems
{
    /// <summary>
    ///  Gets the lock for calls that change SDL's initialized subsystems.
    /// </summary>
    internal static Lock Gate { get; } = new();

    /// <summary>
    ///  Leaves timer resolution to the host's run loop rather than requesting it for SDL's lifetime.
    ///  Call under <see cref="Gate"/> before initializing a subsystem.
    /// </summary>
    internal static void LeaveTimingToHost()
    {
        if (OperatingSystem.IsWindows()) { SDL.SetHint(SDL.Hints.TimerResolution, "0"); }
    }
}
