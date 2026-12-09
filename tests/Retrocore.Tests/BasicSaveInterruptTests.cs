// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Writing a BASIC program while BASIC waits for a key, where no statement comes, saves from BASIC's own code, never
///  from inside an interrupt's handler.
/// </summary>
/// <remarks>
///  <para>
///   At the prompt after a program ends, Color BASIC and Microsoft's 6502 BASIC still have the program's last line in
///   their current line until a line is typed, so a save waits for a statement that never comes. Where that wait
///   ended was the instruction the save started from: at the CoCo's IRQVEC in RAM it refused ("the CPU is at $010C,
///   outside the ROM"), and in a handler in the ROM it put BASIC at its prompt with the handler's frame dropped and
///   IRQs still masked, which on a C64 also stops the keyboard scan. Each test sets the wait to nothing, so that it
///   ends where the machine stopped, as a quarter of a second's wait does only by chance.
///  </para>
/// </remarks>
[TestClass]
public class BasicSaveInterruptTests
{
    /// <summary>
    ///  A CoCo 2 stopped as an IRQ goes through IRQVEC, the JMP at $010C in RAM, or one instruction on, in Extended
    ///  BASIC's handler in the ROM, saves from its prompt once the handler returns.
    /// </summary>
    /// <param name="steps">The instructions stepped past IRQVEC first.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    [Timeout(120000)]
    public void CocoSaveAtThePromptLeavesTheInterruptHandler(int steps)
    {
        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Coco");
        ushort prompt = (ushort)CocoSdkModules.AssembleColorBasic(Path.Join(roms, "ColorBasic.asm"), 12).Symbols["OKPRMT"];
        Save(
            new()
            {
                ["machine"] = "coco",
                ["model"] = "coco2",
                ["sdkRoms"] = roms,
                ["roms"] = "sdk",
                ["sound"] = "off"
            },
            "colorbasic",
            handler: 0x010C,
            steps,
            mask: ("CC", 0x10),
            prompt);
    }

    /// <summary>
    ///  A handler that does not return before the time runs out is not saved from: the save is refused, and the
    ///  program is left as it was. Here IRQVEC is made a JMP to Color BASIC's <c>WAITKY_LOOP</c>, which waits in the
    ///  ROM for a key no one types, with IRQs masked, so the interrupt's frame stays on the stack.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void CocoSaveRefusesAHandlerThatDoesNotReturn()
    {
        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Coco");
        ushort wait = (ushort)CocoSdkModules.AssembleColorBasic(Path.Join(roms, "ColorBasic.asm"), 12).Symbols["WAITKY_LOOP"];
        Refused(roms, wait);
    }

    /// <summary>
    ///  A statement start reached inside a handler is not one to save from: here IRQVEC is made a JMP to GONE2, the
    ///  statement loop's start, with IRQs masked and the interrupt's frame on the stack. BASIC finds the program's end
    ///  there and goes back to wait at OK, still in the handler, so the save is refused rather than taken at GONE2.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void CocoSaveSkipsAStatementStartInsideAHandler()
    {
        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Coco");
        ushort gone = (ushort)CocoSdkModules.AssembleColorBasic(Path.Join(roms, "ColorBasic.asm"), 12).Symbols["GONE2"];
        Refused(roms, gone);
    }

    /// <summary>
    ///  A C64 stopped as its IRQ enters the KERNAL's handler at $FF48, the 6502's tracker's sibling of the CoCo's
    ///  case, saves once the handler returns, with the IRQ that scans the keyboard unmasked.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void C64SaveAtThePromptLeavesTheInterruptHandler() =>
        Save(
            new()
            {
                ["machine"] = "c64",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs", "Pet"),
                ["controllers"] = false,
                ["sound"] = "off"
            },
            "cbmbasic",
            handler: 0xFF48,
            steps: 0,
            mask: ("P", 0x04),
            prompt: null);

    // Stops at the next IRQ's handler, at the prompt, then saves with no wait.
    private static void Save(
        JsonObject launch,
        string dialect,
        ushort handler,
        int steps,
        (string Register, int Bit) mask,
        ushort? prompt)
    {
        using DapTestClient client = StopInHandler(launch, dialect, handler, out string program);
        try
        {
            for (int step = 0; step < steps; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            (Register(client, mask.Register) & mask.Bit).Should().NotBe(0, "the handler runs with IRQs masked");
            JsonObject before = client.Request("retro/basic/program", []);
            before.String("text").Should().Be("10 A=1\n");
            before.Bool("running").Should().BeTrue("the current line still holds line 10, so the save waits for a statement");

            client.Session.StatementWaitSeconds = 0;
            JsonObject written = client.Request("retro/basic/write", new() { ["text"] = "10 PRINT 42\n" });
            written.Bool("success").Should().BeTrue();
            written.Bool("returnedToPrompt").Should().BeTrue();
            if (prompt is { } address) { Register(client, "PC").Should().Be(address, "BASIC is back at its prompt"); }
            (Register(client, mask.Register) & mask.Bit).Should().Be(0, "the handler returned before the prompt, unmasking IRQs");
            client.Request("retro/basic/program", []).String("text").Should().Be("10 PRINT 42\n");
        }
        finally
        {
            File.Delete(program);
        }
    }

    // Stops a CoCo 2 at IRQVEC, makes it a JMP to a ROM address, and saves with no wait: refused, as the handler
    // never returns, and nothing is written.
    private static void Refused(string roms, ushort jump)
    {
        using DapTestClient client = StopInHandler(
            new()
            {
                ["machine"] = "coco",
                ["model"] = "coco2",
                ["sdkRoms"] = roms,
                ["roms"] = "sdk",
                ["sound"] = "off"
            },
            "colorbasic",
            handler: 0x010C,
            out string program);

        try
        {
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x010C",
                ["data"] = Convert.ToBase64String([0x7E, (byte)(jump >> 8), (byte)jump])
            });

            client.Session.StatementWaitSeconds = 0;
            string refused = client.Fails("retro/basic/write", new() { ["text"] = "10 PRINT 42\n" });
            refused.Should().StartWith("BASIC did not reach a statement, and the CPU is in an interrupt's handler at $");
            client.Request("retro/basic/program", []).String("text").Should().Be("10 A=1\n", "nothing was written");
        }
        finally
        {
            File.Delete(program);
        }
    }

    // Launches a one-line program, which ends at the prompt, and stops at an IRQ's handler half a second of IRQs on.
    // The caller deletes the program's file.
    private static DapTestClient StopInHandler(JsonObject launch, string dialect, ushort handler, out string program)
    {
        program = Path.Join(Path.GetTempPath(), $"retrocore-save-{Environment.ProcessId}-{Guid.NewGuid():N}.{dialect}.bas");
        File.WriteAllText(program, "10 A=1\n");
        DapTestClient client = new();
        client.Request("initialize", []);
        launch["basic"] = program;
        launch["stopOnEntry"] = false;
        launch["speed"] = "max";
        client.Request("launch", launch);
        client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject
            {
                ["instructionReference"] = $"0x{handler:X4}", ["hitCondition"] = "30"
            })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
        Register(client, "PC").Should().Be(handler);
        client.Request("setInstructionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
        return client;
    }

    // A register's value, from the start of the result the debugger evaluates it to, such as $10.
    private static int Register(DapTestClient client, string name)
    {
        string result = client.Request("evaluate", new() { ["expression"] = name }).String("result") ?? "";
        return Convert.ToInt32(result.TrimStart('$').Split(' ')[0], 16);
    }
}
