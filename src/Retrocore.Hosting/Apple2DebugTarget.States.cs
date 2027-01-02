// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.States;
using System.Security.Cryptography;

namespace Retrocore.Hosting;

// Saving the machine's state.
internal sealed partial class Apple2DebugTarget : IStateTarget
{
    /// <inheritdoc/>
    public IStateful StatefulMachine
    {
        get
        {
            if (_model.IsIIc())
            {
                throw new SaveStateException($"The {_model.DisplayName()} can't save its state yet.");
            }

            if (_machine.Bus.SuperDrive is not null)
            {
                throw new SaveStateException("A machine with a 3.5 Disk Controller Card can't save its state yet.");
            }

            if (Enumerable.Range(1, 7).Any(slot => _machine.Bus.GrapplerIn(slot)?.Port.Printer is not null
                || _machine.Bus.SuperSerialIn(slot)?.ImageWriter is not null))
            {
                throw new SaveStateException("A machine with a printer can't save its state yet.");
            }

            return _machine;
        }
    }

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

        // A new sink drops what the machine sounded as it was built.
        SetSound(_soundMode);
        _machine.Bus.GoOnWithSound();
    }
}
