// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Stops checked where the host's 6502 resumes once its SoftCard's Z80 gives the bus back: the 6502 starts that
///  instruction beside the Z80's last T-states, so the boundary is checked there rather than in the run loop.
/// </summary>
[TestClass]
public class SoftCardHandbackStopTests
{
    /// <summary>
    ///  A BRK at the address the host resumes at stops a run there, with the BRK exception filter on, on its first
    ///  arrival and before it runs; continuing then runs the BRK rather than reporting it again.
    /// </summary>
    /// <param name="apple3">Whether the host is an Apple III.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(60000)]
    public void BrkWhereTheHostResumesStopsOnce(bool apple3)
    {
        // The host's hand-off ends just before $0300, where it is held while the Z80 runs.
        byte[] host = apple3
            ?
            [
                0xA9, 0x10,         // $02F8: LDA #$10
                0x8D, 0xC0, 0xC0,   // $02FA: STA $C0C0     lets the slot-4 SoftCard answer $FFFC
                0xAD, 0xFC, 0xFF,   // $02FD: LDA $FFFC     gives the Z80 the bus
                0x00, 0x00,         // $0300: BRK           must stop here, before it runs
                0x4C, 0x00, 0x03    // $0302: JMP $0300
            ]
            :
            [
                0xA9, 0x00,         // $02FB: LDA #0
                0x8D, 0x00, 0xC4,   // $02FD: STA $C400     gives the Z80 the bus
                0x00, 0x00,         // $0300: BRK           must stop here, before it runs
                0x4C, 0x00, 0x03    // $0302: JMP $0300
            ];

        byte[] z80 = apple3
            ?
            [
                0x3E, 0x5A,         // $0000: LD A,$5A
                0x06, 0x00,         // $0002: LD B,0
                0xD3, 0x00,         // $0004: OUT ($00),A   gives the bus back to the Apple III
                0x18, 0xFE          // $0006: JR $0006
            ]
            :
            [
                0x00,               // $0000: NOP
                0x00,               // $0001: NOP
                0x32, 0x00, 0xE4,   // $0002: LD ($E400),A  gives the bus back to the Apple
                0x18, 0xFE          // $0005: JR $0005
            ];

        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, host);
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = new()
            {
                ["machine"] = apple3 ? "apple3" : "apple2",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["textOnly"] = true,
                ["program"] = program,
                ["loadAddress"] = apple3 ? 0x02F8 : 0x02FB,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple3) { launch["softCard3"] = 4; }
            else
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["softCard"] = 4;
            }

            client.Request("launch", launch);
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000",
                ["data"] = Convert.ToBase64String(z80)
            });

            client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("brk") });
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            string stack = Evaluate(client, "SP");

            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("exception", "the BRK stops the run: {0}", stop.ToJsonString());
            stop.Int("threadId").Should().Be(1);
            stop.String("description").Should().Contain("at $0300");
            Pc(client, 1).Should().Be("0x0300");
            Evaluate(client, "SP").Should().Be(stack, "the BRK has not run: it stopped on the host's first arrival");
            Pc(client, 8193).Should().Be(apple3 ? "z80:0x0006" : "z80:0x0005", "the Z80 gave the bus back first");

            // Continuing runs the BRK, into the handler its vector names, without reporting it again. The run loop's own
            // resume rules would keep it from repeating even with a stray token, so this checks resuming, not the token.
            byte[] vector = Convert.FromBase64String(
                client.Request("readMemory", new() { ["memoryReference"] = "0xFFFE", ["count"] = 2 }).String("data")
                    ?? throw new AssertFailedException("The BRK vector could not be read."));

            string handler = $"0x{vector[0] | (vector[1] << 8):X4}";
            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = handler })
            });

            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject next = client.Event("stopped");
            next.String("reason").Should().Be("instruction breakpoint", "the BRK is reported once: {0}", next.ToJsonString());
            Pc(client, 1).Should().Be(handler);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A pause of the BASIC thread whose deadline passes while the Z80 has the bus stops where the Apple resumes, on
    ///  its first boundary after the deadline, before the instruction there runs.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void BasicPauseStopsWhereTheAppleResumes()
    {
        string program = Path.Join(Path.GetTempPath(), $"retrocore-handback-{Environment.ProcessId}-{Guid.NewGuid():N}.applesoft.bas");
        File.WriteAllText(program, "10 CALL 763\n20 GOTO 10\n");
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple2",
                ["model"] = "iiplus",
                ["controllers"] = false,
                ["softCard"] = 4,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["basic"] = program,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x02FB",
                ["data"] = Convert.ToBase64String(
                [
                    0xA9, 0x00,         // $02FB: LDA #0
                    0x8D, 0x00, 0xC4,   // $02FD: STA $C400     gives the Z80 the bus
                    0xE6, 0x06,         // $0300: INC $06       must not have run when the pause stops
                    0x60                // $0302: RTS
                ])
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x0006",
                ["data"] = Convert.ToBase64String([0])
            });

            // About three and a third seconds of the Z80's time, well past the half second a BASIC pause waits.
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000",
                ["data"] = Convert.ToBase64String(
                [
                    0x16, 0x04,         // $0000: LD D,4
                    0x01, 0x00, 0x00,   // $0002: LD BC,0
                    0x0B,               // $0005: DEC BC
                    0x78,               // $0006: LD A,B
                    0xB1,               // $0007: OR C
                    0x20, 0xFB,         // $0008: JR NZ,$0005
                    0x15,               // $000A: DEC D
                    0x20, 0xF5,         // $000B: JR NZ,$0002
                    0x32, 0x00, 0xE4,   // $000D: LD ($E400),A  gives the bus back to the Apple
                    0x18, 0xFE          // $0010: JR $0010
                ])
            });

            // Stop as the Z80 starts its delay, then pause BASIC while it runs.
            SetBreakpoints(client, "z80:0x0005");
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject z80 = client.Event("stopped");
            z80.String("reason").Should().Be("instruction breakpoint");
            z80.Int("threadId").Should().Be(4);
            SetBreakpoints(client);

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Request("pause", new() { ["threadId"] = 2 });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("pause", "{0}", stop.ToJsonString());
            stop.Int("threadId").Should().Be(2);
            Pc(client, 1).Should().Be("0x0300", "the pause meets the Apple's first boundary after the deadline");
            ReadByte(client, "0x0006").Should().Be(0, "the INC there has not run");
            Pc(client, 8193).Should().Be("z80:0x0010", "the Z80 gave the bus back first");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A pause of the Pascal thread whose deadline passes while the Z80 has the bus stops where the Apple resumes, on
    ///  its first boundary after the deadline, before the instruction there runs.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The p-machine is found by the shape of its fetch in the language card's RAM (<c>PascalInterpreter.IsFetch</c>),
    ///   so the program copies that shape there, rather than booting Apple Pascal from its disks: the pause's deadline
    ///   is checked at any boundary, whether or not the interpreter runs.
    ///  </para>
    /// </remarks>
    [TestMethod]
    [Timeout(120000)]
    public void PascalPauseStopsWhereTheAppleResumes()
    {
        byte[] apple =
        [
            0xAD, 0x83, 0xC0,       // $02EA: LDA $C083     two reads: the language card's RAM, bank 2, read and written
            0xAD, 0x83, 0xC0,       // $02ED: LDA $C083
            0xA2, 0x06,             // $02F0: LDX #6
            0xBD, 0x10, 0x03,       // $02F2: LDA $0310,X
            0x9D, 0x00, 0xD0,       // $02F5: STA $D000,X   the fetch's shape, at $D000
            0xCA,                   // $02F8: DEX
            0x10, 0xF7,             // $02F9: BPL $02F2
            0xA9, 0x00,             // $02FB: LDA #0
            0x8D, 0x00, 0xC4,       // $02FD: STA $C400     gives the Z80 the bus
            0xE6, 0x06,             // $0300: INC $06       must not have run when the pause stops
            0x4C, 0x02, 0x03,       // $0302: JMP $0302
            0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, // $0305: padding to $0310
            0xA0, 0x00,             // $0310: LDY #0       copied to $D000
            0xB1, 0x58,             // $0312: LDA (IPC),Y  the interpreter's fetch of the next p-code, at $D002
            0x10, 0x00,             // $0314: BPL
            0x0A                    // $0316: ASL A
        ];

        // About six and a half seconds of the Z80's time, well past the two seconds a Pascal pause waits.
        byte[] z80 =
        [
            0x16, 0x08,             // $0000: LD D,8
            0x01, 0x00, 0x00,       // $0002: LD BC,0
            0x0B,                   // $0005: DEC BC
            0x78,                   // $0006: LD A,B
            0xB1,                   // $0007: OR C
            0x20, 0xFB,             // $0008: JR NZ,$0005
            0x15,                   // $000A: DEC D
            0x20, 0xF5,             // $000B: JR NZ,$0002
            0x32, 0x00, 0xE4,       // $000D: LD ($E400),A  gives the bus back to the Apple
            0x18, 0xFE              // $0010: JR $0010
        ];

        string program = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(program, apple);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple2",
                ["model"] = "iiplus",
                ["controllers"] = false,
                ["softCard"] = 4,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["textOnly"] = true,
                ["program"] = program,
                ["loadAddress"] = 0x02EA,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "z80:0x0000",
                ["data"] = Convert.ToBase64String(z80)
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x0006",
                ["data"] = Convert.ToBase64String([0])
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");

            // The running machine finds the interpreter within about a second, while the Z80 still has the bus.
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject thread = client.Event("thread");
            thread.String("reason").Should().Be("started");
            thread.Int("threadId").Should().Be(3);

            client.Request("pause", new() { ["threadId"] = 3 });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("pause", "{0}", stop.ToJsonString());
            stop.Int("threadId").Should().Be(3);
            Pc(client, 1).Should().Be("0x0300", "the pause meets the Apple's first boundary after the deadline");
            ReadByte(client, "0x0006").Should().Be(0, "the INC there has not run");
            Pc(client, 8193).Should().Be("z80:0x0010", "the Z80 gave the bus back first");
        }
        finally
        {
            File.Delete(program);
        }
    }

    private static void SetBreakpoints(DapTestClient client, params string[] addresses) =>
        client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray([.. addresses.Select(address =>
                (JsonNode)new JsonObject { ["instructionReference"] = address })])
        });

    private static byte ReadByte(DapTestClient client, string address)
    {
        JsonObject read = client.Request("readMemory", new() { ["memoryReference"] = address, ["count"] = 1 });
        return Convert.FromBase64String(read.String("data") ?? throw new AssertFailedException("No data was read."))[0];
    }

    private static string Evaluate(DapTestClient client, string expression) =>
        client.Request("evaluate", new() { ["expression"] = expression, ["frameId"] = 1 }).String("result")
            ?? throw new AssertFailedException($"'{expression}' has no value.");

    private static string Pc(DapTestClient client, int frame) =>
        client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = frame }).String("memoryReference")
            ?? throw new AssertFailedException("The frame has no PC.");
}
