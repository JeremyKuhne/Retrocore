// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Input;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  The ColecoVision's and the Adam's two hand controllers as a debug target holds them: game controllers, which SDL
///  reads on a thread of its own whatever window has focus, and <c>retro/joystick</c>, which the ColecoVision's display
///  keys send. A controller's buttons are the two together, so either holds one.
/// </summary>
/// <param name="first">The first controller.</param>
/// <param name="second">The second controller.</param>
internal sealed class ColecoControllerInput(ColecoController first, ColecoController second) : DisposableBase
{
    private readonly ColecoController _first = first;
    private readonly ColecoController _second = second;

    // A controller's stick, past which it pushes the joystick: half way.
    private const short StickThreshold = 16384;

    // The right stick's dead zone, inside which the spinner is still, and its full-tilt speed.
    private const short SpinnerDeadZone = 4096;
    private const int SpinnerFullSpeed = 64;

    // The buttons retro/joystick names, by its names.
    private static readonly (string Name, ColecoButton Button)[] s_buttons =
    [
        ("up", ColecoButton.Up),
        ("right", ColecoButton.Right),
        ("down", ColecoButton.Down),
        ("left", ColecoButton.Left),
        ("fire", ColecoButton.LeftFire),
        ("fire2", ColecoButton.RightFire),
        ("0", ColecoButton.Key0),
        ("1", ColecoButton.Key1),
        ("2", ColecoButton.Key2),
        ("3", ColecoButton.Key3),
        ("4", ColecoButton.Key4),
        ("5", ColecoButton.Key5),
        ("6", ColecoButton.Key6),
        ("7", ColecoButton.Key7),
        ("8", ColecoButton.Key8),
        ("9", ColecoButton.Key9),
        ("*", ColecoButton.Star),
        ("#", ColecoButton.Pound),
        ("blue", ColecoButton.Blue),
        ("purple", ColecoButton.Purple)
    ];

    private readonly uint[] _keyButtons = new uint[2];
    private readonly uint[] _controllerButtons = new uint[2];
    private readonly int[] _keySpinners = new int[2];
    private readonly int[] _controllerSpinners = new int[2];
    private bool _roller;

    // Held while the buttons are worked out and set: game controllers change them from their own thread, and
    // retro/joystick from the session's.
    private readonly Lock _buttonsLock = new();
    private ControllerMonitor? _controllers;

    /// <summary>
    ///  Starts reading game controllers into the machine's, unless the launch's <c>controllers</c> is false.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    internal void Start(JsonObject args)
    {
        _roller = args.Bool("rollerController") ?? false;
        if (args.Bool("controllers") ?? true) { Read(); }
    }

    /// <summary>
    ///  Starts reading game controllers, if they are not read already.
    /// </summary>
    internal void Read() => _controllers ??= new(ApplyControllers);

    /// <summary>
    ///  Sets the buttons the game controllers hold, the first on the first ColecoVision controller and the second on
    ///  the second. The left stick past half way or the d-pad pushes the joystick; A or X (Cross or Square) is the left
    ///  fire button, B or Y (Circle or Triangle) the right; Start is <c>#</c> and Back <c>*</c>; the shoulder buttons are
    ///  the Super Action Controller's blue (left) and purple (right) buttons. The right stick's X turns the port's
    ///  spinner; with <c>rollerController</c>, the first controller's right stick is the Roller Controller's ball, X
    ///  the first port's spinner and Y the second's.
    /// </summary>
    /// <param name="controllers">The connected controllers; more than two are ignored.</param>
    internal void ApplyControllers(IReadOnlyList<ControllerState> controllers)
    {
        lock (_buttonsLock)
        {
            for (int index = 0; index < 2; index++)
            {
                _controllerButtons[index] = index < controllers.Count ? Buttons(controllers[index]) : 0;
                _controllerSpinners[index] = index < controllers.Count ? Speed(controllers[index].RightX) : 0;
            }

            if (_roller) { _controllerSpinners[1] = controllers.Count > 0 ? Speed(controllers[0].RightY) : 0; }
            ApplyButtons();
        }
    }

    /// <summary>
    ///  Answers <c>retro/joystick</c>: a controller's buttons as the display's keys (on the ColecoVision) hold them, by
    ///  <c>port</c> 1 or 2: <c>up</c>, <c>right</c>, <c>down</c>, <c>left</c>, <c>fire</c> (the left button),
    ///  <c>fire2</c> (the right), the keypad's <c>0</c>-<c>9</c>, <c>*</c> and <c>#</c>, the Super Action
    ///  Controller's <c>blue</c> and <c>purple</c>, and <c>spinner</c>, the spinner's speed from -128 to 127 (0 or left
    ///  out for still).
    /// </summary>
    /// <param name="args">The request's arguments.</param>
    /// <returns>The controllers' state, as <see cref="State"/>.</returns>
    internal JsonObject Joystick(JsonObject args)
    {
        int port = args.Int("port") ?? throw new ArgumentException("port is required.");
        if (port is not (1 or 2)) { throw new ArgumentException("port must be 1 or 2."); }
        uint held = 0;
        foreach ((string name, ColecoButton button) in s_buttons)
        {
            if (args.Bool(name) ?? false) { held |= Bit(button); }
        }

        int spinner = args.Int("spinner") ?? 0;
        if (spinner is < -128 or > 127) { throw new ArgumentException("spinner is from -128 to 127."); }
        lock (_buttonsLock)
        {
            _keyButtons[port - 1] = held;
            _keySpinners[port - 1] = spinner;
            ApplyButtons();
        }

        return State();
    }

    /// <summary>
    ///  Gets the controllers' buttons and spinners, by port, as the machine reads them.
    /// </summary>
    /// <returns><c>port1</c> and <c>port2</c>, the buttons held, and <c>spinner1</c> and <c>spinner2</c>.</returns>
    internal JsonObject State() => new JsonObject
    {
        ["port1"] = Held(_first),
        ["port2"] = Held(_second),
        ["spinner1"] = _first.Spinner,
        ["spinner2"] = _second.Spinner
    };

    private static string Held(ColecoController controller)
    {
        string[] held = [.. s_buttons.Where(entry => controller.IsPressed(entry.Button)).Select(entry => entry.Name)];
        return held.Length == 0 ? "none" : string.Join(", ", held);
    }

    // Sets each controller's buttons in one write, under _buttonsLock, as the machine reads them on its own thread; a
    // typed key is held apart (ColecoController.TypedKey), so neither lets go of the other's.
    private void ApplyButtons()
    {
        _first.Held = _keyButtons[0] | _controllerButtons[0];
        _second.Held = _keyButtons[1] | _controllerButtons[1];
        _first.Spinner = Math.Clamp(_keySpinners[0] + _controllerSpinners[0], -128, 127);
        _second.Spinner = Math.Clamp(_keySpinners[1] + _controllerSpinners[1], -128, 127);
    }

    // A right stick's axis as a spinner's speed: still inside the dead zone, else proportional, -SpinnerFullSpeed at
    // full tilt left and one less at full tilt right.
    private static int Speed(short axis) =>
        Math.Abs((int)axis) < SpinnerDeadZone ? 0 : axis * SpinnerFullSpeed / 32768;

    private static uint Bit(ColecoButton button) => 1u << (int)button;

    private static uint Buttons(ControllerState controller)
    {
        ControllerButtons buttons = controller.Buttons;
        short x = controller.LeftX;
        short y = controller.LeftY;
        uint held = 0;
        held |= Push(buttons.HasFlag(ControllerButtons.Up) || y < -StickThreshold, ColecoButton.Up);
        held |= Push(buttons.HasFlag(ControllerButtons.Down) || y > StickThreshold, ColecoButton.Down);
        held |= Push(buttons.HasFlag(ControllerButtons.Left) || x < -StickThreshold, ColecoButton.Left);
        held |= Push(buttons.HasFlag(ControllerButtons.Right) || x > StickThreshold, ColecoButton.Right);
        held |= Push((buttons & (ControllerButtons.South | ControllerButtons.West)) != 0, ColecoButton.LeftFire);
        held |= Push((buttons & (ControllerButtons.East | ControllerButtons.North)) != 0, ColecoButton.RightFire);
        held |= Push(buttons.HasFlag(ControllerButtons.Start), ColecoButton.Pound);
        held |= Push(buttons.HasFlag(ControllerButtons.Back), ColecoButton.Star);
        held |= Push(buttons.HasFlag(ControllerButtons.LeftShoulder), ColecoButton.Blue);
        held |= Push(buttons.HasFlag(ControllerButtons.RightShoulder), ColecoButton.Purple);
        return held;
    }

    private static uint Push(bool pushed, ColecoButton button) => pushed ? Bit(button) : 0;

    /// <summary>
    ///  Gets the Machine view's controllers row: the game controllers, or why none can be read, and what each port
    ///  holds.
    /// </summary>
    /// <returns>The row's value.</returns>
    internal string Text()
    {
        string controllers = _controllers switch
        {
            null => "controllers off",
            { Error: { } error } => "no controllers: " + error,
            { Names.Count: 0 } => "no controller",
            { } monitor => string.Join("; ", monitor.Names)
        };

        return $"{controllers}; port 1 {Held(_first)}, port 2 {Held(_second)}";
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Stops reading game controllers and lets go of the buttons they held.
    ///  </para>
    /// </remarks>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _controllers?.Dispose();
        _controllers = null;
        lock (_buttonsLock)
        {
            _controllerButtons.AsSpan().Clear();
            _controllerSpinners.AsSpan().Clear();
            ApplyButtons();
        }
    }
}
