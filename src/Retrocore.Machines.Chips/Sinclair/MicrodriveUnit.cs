// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Sinclair ZX Microdrive of 1983: a motor that pulls a cartridge's loop of tape past an erase head and two heads that
///  read or write a track each.
/// </summary>
/// <remarks>
///  <para>
///   From Sinclair's circuit diagram of 16 September 1983 and Ferranti's of its chip, the 2G007, of 28 April. The drives
///   are a chain. Each has one flip-flop, which takes what the one before it has when the computer's clock line falls,
///   and while it is set the drive's motor runs and its chip reads or writes. The drives have no reset line.
///  </para>
///  <para>
///   The erase head is before the others: the Sinclair Wiki ("ZX Interface 1") has erasing go on 2 ms before writing
///   and take that long to stop, which is the time the tape takes from it to them here. Its speed is as soon reached
///   and lost here as the motor starts and stops, and the microswitch on the cartridge's tab tells the computer, which
///   doesn't record on a protected cartridge, but here nothing else can either.
///  </para>
/// </remarks>
public sealed class MicrodriveUnit : ITapeDrive, IMediumSlot, IBlankMediumSource
{
    // How far before the others the erase head is: 2 ms.
    private const int EraseLead = MicrodriveCartridge.CellsPerSecond / 500;

    private static readonly BlankMedium s_blank = new()
    {
        Id = BlankMedium.TapeId,
        Label = "Microdrive cartridge",
        Description = "Nothing recorded on it, for the machine to FORMAT",
        Formats = ["mdr"]
    };

    private string _label = "";
    private string _format = "";

    // Whether the last cell was recorded in this run of writing.
    private bool _isInBlock;
    private bool _writes;

    /// <summary>
    ///  Creates an empty drive.
    /// </summary>
    /// <param name="number">The drive's number, 1 to 8.</param>
    /// <param name="controller">What drives it.</param>
    public MicrodriveUnit(int number, string controller)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(number, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(number, 8);
        Id = $"microdrive{number}";
        Info = new()
        {
            Name = $"Microdrive {number}",
            ShortName = $"{number}",
            Description = "ZX Microdrive, a tape cartridge of about 100K",
            Controller = controller,
            Formats = ["mdr"],
            SaveFormats = ["mdr"],
            Blanks = [s_blank],
            Operations = MediaOperations.Insert
                | MediaOperations.Eject
                | MediaOperations.WriteProtect
                | MediaOperations.Save
        };
    }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.TapeDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <inheritdoc/>
    public MediaState? Media => Cartridge is { } cartridge
        ? new(_label, _format, cartridge.IsWriteProtected, cartridge.IsDirty)
        : null;

    /// <inheritdoc/>
    public DeviceActivity Activity => !IsMoving
        ? DeviceActivity.Idle
        : _writes ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    public TapeTransport Transport => new(
        IsMoving,
        !IsMoving ? TapeMode.Stopped : _writes ? TapeMode.Recording : TapeMode.Playing,
        Position,
        Cartridge?.Length ?? 0);

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => Cartridge;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <summary>
    ///  Gets the cartridge in the drive, or null.
    /// </summary>
    public MicrodriveCartridge? Cartridge { get; private set; }

    /// <summary>
    ///  Gets the cell of the tape at the heads.
    /// </summary>
    public int Position { get; private set; }

    /// <summary>
    ///  Gets whether the drive's flip-flop is set, so that its motor runs.
    /// </summary>
    public bool IsSelected { get; private set; }

    /// <summary>
    ///  Gets whether the tape moves.
    /// </summary>
    public bool IsMoving => IsSelected && Cartridge is not null;

    /// <summary>
    ///  Puts a cartridge in, in place of the one there.
    /// </summary>
    /// <param name="cartridge">The cartridge.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image's format.</param>
    public void Insert(MicrodriveCartridge cartridge, string label = "", string format = MicrodriveCartridgeCodec.Name)
    {
        ArgumentNullException.ThrowIfNull(cartridge);
        Set(cartridge, label ?? "", format ?? "");
    }

    /// <summary>
    ///  Takes the cartridge out.
    /// </summary>
    /// <returns>The cartridge, or null when the drive was empty.</returns>
    public MicrodriveCartridge? Eject()
    {
        MicrodriveCartridge? cartridge = Cartridge;
        if (cartridge is not null) { Set(cartridge: null, "", ""); }
        return cartridge;
    }

    private void Set(MicrodriveCartridge? cartridge, string label, string format)
    {
        Cartridge = cartridge;
        Position = 0;
        _isInBlock = false;
        _label = label;
        _format = format;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Breaks off or puts back the cartridge's tab: nothing records on it without one.
    /// </summary>
    /// <param name="writeProtected">Whether it is broken off.</param>
    /// <exception cref="InvalidOperationException">The drive is empty.</exception>
    public void SetWriteProtected(bool writeProtected) => Loaded.IsWriteProtected = writeProtected;

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (whole) { Loaded.MarkSaved(); }
        else { Loaded.MarkChanged(); }

        _label = label;
        _format = format;
    }

    private MicrodriveCartridge Loaded => Cartridge ?? throw new InvalidOperationException($"{Info.Name} is empty.");

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format)
    {
        if (medium is not MicrodriveCartridge cartridge)
        {
            throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium));
        }

        Insert(cartridge, label, format);
    }

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <inheritdoc/>
    public IMedium CreateBlank(string kind, int? size) => kind == BlankMedium.TapeId && size is null
        ? new MicrodriveCartridge()
        : throw new ArgumentException($"{Info.Name} makes one kind of cartridge.", nameof(kind));

    /// <summary>
    ///  Clocks the drive's flip-flop.
    /// </summary>
    /// <param name="select">The one before it, or for the first drive the computer's line.</param>
    /// <returns>What it had, for the next drive.</returns>
    public bool Clock(bool select)
    {
        bool had = IsSelected;
        IsSelected = select;
        if (!select) { _isInBlock = _writes = false; }
        return had;
    }

    /// <summary>
    ///  Moves the tape by a cell, reading what is in it.
    /// </summary>
    /// <param name="erase">Whether the erase head is on.</param>
    /// <param name="starts">Whether a recording starts in the cell.</param>
    /// <returns>The byte, or <see cref="MicrodriveCartridge.Blank"/>.</returns>
    public int Read(bool erase, out bool starts)
    {
        starts = false;
        _writes = _isInBlock = false;
        if (Cartridge is not { } cartridge) { return MicrodriveCartridge.Blank; }
        int value = cartridge.ReadCell(Position, out starts);
        Move(cartridge, erase);
        return value;
    }

    /// <summary>
    ///  Moves the tape by a cell, recording in it.
    /// </summary>
    /// <param name="erase">Whether the erase head is on.</param>
    /// <param name="value">The byte, or <see cref="MicrodriveCartridge.Blank"/> for none.</param>
    public void Write(bool erase, int value)
    {
        if (Cartridge is not { } cartridge) { return; }
        _writes = true;
        if (!cartridge.IsWriteProtected)
        {
            if (value == MicrodriveCartridge.Blank) { cartridge.EraseCell(Position); }
            else { cartridge.WriteCell(Position, (byte)value, starts: !_isInBlock); }
        }

        _isInBlock = value != MicrodriveCartridge.Blank;
        Move(cartridge, erase);
    }

    private void Move(MicrodriveCartridge cartridge, bool erase)
    {
        if (erase && !cartridge.IsWriteProtected) { cartridge.EraseCell((Position + EraseLead) % cartridge.Length); }
        Position = (Position + 1) % cartridge.Length;
    }
}
