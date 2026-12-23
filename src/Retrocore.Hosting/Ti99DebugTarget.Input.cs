// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Input;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Ti99;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// The two joysticks: game controllers, which SDL reads on a thread of its own whatever window has focus, and the
// display's keys, through retro/joystick. A joystick is the two together, so either moves it.
internal sealed partial class Ti99DebugTarget : IControllerTarget
{
    // A controller's stick, past which it pushes the joystick's switch: half way.
    private const short StickThreshold = 16384;

    private readonly Lock _joystickLock = new();
    private readonly Ti99Joystick[] _keyJoysticks = new Ti99Joystick[2];
    private readonly Ti99Joystick[] _controllerJoysticks = new Ti99Joystick[2];
    private ControllerMonitor? _controllers;

    /// <summary>
    ///  Starts reading game controllers into the joysticks, unless the launch's <c>controllers</c> is false.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    private void StartControllers(JsonObject args)
    {
        if (args.Bool("controllers") ?? true) { ReadControllers(); }
    }

    /// <inheritdoc/>
    public void ReadControllers() => _controllers ??= new(ApplyControllers);

    /// <summary>
    ///  Sets the joysticks the game controllers hold, the first joystick 1 and the second joystick 2. The left stick
    ///  past half way or the d-pad pushes a direction, and A, B, X or Y (Cross, Circle, Square or Triangle) is the
    ///  fire button.
    /// </summary>
    /// <param name="controllers">The connected controllers; more than two are ignored.</param>
    internal void ApplyControllers(IReadOnlyList<ControllerState> controllers)
    {
        lock (_joystickLock)
        {
            for (int index = 0; index < 2; index++)
            {
                _controllerJoysticks[index] = index < controllers.Count ? Stick(controllers[index]) : Ti99Joystick.None;
            }

            ApplyJoysticks();
        }
    }

    // retro/joystick: a joystick's switches as the display's keys hold them; its port is the joystick, 1 or 2, as TI
    // BASIC's CALL JOYST numbers them.
    private JsonObject Joystick(JsonObject args)
    {
        int port = args.Int("port") ?? throw new ArgumentException("port is required.");
        if (port is not (1 or 2)) { throw new ArgumentException("port must be 1 or 2."); }
        Ti99Joystick stick = Push(args.Bool("up") ?? false, Ti99Joystick.Up)
            | Push(args.Bool("down") ?? false, Ti99Joystick.Down)
            | Push(args.Bool("left") ?? false, Ti99Joystick.Left)
            | Push(args.Bool("right") ?? false, Ti99Joystick.Right)
            | Push(args.Bool("fire") ?? false, Ti99Joystick.Fire);

        lock (_joystickLock)
        {
            _keyJoysticks[port - 1] = stick;
            ApplyJoysticks();
            return new JsonObject { ["port1"] = Switches(0), ["port2"] = Switches(1) };
        }
    }

    // A joystick's closed switches, by index 0 or 1.
    private string Switches(int index)
    {
        Ti99Joystick stick = _keyJoysticks[index] | _controllerJoysticks[index];
        return stick == Ti99Joystick.None
            ? "centered"
            : string.Join(", ", Enum.GetValues<Ti99Joystick>()
                .Where(flag => flag != Ti99Joystick.None && stick.HasFlag(flag))
                .Select(flag => flag.ToString().ToLowerInvariant()));
    }

    private void ApplyJoysticks()
    {
        for (int index = 0; index < 2; index++)
        {
            _machine.Console.Keyboard.SetJoystick(index + 1, _keyJoysticks[index] | _controllerJoysticks[index]);
        }
    }

    private static Ti99Joystick Stick(ControllerState controller)
    {
        const ControllerButtons Fire =
            ControllerButtons.South | ControllerButtons.East | ControllerButtons.West | ControllerButtons.North;

        ControllerButtons buttons = controller.Buttons;
        short x = controller.LeftX;
        short y = controller.LeftY;
        return Push(buttons.HasFlag(ControllerButtons.Up) || y < -StickThreshold, Ti99Joystick.Up)
            | Push(buttons.HasFlag(ControllerButtons.Down) || y > StickThreshold, Ti99Joystick.Down)
            | Push(buttons.HasFlag(ControllerButtons.Left) || x < -StickThreshold, Ti99Joystick.Left)
            | Push(buttons.HasFlag(ControllerButtons.Right) || x > StickThreshold, Ti99Joystick.Right)
            | Push((buttons & Fire) != 0, Ti99Joystick.Fire);
    }

    private static Ti99Joystick Push(bool pushed, Ti99Joystick state) => pushed ? state : Ti99Joystick.None;

    // The Machine view's joystick row: the controllers driving the joysticks, or why none can, and what they hold.
    private string JoysticksText()
    {
        string controllers = _controllers switch
        {
            null => "controllers off",
            { Error: { } error } => "no controllers: " + error,
            { Names.Count: 0 } => "no controller",
            { } monitor => string.Join("; ", monitor.Names)
        };

        lock (_joystickLock)
        {
            return $"{controllers}; joystick 1 {Switches(0)}, joystick 2 {Switches(1)}";
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Stops reading game controllers and lets go of the joysticks they held.
    ///  </para>
    /// </remarks>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _controllers?.Dispose();
        _controllers = null;
        ApplyControllers([]);
    }
}
