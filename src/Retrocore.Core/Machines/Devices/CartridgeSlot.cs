// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  The shared ROM-only state of a cartridge slot. A machine supplies its cartridge type, validation and, when
///  needed, whether the slot is selected.
/// </summary>
/// <typeparam name="TCartridge">The machine's cartridge type; it need not be a mutable medium.</typeparam>
/// <remarks>
///  <para>
///   The machine owns the cartridge and any bus mapping. It can read <see cref="Cartridge"/> from the slot or apply
///   a successful change to its bus without an intervening eject. Validation runs before committing a replacement;
///   it must not change the old cartridge or bus. Hosts call this while the machine is not running a step.
///  </para>
/// </remarks>
public class CartridgeSlot<TCartridge> : ICartridgeSlot<TCartridge> where TCartridge : class
{
    private readonly Lock _lock = new();
    private readonly CartridgeSlotCapabilities _capabilities;
    private readonly Action<TCartridge>? _validate;
    private readonly Func<bool>? _resetPolicy;
    private CartridgeMount<TCartridge>? _mount;
    private int _mountGeneration;
    private bool _resetPending;

    /// <summary>
    ///  Creates a slot, optionally with the cartridge chosen at launch.
    /// </summary>
    /// <param name="id">The stable identifier of the physical slot.</param>
    /// <param name="info">The slot's description and input formats; save and record formats are forbidden.</param>
    /// <param name="capabilities">The slot's runtime capabilities.</param>
    /// <param name="initial">The cartridge chosen at launch, or null for an empty slot.</param>
    /// <param name="validate">Validates a candidate before it replaces the current cartridge, or null.</param>
    /// <param name="resetRequired">
    ///  Reads whether a change requires reset now, for a slot whose selection can change; it must have no side
    ///  effects. Null uses the fixed capability policy.
    /// </param>
    /// <exception cref="ArgumentException">The metadata or capabilities contradict the ROM-only contract.</exception>
    public CartridgeSlot(
        string id,
        DeviceInfo info,
        CartridgeSlotCapabilities capabilities,
        CartridgeMount<TCartridge>? initial = null,
        Action<TCartridge>? validate = null,
        Func<bool>? resetRequired = null)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(id);
        ArgumentNullException.ThrowIfNull(info);
        if ((capabilities & ~(CartridgeSlotCapabilities.Insert
                | CartridgeSlotCapabilities.Eject
                | CartridgeSlotCapabilities.LaunchOnly
                | CartridgeSlotCapabilities.ResetRequired
                | CartridgeSlotCapabilities.ResetsMachine)) != 0)
        {
            throw new ArgumentOutOfRangeException(nameof(capabilities), capabilities, "Unknown capability.");
        }

        if ((capabilities & CartridgeSlotCapabilities.LaunchOnly) != 0
            && (capabilities & (CartridgeSlotCapabilities.Insert | CartridgeSlotCapabilities.Eject)) != 0)
        {
            throw new ArgumentException("A launch-only slot cannot insert or eject at runtime.", nameof(capabilities));
        }

        if (info.SaveFormats.Count != 0
            || info.RecordFormats.Count != 0
            || (info.Operations & ~(MediaOperations.Insert | MediaOperations.Eject)) != 0)
        {
            throw new ArgumentException("ROM cartridges have no save, record or mutable-media operations.", nameof(info));
        }

        MediaOperations operations = MediaOperations.None;
        if ((capabilities & CartridgeSlotCapabilities.Insert) != 0) { operations |= MediaOperations.Insert; }
        if ((capabilities & CartridgeSlotCapabilities.Eject) != 0) { operations |= MediaOperations.Eject; }

        if (info.Operations != MediaOperations.None && info.Operations != operations)
        {
            throw new ArgumentException("Device operations do not match cartridge capabilities.", nameof(info));
        }

        if (initial is not null) { validate?.Invoke(initial.Cartridge); }
        Id = id;
        Info = info.Operations == operations ? info : info with { Operations = operations };
        _capabilities = capabilities;
        _validate = validate;
        _resetPolicy = resetRequired;
        _mount = initial;
        _mountGeneration = DeviceMountGenerations.Next();
    }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.Cartridge;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <inheritdoc/>
    public MediaState? Media => Mount is { } mount
        ? new(mount.Label, mount.Format, WriteProtected: true, Changed: false)
        : null;

    /// <inheritdoc/>
    public virtual DeviceActivity Activity => DeviceActivity.Idle;

    /// <inheritdoc/>
    public CartridgeSlotCapabilities Capabilities
    {
        get
        {
            if (_resetPolicy is null) { return _capabilities; }
            CartridgeSlotCapabilities capabilities = _capabilities & ~CartridgeSlotCapabilities.ResetRequired;
            return _resetPolicy() ? capabilities | CartridgeSlotCapabilities.ResetRequired : capabilities;
        }
    }

    /// <inheritdoc/>
    public int MountGeneration
    {
        get
        {
            lock (_lock) { return _mountGeneration; }
        }
    }

    /// <inheritdoc/>
    public bool ResetRequired
    {
        get
        {
            lock (_lock) { return _resetPending; }
        }
    }

    /// <inheritdoc/>
    public string? Board => Mount?.Board;

    /// <inheritdoc/>
    public string? Source => Mount?.Source;

    /// <inheritdoc/>
    public string? SourceHash => Mount?.SourceHash;

    /// <inheritdoc/>
    public TCartridge? Cartridge => Mount?.Cartridge;

    /// <inheritdoc/>
    public CartridgeMount<TCartridge>? Mount
    {
        get
        {
            lock (_lock) { return _mount; }
        }
    }

    /// <inheritdoc/>
    public void Insert(
        TCartridge cartridge,
        string label,
        string format,
        string? board = null,
        string? source = null,
        string? sourceHash = null)
    {
        if ((_capabilities & CartridgeSlotCapabilities.Insert) == 0)
        {
            throw new NotSupportedException($"{Info.Name} does not support runtime cartridge insert.");
        }

        CartridgeMount<TCartridge> mount = new(cartridge, label, format, board, source, sourceHash);
        _validate?.Invoke(cartridge);
        lock (_lock)
        {
            bool reset = (Capabilities & CartridgeSlotCapabilities.ResetRequired) != 0;
            int generation = DeviceMountGenerations.Next();
            _mount = mount;
            _mountGeneration = generation;
            _resetPending |= reset;
        }

        OnChanged(cartridge);
    }

    /// <inheritdoc/>
    public bool Eject()
    {
        if ((_capabilities & CartridgeSlotCapabilities.Eject) == 0)
        {
            throw new NotSupportedException($"{Info.Name} does not support runtime cartridge eject.");
        }

        lock (_lock)
        {
            if (_mount is null) { return false; }
            bool reset = (Capabilities & CartridgeSlotCapabilities.ResetRequired) != 0;
            int generation = DeviceMountGenerations.Next();
            _mount = null;
            _mountGeneration = generation;
            _resetPending |= reset;
        }

        OnChanged(cartridge: null);
        return true;
    }

    /// <summary>
    ///  Applies a change to the machine, after the slot has it.
    /// </summary>
    /// <param name="cartridge">The cartridge now in the slot, or null for none.</param>
    protected virtual void OnChanged(TCartridge? cartridge)
    {
    }

    /// <inheritdoc/>
    public void AcknowledgeReset()
    {
        lock (_lock) { _resetPending = false; }
    }

    /// <inheritdoc/>
    public void AcknowledgeReset(int mountGeneration)
    {
        lock (_lock)
        {
            if (mountGeneration != _mountGeneration)
            {
                throw new InvalidOperationException($"Another mount is in {Info.Name} since the reset was requested.");
            }

            _resetPending = false;
        }
    }
}
