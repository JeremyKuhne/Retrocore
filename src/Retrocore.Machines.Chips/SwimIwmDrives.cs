// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The drives of a <see cref="Swim"/> as its IWM half reaches them: not at all while the ISM shows.
/// </summary>
/// <param name="swim">The chip.</param>
internal sealed class SwimIwmDrives(Swim swim) : IIwmDrives
{
    /// <inheritdoc/>
    public bool Sense => swim.Drives?.Sense ?? true;

    private IIwmDrives? Drives => swim.IsIsm ? null : swim.Drives;

    /// <inheritdoc/>
    public void SetLines(int phases, int drive)
    {
        if (!swim.IsIsm) { swim.SetLines(); }
    }

    /// <inheritdoc/>
    public int Read(int clocks, out bool pulse)
    {
        pulse = false;
        return Drives?.Read(clocks, out pulse) ?? clocks;
    }

    /// <inheritdoc/>
    public void Write(int clocks, bool transition) => Drives?.Write(clocks, transition);

    /// <inheritdoc/>
    public void Wait(ulong clocks) => Drives?.Wait(clocks);
}
