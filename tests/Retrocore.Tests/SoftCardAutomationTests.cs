// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Scripted runs (<c>retro/runUntil</c>) on an Apple II or III whose SoftCard's Z80 takes the bus: input waits for
///  the Apple's own keyboard read, instruction stops belong to the Apple's CPU and see where it resumes, and a budget
///  never parks the Apple partway through an instruction.
/// </summary>
[TestClass]
public class SoftCardAutomationTests
{
    // LDA #0; STA $C400: gives the bus to the slot-4 SoftCard's Z80, which starts at its $0000 (the Apple's $1000).
    private static readonly byte[] s_handOff = [0xA9, 0x00, 0x8D, 0x00, 0xC4];

    /// <summary>
    ///  Guest-demand input stays with the host until the Apple reaches the Monitor's keyboard read, which it does only
    ///  once the Z80 has given the bus back; then the key goes in and the read takes it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The Apple gives the Z80 the bus only by its own write, so it is never held on the Monitor's poll, and its PC
    ///   alone rules out demand while the Z80 runs. This checks the contract end to end; it does not isolate the
    ///   checks that keep a held Apple's read from counting as demand.
    ///  </para>
    /// </remarks>
    [TestMethod]
    [Timeout(30000)]
    public void GuestInputWaitsForTheAppleToHaveTheBus()
    {
        // A launch with no boot time skips the Monitor's reset, so the program sets up what ReadKey reads itself, with
        // the cursor at the top left of text page 1.
        byte[] apple =
        [
            0xA9, 0x1B, 0x85, 0x38, // $0200: LDA #<KeyboardIn; STA InputHook           (KEYIN, KSWL)
            0xA9, 0xFD, 0x85, 0x39, // $0204: LDA #>KeyboardIn; STA InputHookHigh       (KSWH)
            0xA9, 0x00, 0x85, 0x28, // $0208: LDA #0; STA TextBase                      (BASL)
            0x85, 0x24,             // $020C: STA CursorColumn                          (CH)
            0xA9, 0x04, 0x85, 0x29, // $020E: LDA #4; STA TextBaseHigh                  (BASH)
            .. s_handOff,           // $0212
            0x20, 0x0C, 0xFD,       // $0217: JSR ReadKey                               (RDKEY)
            0x8D, 0x00, 0x03,       // $021A: STA $0300
            0x4C, 0x17, 0x02        // $021D: JMP $0217
        ];

        byte[] z80 =
        [
            0x01, 0x00, 0x00,       // $0000: LD BC,0           65,536 passes of about 26 T-states
            0x0B,                   // $0003: DEC BC
            0x78,                   // $0004: LD A,B
            0xB1,                   // $0005: OR C
            0x20, 0xFB,             // $0006: JR NZ,$0003
            0x32, 0x00, 0xE4,       // $0008: LD ($E400),A      gives the bus back to the Apple
            0x18, 0xFE              // $000B: JR $000B
        ];

        string program = Path.GetTempFileName();
        try
        {
            using DapTestClient client = Launch(program, apple, z80);
            (JsonObject early, JsonObject earlyStop) = Run(client, Demand(), maxCycles: 50_000, text: "A");
            early.String("outcome").Should().Be("cycleBudgetExceeded");
            Field(early, "demand").String("status")
                .Should().Be("unknown", "the Apple is not at its keyboard read while the Z80 runs");
            JsonObject held = Field(early, "input");
            held.Int("delivered").Should().Be(0, "no key goes in before the Apple reaches its keyboard read");
            held.Int("cancelled").Should().Be(1);
            earlyStop.Int("threadId").Should().Be(4, "the Z80 had the bus when the budget ran out");

            (JsonObject ready, JsonObject readyStop) = Run(client, Demand(), maxCycles: 20_000_000, text: "A");
            ready.String("outcome").Should().Be("inputDemand");
            Field(ready, "demand").String("profile").Should().Be("apple2Monitor");
            JsonObject taken = Field(ready, "input");
            taken.Int("delivered").Should().Be(1);
            taken.Int("accepted").Should().Be(1);
            taken.Int("unconfirmed").Should().Be(0);
            readyStop.Int("threadId").Should().Be(1);

            client.Request("readMemory", new() { ["memoryReference"] = "0x0300", ["count"] = 1 })
                .String("data").Should().Be(
                    Convert.ToBase64String([0xC1]), "ReadKey returned the key with its high bit set");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  An instruction stop is an address of the host's CPU. The host, held by the Z80 on the very instruction the run
    ///  waits for, has not run it, so the run ends as the Z80 gives the bus back and the host reaches it, before the
    ///  host runs it.
    /// </summary>
    /// <param name="apple3">Whether the host is an Apple III.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void InstructionStopMatchesWhereTheHeldHostResumes(bool apple3)
    {
        // The host's hand-off ends just before $0300, where it is held while the Z80 runs.
        byte[] host = apple3
            ?
            [
                0xA9, 0x10,         // $02F8: LDA #$10
                0x8D, 0xC0, 0xC0,   // $02FA: STA $C0C0     gives the bus to the slot-4 SoftCard's Z80
                0xAD, 0xFC, 0xFF,   // $02FD: LDA $FFFC     still runs before the Z80 takes the bus
                0xE6, 0x06,         // $0300: INC $06       must not have run when the run matches
                0x4C, 0x00, 0x03    // $0302: JMP $0300
            ]
            :
            [
                .. s_handOff,       // $02FB
                0xE6, 0x06,         // $0300: INC $06       must not have run when the run matches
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
            using DapTestClient client = Launch(program, host, z80, loadAddress: apple3 ? 0x02F8 : 0x02FB, apple3);
            Write(client, "0x0006", [0]);
            (JsonObject matched, JsonObject stop) = Run(
                client, new JsonObject { ["kind"] = "instruction", ["address"] = 0x0300 }, maxCycles: 1_000_000);

            matched.String("outcome").Should().Be("matched");
            stop.Int("threadId").Should().Be(1, "only the host's CPU reaching $0300 can match");
            client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1 })
                .String("memoryReference").Should().Be("0x0300");

            client.Request("readMemory", new() { ["memoryReference"] = "0x0006", ["count"] = 1 })
                .String("data").Should().Be(Convert.ToBase64String([0]), "the run matches the host's first arrival");

            ZilogPc(client).Should().Be(apple3 ? "z80:0x0006" : "z80:0x0005", "the Z80 gave the bus back first");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A budget that runs out as the bus changes hands parks the Apple between instructions, never partway through
    ///  the instruction it resumes with.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void BudgetExpiryAtAHandoffParksBetweenInstructions()
    {
        // The two CPUs pass the bus back and forth, so short budgets keep ending close to a handoff.
        byte[] apple =
        [
            .. s_handOff,           // $0200
            0x4C, 0x00, 0x02        // $0205: JMP $0200
        ];

        byte[] z80 =
        [
            0x32, 0x00, 0xE4,       // $0000: LD ($E400),A      gives the bus back to the Apple
            0xC3, 0x00, 0x00        // $0003: JP $0000
        ];

        string[] appleBoundaries = ["0x0200", "0x0202", "0x0205"];
        string[] z80Boundaries = ["z80:0x0000", "z80:0x0003"];
        string program = Path.GetTempFileName();
        try
        {
            using DapTestClient client = Launch(program, apple, z80);
            JsonObject never = new() { ["kind"] = "instruction", ["address"] = 0xFFF0 };
            for (int trial = 0; trial < 120; trial++)
            {
                int budget = (trial % 40) + 1;
                (JsonObject expired, _) = Run(client, never, maxCycles: budget);
                expired.String("outcome").Should().Be("cycleBudgetExceeded");
                long cycles = expired.Long("cycles") ?? throw new AssertFailedException("The result has no cycles.");
                long start = expired.Long("startCycle")
                    ?? throw new AssertFailedException("The result has no startCycle.");
                cycles.Should().BeGreaterThanOrEqualTo(start + budget);
                client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1 })
                    .String("memoryReference")
                    .Should().BeOneOf(appleBoundaries, "trial {0}, budget {1}", trial, budget);

                // A Z80 in the last T-states of its handback already shows the next address, so this only checks that
                // the Z80 is somewhere sensible; it cannot tell a Z80 parked mid-instruction from one between them.
                ZilogPc(client).Should().BeOneOf(z80Boundaries, "trial {0}, budget {1}", trial, budget);
            }
        }
        finally
        {
            File.Delete(program);
        }
    }

    private static JsonObject Demand() => new() { ["kind"] = "inputDemand" };

    private static JsonObject Field(JsonObject body, string name) =>
        body[name] as JsonObject ?? throw new AssertFailedException($"The result has no '{name}' object.");

    private static void Write(DapTestClient client, string address, byte[] bytes) =>
        client.Request("writeMemory", new()
        {
            ["memoryReference"] = address,
            ["data"] = Convert.ToBase64String(bytes)
        });

    /// <summary>
    ///  Launches an Apple II Plus (or an Apple III) with a SoftCard in slot 4, its program and the Z80's (at the Z80's
    ///  $0000) in place, and waits for the stop on entry.
    /// </summary>
    /// <param name="program">The file to hold the Apple's program.</param>
    /// <param name="apple">The Apple's program.</param>
    /// <param name="z80">The Z80's program.</param>
    /// <param name="loadAddress">Where the Apple's program loads and starts.</param>
    /// <param name="apple3">Whether the host is an Apple III, with its SoftCard in slot 4.</param>
    /// <returns>The connected client.</returns>
    private static DapTestClient Launch(
        string program, byte[] apple, byte[] z80, int loadAddress = 0x0200, bool apple3 = false)
    {
        File.WriteAllBytes(program, apple);
        DapTestClient client = new();
        try
        {
            client.Request("initialize", []);
            JsonObject launch = new()
            {
                ["machine"] = apple3 ? "apple3" : "apple2",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["sound"] = "off",
                ["textOnly"] = true,
                ["program"] = program,
                ["loadAddress"] = loadAddress,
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

            Write(client, "z80:0x0000", z80);
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            return client;
        }
        catch
        {
            client.Dispose();
            throw;
        }
    }

    /// <summary>
    ///  Runs a scripted run to its correlated result and the DAP stop that parks the machine.
    /// </summary>
    /// <param name="client">The connected client.</param>
    /// <param name="stopOn">The stop condition.</param>
    /// <param name="maxCycles">The cycle budget.</param>
    /// <param name="text">Guest-demand input, or null for none.</param>
    /// <returns>The result and the stop.</returns>
    private static (JsonObject Result, JsonObject Stop) Run(
        DapTestClient client, JsonObject stopOn, long maxCycles, string? text = null)
    {
        JsonObject started = client.Request("retro/runUntil", new JsonObject
        {
            ["policy"] = "scripted",
            ["maxCycles"] = maxCycles,
            ["stopOn"] = stopOn.DeepClone(),
            ["input"] = text is null ? null : new JsonObject { ["text"] = text }
        });

        JsonObject result = client.Event("retro/run/result");
        result.Long("launchId").Should().Be(started.Long("launchId"));
        result.Long("runId").Should().Be(started.Long("runId"));
        JsonObject stop = client.Event("stopped");
        stop.String("reason")
            .Should().Be("pause", "the run parked: {0} {1}", stop.ToJsonString(), result.ToJsonString());
        return (result, stop);
    }

    private static string ZilogPc(DapTestClient client) =>
        client.Request("evaluate", new() { ["expression"] = "PC", ["frameId"] = 1001 }).String("memoryReference")
            ?? throw new AssertFailedException("The Z80 frame has no PC.");
}
