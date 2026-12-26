// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  Requests finer Windows waits for a host that is pacing a running machine.
/// </summary>
internal sealed partial class FineTimer : DisposableBase
{
    private bool _running;
    private bool _requested;

    /// <summary>
    ///  Starts or ends the timer request as pacing starts or stops.
    /// </summary>
    /// <param name="running">Whether the host is pacing its machine.</param>
    internal void SetRunning(bool running)
    {
        if (!OperatingSystem.IsWindows() || _running == running) { return; }
        _running = running;
        if (running)
        {
            _requested = TimeBeginPeriod(1) == 0;
        }
        else if (_requested)
        {
            TimeEndPeriod(1);
            _requested = false;
        }
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { SetRunning(running: false); }
    }

    [LibraryImport("winmm.dll", EntryPoint = "timeBeginPeriod")]
    private static partial uint TimeBeginPeriod(uint milliseconds);

    [LibraryImport("winmm.dll", EntryPoint = "timeEndPeriod")]
    private static partial uint TimeEndPeriod(uint milliseconds);
}
