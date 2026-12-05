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
    ///  Loads one program, rejecting physical RAM aliases among its sections and reserved storage before writing.
    /// </summary>
    /// <param name="sections">The sections and their load addresses.</param>
    /// <param name="reserved">No-output storage and the addresses it occupies.</param>
    void LoadSections(
        IReadOnlyList<(int Address, ReadOnlyMemory<byte> Bytes)> sections,
        IReadOnlyList<(int Address, int Size)> reserved);

    /// <summary>
    ///  Runs the machine for a duration.
    /// </summary>
    /// <param name="seconds">The number of seconds to run.</param>
    void Boot(double seconds);
}
