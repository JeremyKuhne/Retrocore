// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
}
