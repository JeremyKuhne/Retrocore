// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Input;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// The joysticks: game controllers, which SDL reads on a thread of its own whatever window has focus, and the display's
// keys, through retro/joystick. A port's stick is the two together, so either moves it. The request's port 1
// is the ST's port 1, which most games read, and 2 its port 0, which the mouse is in. 3 to 6 are the STE's joysticks 0
// to 3, on its controller ports.
internal sealed partial class StDebugTarget : IControllerTarget
{
    // A controller's stick, past which it pushes the joystick's switch: half way.
    private const short StickThreshold = 16384;

    private const int KeyboardPorts = 2;

    private readonly StJoystick[] _keyJoysticks = new StJoystick[KeyboardPorts + StControllerPorts.Joysticks];
    private readonly StJoystick[] _controllerJoysticks = new StJoystick[KeyboardPorts + StControllerPorts.Joysticks];

    // Held while a stick changes, as the controllers' thread and the requests' can do so together.
    private readonly Lock _joystickLock = new();
    private ControllerMonitor? _controllers;

    private int JoystickPorts => _machine.Bus.Controllers is null ? KeyboardPorts : _keyJoysticks.Length;

    /// <inheritdoc/>
    public void ReadControllers() => _controllers ??= new(ApplyControllers);

    /// <summary>
    ///  Sets the joysticks the game controllers hold: the first in the ST's port 1, the second in port 0, beside the
    ///  mouse, and on the STE four more as the joysticks 0 to 3 of its controller ports. The left stick past half
    ///  way or the d-pad pushes a direction, and A, B, X or Y (Cross, Circle, Square or Triangle) is the fire
    ///  button.
    /// </summary>
    /// <param name="controllers">The connected controllers; more than there are ports are ignored.</param>
    internal void ApplyControllers(IReadOnlyList<ControllerState> controllers)
    {
        lock (_joystickLock)
        {
            for (int i = 0; i < JoystickPorts; i++)
            {
                _controllerJoysticks[i] = i < controllers.Count ? Stick(controllers[i]) : StJoystick.None;
            }

            ApplyJoysticks();
        }
    }

    // retro/joystick: a port's switches as the display's keys hold them.
    private JsonObject Joystick(JsonObject args)
    {
        int port = args.Int("port") ?? throw new ArgumentException("port is required.");
        if (port < 1 || port > JoystickPorts)
        {
            throw new ArgumentException(
                JoystickPorts == KeyboardPorts ? "port must be 1 or 2." : $"port must be 1 to {JoystickPorts}.");
        }

        StJoystick held = StJoystick.None;
        foreach (StJoystick part in Enum.GetValues<StJoystick>())
        {
            if (args.Bool(part.ToString().ToLowerInvariant()) ?? false) { held |= part; }
        }

        lock (_joystickLock)
        {
            _keyJoysticks[port - 1] = held;
            ApplyJoysticks();
            JsonObject state = [];
            for (int i = 0; i < JoystickPorts; i++) { state[$"port{i + 1}"] = Switches(Held(i)); }
            return state;
        }
    }

    private static string Switches(StJoystick stick) =>
        stick == StJoystick.None ? "centred" : stick.ToString().ToLowerInvariant();

    private StJoystick Held(int index) => _keyJoysticks[index] | _controllerJoysticks[index];

    private void ApplyJoysticks()
    {
        StKeyboard keyboard = _machine.Bus.Keyboard;
        keyboard.Joystick1 = Held(0);
        keyboard.Joystick0 = Held(1);
        for (int i = KeyboardPorts; i < JoystickPorts; i++)
        {
            _machine.Bus.Controllers?.SetJoystick(i - KeyboardPorts, Held(i));
        }
    }

    private static StJoystick Stick(ControllerState controller)
    {
        ControllerButtons buttons = controller.Buttons;
        short x = controller.LeftX;
        short y = controller.LeftY;
        const ControllerButtons Fire =
            ControllerButtons.South | ControllerButtons.East | ControllerButtons.West | ControllerButtons.North;

        return Push(buttons.HasFlag(ControllerButtons.Up) || y < -StickThreshold, StJoystick.Up)
            | Push(buttons.HasFlag(ControllerButtons.Down) || y > StickThreshold, StJoystick.Down)
            | Push(buttons.HasFlag(ControllerButtons.Left) || x < -StickThreshold, StJoystick.Left)
            | Push(buttons.HasFlag(ControllerButtons.Right) || x > StickThreshold, StJoystick.Right)
            | Push((buttons & Fire) != 0, StJoystick.Fire);
    }

    private static StJoystick Push(bool pushed, StJoystick part) => pushed ? part : StJoystick.None;

    // The Machine view's joystick row: the controllers driving the ports, or why none can.
    private string JoysticksText()
    {
        string controllers = _controllers switch
        {
            null => "controllers off",
            { Error: { } error } => "no controllers: " + error,
            { Names.Count: 0 } => "no controller",
            { } monitor => string.Join("; ", monitor.Names)
        };

        string others = string.Concat(
            Enumerable.Range(0, JoystickPorts - KeyboardPorts)
                .Select(i => $", joystick {i} {Switches(Held(i + KeyboardPorts))}"));

        return $"{controllers}; port 1 {Switches(Held(0))}, port 0 {Switches(Held(1))}{others}";
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Stops reading game controllers and lets go of the sticks they held.
    ///  </para>
    /// </remarks>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _controllers?.Dispose();
        _controllers = null;
        lock (_joystickLock)
        {
            _controllerJoysticks.AsSpan().Clear();
            ApplyJoysticks();
        }
    }
}
