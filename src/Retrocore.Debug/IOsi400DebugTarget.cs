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
    ///  Loads all sections of one program, rejecting physical RAM aliases before writing anything.
    /// </summary>
    /// <param name="sections">The sections and their load addresses.</param>
    void LoadSections(IReadOnlyList<(int Address, ReadOnlyMemory<byte> Bytes)> sections);

    /// <summary>
    ///  Runs the machine for a duration.
    /// </summary>
    /// <param name="seconds">The number of seconds to run.</param>
    void Boot(double seconds);
}
