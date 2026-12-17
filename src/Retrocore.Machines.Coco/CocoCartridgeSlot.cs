// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coco;

/// <summary>
///  A physical CoCo cartridge slot, with a ROM-only slot for a pack or an empty slot and a launch-only one for
///  another pak. The bus keeps the pak; the shared slot keeps its mount and reset state.
/// </summary>
internal sealed class CocoCartridgeSlot : ICartridgeSlot<CocoCartridge>
{
    private readonly Lock _lock = new();
    private readonly CocoBus _bus;
    private readonly int _slot;
    private CartridgeSlot<CocoCartridge> _state;
    private CocoPak? _observed;
    private bool _seen;

    /// <summary>
    ///  Creates the direct port's slot (0), or one of the Multi-Pak's slots (1 to 4).
    /// </summary>
    /// <param name="bus">The bus with the port.</param>
    /// <param name="slot">The physical slot.</param>
    internal CocoCartridgeSlot(CocoBus bus, int slot)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(slot);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(slot, CocoMultiPak.SlotCount);
        _bus = bus;
        _slot = slot;
        Id = slot switch
        {
            0 => CartridgeSlotIds.Cartridge,
            1 => CartridgeSlotIds.MultiPakSlot1,
            2 => CartridgeSlotIds.MultiPakSlot2,
            3 => CartridgeSlotIds.MultiPakSlot3,
            _ => CartridgeSlotIds.MultiPakSlot4
        };

        _state = State(pak: null, initial: null);
    }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.Cartridge;

    /// <inheritdoc/>
    public DeviceInfo Info => Current().Info;

    /// <inheritdoc/>
    public MediaState? Media => Current().Media;

    /// <inheritdoc/>
    public DeviceActivity Activity => Current().Activity;

    /// <inheritdoc/>
    public CartridgeSlotCapabilities Capabilities => Current().Capabilities;

    /// <inheritdoc/>
    public int MountGeneration => Current().MountGeneration;

    /// <inheritdoc/>
    public bool ResetRequired => Current().ResetRequired;

    /// <inheritdoc/>
    public string? Board => Current().Board;

    /// <inheritdoc/>
    public string? Source => Current().Source;

    /// <inheritdoc/>
    public string? SourceHash => Current().SourceHash;

    /// <inheritdoc/>
    public CocoCartridge? Cartridge => Current().Cartridge;

    /// <inheritdoc/>
    public CartridgeMount<CocoCartridge>? Mount => Current().Mount;

    /// <summary>
    ///  Reads a change the bus made directly, as a launch or a low-level caller can.
    /// </summary>
    internal void Sync()
    {
        lock (_lock) { SyncCore(); }
    }

    /// <summary>
    ///  Describes the cartridge a launch fitted, without marking a runtime reset.
    /// </summary>
    /// <param name="mount">The mounted cartridge and its source.</param>
    internal void MountAtLaunch(CartridgeMount<CocoCartridge> mount)
    {
        lock (_lock)
        {
            if (!Active || !ReferenceEquals(Pak(), mount.Cartridge))
            {
                throw new InvalidOperationException($"The launch's cartridge is not in {Id}.");
            }

            _state = State(mount.Cartridge, mount);
            _observed = mount.Cartridge;
            _seen = true;
        }
    }

    /// <inheritdoc/>
    public void Insert(
        CocoCartridge cartridge,
        string label,
        string format,
        string? board = null,
        string? source = null,
        string? sourceHash = null)
    {
        lock (_lock)
        {
            SyncCore();
            if (!_state.Capabilities.HasFlag(CartridgeSlotCapabilities.Insert))
            {
                throw new NotSupportedException($"{_state.Info.Name} is launch-only; restart to change it.");
            }

            CartridgeMount<CocoCartridge> mount = new(cartridge, label, format, board, source, sourceHash);
            Apply(cartridge);
            _state.Insert(mount.Cartridge, mount.Label, mount.Format, mount.Board, mount.Source, mount.SourceHash);
            _observed = cartridge;
            _seen = true;
        }
    }

    /// <inheritdoc/>
    public bool Eject()
    {
        lock (_lock)
        {
            SyncCore();
            if (!_state.Capabilities.HasFlag(CartridgeSlotCapabilities.Eject))
            {
                throw new NotSupportedException($"{_state.Info.Name} is launch-only; restart to change it.");
            }

            if (_state.Cartridge is null) { return false; }
            Apply(cartridge: null);
            bool ejected = _state.Eject();
            _observed = null;
            _seen = true;
            return ejected;
        }
    }

    /// <inheritdoc/>
    public void AcknowledgeReset()
    {
        lock (_lock)
        {
            SyncCore();
            _state.AcknowledgeReset();
        }
    }

    /// <inheritdoc/>
    public void AcknowledgeReset(int mountGeneration)
    {
        lock (_lock)
        {
            SyncCore();
            _state.AcknowledgeReset(mountGeneration);
        }
    }

    private CartridgeSlot<CocoCartridge> Current()
    {
        lock (_lock)
        {
            SyncCore();
            return _state;
        }
    }

    private bool Active => _slot == 0 ? _bus.MultiPak is null : _bus.MultiPak is not null;

    private CocoPak? Pak() => _slot == 0 ? _bus.CartridgePort : _bus.MultiPak?.Slots[_slot - 1];

    private void SyncCore()
    {
        if (!Active) { return; }
        CocoPak? current = Pak();
        if (_seen && ReferenceEquals(current, _observed)) { return; }
        bool hardware = current is not null and not CocoCartridge;
        if (!_seen)
        {
            _state = State(current, current is CocoCartridge initial ? Fallback(initial) : null);
        }
        else if (hardware || _state.Capabilities.HasFlag(CartridgeSlotCapabilities.LaunchOnly))
        {
            _state = State(current, initial: null);
            if (current is CocoCartridge cartridge) { InsertFallback(cartridge); }
        }
        else if (current is CocoCartridge cartridge)
        {
            InsertFallback(cartridge);
        }
        else if (_state.Cartridge is not null)
        {
            _state.Eject();
        }

        _observed = current;
        _seen = true;
    }

    private void InsertFallback(CocoCartridge cartridge)
    {
        CartridgeMount<CocoCartridge> mount = Fallback(cartridge);
        _state.Insert(cartridge, mount.Label, mount.Format, mount.Board);
    }

    private static CartridgeMount<CocoCartridge> Fallback(CocoCartridge cartridge) =>
        new(cartridge, "ROM pack", "ROM", "ROM pack");

    private void Apply(CocoCartridge? cartridge)
    {
        if (!Active) { throw new InvalidOperationException($"{Id} is no longer in the cartridge port."); }
        CocoPak? current = Pak();
        if (current is not null and not CocoCartridge)
        {
            throw new NotSupportedException($"{_state.Info.Name} is launch-only; restart to change it.");
        }

        if (_slot == 0)
        {
            _bus.CartridgePort = cartridge;
        }
        else
        {
            CocoMultiPak multiPak = _bus.MultiPak ?? throw new InvalidOperationException($"{Id} is no longer installed.");
            multiPak.Fit(_slot, cartridge);
        }
    }

    private CartridgeSlot<CocoCartridge> State(CocoPak? pak, CartridgeMount<CocoCartridge>? initial)
    {
        bool hardware = pak is not null and not CocoCartridge;
        CartridgeSlotCapabilities capabilities = hardware
            ? CartridgeSlotCapabilities.LaunchOnly
            : CartridgeSlotCapabilities.Insert | CartridgeSlotCapabilities.Eject;

        if (!hardware && _slot == 0) { capabilities |= CartridgeSlotCapabilities.ResetRequired; }

        return new(
            Id,
            new DeviceInfo
            {
                Name = _slot == 0 ? "Cartridge" : $"Multi-Pak slot {_slot}",
                Description = hardware ? Hardware(pak) : "ROM pack at $C000-$FEFF; reset to start a selected change.",
                Controller = _slot == 0 ? "Cartridge port" : $"Multi-Pak Interface, slot {_slot}",
                Formats = hardware ? [] : ["ccc", "rom"]
            },
            capabilities,
            initial,
            resetRequired: _slot == 0 || hardware ? null : () => _bus.MultiPak?.CtsSlot == _slot);
    }

    private static string Hardware(CocoPak? pak) => pak switch
    {
        CocoDiskController => "A disk controller occupies this slot; change it at launch.",
        CocoRs232Pak => "An RS-232 Pak occupies this slot; change it at launch.",
        _ => "A pak occupies this slot; change it at launch."
    };
}
