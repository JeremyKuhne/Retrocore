// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Input;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// The joysticks in the control ports: game controllers, which SDL reads on a thread of its own whatever window has
// focus, and the display's keys, through retro/joystick. A port's stick is the two together, so either moves it.
internal sealed partial class C64DebugTarget : IControllerTarget
{
    // A controller's stick, past which it pushes the joystick's switch: half way.
    private const short StickThreshold = 16384;

    private readonly CommodoreJoystick[] _keyJoysticks = new CommodoreJoystick[2];
    private readonly CommodoreJoystick[] _controllerJoysticks = new CommodoreJoystick[2];
    private readonly Dictionary<string, Func<JsonObject, JsonObject>> _requests;
    private ControllerMonitor? _controllers;

    /// <summary>
    ///  Gets or sets the control port the first game controller drives, 1 or 2; the second drives the other. Most
    ///  games read port 2.
    /// </summary>
    internal int ControllerPort { get; set; } = 2;

    /// <summary>
    ///  Gets the KoalaPad in control port 1, or null when the launch connects none.
    /// </summary>
    internal KoalaPad? Pad { get; private set; }

    // The pad's buttons are a pair of paddles', the joystick's left and right (Programmer's Reference Guide, chapter 6,
    // the game ports). The one game controller left drives port 2.
    private void ConnectPad()
    {
        ControllerPort = 2;
        Pad = new(pad =>
        {
            _machine.Bus.Paddles[0] = pad.X;
            _machine.Bus.Paddles[1] = pad.Y;
            ApplyJoysticks();
        });

        Pad.Connect();
    }

    // The mouse is in port 1, as Commodore's demonstration and GEOS expect, and the one game controller left drives port 2.
    private void ConnectMouse(CommodoreController controller)
    {
        ControllerPort = 2;
        _machine.Bus.Mouse = Mouse1351.Connect(controller, _machine.Vic.CpuHertz, _requests);
    }

    /// <summary>
    ///  Starts reading game controllers into the control ports, unless the launch's <c>controllers</c> is false.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    private void StartControllers(JsonObject args)
    {
        if (args.Bool("controllers") ?? true) { ReadControllers(); }
    }

    /// <inheritdoc/>
    public void ReadControllers() => _controllers ??= new(ApplyControllers);

    /// <summary>
    ///  Sets the joysticks the game controllers hold: the first in <see cref="ControllerPort"/>, the second in the
    ///  other port. The left stick past half way or the d-pad pushes a direction, and A, B, X or Y (Cross, Circle,
    ///  Square or Triangle) is the fire button.
    /// </summary>
    /// <param name="controllers">The connected controllers; more than two are ignored.</param>
    internal void ApplyControllers(IReadOnlyList<ControllerState> controllers)
    {
        for (int index = 0; index < 2; index++)
        {
            int port = index == 0 ? ControllerPort : 3 - ControllerPort;
            _controllerJoysticks[port - 1] = index < controllers.Count
                ? Stick(controllers[index])
                : CommodoreJoystick.None;
        }

        ApplyJoysticks();
    }

    // retro/joystick: a port's switches as the display's keys hold them, by port 1 or 2.
    private JsonObject Joystick(JsonObject args)
    {
        int port = args.Int("port") ?? throw new ArgumentException("port is required.");
        if (port is not (1 or 2)) { throw new ArgumentException("port must be 1 or 2."); }
        CommodoreJoystick stick = CommodoreJoystick.None;
        ReadOnlySpan<(string, CommodoreJoystick)> switches =
        [
            ("up", CommodoreJoystick.Up),
            ("down", CommodoreJoystick.Down),
            ("left", CommodoreJoystick.Left),
            ("right", CommodoreJoystick.Right),
            ("fire", CommodoreJoystick.Fire)
        ];

        foreach ((string name, CommodoreJoystick flag) in switches)
        {
            if (args.Bool(name) ?? false) { stick |= flag; }
        }

        _keyJoysticks[port - 1] = stick;
        ApplyJoysticks();
        return JoystickState();
    }

    // The ports' switches, by port, as the machine reads them.
    private JsonObject JoystickState() => new JsonObject
    {
        ["port1"] = Switches(_machine.Bus.Joystick1),
        ["port2"] = Switches(_machine.Bus.Joystick2)
    };

    private static string Switches(CommodoreJoystick stick) => stick == CommodoreJoystick.None
        ? "centred"
        : string.Join(", ", Enum.GetValues<CommodoreJoystick>()
            .Where(flag => flag != CommodoreJoystick.None && stick.HasFlag(flag))
            .Select(flag => flag.ToString().ToLowerInvariant()));

    private void ApplyJoysticks()
    {
        // The mouse, when there is one, closes port 1's switches itself.
        if (_machine.Bus.Mouse is null)
        {
            _machine.Bus.Joystick1 = Pad?.Switches ?? (_keyJoysticks[0] | _controllerJoysticks[0]);
        }

        _machine.Bus.Joystick2 = _keyJoysticks[1] | _controllerJoysticks[1];
    }

    private static CommodoreJoystick Stick(ControllerState controller)
    {
        ControllerButtons buttons = controller.Buttons;
        CommodoreJoystick stick = CommodoreJoystick.None;
        short x = controller.LeftX;
        short y = controller.LeftY;
        stick |= Push(buttons.HasFlag(ControllerButtons.Up) || y < -StickThreshold, CommodoreJoystick.Up);
        stick |= Push(buttons.HasFlag(ControllerButtons.Down) || y > StickThreshold, CommodoreJoystick.Down);
        stick |= Push(buttons.HasFlag(ControllerButtons.Left) || x < -StickThreshold, CommodoreJoystick.Left);
        stick |= Push(buttons.HasFlag(ControllerButtons.Right) || x > StickThreshold, CommodoreJoystick.Right);
        const ControllerButtons Fire =
            ControllerButtons.South | ControllerButtons.East | ControllerButtons.West | ControllerButtons.North;

        stick |= Push((buttons & Fire) != 0, CommodoreJoystick.Fire);
        return stick;
    }

    private static CommodoreJoystick Push(bool pushed, CommodoreJoystick direction) =>
        pushed ? direction : CommodoreJoystick.None;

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

        string? taken = _machine.Bus.Mouse is { } mouse ? Mouse1351.Text(mouse) : Pad is null ? null : KoalaPad.Name;
        string pad = taken is null ? "" : taken + KoalaPad.InPort1;
        return $"{pad}{controllers}; port 1 {Switches(_machine.Bus.Joystick1)}, port 2 {Switches(_machine.Bus.Joystick2)}";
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
        _controllerJoysticks.AsSpan().Clear();
        ApplyJoysticks();
    }
}
