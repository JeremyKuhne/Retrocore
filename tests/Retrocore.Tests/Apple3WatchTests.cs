// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Apple3;

namespace Retrocore.Tests;

/// <summary>
///  Data breakpoints in the Apple III's memory banks stop for the accesses that reach the bank's byte: through an X-byte,
///  through the bank register or under the ROM.
/// </summary>
[TestClass]
public class Apple3WatchTests
{
    // Writes and reads through X-byte $81 at $3000, which is the byte $3000 into bank 1, at $5000 while that bank is
    // switched in; then without an X-byte: bank 0's $3000, and the RAM under the ROM.
    private static readonly string[] s_program =
    [
        ".cpu Mos6502",
        "Start:",
        "    lda #$43", "    sta $FFDF", "    lda #$FF", "    sta $FFD3",
        "    lda #$40", "    sta $FFEF", "    lda #$FF", "    sta $FFE3",
        "    lda #$1A", "    sta $FFD0", "    lda #$FF", "    sta $FFD2",
        "    lda #$00", "    sta $E0", "    lda #$30", "    sta $E1",
        "    lda #$81", "    sta $16E1",
        "    ldy #0", "    lda #$5A",
        "    sta ($E0),y",
        "    lda ($E0),y",
        "    sta $3000",
        "    lda $3000",
        "    sta $F800",
        "    lda $F800",
        "Loop:",
        "    jmp Loop"
    ];

    /// <summary>
    ///  Each watch stops for its own bank's accesses, in order, and for no other bank's at the same CPU address.
    /// </summary>
    /// <param name="watch">The watch's bank and address.</param>
    /// <param name="access">The accesses it watches.</param>
    /// <param name="stops">
    ///  The accesses it stops for. The 6502's <c>STA (zp),Y</c> reads the address before it writes there.
    /// </param>
    [TestMethod]
    [DataRow("x81:3000", "write", "Wrote $5A to x81:$3000.")]
    [DataRow("x81:3000", "read", "Read|Read $5A from x81:$3000.")]
    [DataRow("bank1:5000", "write", "Wrote $5A to bank1:$5000.")]
    [DataRow("bank1:5000", "read", "Read|Read $5A from bank1:$5000.")]
    [DataRow("x80:B000", "write", "Wrote $5A to x80:$B000.")]
    [DataRow("x80:B000", "read", "Read|Read $5A from x80:$B000.")]
    [DataRow("bank0:3000", "readWrite", "Wrote $5A to bank0:$3000.|Read $5A from bank0:$3000.")]
    [DataRow("x8f:3000", "readWrite", "Wrote $5A to x8f:$3000.|Read $5A from x8f:$3000.")]
    [DataRow("bank1:3000", "readWrite", "")]
    [DataRow("system:F800", "readWrite", "Wrote $5A to system:$F800.")]
    [DataRow("rom:F800", "readWrite", "Read")]
    public void StopsForItsOwnBank(string watch, string access, string stops)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-apple3").FullName;
        try
        {
            string source = Path.Join(folder, "banks.asm");
            File.WriteAllLines(source, s_program);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple3",
                ["roms"] = "sdk",
                ["source"] = source,
                ["loadAddress"] = 0xA000,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            // The end of the program stops too, so that a watch that missed doesn't wait.
            client.Request("setFunctionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["name"] = "Loop" })
            });

            client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["dataId"] = $"bank:{watch}:1",
                    ["accessType"] = access
                })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            foreach (string expected in stops.Split('|', StringSplitOptions.RemoveEmptyEntries))
            {
                client.Request("continue", new() { ["threadId"] = 1 });
                JsonObject stop = client.Event("stopped");
                stop.String("reason").Should().Be("data breakpoint", expected);
                stop.String("description").Should().StartWith(expected);
            }

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("function breakpoint");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The write that hides the VIAs went to a VIA, and the next one there goes to the RAM under them.
    /// </summary>
    [TestMethod]
    public void WriteThatHidesTheViasReachesNoRam()
    {
        Apple3Bus bus = Apple3MachineTests.Machine(128).Bus;
        bus.Write(0xFFDF, 0x43);
        bus.Write(0xFFD3, 0xFF);
        bus.Write(0xFFEF, 0x40);
        bus.Write(0xFFE3, 0xFF);
        bus.AccessedOffset(0xFFE3, write: true, isDma: false).Should().BeNull();
        bus.Write(0xFFEF, 0x00);
        bus.WriteOffset(0xFFEF).Should().NotBeNull("the VIAs are hidden now, and write protection is off");
        bus.AccessedOffset(0xFFEF, write: true, isDma: false).Should().BeNull();
        bus.Write(0xFFEF, 0x5A);
        bus.AccessedOffset(0xFFEF, write: true, isDma: false).Should().Be(bus.WriteOffset(0xFFEF));
    }

    /// <summary>
    ///  A read that the SoftCard III answers, to take the bus, reaches neither the ROM nor RAM.
    /// </summary>
    /// <param name="environment">The environment register, with the ROM on or off.</param>
    [TestMethod]
    [DataRow(0x43)]
    [DataRow(0x42)]
    public void ReadThatACardAnswersReachesNoMemory(int environment)
    {
        Apple3Bus bus = Apple3MachineTests.Machine(128).Bus;
        SoftCard3 card = bus.InstallSoftCard(slot: 4, SoftCard3Tests.Prom());
        bus.Write(0xFFDF, (byte)environment);
        bus.Write(0xFFD3, 0xFF);
        Reached().Should().BeTrue();
        card.WriteIo(0, 0x10);
        Reached().Should().BeFalse();

        bool Reached() => bus.AccessedRom(0xFFFC, write: false, isDma: false)
            || bus.AccessedOffset(0xFFFC, write: false, isDma: false) is not null;
    }

    /// <summary>
    ///  The address an X-byte has for a RAM offset is the inverse of the offset it has for an address, with any X-byte and
    ///  RAM size.
    /// </summary>
    /// <param name="ramKilobytes">The RAM size.</param>
    [TestMethod]
    [DataRow(128)]
    [DataRow(256)]
    [DataRow(512)]
    public void ExtendedAddressIsTheInverse(int ramKilobytes)
    {
        Apple3Bus bus = Apple3MachineTests.Machine(ramKilobytes).Bus;
        for (int xByte = 0x80; xByte <= 0x8F; xByte++)
        {
            for (int address = 0x100; address <= 0xFFFF; address += 0x7F)
            {
                int offset = bus.ExtendedOffset((byte)xByte, (ushort)address);
                bus.ExtendedAddress((byte)xByte, offset).Should().Be((ushort)address);
            }
        }
    }
}
