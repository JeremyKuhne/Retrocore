// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Input;
using Retrocore.Machines.Apple2;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// Game controllers on the game port: SDL reads them on a thread of its own, whatever window has focus, and each
// change sets the paddles and buttons.
internal sealed partial class Apple2DebugTarget : IControllerTarget
{
    private ControllerMonitor? _controllers;
    private KoalaPad? _pad;

    /// <summary>
    ///  Starts reading game controllers into the game port, unless the launch's <c>controllers</c> is false.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    private void StartControllers(JsonObject args)
    {
        if (args.Bool("controllers") ?? true) { ReadControllers(); }
    }

    /// <inheritdoc/>
    public void ReadControllers()
    {
        // The game port has one connector, so nothing else drives it with the pad or the IIc's mouse there.
        if (_pad is null && _machine.Bus.Ports?.Mouse.IsConnected != true)
        {
            _controllers ??= new(states => _machine.Bus.GamePort.Apply(states));
        }
    }

    private void ConnectPad() => _pad = Pad(_machine.Bus.GamePort);

    /// <summary>
    ///  Connects a KoalaPad to an Apple II's game port: paddles 0 and 1, and push buttons 0, the left, and 1, the right
    ///  (KoalaPad Touch Tablet Owner's Manual, version two; The KoalaPad Book, chapter 6).
    /// </summary>
    /// <param name="port">The game port.</param>
    /// <returns>The pad.</returns>
    internal static KoalaPad Pad(Apple2GamePort port)
    {
        KoalaPad pad = new(pad =>
        {
            port.SetPaddle(0, pad.X);
            port.SetPaddle(1, pad.Y);
            port.SetButton(0, pad.Left);
            port.SetButton(1, pad.Right);
        });

        pad.Connect();
        return pad;
    }

    private HardwareRow GamePortRow() => GamePortRow(_controllers, _pad);

    /// <summary>
    ///  Gets the Retro Devices view's row for an Apple II's game port: the controllers driving it, or why none can.
    /// </summary>
    /// <param name="controllers">What reads the controllers, or null when they are off.</param>
    /// <param name="pad">The KoalaPad, or null when there is none.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow GamePortRow(ControllerMonitor? controllers, KoalaPad? pad)
    {
        if (pad is not null) { return new("gamePort", "Game port", KoalaPad.Name, KoalaPad.Description); }
        string value = "Controllers off";
        if (controllers?.Error is { } error)
        {
            value = "No controllers: " + error;
        }
        else if (controllers is not null)
        {
            value = controllers.Names.Count == 0 ? "No controller" : string.Join("; ", controllers.Names);
        }

        return new(
            "gamePort",
            "Game port",
            value,
            "Game controllers drive the game port. The first is the joystick: its left stick or d-pad moves paddles 0 "
                + "and 1, and its A, B and X buttons (Cross, Circle and Square) press buttons 0, 1 and 2. A second "
                + "controller is paddles 2 and 3, its A button pressing button 2. The launch option controllers: false "
                + "turns this off, and controllerType koalaPad connects a KoalaPad instead.");
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _controllers?.Dispose();
        _controllers = null;
        _machine.Bus.GamePort.Release();
    }
}
