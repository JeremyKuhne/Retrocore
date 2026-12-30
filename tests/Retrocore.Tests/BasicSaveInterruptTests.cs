// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Writing a BASIC program while BASIC waits for a key, where no statement comes, saves from BASIC's own code, never
///  from inside an interrupt's handler; and at a statement start that comes, as after a BBC BASIC error, when no
///  interrupt's handler is still running.
/// </summary>
/// <remarks>
///  <para>
///   At the prompt after a program ends, Color BASIC and Microsoft's 6502 BASIC still have the program's last line in
///   their current line until a line is typed, so a save waits for a statement that never comes. Where that wait
///   ended was the instruction the save started from: at the CoCo's IRQVEC in RAM it refused ("the CPU is at $010C,
///   outside the ROM"), and in a handler in the ROM it put BASIC at its prompt with the handler's frame dropped and
///   IRQs still masked, which on a C64 also stops the keyboard scan. Each CoCo and C64 test sets the wait for a
///   statement to nothing, so that the save looks for BASIC's code from where the machine stopped; the quarter of a
///   second's wait would run the machine on, and stop in a handler only by chance.
///  </para>
/// </remarks>
[TestClass]
public class BasicSaveInterruptTests
{
    // Where the 6809's IRQ goes through RAM on the CoCo: IRQVEC, a JMP to the ROM's handler.
    private const ushort IrqVector = 0x010C;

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
            handler: IrqVector,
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
        Refused(roms, (IrqVector, [0x7E, (byte)(wait >> 8), (byte)wait]));   // JMP WAITKY_LOOP
    }

    /// <summary>
    ///  A statement start reached inside a handler is not one to save from. IRQVEC is made a JMP to a stub in RAM that
    ///  clears A and calls GONE2, the statement loop's start, which with the zero flag set returns at once
    ///  (<c>CONT_DONE</c>); the stub then waits at <c>WAITKY_LOOP</c> in the ROM, with IRQs masked and the
    ///  interrupt's frame on the stack. GONE2 is reached once, in the handler, so the save is refused rather than
    ///  taken there.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void CocoSaveSkipsAStatementStartInsideAHandler()
    {
        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Coco");
        IReadOnlyDictionary<string, long> symbols =
            CocoSdkModules.AssembleColorBasic(Path.Join(roms, "ColorBasic.asm"), 12).Symbols;

        ushort gone = (ushort)symbols["GONE2"];
        ushort wait = (ushort)symbols["WAITKY_LOOP"];
        const ushort Stub = 0x3000;
        Refused(
            roms,
            (IrqVector, [0x7E, Stub >> 8, Stub & 0xFF]),                         // JMP Stub
            (Stub,
            [
                0x4F,                                                            // CLRA
                0xBD, (byte)(gone >> 8), (byte)gone,                             // JSR GONE2
                0x7E, (byte)(wait >> 8), (byte)wait                              // JMP WAITKY_LOOP
            ]));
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
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs", "Commodore"),
                ["controllers"] = false,
                ["sound"] = "off"
            },
            "cbmbasic",
            handler: 0xFF48,
            steps: 0,
            mask: ("P", 0x04),
            prompt: null);

    /// <summary>
    ///  A save stopped at a BBC BASIC error that ON ERROR handles is taken at the first statement start that follows,
    ///  the ON ERROR text's GOTO, which <c>BRK_HANDLER</c> runs once it has reset the 6502 stack with TXS: line 30,
    ///  which would write &amp;900, never runs. The BRK's frame stays active through the MOS's <c>IRQ_ENTRY</c>, which
    ///  pulls the stacked P to test its B flag and pushes it back, until that TXS suspends it; a suspended frame is no
    ///  handler BASIC is still in, so the statement start is taken. Line 30 masks IRQs and loops in machine code in RAM,
    ///  so a save that took no statement start would find no ROM code and be refused.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void BbcSaveAtAHandledErrorTakesAStatementStart()
    {
        string program = Path.Join(Path.GetTempPath(), $"retrocore-save-{Environment.ProcessId}-{Guid.NewGuid():N}.bbcbasic.bas");
        // SEI: JMP &0901, put on purpose in the MOS's output buffer page at &900, which the MOS does not use while the
        // test runs.
        File.WriteAllText(program, "10 ON ERROR GOTO 30\n20 X=1/0\n30 !&900=&09014C78:CALL &900\n");
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "bbc",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs", "Acorn"),
                ["roms"] = "sdk",
                ["basic"] = program,
                ["stopOnEntry"] = false,
                ["speed"] = "max",
                ["sound"] = "off"
            });

            JsonArray filters = ["basicErrors", "basicHandledErrors"];
            client.Request("setExceptionBreakpoints", new() { ["filters"] = filters });
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x0900", ["data"] = Convert.ToBase64String([0, 0, 0, 0])
            });

            client.Request("configurationDone", []);
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("exception");
            stop.String("description").Should().Contain("Division by zero");
            client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray() });

            JsonObject written = client.Request("retro/basic/write", new() { ["text"] = "10 PRINT 42\n" });
            written.Bool("success").Should().BeTrue();
            written.Bool("returnedToPrompt").Should().BeTrue();
            client.Request("retro/basic/program", []).String("text").Should().Be("10 PRINT 42\n");
            JsonObject buffer = client.Request("readMemory", new() { ["memoryReference"] = "0x0900", ["count"] = 4 });
            buffer.String("data").Should().Be(Convert.ToBase64String([0, 0, 0, 0]), "line 30 never ran");
        }
        finally
        {
            File.Delete(program);
        }
    }

    // Stops at an IRQ's handler at the prompt, as StopInHandler does, then saves with no wait.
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

    // Stops a CoCo 2 at IRQVEC, writes code that keeps the handler from returning, and saves with no wait: refused,
    // and nothing is written.
    private static void Refused(string roms, params (ushort Address, byte[] Code)[] patches)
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
            handler: IrqVector,
            out string program);

        try
        {
            foreach ((ushort address, byte[] code) in patches)
            {
                client.Request("writeMemory", new()
                {
                    ["memoryReference"] = $"0x{address:X4}", ["data"] = Convert.ToBase64String(code)
                });
            }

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
    // The caller deletes the program's file and disposes the client; on a failure here, this does both.
    private static DapTestClient StopInHandler(JsonObject launch, string dialect, ushort handler, out string program)
    {
        program = Path.Join(Path.GetTempPath(), $"retrocore-save-{Environment.ProcessId}-{Guid.NewGuid():N}.{dialect}.bas");
        File.WriteAllText(program, "10 A=1\n");
        DapTestClient? client = null;
        try
        {
            client = new();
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
        catch
        {
            // The caller's using and finally have not started: a machine left running at max speed would slow every
            // test after this one.
            try
            {
                client?.Dispose();
            }
            catch (Exception)
            {
                // The setup's own failure is the one to report, not a failure to clean up after it.
            }
            finally
            {
                try
                {
                    File.Delete(program);
                }
                catch (IOException)
                {
                    // Likewise: a temp file left behind matters less than why the setup failed.
                }
            }

            throw;
        }
    }

    // A register's value, from the start of the result the debugger evaluates it to, such as $10.
    private static int Register(DapTestClient client, string name)
    {
        string result = client.Request("evaluate", new() { ["expression"] = name }).String("result") ?? "";
        return Convert.ToInt32(result.TrimStart('$').Split(' ')[0], 16);
    }
}
