// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Tpdd;

namespace Retrocore.Machines.Chips.Tpdd;

public sealed partial class TpddDrive
{
    /// <summary>
    ///  Captures the drive's state.
    /// </summary>
    /// <returns>The snapshot.</returns>
    public Snapshot CaptureState() => new()
    {
        Model = _model,
        Fdc = _fdc,
        Syncs = _syncs,
        Received = _received,
        Request = [.. _request],
        Reference = [.. _reference],
        ReferenceAttribute = _referenceAttribute,
        ReferenceBank = _referenceBank,
        Referenced = _referenced,
        Cursor = [.. _cursor],
        Listing = _listing,
        SecondPass = _secondPass,
        OpenMode = _openMode,
        ReadData = _readData,
        ReadOffset = _readOffset,
        Line = _line.ToString(),
        FdcData = [.. _fdcData],
        FdcCommand = _fdcCommand,
        FdcSector = _fdcSector,
        FdcLogical = _fdcLogical,
        FdcAwaiting = _fdcAwaiting,
        Ram = [.. _ram],
        Reads = Reads,
        Writes = Writes
    };

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>, with the disk or folder now in the drive.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    /// <remarks>
    ///  <para>
    ///   A file open to write is opened again at its end, as the volume's own write was not captured; if the volume no
    ///   longer has it, the file is closed. A volume in the drive keeps its own model, so a TPDD-2's drive is never
    ///   left in FDC-emulation mode, and a reference to a bank the volume lacks is dropped.
    ///  </para>
    /// </remarks>
    public void RestoreState(Snapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        Volume?.EndWrite();
        _model = Volume?.Model ?? snapshot.Model;
        _fdc = snapshot.Fdc && _model == TpddModel.Tpdd1;
        _syncs = snapshot.Syncs;
        _received = snapshot.Received;
        snapshot.Request.CopyTo(_request, 0);
        snapshot.Reference.CopyTo(_reference, 0);
        _referenceAttribute = snapshot.ReferenceAttribute;
        _referenceBank = snapshot.ReferenceBank;
        _referenced = snapshot.Referenced;
        snapshot.Cursor.CopyTo(_cursor, 0);
        _listing = snapshot.Listing;
        _secondPass = snapshot.SecondPass;
        _openMode = snapshot.OpenMode;
        _readData = snapshot.ReadData;
        _readOffset = Math.Clamp(snapshot.ReadOffset, 0, _readData.Length);
        _line.Clear().Append(snapshot.Line);
        _fdcData.Clear();
        _fdcData.AddRange(snapshot.FdcData);
        _fdcCommand = snapshot.FdcCommand;
        _fdcSector = snapshot.FdcSector;
        _fdcLogical = snapshot.FdcLogical;
        _fdcAwaiting = snapshot.FdcAwaiting;
        snapshot.Ram.CopyTo(_ram, 0);
        Reads = snapshot.Reads;
        Writes = snapshot.Writes;

        if (Volume is not null && _referenceBank >= Volume.Banks) { _referenced = false; }
        if (_openMode is OpenWrite or OpenAppend
            && (Volume is null || _referenceBank >= Volume.Banks || Volume.BeginAppend(_referenceBank, _reference) != 0))
        {
            _openMode = 0;
        }
    }
}
