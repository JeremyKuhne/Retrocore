// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Touki;

namespace Retrocore.Input;

/// <summary>
///  Reads game controllers on a thread apart, for a process with no event loop of SDL's, such as the debug host or the
///  desktop app. It reports the controllers' state each time it changes, and reads them whatever window has focus.
/// </summary>
/// <remarks>
///  <para>
///   SDL has one queue of events in a process, so the monitors share one thread (<see cref="ControllerReader"/>), which
///   runs while there is any.
///  </para>
/// </remarks>
public sealed class ControllerMonitor : DisposableBase
{
    private static readonly Lock s_gate = new();
    private static ControllerReader? s_reader;

    private readonly ControllerReader _reader;
    private readonly Action<IReadOnlyList<ControllerState>> _changed;

    /// <summary>
    ///  Starts reading controllers.
    /// </summary>
    /// <param name="changed">
    ///  Called on the monitors' thread with every controller's state, in the order they connected: once as reading
    ///  starts, and whenever any of them changes, including when one connects or disconnects.
    /// </param>
    public ControllerMonitor(Action<IReadOnlyList<ControllerState>> changed)
    {
        _changed = changed;
        lock (s_gate)
        {
            _reader = s_reader ??= new();
            _reader.Add(_changed);
        }
    }

    /// <summary>
    ///  Gets why controllers can't be read, such as SDL's native library missing, or null when they can.
    /// </summary>
    public string? Error => _reader.Error;

    /// <summary>
    ///  Gets the connected controllers' names, in the order they connected.
    /// </summary>
    public IReadOnlyList<string> Names => _reader.Names;

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        lock (s_gate)
        {
            if (!_reader.Remove(_changed)) { return; }
            s_reader = null;
            _reader.Stop();
        }
    }
}
