// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Input;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  What is in the Atari's controller ports, as a debug target drives it: joysticks, paddles, a light pen or a KoalaPad,
///  held by game controllers, which SDL reads on a thread of its own whatever window has focus, by the display's keys,
///  through <c>retro/joystick</c>, and by the display's pointer, for the light pen through <c>atari/pen</c> and for the
///  pad through <c>retro/koalaPad</c>.
/// </summary>
/// <remarks>
///  <para>
///   A joystick is its port's four switches and its trigger; a paddle pair is the port's two <c>POT</c> inputs, with
///   the left and right switches its triggers; the pen's button is the up switch (Hardware Manual, III.24, and the
///   OS manual's appendix L). The KoalaPad is read as a pair of paddles, its buttons their triggers (KoalaWare Instant
///   Programmer's Guide, Atari Version, page 3).
///  </para>
/// </remarks>
/// <param name="bus">The machine's bus.</param>
internal sealed class AtariControllerInput(AtariBus bus) : DisposableBase
{
    private const string ControllersOff = "controllers off";
    private const string OffControllers = "controllers, read while it runs";

    // The port the light pen or the KoalaPad is in; game controllers' joysticks take the ones after it.
    private const int PenPort = 0;

    // The KoalaPad's readings (Instant Programmer's Guide, page 3): up to 228, typically about 4 or less at its
    // edges, and typically less than 4 but not 0 where it isn't.
    private const byte PadLifted = 3;
    private const byte PadLeast = 4;
    private const byte PadMost = 228;

    // A controller's stick, past which it pushes the joystick's switch: half way.
    private const short StickThreshold = 16384;

    // A port's switches, as AtariBus.SetJoystick takes them, and its trigger above them.
    private const int Up = 1;
    private const int Down = 2;
    private const int Left = 4;
    private const int Right = 8;
    private const int Fire = 16;

    private static readonly (string Name, int Switch)[] s_switches =
        [("up", Up), ("down", Down), ("left", Left), ("right", Right), ("fire", Fire)];

    private readonly AtariBus _bus = bus;
    private readonly int[] _keys = new int[bus.Model.ControllerPorts];
    private readonly int[] _controllers = new int[bus.Model.ControllerPorts];
    private bool _penButton;

    // Held while the ports are worked out and set: game controllers change them from their own thread, and the requests
    // from the session's.
    private readonly Lock _lock = new();
    private ControllerMonitor? _monitor;

    /// <summary>
    ///  Gets what the ports hold: the launch's <c>controllerType</c>.
    /// </summary>
    internal AtariControllerType Type { get; private set; }

    /// <summary>
    ///  Gets the KoalaPad in port 1, or null when the launch connects none.
    /// </summary>
    internal KoalaPad? Pad { get; private set; }

    /// <summary>
    ///  Gets the controller ports: four on the 400 and 800, two on the XL and XE.
    /// </summary>
    internal int Ports => _keys.Length;

    /// <summary>
    ///  Gets the paddles' readings, 1 to 228, or null for one that is not there.
    /// </summary>
    internal int?[] Paddles { get; } = new int?[bus.Model.ControllerPorts * 2];

    /// <summary>
    ///  Plugs the controllers into the ports, and starts reading game controllers into them.
    /// </summary>
    /// <param name="type">What the ports hold.</param>
    /// <param name="read">Whether game controllers are read: the launch's <c>controllers</c>.</param>
    internal void Start(AtariControllerType type, bool read)
    {
        Type = type;
        if (type == AtariControllerType.KoalaPad)
        {
            Pad = new(SetPad, PadLifted, PadLeast, PadMost);
            Pad.Connect();
        }

        if (read) { Read(); }
    }

    /// <summary>
    ///  Starts reading game controllers, if they are not read already.
    /// </summary>
    internal void Read() => _monitor ??= new(ApplyControllers);

    /// <summary>
    ///  Reads the launch's <c>controllerType</c>.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The type, joysticks when it is left out.</returns>
    /// <exception cref="ArgumentException">It is none of its values.</exception>
    internal static AtariControllerType ParseType(JsonObject args) => (args.String("controllerType") ?? "joystick") switch
    {
        "joystick" => AtariControllerType.Joystick,
        "paddles" => AtariControllerType.Paddles,
        "lightPen" => AtariControllerType.LightPen,
        KoalaPad.TypeName => AtariControllerType.KoalaPad,
        _ => throw new ArgumentException("controllerType must be joystick, paddles, lightPen or koalaPad.")
    };

    /// <summary>
    ///  Sets what the game controllers hold. As joysticks, the first is in port 1 and so on, or in port 2 when the light
    ///  pen or KoalaPad is in port 1: the left stick past half way or the d-pad pushes a direction, and A, B, X or Y (Cross, Circle,
    ///  Square or Triangle) is the trigger. As paddles, each is a port's pair: the left stick's X or the d-pad turns the
    ///  left one, whose trigger is A, X or the left shoulder button, and the right stick's X the right one, whose
    ///  trigger is B, Y or the right shoulder button.
    /// </summary>
    /// <param name="controllers">The connected controllers; more than there are ports are ignored.</param>
    internal void ApplyControllers(IReadOnlyList<ControllerState> controllers)
    {
        lock (_lock)
        {
            int first = Type is AtariControllerType.LightPen or AtariControllerType.KoalaPad ? PenPort + 1 : 0;
            for (int port = 0; port < Ports; port++)
            {
                int index = port - first;
                ControllerState? controller = index >= 0 && index < controllers.Count ? controllers[index] : null;
                if (Type == AtariControllerType.Paddles)
                {
                    _controllers[port] = controller is { } pair ? PaddleTriggers(pair.Buttons) : 0;
                    Paddles[port * 2] = controller is { } left ? Turn(left.StickX()) : null;
                    Paddles[(port * 2) + 1] = controller is { } right ? Turn((right.RightX + 32768) >> 8) : null;
                }
                else
                {
                    _controllers[port] = controller is { } stick ? Stick(stick) : 0;
                }
            }

            Apply();
        }
    }

    /// <summary>
    ///  Answers <c>retro/joystick</c>: a port's joystick as the display's keys hold it, by <c>port</c>, 1 to
    ///  <see cref="Ports"/>, and <c>up</c>, <c>down</c>, <c>left</c>, <c>right</c> and <c>fire</c>.
    /// </summary>
    /// <param name="args">The request's arguments.</param>
    /// <returns>The ports, as <see cref="State"/>.</returns>
    internal JsonObject Joystick(JsonObject args)
    {
        int port = args.Int("port") ?? throw new ArgumentException("port is required.");
        if (port < 1 || port > Ports) { throw new ArgumentException($"port must be 1 to {Ports}."); }
        int held = 0;
        foreach ((string name, int flag) in s_switches)
        {
            if (args.Bool(name) ?? false) { held |= flag; }
        }

        lock (_lock)
        {
            _keys[port - 1] = held;
            Apply();
            return State();
        }
    }

    /// <summary>
    ///  Answers <c>atari/pen</c>: points the light pen at <c>x</c> and <c>y</c>, each a fraction from 0 to 1 of the
    ///  picture, or with <c>lifted</c> true takes it away; <c>pressed</c> holds or lets go of its button. What is left
    ///  out stays as it was. Without the light pen in its port, nothing happens.
    /// </summary>
    /// <param name="args">The request's arguments.</param>
    /// <returns>Whether the light pen is there, as <c>lightPen</c>.</returns>
    internal JsonObject Pen(JsonObject args)
    {
        if (Type != AtariControllerType.LightPen) { return new JsonObject { ["lightPen"] = false }; }
        lock (_lock)
        {
            if (args.Bool("lifted") == true)
            {
                _bus.SetLightPen(PenPort, place: null);
            }
            else if (args.Double("x") is { } x && args.Double("y") is { } y)
            {
                _bus.SetLightPen(PenPort, (Pixel(x, Gtia.FrameWidth), Pixel(y, Gtia.FrameHeight)));
            }

            if (args.Bool("pressed") is { } pressed) { _penButton = pressed; }
            Apply();
        }

        return new JsonObject { ["lightPen"] = true };
    }

    private void SetPad(KoalaPad pad)
    {
        lock (_lock)
        {
            Paddles[PenPort * 2] = pad.X;
            Paddles[(PenPort * 2) + 1] = pad.Y;
            Apply();
        }
    }

    // The ports' switches, by port, as the machine reads them.
    private JsonObject State()
    {
        JsonObject state = [];
        for (int port = 0; port < Ports; port++) { state[$"port{port + 1}"] = Switches(Held(port)); }
        return state;
    }

    /// <summary>
    ///  Gets the controllers row of a machine that is off, which still says what the ports hold: the Atari's, or the
    ///  64's with a KoalaPad or a 1351 mouse.
    /// </summary>
    /// <param name="text">The row's value, as <see cref="Text"/> gives it with the game controllers off.</param>
    /// <returns>The value, or <see langword="null"/> for a row that says only what the controllers do.</returns>
    internal static string? OffText(string text)
    {
        if (text.EndsWith(": " + ControllersOff, StringComparison.Ordinal))
        {
            return text[..^ControllersOff.Length] + OffControllers;
        }

        int port = text.IndexOf(KoalaPad.InPort1, StringComparison.Ordinal);
        return port > 0 ? text[..(port + KoalaPad.InPort1.Length)] + OffControllers : null;
    }

    /// <summary>
    ///  Gets the Machine view's controllers row: the game controllers, or why none can be read, and what the ports hold.
    /// </summary>
    /// <returns>The row's value.</returns>
    internal string Text()
    {
        string controllers = _monitor switch
        {
            null => ControllersOff,
            { Error: { } error } => "no controllers: " + error,
            { Names.Count: 0 } => "no controller",
            { } monitor => string.Join("; ", monitor.Names)
        };

        string type = Type switch
        {
            AtariControllerType.Paddles => "Paddles",
            AtariControllerType.LightPen => "Light pen in port 1, joysticks",
            AtariControllerType.KoalaPad => "KoalaPad in port 1, joysticks",
            _ => "Joysticks"
        };

        return $"{type}: {controllers}";
    }

    // The KoalaPad's port has no joystick for the keys to hold.
    private int Held(int port) => port == PenPort && Pad is { } pad
        ? (pad.Left ? Left : 0) | (pad.Right ? Right : 0)
        : _keys[port] | _controllers[port] | (port == PenPort && _penButton ? Up : 0);

    // Sets the ports, under _lock.
    private void Apply()
    {
        for (int port = 0; port < Ports; port++)
        {
            int held = Held(port);
            _bus.SetJoystick(port, held & (Up | Down | Left | Right));
            _bus.SetTrigger(port, (held & Fire) != 0);
        }

        for (int paddle = 0; paddle < Paddles.Length; paddle++) { _bus.SetPaddle(paddle, Paddles[paddle]); }
    }

    private static string Switches(int held) => held == 0
        ? "centred"
        : string.Join(", ", s_switches.Where(entry => (held & entry.Switch) != 0).Select(entry => entry.Name));

    private static int Pixel(double fraction, int size) => (int)(Math.Clamp(fraction, 0, 1) * (size - 1));

    // A stick's 0 (left) to 255 (right) as a paddle's reading: 228 counterclockwise to 1 clockwise.
    private static int Turn(int across) => 228 - (across * 227 / 255);

    private static int PaddleTriggers(ControllerButtons buttons)
    {
        const ControllerButtons LeftTrigger =
            ControllerButtons.South | ControllerButtons.West | ControllerButtons.LeftShoulder;

        const ControllerButtons RightTrigger =
            ControllerButtons.East | ControllerButtons.North | ControllerButtons.RightShoulder;

        return ((buttons & LeftTrigger) != 0 ? Left : 0) | ((buttons & RightTrigger) != 0 ? Right : 0);
    }

    private static int Stick(ControllerState controller)
    {
        ControllerButtons buttons = controller.Buttons;
        const ControllerButtons Trigger =
            ControllerButtons.South | ControllerButtons.East | ControllerButtons.West | ControllerButtons.North;

        return (buttons.HasFlag(ControllerButtons.Up) || controller.LeftY < -StickThreshold ? Up : 0)
            | (buttons.HasFlag(ControllerButtons.Down) || controller.LeftY > StickThreshold ? Down : 0)
            | (buttons.HasFlag(ControllerButtons.Left) || controller.LeftX < -StickThreshold ? Left : 0)
            | (buttons.HasFlag(ControllerButtons.Right) || controller.LeftX > StickThreshold ? Right : 0)
            | ((buttons & Trigger) != 0 ? Fire : 0);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Stops reading game controllers and lets go of what they held.
    ///  </para>
    /// </remarks>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _monitor?.Dispose();
        _monitor = null;
        ApplyControllers([]);
    }
}
