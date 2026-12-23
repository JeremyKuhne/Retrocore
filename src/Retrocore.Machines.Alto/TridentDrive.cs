// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  A Century Data Trident drive on the Alto's Trident controller, a T-80 or a T-300 as its pack needs.
/// </summary>
/// <remarks>
///  <para>
///   From Bates's <i>Trident disk for the Alto</i> (November 24, 1979): section 4's status bits, commands and seek times.
///   A drive with a pack is on line, and ready unless it is seeking. A device check stays until a device check reset or a
///   re-zero, and a head overflow while the selected head is one that the drive doesn't have.
///  </para>
/// </remarks>
public sealed partial class TridentDrive
{
    /// <summary>
    ///  The status of a drive that isn't there: not selected, not on line and not ready.
    /// </summary>
    internal const int Missing = NotSelected | NotOnLine | NotReady;

    private const int HeadOverflow = 0x4000;
    private const int DeviceCheck = 0x2000;
    private const int NotSelected = 0x1000;
    private const int NotOnLine = 0x0800;
    private const int NotReady = 0x0400;
    private const int ReadOnly = 0x0020;
    private const int Offset = 0x0010;

    // The control lines (section 4's read and write command).
    private const int WriteLine = 0x0080;
    private const int HeadResetLine = 0x0010;
    private const int CheckResetLine = 0x0008;
    private const int RezeroLine = 0x0002;
    private const int AdvanceHeadLine = 0x0001;

    // The head's word, a command block's DCB+1 left byte: the offset that is used to recover bad data, and the head.
    private const int OffsetLine = 0x0080;
    private const int HeadMask = 0x1F;

    private readonly TridentController _controller;
    private long _settleCycles;
    private bool _deviceCheck;
    private bool _offset;

    /// <summary>
    ///  Creates a drive on a controller.
    /// </summary>
    /// <param name="controller">The controller.</param>
    /// <param name="number">The drive's number, 0 to 7.</param>
    internal TridentDrive(TridentController controller, int number)
    {
        _controller = controller;
        Number = number;
        Id = $"trident{number}";
    }

    /// <summary>
    ///  Gets the drive's number, 0 to 7.
    /// </summary>
    public int Number { get; }

    /// <summary>
    ///  Gets the pack in the drive, or <see langword="null"/> when it is empty.
    /// </summary>
    public TridentPack? Pack { get; private set; }

    /// <summary>
    ///  Gets the drive's model: its pack's, or its last pack's.
    /// </summary>
    public TridentModel Model { get; private set; } = TridentModel.T80;

    /// <summary>
    ///  Gets the cylinder the heads are on, or moving to.
    /// </summary>
    public int Cylinder { get; private set; }

    /// <summary>
    ///  Gets the head that is selected.
    /// </summary>
    public int SelectedHead { get; private set; }

    /// <summary>
    ///  Gets whether a seek is under way.
    /// </summary>
    public bool Seeking => _settleCycles != 0;

    /// <summary>
    ///  Gets whether the drive has a pack and isn't seeking.
    /// </summary>
    public bool Ready => Pack is not null && !Seeking;

    /// <summary>
    ///  Gets the drive's bits of the controller's status word.
    /// </summary>
    internal int Status =>
        (_deviceCheck ? DeviceCheck : 0)
            | (SelectedHead < Model.Heads ? 0 : HeadOverflow)
            | (Pack is null ? NotOnLine : 0)
            | (Ready ? 0 : NotReady)
            | (_offset ? Offset : 0)
            | (Pack is { IsWriteProtected: true } ? ReadOnly : 0);

    /// <summary>
    ///  Runs the drive for one processor cycle.
    /// </summary>
    internal void Step()
    {
        if (_settleCycles != 0)
        {
            _settleCycles--;
        }
    }

    /// <summary>
    ///  Seeks a cylinder.
    /// </summary>
    /// <param name="cylinder">
    ///  The cylinder; one the drive doesn't have is a device check, and so is any while the heads are offset.
    /// </param>
    internal void Seek(int cylinder)
    {
        if (!Ready || _offset || cylinder >= TridentModel.Cylinders)
        {
            _deviceCheck = true;
            return;
        }

        _settleCycles = TridentModel.SeekCycles(Math.Abs(cylinder - Cylinder));
        Cylinder = cylinder;
    }

    /// <summary>
    ///  Selects a head, and moves the heads off the track's center or back; a pack here reads the same from either.
    /// </summary>
    /// <param name="lines">The controller's lines.</param>
    internal void SelectHead(int lines)
    {
        if (!Ready)
        {
            _deviceCheck = true;
            return;
        }

        _offset = (lines & OffsetLine) != 0;
        SelectedHead = lines & HeadMask;
    }

    /// <summary>
    ///  Takes the control lines.
    /// </summary>
    /// <param name="lines">The controller's lines.</param>
    internal void Control(int lines)
    {
        if ((lines & CheckResetLine) != 0)
        {
            _deviceCheck = false;
        }

        if ((lines & HeadResetLine) != 0)
        {
            SelectedHead = 0;
        }

        if ((lines & AdvanceHeadLine) != 0)
        {
            SelectedHead = (SelectedHead + 1) & HeadMask;
        }

        if ((lines & RezeroLine) != 0 && Pack is not null)
        {
            // The arm goes back all the way before it finds cylinder 0.
            _deviceCheck = false;
            _offset = false;
            Cylinder = 0;
            _settleCycles = TridentModel.SeekCycles(TridentModel.Cylinders - 1);
        }

        if ((lines & WriteLine) != 0 && (!Ready || Pack is { IsWriteProtected: true }))
        {
            _deviceCheck = true;
        }
    }

    /// <summary>
    ///  Reads 16 cells of the track under the selected head.
    /// </summary>
    /// <param name="sector">The sector, from the index pulse.</param>
    /// <param name="cell">The first cell; one before the sector reads 0.</param>
    /// <returns>The bits.</returns>
    internal ushort Read(int sector, int cell) => cell >= 0 && Track(sector) is { } track ? track.Read(cell) : (ushort)0;

    /// <summary>
    ///  Finds the next 1 bit of a sector.
    /// </summary>
    /// <param name="sector">The sector, from the index pulse.</param>
    /// <param name="cell">The cell to start from.</param>
    /// <returns>Its cell, or -1.</returns>
    internal int FindOne(int sector, int cell) => Track(sector)?.FindOne(cell) ?? -1;

    /// <summary>
    ///  Writes 16 cells of the track under the selected head.
    /// </summary>
    /// <param name="sector">The sector, from the index pulse.</param>
    /// <param name="cell">The first cell.</param>
    /// <param name="word">The bits.</param>
    internal void Write(int sector, int cell, ushort word)
    {
        if (Pack is { } pack && !Seeking && SelectedHead < Model.Heads)
        {
            pack.Write(pack.Index(Cylinder, SelectedHead, sector), cell, word);
        }
    }

    private TridentTrack? Track(int sector) => Pack is { } pack && !Seeking && SelectedHead < Model.Heads
        ? pack.Track(pack.Index(Cylinder, SelectedHead, sector))
        : null;
}
