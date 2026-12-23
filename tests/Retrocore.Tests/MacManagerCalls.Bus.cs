// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

internal sealed partial class MacManagerCalls
{
    /// <summary>
    ///  Calls the Apple Desktop Bus Manager, which came with the Macintosh SE.
    /// </summary>
    public void UseBus()
    {
        System("CountADBs").D0.Should().Be(2);
        uint record = _calls.Bytes(new byte[10]);
        uint keyboard = System("GetIndADB", record, 1).D0 & 0xFF;
        keyboard.Should().Be(2);
        _calls.BytesAt(record, 2)[1].Should().Be(2, "it is at its first address");
        System("GetIndADB", record, 3).D0.Should().Be(0, "there are two");
        (System("GetIndADB", record, 17).D0 & 0xFF).Should().Be(0xFF);
        (System("GetADBInfo", record, 9).D0 & 0xFF).Should().Be(0xFF);
        (System("GetADBInfo", record, keyboard).D0 & 0xFF).Should().Be(0);
        uint routine = _calls.LongAt(record + 2);
        (System("SetADBInfo", record + 2, keyboard).D0 & 0xFF).Should().Be(0);
        System("GetADBInfo", record, keyboard);
        _calls.LongAt(record + 2).Should().Be(routine);

        // More requests than the queue holds, for the keyboard's register 3: ADDQ.L #1,answers; RTS.
        uint answers = _calls.Words(0, 0);
        uint count = _calls.Words(0x52B9, (int)(answers >> 16), (int)(answers & 0xFFFF), 0x4E75);
        uint buffer = _calls.Bytes(new byte[10]);
        uint block = _calls.Words([.. new int[6]]);
        _calls.SetLong(block, buffer);
        _calls.SetLong(block + 4, count);
        uint command = (keyboard << 4) | 15;
        int taken = 0;
        while ((System("ADBOp", block, command).D0 & 0xFFFF) == 0 && taken < 50) { taken++; }
        taken.Should().BeInRange(2, 49);
        Ticks(120);
        _calls.LongAt(answers).Should().Be((uint)taken);
        _calls.BytesAt(buffer, 1)[0].Should().Be(2, "the register has two bytes");

        machine.Bus.Keyboard.Type('x').Should().BeTrue();
        MoveTo(100, 100);
        Ticks(20);
        System("ADBReInit");
        System("CountADBs").D0.Should().Be(2);
    }

    /// <summary>
    ///  Calls what keeps the settings of a startup in the Macintosh SE's parameter memory.
    /// </summary>
    public void UseStartupSettings()
    {
        // How long to wait for a SCSI disk, and two flags of the wait.
        System("InternalWait", 1, 40);
        System("InternalWait", 0).D0.Should().Be(31, "no more than five bits");
        for (uint code = 4; code < 8; code++) { System("InternalWait", code); }
        System("InternalWait", 1, 2);
        System("InternalWait", 0).D0.Should().Be(2);

        // The second drive, which is empty, by the disk driver's number.
        uint setting = _calls.Words(2, -5), read = _calls.Words(0, 0);
        System("SetDefaultStartup", setting);
        System("GetDefaultStartup", read);
        _calls.LongAt(read).Should().Be(_calls.LongAt(setting));
    }
}
