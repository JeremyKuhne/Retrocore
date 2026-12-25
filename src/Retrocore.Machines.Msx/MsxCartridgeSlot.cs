// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Msx;

/// <summary>
///  The MSX's cartridge slot, including a distinct debugger overlay. The bus reads the shared slot's
///  cartridge.
/// </summary>
/// <param name="number">The slot's number: 2 on the SVI-728, 1 or 2 on the NMS 8250.</param>
/// <param name="id">The device's identifier.</param>
/// <param name="name">The device's name.</param>
internal sealed class MsxCartridgeSlot(int number, string id, string name) : ICartridgeSlot<MsxCartridge>
{
    private readonly Lock _lock = new();
    private CartridgeSlot<MsxCartridge> _state = State(number, id, name, initial: null);
    private volatile MsxCartridge? _current;

    /// <inheritdoc/>
    public string Id => id;

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.Cartridge;

    /// <inheritdoc/>
    public DeviceInfo Info
    {
        get
        {
            lock (_lock) { return _state.Info; }
        }
    }

    /// <inheritdoc/>
    public MediaState? Media
    {
        get
        {
            lock (_lock) { return _state.Media; }
        }
    }

    /// <inheritdoc/>
    public DeviceActivity Activity => DeviceActivity.Idle;

    /// <inheritdoc/>
    public CartridgeSlotCapabilities Capabilities
    {
        get
        {
            lock (_lock) { return _state.Capabilities; }
        }
    }

    /// <inheritdoc/>
    public int MountGeneration
    {
        get
        {
            lock (_lock) { return _state.MountGeneration; }
        }
    }

    /// <inheritdoc/>
    public bool ResetRequired
    {
        get
        {
            lock (_lock) { return _state.ResetRequired; }
        }
    }

    /// <inheritdoc/>
    public string? Board
    {
        get
        {
            lock (_lock) { return _state.Board; }
        }
    }

    /// <inheritdoc/>
    public string? Source
    {
        get
        {
            lock (_lock) { return _state.Source; }
        }
    }

    /// <inheritdoc/>
    public string? SourceHash
    {
        get
        {
            lock (_lock) { return _state.SourceHash; }
        }
    }

    /// <inheritdoc/>
    public MsxCartridge? Cartridge
    {
        get
        {
            lock (_lock) { return _state.Cartridge; }
        }
    }

    /// <summary>
    ///  Gets the cartridge for the bus's hot read path without taking the slot's lock.
    /// </summary>
    internal MsxCartridge? Current => _current;

    /// <inheritdoc/>
    public CartridgeMount<MsxCartridge>? Mount
    {
        get
        {
            lock (_lock) { return _state.Mount; }
        }
    }

    /// <summary>
    ///  Sets a launch's cartridge.
    /// </summary>
    /// <param name="mount">The cartridge and its source.</param>
    internal void MountAtLaunch(CartridgeMount<MsxCartridge> mount)
    {
        lock (_lock)
        {
            if (mount.Board is null)
            {
                string board = BoardOf(mount.Cartridge);
                mount = new(mount.Cartridge, mount.Label, mount.Format, board, mount.Source, mount.SourceHash);
            }

            _state = State(number, id, name, mount);
            _current = mount.Cartridge;
        }
    }

    /// <summary>
    ///  Sets a debugger-loaded overlay, distinct from an image that can be reinserted.
    /// </summary>
    /// <param name="cartridge">The program's cartridge.</param>
    internal void MountOverlay(MsxCartridge cartridge)
    {
        lock (_lock)
        {
            _state.Insert(cartridge, "loaded program", "ROM", BoardOf(cartridge), "overlay");
            _current = cartridge;
        }
    }

    /// <summary>
    ///  Sets a cartridge through the bus's low-level property, without source metadata.
    /// </summary>
    /// <param name="cartridge">The cartridge, or null.</param>
    internal void SetDirect(MsxCartridge? cartridge)
    {
        lock (_lock)
        {
            if (ReferenceEquals(_state.Cartridge, cartridge)) { return; }
            if (cartridge is null) { _state.Eject(); }
            else { _state.Insert(cartridge, "Cartridge", "ROM", BoardOf(cartridge)); }
            _current = cartridge;
        }
    }

    /// <inheritdoc/>
    public void Insert(
        MsxCartridge cartridge,
        string label,
        string format,
        string? board = null,
        string? source = null,
        string? sourceHash = null)
    {
        lock (_lock)
        {
            _state.Insert(cartridge, label, format, board ?? BoardOf(cartridge), source, sourceHash);
            _current = cartridge;
        }
    }

    /// <inheritdoc/>
    public bool Eject()
    {
        lock (_lock)
        {
            bool ejected = _state.Eject();
            if (ejected) { _current = null; }
            return ejected;
        }
    }

    /// <inheritdoc/>
    public void AcknowledgeReset()
    {
        lock (_lock) { _state.AcknowledgeReset(); }
    }

    /// <inheritdoc/>
    public void AcknowledgeReset(int mountGeneration)
    {
        lock (_lock) { _state.AcknowledgeReset(mountGeneration); }
    }

    private static string BoardOf(MsxCartridge cartridge) => MsxCartridgeBoards.NameOf(cartridge.Board);

    private static CartridgeSlot<MsxCartridge> State(
        int number,
        string id,
        string name,
        CartridgeMount<MsxCartridge>? initial) => new(
        id,
        new DeviceInfo
        {
            Name = name,
            Description = $"ROM cartridge in slot {number}.",
            Controller = $"Slot {number}",
            Formats = ["rom", "bin"]
        },
        CartridgeSlotCapabilities.Insert | CartridgeSlotCapabilities.Eject | CartridgeSlotCapabilities.ResetRequired,
        initial);
}
