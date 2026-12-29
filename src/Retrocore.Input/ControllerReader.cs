// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using SDL3;

namespace Retrocore.Input;

/// <summary>
///  The thread that reads the game controllers for every <see cref="ControllerMonitor"/> of the process.
/// </summary>
internal sealed class ControllerReader
{
    // How long the thread waits for an SDL event before reading the controllers again: about 4 ms is finer than
    // a 60 Hz frame and costs nothing when no controller is connected.
    private const int PollMilliseconds = 4;

    // Those told of changes, and those of them not told of anything yet. The lock is held while they are told, so one
    // removed is not told afterwards.
    private readonly Lock _gate = new();
    private readonly List<Action<IReadOnlyList<ControllerState>>> _told = [];
    private readonly List<Action<IReadOnlyList<ControllerState>>> _new = [];

    private readonly Thread _thread;
    private volatile bool _stopping;
    private string? _error;
    private string[] _names = [];

    /// <summary>
    ///  Starts the thread.
    /// </summary>
    internal ControllerReader()
    {
        _thread = new(Run) { IsBackground = true, Name = "Retrocore controllers" };
        _thread.Start();
    }

    /// <summary>
    ///  Gets why controllers can't be read, or null when they can.
    /// </summary>
    internal string? Error => Volatile.Read(ref _error);

    /// <summary>
    ///  Gets the connected controllers' names, in the order they connected.
    /// </summary>
    internal IReadOnlyList<string> Names => Volatile.Read(ref _names);

    /// <summary>
    ///  Tells of the controllers as they are, and then of each change.
    /// </summary>
    /// <param name="changed">Called on the thread with every controller's state.</param>
    internal void Add(Action<IReadOnlyList<ControllerState>> changed)
    {
        lock (_gate)
        {
            _told.Add(changed);
            _new.Add(changed);
        }
    }

    /// <summary>
    ///  Stops telling of changes.
    /// </summary>
    /// <param name="changed">What <see cref="Add"/> was given.</param>
    /// <returns>Whether nothing else is told of them.</returns>
    internal bool Remove(Action<IReadOnlyList<ControllerState>> changed)
    {
        lock (_gate)
        {
            _told.Remove(changed);
            _new.Remove(changed);
            return _told.Count == 0;
        }
    }

    /// <summary>
    ///  Ends the thread.
    /// </summary>
    internal void Stop()
    {
        _stopping = true;
        _thread.Join();
    }

    private void Run()
    {
        try
        {
            // The host has no window, so it never has focus; without this SDL would ignore every controller.
            lock (SdlSubsystems.Gate)
            {
                SdlSubsystems.LeaveTimingToHost();
                SDL.SetHint(SDL.Hints.JoystickAllowBackgroundEvents, "1");
                if (!SDL.Init(SDL.InitFlags.Gamepad))
                {
                    Volatile.Write(ref _error, SDL.GetError());
                    return;
                }
            }
        }
        catch (Exception exception) when (exception is DllNotFoundException or EntryPointNotFoundException)
        {
            Volatile.Write(ref _error, exception.Message);
            return;
        }

        try
        {
            using Controllers controllers = new();
            List<ControllerState> states = [];
            List<ControllerState> last = [];
            bool changed = true;
            while (!_stopping)
            {
                if (SDL.WaitEventTimeout(out SDL.Event input, PollMilliseconds))
                {
                    changed |= controllers.Handle(input);
                    while (SDL.PollEvent(out input)) { changed |= controllers.Handle(input); }
                }

                controllers.Read(states);
                if (changed) { Volatile.Write(ref _names, [.. controllers.Names]); }
                bool all = changed || !states.SequenceEqual(last);
                Tell(states, all);
                if (all) { (last, states) = (states, last); }
                changed = false;
            }
        }
        finally
        {
            lock (SdlSubsystems.Gate) { SDL.QuitSubSystem(SDL.InitFlags.Gamepad); }
        }
    }

    // Tells everyone of the states, or only those not told of any yet.
    private void Tell(List<ControllerState> states, bool all)
    {
        lock (_gate)
        {
            if (!all && _new.Count == 0) { return; }
            foreach (Action<IReadOnlyList<ControllerState>> changed in (all ? _told : _new).ToArray())
            {
                changed(states);
            }

            _new.Clear();
        }
    }
}
