// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Input;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  The joysticks of a machine's ports: the display's keys, through <c>retro/joystick</c>, and game controllers, which
///  SDL reads on a thread of its own once <see cref="ReadControllers"/> starts it. Either moves a port's joystick.
/// </summary>
/// <param name="count">The machine's ports, numbered from 1.</param>
/// <param name="first">The port the first controller drives; a second drives the other.</param>
/// <param name="apply">Sets a port's joystick on the machine, by its number.</param>
internal sealed class JoystickPorts(int count, int first, Action<int, JoystickPosition> apply) : DisposableBase
{
    private readonly Lock _lock = new();
    private readonly JoystickPosition[] _keys = [.. Enumerable.Repeat(JoystickPosition.Centered, count)];
    private readonly JoystickPosition[] _controllers = [.. Enumerable.Repeat(JoystickPosition.Centered, count)];
    private ControllerMonitor? _monitor;

    /// <summary>
    ///  Gets or sets the port something other than a joystick is in, such as the KoalaPad, or 0. No joystick is set
    ///  there, and the game controllers drive the others.
    /// </summary>
    internal int TakenPort { get; set; }

    /// <summary>
    ///  Gets the game controllers read, for the Machine view: their names, or why there are none.
    /// </summary>
    internal string ControllersText => _monitor switch
    {
        null => "controllers off",
        { Error: { } error } => "no controllers: " + error,
        { Names.Count: 0 } => "no controller",
        { } monitor => string.Join("; ", monitor.Names)
    };

    /// <summary>
    ///  Starts reading game controllers.
    /// </summary>
    internal void ReadControllers() => _monitor ??= new(Apply);

    /// <summary>
    ///  Sets the joysticks the game controllers hold.
    /// </summary>
    /// <param name="controllers">The connected controllers; those past the ports are ignored.</param>
    internal void Apply(IReadOnlyList<ControllerState> controllers)
    {
        lock (_lock)
        {
            int next = 0;
            for (int index = 0; index < count; index++)
            {
                int port = (first - 1 + index) % count;
                if (port + 1 == TakenPort) { continue; }
                _controllers[port] = next < controllers.Count
                    ? JoystickPosition.Of(controllers[next++])
                    : JoystickPosition.Centered;

                apply(port + 1, _controllers[port].With(_keys[port]));
            }
        }
    }

    /// <summary>
    ///  Answers <c>retro/joystick</c>: a port's joystick as the display's keys hold it, by <c>port</c> and the switches
    ///  held.
    /// </summary>
    /// <param name="args">The request's arguments.</param>
    /// <returns>Each port's joystick, by the directions pushed.</returns>
    /// <exception cref="ArgumentException">The machine has no such port.</exception>
    internal JsonObject Request(JsonObject args)
    {
        int port = args.Int("port") ?? throw new ArgumentException("port is required.");
        if (port < 1 || port > count)
        {
            throw new ArgumentException(count == 1 ? "port must be 1." : "port must be 1 or 2.");
        }

        lock (_lock)
        {
            _keys[port - 1] = new(
                Axis(args, "left", "right"),
                Axis(args, "up", "down"),
                args.Bool("fire") ?? false,
                args.Bool("fire2") ?? false);

            if (port != TakenPort) { apply(port, _controllers[port - 1].With(_keys[port - 1])); }
            JsonObject state = [];
            for (int index = 0; index < count; index++)
            {
                CommodoreJoystick held = index + 1 == TakenPort
                    ? CommodoreJoystick.None
                    : _controllers[index].With(_keys[index]).Switches;

                state[$"port{index + 1}"] = held == CommodoreJoystick.None ? "centred" : held.ToString().ToLowerInvariant();
            }

            return state;
        }
    }

    // An axis with the key of either end held; both leave it centered.
    private static byte Axis(JsonObject args, string low, string high) =>
        (args.Bool(low) ?? false, args.Bool(high) ?? false) switch
        {
            (true, false) => 0,
            (false, true) => 255,
            _ => 128
        };

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _monitor?.Dispose();
        _monitor = null;
        lock (_lock)
        {
            for (int port = 1; port <= count; port++)
            {
                if (port != TakenPort) { apply(port, JoystickPosition.Centered); }
            }
        }
    }
}