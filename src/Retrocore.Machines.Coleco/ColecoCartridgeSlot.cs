// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The ColecoVision's ROM-only cartridge slot, including a launch-only split-file mount and a distinct debugger
///  overlay. The bus reads the shared slot's cartridge.
/// </summary>
internal sealed class ColecoCartridgeSlot : ICartridgeSlot<ColecoCartridge>
{
    private readonly Lock _lock = new();
    private CartridgeSlot<ColecoCartridge> _state = State(initial: null, launchOnly: false);
    private volatile ColecoCartridge? _current;

    /// <inheritdoc/>
    public string Id => CartridgeSlotIds.Cartridge;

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
    public ColecoCartridge? Cartridge
    {
        get
        {
            lock (_lock) { return _state.Cartridge; }
        }
    }

    /// <summary>
    ///  Gets the cartridge for the bus's hot read path without taking the slot's lock.
    /// </summary>
    internal ColecoCartridge? Current => _current;

    /// <inheritdoc/>
    public CartridgeMount<ColecoCartridge>? Mount
    {
        get
        {
            lock (_lock) { return _state.Mount; }
        }
    }

    /// <summary>
    ///  Sets a launch's cartridge, with split-file images fixed at launch.
    /// </summary>
    /// <param name="mount">The cartridge and its source.</param>
    /// <param name="launchOnly">Whether the launch combined several files.</param>
    internal void MountAtLaunch(CartridgeMount<ColecoCartridge> mount, bool launchOnly)
    {
        lock (_lock)
        {
            if (mount.Board is null)
            {
                mount = new(mount.Cartridge, mount.Label, mount.Format, BoardOf(mount.Cartridge), mount.Source, mount.SourceHash);
            }

            _state = State(mount, launchOnly);
            _current = mount.Cartridge;
        }
    }

    /// <summary>
    ///  Sets a debugger-loaded overlay, distinct from an image that can be reinserted.
    /// </summary>
    /// <param name="cartridge">The program's cartridge.</param>
    internal void MountOverlay(ColecoCartridge cartridge)
    {
        lock (_lock)
        {
            if (_state.Capabilities.HasFlag(CartridgeSlotCapabilities.LaunchOnly))
            {
                _state = State(initial: null, launchOnly: false);
            }

            _state.Insert(cartridge, "loaded program", "ROM", BoardOf(cartridge), "overlay");
            _current = cartridge;
        }
    }

    /// <summary>
    ///  Sets a cartridge through the bus's low-level property, without source metadata.
    /// </summary>
    /// <param name="cartridge">The cartridge, or null.</param>
    internal void SetDirect(ColecoCartridge? cartridge)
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
        ColecoCartridge cartridge,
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

    private static CartridgeSlot<ColecoCartridge> State(CartridgeMount<ColecoCartridge>? initial, bool launchOnly) => new(
        CartridgeSlotIds.Cartridge,
        new DeviceInfo
        {
            Name = "Cartridge",
            Description = launchOnly ? "Split-file cartridge; restart to change it." : "ROM cartridge at $8000-$FFFF.",
            Controller = "Cartridge port",
            Formats = ["col", "rom", "bin"]
        },
        launchOnly
            ? CartridgeSlotCapabilities.LaunchOnly
            : CartridgeSlotCapabilities.Insert | CartridgeSlotCapabilities.Eject | CartridgeSlotCapabilities.ResetRequired,
        initial);

    private static string BoardOf(ColecoCartridge cartridge) => cartridge.Kind switch
    {
        ColecoCartridgeKind.MegaCart => "MegaCart",
        ColecoCartridgeKind.XIn1 => "X-in-1",
        _ => "standard"
    };
}
