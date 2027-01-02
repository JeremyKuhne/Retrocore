// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;
using System.Security.Cryptography;

namespace Retrocore.Hosting;

// Saving the machine's state.
internal sealed partial class Apple2DebugTarget : IStateTarget
{
    /// <inheritdoc/>
    public IStateful StatefulMachine => _machine;

    /// <inheritdoc/>
    public string RomHash => Convert.ToHexStringLower(SHA256.HashData(_machine.Bus.Roms.System));

    /// <inheritdoc/>
    public void StateLoaded()
    {
        // The reset its launch began is not part of the state, and the keys and buttons held then are not held now.
        _resetPending = false;
        _machine.Bus.GamePort.Release();
        for (int button = 0; button < 3; button++) { _machine.Bus.SetButton(button, pressed: false); }
        _machine.Bus.Mouse.Button = false;
        if (_machine.Bus.Ports is { } ports) { ports.Mouse.Button = false; }

        // A new sink drops what the machine sounded as it was built.
        SetSound(_soundMode);
        _machine.Bus.GoOnWithSound();
    }
}
