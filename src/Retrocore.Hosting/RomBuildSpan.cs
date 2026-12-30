// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Hosting;

/// <summary>
///  A piece of work that <see cref="RomBuildTimes"/> measures, which ends as it is disposed.
/// </summary>
/// <param name="started">When it started, or 0 when nothing is measured.</param>
/// <param name="reading">Whether it is the reading of a source.</param>
[StructLayout(LayoutKind.Auto)]
internal readonly struct RomBuildSpan(long started, bool reading) : IDisposable
{
    /// <inheritdoc/>
    public void Dispose()
    {
        if (started != 0) { RomBuildTimes.End(started, reading); }
    }
}
