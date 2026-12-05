// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  A Model 400 target with shared terminal, memory and monitor-source behavior.
/// </summary>
internal interface IOsi400DebugTarget : IDebugTarget, IDisposable
{
    /// <summary>
    ///  Runs the machine for a duration.
    /// </summary>
    /// <param name="seconds">The number of seconds to run.</param>
    void Boot(double seconds);
}
