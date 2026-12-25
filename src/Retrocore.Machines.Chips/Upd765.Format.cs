// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

public sealed partial class Upd765
{
    private readonly byte[] _id = new byte[4];
    private readonly List<FloppySector> _formatted = [];

    // How much of the next sector's ID has come, and when its field begins and its data ends.
    private int _idCount;
    private long _idStart;
    private long _fieldEnd;
    private bool _idWritten;

    // The bytes from the index hole to the first ID field and between a sector's gap 3 and the next one's ID field: for MFM
    // 80 of gap 4a, 12 of sync, 4 of index mark and 50 of gap 1 first; the sync and the ID mark both times.
    private int IdLead => IsMfm ? 12 + 4 : 6 + 1;

    private int IndexToId => (IsMfm ? 80 + 12 + 4 + 50 : 40 + 6 + 1 + 26) + IdLead;

    private void StartFormat()
    {
        _phase = Phase.Formatting;
        _formatted.Clear();
        _sizeNumber = _command[2];
        _idCount = 0;
        _idWritten = false;
        _idStart = Time + ByteTicks(IndexToId);
        _supplied = false;
        _request = _command[3] > 0;
        Wait(ByteTicks(1));
    }

    private void FormatByte()
    {
        if (_supplied)
        {
            _supplied = false;
            _id[_idCount++] = _data;
            _request = _idCount < _id.Length && !_terminated;
        }

        // The rest of the track is gap, to the index hole.
        if (Turn())
        {
            CommitFormat();
            Finish();
            return;
        }

        bool more = _idCount == _id.Length || (_formatted.Count < _command[3] && !_terminated);
        if (more && !_idWritten && Time >= _idStart)
        {
            if (_idCount < _id.Length)
            {
                StopWriting();
                Fail(OverRun);
                return;
            }

            (_cylinderNumber, _headNumber, _sectorNumber, _sizeNumber) = (_id[0], _id[1], _id[2], _id[3]);
            _idWritten = true;
            _fieldEnd = _idStart + ByteTicks(IdToData + (128 << (_command[2] & 7)) + CrcBytes);
        }

        if (_idWritten && Time >= _fieldEnd)
        {
            byte[] data = new byte[128 << (_command[2] & 7)];
            data.AsSpan().Fill(_command[5]);
            _formatted.Add(new(_id[0], _id[1], _id[2], data, IsMfm) { SizeCode = _id[3] });
            _sectorNumber++;
            _idWritten = false;
            _idCount = 0;
            _request = _formatted.Count < _command[3] && !_terminated;
            _idStart = _fieldEnd + ByteTicks(_command[4] + IdLead);
        }

        Wait(ByteTicks(1));
    }

    private void CommitFormat() => _board.Drive(Unit)?.Format(Head, _formatted);
}
