// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Input;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// Game controllers on the joystick ports: SDL reads them on a thread of its own, whatever window has focus, and each
// change moves the joysticks.
internal sealed partial class Apple3DebugTarget : IControllerTarget
{
    private ControllerMonitor? _controllers;

    /// <summary>
    ///  Starts reading game controllers into the joystick ports, unless the launch's <c>controllers</c> is false.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    private void StartControllers(JsonObject args)
    {
        if (args.Bool("controllers") ?? true) { ReadControllers(); }
    }

    /// <inheritdoc/>
    public void ReadControllers() => _controllers ??= new(_machine.Bus.Joysticks.Apply);

    // The Machine view's joystick row: the controllers driving the ports, or why none can.
    private HardwareRow JoystickRow()
    {
        string value = "Controllers off";
        if (_controllers?.Error is { } error)
        {
            value = "No controllers: " + error;
        }
        else if (_controllers is not null)
        {
            value = _controllers.Names.Count == 0 ? "No controller" : string.Join("; ", _controllers.Names);
        }

        return new(
            "joysticks",
            "Joystick ports",
            value,
            "Game controllers drive the joysticks: the first is SOS's joystick 0, in port B, and the second joystick 1, "
                + "in port A. The left stick or d-pad moves the stick, the A button (Cross) is its pushbutton and B "
                + "(Circle) its switch. In Apple II emulation the first is the Apple II's joystick, paddles 0 and 1 with "
                + "buttons 0 and 1, and the second paddles 2 and 3 with button 2. The launch option controllers: false "
                + "turns this off.");
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _controllers?.Dispose();
        _controllers = null;
        _machine.Bus.Joysticks.Release();
    }
}
