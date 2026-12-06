// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Machines.Trs80Model100;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Step out to the contract the call trackers keep: it ends once its caller's frame returns, wherever that goes, keeps
///  the caller through loads of the stack pointer, and stops when the caller is lost.
/// </summary>
[TestClass]
public class StepOutTests
{
    /// <summary>
    ///  A stack switch ends no call: step out keeps the caller, suspended or not, and a return on the new stack does not
    ///  pop it, so the step runs on to a breakpoint with the caller tracked.
    /// </summary>
    /// <param name="machine">The CPU and machine.</param>
    /// <param name="breakpoint">Whether a breakpoint is at the stack switch's successor.</param>
    [TestMethod]
    [DataRow("apple2", false)]
    [DataRow("apple2", true)]
    [DataRow("coco", false)]
    [DataRow("coco", true)]
    [DataRow("trs80-model1", false)]
    [DataRow("trs80-model1", true)]
    [DataRow("altair", false)]
    [DataRow("altair", true)]
    [Timeout(30000)]
    public void SteppingOutKeepsTheCallerAcrossAStackSwitch(string machine, bool breakpoint)
    {
        string program = Path.GetTempFileName();
        try
        {
            bool apple = machine == "apple2";
            bool coco = machine == "coco";
            int address = apple || coco ? 0x0200 : 0x8000;
            byte[] setup = apple
                ? [0xA2, 0xFF, 0x9A, 0x20, 0x10, 0x02, 0xEA, 0xEA]
                : coco
                    ? [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12, 0x12]
                    : [0x31, 0x00, 0x90, 0xCD, 0x10, 0x80, 0x00, 0x00];

            byte[] routine = apple
                ? [0xA2, 0xE0, 0x9A, 0x60]
                : coco ? [0x10, 0xCE, 0x04, 0x00, 0x39] : [0x31, 0x00, 0x91, 0xC9];

            int stack = apple ? 0x01E1 : coco ? 0x0400 : 0x9100;
            byte[] returnAddress = apple ? [0x05, 0x02] : coco ? [0x02, 0x07] : [0x06, 0x80];
            int switchEnd = address + 0x10 + (apple ? 3 : coco ? 4 : 3);
            int later = address + (coco ? 8 : 7);
            byte[] code = new byte[0x15];
            setup.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            JsonObject launch = new()
            {
                ["machine"] = machine,
                ["program"] = program,
                ["loadAddress"] = address,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple)
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["sound"] = "off";
            }

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            client.Request("writeMemory", new()
            {
                ["memoryReference"] = $"0x{stack:X4}", ["data"] = Convert.ToBase64String(returnAddress)
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = $"0x{(breakpoint ? switchEnd : later):X4}"
                })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < (apple ? 3 : 2); step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            // The switch ends no call, and the routine's return on its new stack does not pop the caller: step out runs on
            // to the breakpoint, after the switch or back in the program, with the caller still tracked.
            stop.String("reason").Should().Be("instruction breakpoint");
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be($"0x{(breakpoint ? switchEnd : later):X4}");

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A 6809 LEAS n,S that moves S past the caller pops it, and step out ends there; one that loads S ends no call.
    /// </summary>
    /// <param name="operation">The instruction that changes S.</param>
    [TestMethod]
    [DataRow("tfr")]
    [DataRow("exg-ds")]
    [DataRow("exg-sd")]
    [DataRow("leas")]
    [DataRow("leas-indirect")]
    [DataRow("leas-x-discard")]
    [DataRow("leas-s-discard")]
    [DataRow("leas-address")]
    [DataRow("pulu")]
    [Timeout(30000)]
    public void SteppingOutFollows6809StackMoves(string operation)
    {
        string program = Path.GetTempFileName();
        try
        {
            byte[] setup = [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12];
            byte[] routine = operation switch
            {
                "tfr" => [0xCC, 0x04, 0x00, 0x1F, 0x04, 0x12, 0x12],
                "exg-ds" => [0xCC, 0x04, 0x00, 0x1E, 0x04, 0x12, 0x12],
                "exg-sd" => [0xCC, 0x04, 0x00, 0x1E, 0x40, 0x12, 0x12],
                "leas" => [0x8E, 0x04, 0x00, 0x32, 0x84, 0x12, 0x12],
                "leas-indirect" => [0x12, 0x1F, 0x41, 0x32, 0x94, 0x12, 0x12],
                "leas-x-discard" => [0x12, 0x1F, 0x41, 0x32, 0x03, 0x12, 0x12],
                "leas-s-discard" => [0x12, 0x12, 0x12, 0x32, 0x63, 0x12, 0x12],
                "leas-address" => [0x32, 0xEF, 0x04, 0x00, 0x12, 0x12, 0x12],
                "pulu" => [0xCE, 0x03, 0x00, 0x37, 0x40, 0x12, 0x12],
                _ => throw new AssertFailedException("Unexpected operation.")
            };

            byte[] code = new byte[0x17];
            setup.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "coco",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("writeMemory", new()
            {
                ["memoryReference"] = "0x0300", ["data"] = Convert.ToBase64String([0x04, 0x00])
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0216" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");

            // LEAS n,S moving S past the caller pops it, a return wherever it goes. TFR, EXG and PULU of S, and LEAS
            // from X or from an address (the undocumented postbyte $EF, which ignores S), load S, which ends no call,
            // so the step runs on to the breakpoint with the caller suspended; LEAS [,X] lowers S, as an allocation
            // would, and keeps it active.
            bool pops = operation == "leas-s-discard";
            stop.String("reason").Should().Be(pops ? "step" : "instruction breakpoint");
            stop.String("description").Should().BeNull();
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be(pops ? "0x0215" : "0x0216");

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(pops ? 1 : 2);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Step out stops, saying so, when recursion loses its caller: past the frames a 16-bit tracker keeps, which forgets
    ///  the oldest, or, on a 6502, when the stack page wraps. A breakpoint met where the caller is lost stops first.
    /// </summary>
    /// <param name="machine">The CPU and machine.</param>
    /// <param name="recursive">Whether the selected caller is itself a recursive call.</param>
    /// <param name="breakpoint">Whether a breakpoint also fires as the caller is lost.</param>
    [TestMethod]
    [DataRow("apple2", false, false)]
    [DataRow("apple2", true, false)]
    [DataRow("apple2", true, true)]
    [DataRow("trs80-model1", false, false)]
    [DataRow("trs80-model1", true, false)]
    [DataRow("trs80-model1", true, true)]
    [DataRow("altair", false, false)]
    [DataRow("altair", true, false)]
    [Timeout(60000)]
    public void SteppingOutStopsWhenRecursionLosesTheCaller(string machine, bool recursive, bool breakpoint)
    {
        string program = Path.GetTempFileName();
        try
        {
            bool apple = machine == "apple2";
            int address = apple ? 0x0200 : 0x8000;

            // On the Z80 and 8080 the stack starts at SP = $0000, the top of memory as CP/M's programs start it, where
            // 4,096 calls leave the code alone.
            byte[] setup = apple
                ? [0xA2, 0xFF, 0x9A, 0x20, 0x10, 0x02, 0xEA]
                : [0x31, 0x00, 0x00, 0xCD, 0x10, 0x80, 0x00];

            byte[] call = apple ? [0x20, 0x10, 0x02] : [0xCD, 0x10, 0x80];
            byte[] code = new byte[0x13];
            setup.CopyTo(code, 0);
            call.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            JsonObject launch = new()
            {
                ["machine"] = machine,
                ["program"] = program,
                ["loadAddress"] = address,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple)
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["sound"] = "off";
            }

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            int steps = (apple ? 3 : 2) + (recursive ? 1 : 0);
            for (int step = 0; step < steps; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            // The caller is lost by the call whose push is one frame past the last kept, frame 4,097 for the first call
            // and 4,098 for the second; or, on the 6502, by the 128th call from S = $FF, which wraps S past $00 to $FF.
            // The step out's own calls start after the ones stepped, so that call lands at the breakpoint's arrival
            // pushes - 2 for the second caller, pushes - 1 for the first.
            int pushes = apple ? 128 : CallFrames.MaximumFrames + (recursive ? 2 : 1);
            int stack = apple ? 0xFF : (0x10000 - (2 * pushes)) & 0xFFFF;
            int lostAt = pushes - (recursive ? 2 : 1);
            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = $"0x{address + 0x10:X4}",
                    ["hitCondition"] = (breakpoint ? lostAt : lostAt + 4).ToString(System.Globalization.CultureInfo.InvariantCulture)
                })
            });

            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be(breakpoint ? "instruction breakpoint" : "step");
            if (!breakpoint) { stop.String("description").Should().Contain("caller was lost"); }
            client.Request("evaluate", new() { ["expression"] = apple ? "S" : "SP" })
                .String("result").Should().StartWith($"${stack:X} ");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A pushed stack-derived register remains usable after it is restored.
    /// </summary>
    /// <param name="machine">The CPU and register used for the allocation.</param>
    /// <param name="replace">Whether to overwrite the saved register before restoring it.</param>
    [TestMethod]
    [DataRow("altair", false)]
    [DataRow("altair", true)]
    [DataRow("trs80-model1", false)]
    [DataRow("trs80-model1", true)]
    [DataRow("trs80-ix", false)]
    [DataRow("trs80-ix", true)]
    [DataRow("trs80-iy", false)]
    [DataRow("trs80-iy", true)]
    [Timeout(30000)]
    public void StepOutRecognizesSavedStackRegister(string machine, bool replace)
    {
        string program = Path.GetTempFileName();
        try
        {
            byte prefix = machine == "trs80-ix" ? (byte)0xDD : machine == "trs80-iy" ? (byte)0xFD : (byte)0;
            List<byte> routine = [];
            Emit(0x21, 0xFB, 0xFF);
            Emit(0x39);
            Emit(0xE5);
            if (replace)
            {
                routine.AddRange([0x21, 0xF0, 0x8F, 0x22, 0xFC, 0x8F]);
            }
            else
            {
                Emit(0x21, 0, 0);
            }

            Emit(0xE1);
            routine.AddRange([0x01, 0x01, 0x00]);
            Emit(0x09);
            Emit(0xF9);
            int afterTransfer = 0x8010 + routine.Count;
            Emit(0x21, 4, 0);
            Emit(0x39);
            Emit(0xF9);
            routine.Add(0xC9);
            byte[] code = new byte[0x10 + routine.Count];
            byte[] start = [0x31, 0x00, 0x90, 0xCD, 0x10, 0x80, 0x00];
            start.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = machine == "altair" ? "altair" : "trs80-model1",
                ["program"] = program,
                ["loadAddress"] = 0x8000,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            if (replace)
            {
                ShouldNotReturn(stop);
                return;
            }

            stop.String("reason").Should().Be("step");
            stop.String("description").Should().BeNull();
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference").Should().Be("0x8006");

            void Emit(params byte[] bytes)
            {
                if (prefix != 0) { routine.Add(prefix); }
                routine.AddRange(bytes);
            }
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Exchanging a stack-derived register keeps its provenance, unless the saved value is replaced.
    /// </summary>
    /// <param name="machine">The processor to run.</param>
    /// <param name="operation">The exchange and any intermediate save.</param>
    /// <param name="replace">Whether to replace the saved value before transferring it to SP.</param>
    [TestMethod]
    [DataRow("altair", "exchange", false)]
    [DataRow("altair", "exchange", true)]
    [DataRow("altair", "save-de", false)]
    [DataRow("altair", "save-de", true)]
    [DataRow("altair", "stack-exchange", false)]
    [DataRow("altair", "stack-exchange", true)]
    [DataRow("altair", "ldsi-nop", true)]
    [DataRow("trs80-model1", "exchange", false)]
    [DataRow("trs80-model1", "exchange", true)]
    [DataRow("trs80-model1", "prefixed", false)]
    [DataRow("trs80-model1", "prefixed", true)]
    [DataRow("trs80-model1", "save-de", false)]
    [DataRow("trs80-model1", "save-de", true)]
    [DataRow("trs80-model1", "stack-exchange", false)]
    [DataRow("trs80-model1", "stack-exchange", true)]
    [DataRow("trs80-model1", "stack-ix", false)]
    [DataRow("trs80-model1", "stack-ix", true)]
    [DataRow("trs80-model1", "stack-iy", false)]
    [DataRow("trs80-model1", "stack-iy", true)]
    [DataRow("trs80-model1", "exx", false)]
    [DataRow("trs80-model1", "exx", true)]
    [DataRow("trs80-model1", "exx-de", false)]
    [DataRow("trs80-model1", "exx-de", true)]
    [Timeout(30000)]
    public void StepOutRecognizesExchangedStackRegister(string machine, string operation, bool replace)
    {
        string program = Path.GetTempFileName();
        try
        {
            byte indexPrefix = operation == "stack-ix" ? (byte)0xDD : operation == "stack-iy" ? (byte)0xFD : (byte)0;
            List<byte> routine = indexPrefix == 0
                ? [0x21, 0xFE, 0xFF, 0x39]
                : [indexPrefix, 0x21, 0xFE, 0xFF, indexPrefix, 0x39];

            if (operation == "exx")
            {
                routine.Add(0xD9);
                routine.AddRange(replace ? [0x21, 0xE0, 0x8F] : [0x21, 0, 0, 0xD9]);
            }
            else if (operation == "exx-de")
            {
                routine.AddRange([0xEB, 0xD9]);
                routine.AddRange(replace ? [0x11, 0xE0, 0x8F] : [0x11, 0, 0, 0xD9]);
                routine.Add(0xEB);
            }
            else if (operation is "stack-exchange" or "stack-ix" or "stack-iy")
            {
                routine.Add(0xC5);
                if (indexPrefix != 0) { routine.Add(indexPrefix); }
                routine.Add(0xE3);
                if (replace) { routine.AddRange([0x21, 0xE0, 0x8F, 0x22, 0xFC, 0x8F]); }
                if (indexPrefix != 0) { routine.Add(indexPrefix); }
                routine.AddRange([0xE3, 0xC1]);
            }
            else if (operation == "ldsi-nop")
            {
                routine.AddRange([0x11, 0xE0, 0x8F, 0x38, 0xEB]);
            }
            else
            {
                if (operation == "prefixed") { routine.Add(0xDD); }
                routine.Add(0xEB);
                if (operation == "save-de")
                {
                    routine.Add(0xD5);
                    if (replace) { routine.AddRange([0x21, 0xE0, 0x8F, 0x22, 0xFC, 0x8F]); }
                    routine.AddRange([0x11, 0, 0, 0xD1]);
                }
                else if (replace)
                {
                    routine.AddRange([0x11, 0xE0, 0x8F]);
                }

                if (operation == "prefixed") { routine.Add(0xDD); }
                routine.Add(0xEB);
            }

            if (indexPrefix != 0) { routine.Add(indexPrefix); }
            routine.Add(0xF9);
            int afterTransfer = 0x8010 + routine.Count;
            routine.AddRange([0x21, 0x02, 0, 0x39, 0xF9, 0xC9]);
            byte[] code = new byte[0x10 + routine.Count];
            byte[] start = [0x31, 0, 0x90, 0xCD, 0x10, 0x80, 0];
            start.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = machine,
                ["program"] = program,
                ["loadAddress"] = 0x8000,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            if (replace)
            {
                ShouldNotReturn(stop);
                return;
            }

            stop.String("reason").Should().Be("step");
            stop.String("description").Should().BeNull();
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference").Should().Be("0x8006");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A 6502 can save a stack-derived X and restore it from the stack.
    /// </summary>
    /// <param name="nativePush">Whether the 65C02 saves X directly rather than through A.</param>
    /// <param name="replace">Whether to overwrite the saved value before pulling it.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(false, true)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    [Timeout(30000)]
    public void StepOutRecognizes6502SavedStackIndex(bool nativePush, bool replace)
    {
        string program = Path.GetTempFileName();
        try
        {
            byte[] start = [0xA2, 0xFF, 0x9A, 0x20, 0x10, 0x02, 0xEA];
            List<byte> routine = [0xBA, 0xCA, 0xCA];
            routine.AddRange(nativePush ? [0xDA] : [0x8A, 0x48]);
            if (replace) { routine.AddRange([0xA9, 0xE0, 0x8D, 0xFD, 0x01]); }
            routine.AddRange([0xA2, 0, 0xA9, 0]);
            routine.AddRange(nativePush ? [0xFA] : [0x68, 0xAA]);
            routine.Add(0x9A);
            int afterTransfer = 0x0210 + routine.Count;
            routine.AddRange([0xE8, 0xE8, 0x9A, 0x60]);
            byte[] code = new byte[0x10 + routine.Count];
            start.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple2",
                ["model"] = nativePush ? "iie-enhanced" : "iiplus",
                ["controllers"] = false,
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 3; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            if (replace)
            {
                ShouldNotReturn(stop);
                return;
            }

            stop.String("reason").Should().Be("step");
            stop.String("description").Should().BeNull();
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference").Should().Be("0x0206");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Stack-relative accumulator arithmetic allocates and releases locals without replacing the caller.
    /// </summary>
    /// <param name="wrap">Whether the allocation wraps around the stack page.</param>
    /// <param name="decimalMode">Whether the arithmetic runs in decimal mode.</param>
    /// <param name="replace">Whether to replace the derived index before transferring it to S.</param>
    /// <param name="borrow">Whether the arithmetic uses a borrow and a carry.</param>
    [TestMethod]
    [DataRow(false, false, false, false)]
    [DataRow(true, false, false, false)]
    [DataRow(false, true, false, false)]
    [DataRow(false, false, true, false)]
    [DataRow(true, false, true, false)]
    [DataRow(false, false, false, true)]
    [DataRow(true, false, false, true)]
    [DataRow(false, true, false, true)]
    [Timeout(30000)]
    public void StepOutRecognizes6502AccumulatorStackArithmetic(bool wrap, bool decimalMode, bool replace, bool borrow)
    {
        string program = Path.GetTempFileName();
        try
        {
            byte initialStack = wrap ? (byte)0x08 : decimalMode ? (byte)0x62 : (byte)0xE0;
            byte[] start = [0xA2, initialStack, 0x9A, 0x20, 0x10, 0x02, 0xEA];
            List<byte> routine = [0xBA, 0x8A];
            if (decimalMode) { routine.Add(0xF8); }
            byte amount = borrow ? decimalMode ? (byte)0x09 : (byte)0x0F : (byte)0x10;
            routine.AddRange([borrow ? (byte)0x18 : (byte)0x38, 0xE9, amount, 0xAA]);
            if (replace) { routine.AddRange([0xA2, 0xD0]); }
            routine.Add(0x9A);
            int afterTransfer = 0x0210 + routine.Count;
            routine.AddRange([0x8A, borrow ? (byte)0x38 : (byte)0x18, 0x69, amount, 0xAA, 0x9A]);
            if (decimalMode) { routine.Add(0xD8); }
            routine.Add(0x60);
            byte[] code = new byte[0x10 + routine.Count];
            start.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple2",
                ["model"] = "iiplus",
                ["controllers"] = false,
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 3; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            if (replace)
            {
                ShouldNotReturn(stop);
                return;
            }

            stop.String("reason").Should().Be("step");
            stop.String("description").Should().BeNull();
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference").Should().Be("0x0206");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  The 8085 also retains its caller when SPHL restores the stack after a temporary push.
    /// </summary>
    /// <param name="allocate">Whether to allocate locals through SP-relative arithmetic instead of a push.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void Model100RestoredStackKeepsTheCaller(bool allocate)
    {
        Trs80Model100Machine machine = new(new(), new(new byte[0x8000]));
        using Trs80Model100DebugTarget target = new(machine);
        target.Load(0xE000, [0x31, 0x00, 0xF0, 0xCD, 0x10, 0xE0, 0x00]);
        target.Load(0xE010, allocate
            ? [0x21, 0xFE, 0xFF, 0x39, 0xF9, 0x23, 0x23, 0xF9, 0xC9]
            : [0x21, 0xFE, 0xEF, 0xF5, 0xF9, 0xC9]);

        target.ProgramCounter = 0xE000;
        Advance();
        Advance();
        target.CallStack.Depth().Should().Be(1);
        for (int step = 0; step < (allocate ? 6 : 3); step++) { Advance(); }
        target.CallStack.ReturnTarget().Should().Be(((ushort)0xE006, 0xF000));
        Advance();
        target.ProgramCounter.Should().Be(0xE006);
        target.CallStack.Depth().Should().Be(0);

        void Advance()
        {
            for (int cycle = 0; cycle < 64; cycle++)
            {
                target.StepCycle();
                if (target.IsInstructionBoundary) { return; }
            }

            throw new AssertFailedException("The instruction did not finish.");
        }
    }

    /// <summary>
    ///  Arithmetic on a stack-derived accumulator can allocate and restore most of the 6502 stack page.
    /// </summary>
    /// <param name="amount">The number of local stack bytes.</param>
    /// <param name="nested">Whether the selected call has an outer caller.</param>
    /// <param name="complement">Whether to use two's-complement addition and subtraction.</param>
    [TestMethod]
    [DataRow(127, false, false)]
    [DataRow(128, false, false)]
    [DataRow(129, false, false)]
    [DataRow(254, false, false)]
    [DataRow(255, false, false)]
    [DataRow(128, true, false)]
    [DataRow(255, true, false)]
    [DataRow(1, false, true)]
    [Timeout(30000)]
    public void SteppingOutKeepsLargeArithmeticStackAllocations(int amount, bool nested, bool complement)
    {
        string program = Path.GetTempFileName();
        try
        {
            byte[] code = new byte[nested ? 0x2E : 0x1E];
            byte[] start = [0xA2, 0xFF, 0x9A, 0x20, 0x10, 0x02, 0xEA];
            byte operand = (byte)(complement ? 256 - amount : amount);
            byte[] routine =
            [
                0xBA, 0x8A, complement ? (byte)0x18 : (byte)0x38, complement ? (byte)0x69 : (byte)0xE9,
                operand, 0xAA, 0x9A,
                0x8A, complement ? (byte)0x38 : (byte)0x18, complement ? (byte)0xE9 : (byte)0x69,
                operand, 0xAA, 0x9A, 0x60
            ];

            start.CopyTo(code, 0);
            if (nested) { new byte[] { 0x20, 0x20, 0x02, 0x60 }.CopyTo(code, 0x10); }
            routine.CopyTo(code, nested ? 0x20 : 0x10);
            File.WriteAllBytes(program, code);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "apple2",
                ["model"] = "iiplus",
                ["controllers"] = false,
                ["sound"] = "off",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < (nested ? 4 : 3); step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");
            stop.String("description").Should().BeNull();
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be(nested ? "0x0213" : "0x0206");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Discarding an inner frame leaves an intact outer caller, whether stepping from inside or outside the inner call.
    /// </summary>
    /// <param name="machine">The CPU and machine.</param>
    /// <param name="fromOuter">Whether step out starts before the inner call.</param>
    [TestMethod]
    [DataRow("apple2", false)]
    [DataRow("apple2", true)]
    [DataRow("coco", false)]
    [DataRow("coco", true)]
    [DataRow("trs80-model1", false)]
    [DataRow("trs80-model1", true)]
    [DataRow("altair", false)]
    [DataRow("altair", true)]
    [Timeout(30000)]
    public void SteppingOutAcrossAnInnerFrameKeepsTheOuterCaller(string machine, bool fromOuter)
    {
        string program = Path.GetTempFileName();
        try
        {
            bool apple = machine == "apple2";
            bool coco = machine == "coco";
            int address = apple || coco ? 0x0200 : 0x8000;
            byte[] setup = apple
                ? [0xA2, 0xFF, 0x9A, 0x20, 0x10, 0x02, 0xEA]
                : coco
                    ? [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12]
                    : [0x31, 0x00, 0x90, 0xCD, 0x10, 0x80, 0x00];

            byte[] outer = apple
                ? [0xBA, 0x20, 0x20, 0x02, 0x60]
                : coco
                    ? [0x1F, 0x41, 0xBD, 0x02, 0x20, 0x39]
                    : [0x21, 0x00, 0x00, 0x39, 0xCD, 0x20, 0x80, 0xC9];

            byte[] inner = apple ? [0x9A, 0x60] : coco ? [0x1F, 0x14, 0x39] : [0xF9, 0xC9];
            byte[] code = new byte[0x20 + inner.Length];
            setup.CopyTo(code, 0);
            outer.CopyTo(code, 0x10);
            inner.CopyTo(code, 0x20);
            File.WriteAllBytes(program, code);

            JsonObject launch = new()
            {
                ["machine"] = machine,
                ["program"] = program,
                ["loadAddress"] = address,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple)
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["sound"] = "off";
            }

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            int steps = (apple ? 3 : 2) + (apple || coco ? 1 : 2) + (fromOuter ? 0 : 1);
            for (int step = 0; step < steps; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(fromOuter ? 2 : 3);
            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");

            // The inner routine restores the outer one's stack, abandoning its own frame, and the outer one returns: step
            // out from the outer routine meets that return, and from the inner one stops there, its caller lost.
            if (fromOuter) { stop.String("description").Should().BeNull(); }
            else { stop.String("description").Should().Contain("caller was lost"); }
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference")
                .Should().Be(apple ? "0x0206" : coco ? "0x0207" : "0x8006");

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Restoring local stack space after rewriting a return still reaches that return and keeps outer callers.
    /// </summary>
    /// <param name="machine">The CPU and machine.</param>
    /// <param name="nested">Whether an outer caller remains after the rewritten return.</param>
    /// <param name="replace">Whether to switch stacks instead of restoring the saved one.</param>
    [TestMethod]
    [DataRow("apple2", false, false)]
    [DataRow("apple2", true, false)]
    [DataRow("apple2", false, true)]
    [DataRow("coco", false, false)]
    [DataRow("coco", true, false)]
    [DataRow("coco", false, true)]
    [DataRow("trs80-model1", false, false)]
    [DataRow("trs80-model1", true, false)]
    [DataRow("trs80-model1", false, true)]
    [DataRow("altair", false, false)]
    [DataRow("altair", true, false)]
    [DataRow("altair", false, true)]
    [Timeout(30000)]
    public void SteppingOutFollowsARewrittenReturnAfterStackRestore(string machine, bool nested, bool replace)
    {
        string program = Path.GetTempFileName();
        try
        {
            bool apple = machine == "apple2";
            bool coco = machine == "coco";
            int address = apple || coco ? 0x0200 : 0x8000;
            byte[] setup = apple
                ? [0xA2, 0xFF, 0x9A, 0x20, 0x10, 0x02, 0xEA, 0xEA]
                : coco
                    ? [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12, 0x12]
                    : [0x31, 0x00, 0x90, 0xCD, 0x10, 0x80, 0x00, 0x00];

            byte[] outer = apple
                ? [0x20, 0x20, 0x02, 0xEA, 0xEA, 0x60]
                : coco ? [0xBD, 0x02, 0x20, 0x12, 0x12, 0x39] : [0xCD, 0x20, 0x80, 0x00, 0x00, 0xC9];

            byte[] routine = apple
                ? replace
                    ? [0xBA, 0x48, 0xA9, 0x06, 0x8D, 0xFE, 0x01, 0xA2, 0xD0, 0x9A, 0x60]
                    : [0xBA, 0x48, 0xA9, nested ? (byte)0x13 : (byte)0x06, 0x8D, nested ? (byte)0xFC : (byte)0xFE, 0x01, 0x9A, 0x60]
                : coco
                    ? replace
                        ? [0x1F, 0x41, 0x34, 0x02, 0xC6, 0x08, 0xF7, 0x03, 0xFE, 0x8E, 0x03, 0x00, 0x1F, 0x14, 0x39]
                        : [0x1F, 0x41, 0x34, 0x02, 0xC6, nested ? (byte)0x14 : (byte)0x08, 0xF7, 0x03, nested ? (byte)0xFC : (byte)0xFE, 0x1F, 0x14, 0x39]
                    : replace
                        ? [0x21, 0x00, 0x00, 0x39, 0xC5, 0x3E, 0x07, 0x32, 0xFE, 0x8F, 0x21, 0x00, 0x8F, 0xF9, 0xC9]
                        : [0x21, 0x00, 0x00, 0x39, 0xC5, 0x3E, nested ? (byte)0x14 : (byte)0x07, 0x32, nested ? (byte)0xFC : (byte)0xFE, 0x8F, 0xF9, 0xC9];

            byte[] code = new byte[0x30];
            setup.CopyTo(code, 0);
            if (nested) { outer.CopyTo(code, 0x10); }
            routine.CopyTo(code, nested ? 0x20 : 0x10);
            File.WriteAllBytes(program, code);

            JsonObject launch = new()
            {
                ["machine"] = machine,
                ["program"] = program,
                ["loadAddress"] = address,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple)
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["sound"] = "off";
            }

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < (apple ? 3 : 2) + (nested ? 1 : 0); step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(nested ? 3 : 2);
            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            if (replace)
            {
                ShouldNotReturn(stop);
                return;
            }

            stop.String("reason").Should().Be("step");
            stop.String("description").Should().BeNull();
            client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference")
                .Should().Be(nested ? (apple || coco ? "0x0214" : "0x8014") : apple ? "0x0207" : coco ? "0x0208" : "0x8007");

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(nested ? 2 : 1);
            if (nested)
            {
                client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                stop = client.Event("stopped");
                stop.String("reason").Should().Be("step");
                stop.String("description").Should().BeNull();
                client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference")
                    .Should().Be(apple ? "0x0206" : coco ? "0x0207" : "0x8006");

                client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
            }
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Replacing a stack-derived register with an unrelated value still starts a new stack.
    /// </summary>
    /// <param name="machine">The CPU and register used for the stack switch.</param>
    [TestMethod]
    [DataRow("apple2")]
    [DataRow("coco-x")]
    [DataRow("coco-y")]
    [DataRow("coco-u")]
    [DataRow("coco-spill-overwritten")]
    [DataRow("coco-memory-overwritten")]
    [DataRow("coco-small-load-x")]
    [DataRow("coco-small-load-x11")]
    [DataRow("coco-small-load-y")]
    [DataRow("coco-small-load-u")]
    [DataRow("trs80-model1")]
    [DataRow("trs80-ix")]
    [DataRow("trs80-iy")]
    [DataRow("altair")]
    [Timeout(30000)]
    public void SteppingOutStopsWhenTheSavedStackRegisterIsReplaced(string machine)
    {
        string program = Path.GetTempFileName();
        try
        {
            bool apple = machine == "apple2";
            bool coco = machine.StartsWith("coco", StringComparison.Ordinal);
            bool trs = machine.StartsWith("trs80", StringComparison.Ordinal);
            byte[] setup = apple
                ? [0xA2, 0xFF, 0x9A, 0x20, 0x10, 0x02, 0xEA]
                : coco
                    ? [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12]
                    : [0x31, 0x00, 0x90, 0xCD, 0x10, 0x80, 0x00];

            byte[] routine = machine switch
            {
                "apple2" => [0xBA, 0xA2, 0xE0, 0x9A, 0x60],
                "coco-x" => [0x30, 0x7E, 0x8E, 0x03, 0xE0, 0x32, 0x84, 0x39],
                "coco-y" => [0x31, 0x7E, 0x10, 0x8E, 0x03, 0xE0, 0x32, 0xA4, 0x39],
                "coco-u" => [0x33, 0x7E, 0xCE, 0x03, 0xE0, 0x32, 0xC4, 0x39],
                "coco-spill-overwritten" => [0x30, 0x7C, 0x34, 0x10, 0xCC, 0x03, 0xE0, 0xED, 0xE4, 0x35, 0x10, 0x32, 0x84, 0x39],
                "coco-memory-overwritten" => [0x32, 0x7E, 0x30, 0x7C, 0xAF, 0xE4, 0xCC, 0x03, 0xE0, 0xED, 0xE4,
                    0xAE, 0xE4, 0x32, 0x84, 0x39],
                "coco-small-load-x" => [0x32, 0x7E, 0x30, 0x7C, 0xCC, 0x03, 0xF6, 0xED, 0xE4, 0xAE, 0xE4, 0x32, 0x84, 0x39],
                "coco-small-load-x11" => [0x32, 0x7E, 0x30, 0x7C, 0xCC, 0x03, 0xF6, 0xED, 0xE4, 0x11, 0xAE, 0xE4, 0x32, 0x84, 0x39],
                "coco-small-load-y" => [0x32, 0x7E, 0x31, 0x7C, 0xCC, 0x03, 0xF6, 0xED, 0xE4, 0x10, 0xAE, 0xE4, 0x32, 0xA4, 0x39],
                "coco-small-load-u" => [0x32, 0x7E, 0x33, 0x7C, 0xCC, 0x03, 0xF6, 0xED, 0xE4, 0xEE, 0xE4, 0x32, 0xC4, 0x39],
                "trs80-ix" => [0xDD, 0x21, 0, 0, 0xDD, 0x39, 0xDD, 0x21, 0xF0, 0x8F, 0xDD, 0xF9, 0xC9],
                "trs80-iy" => [0xFD, 0x21, 0, 0, 0xFD, 0x39, 0xFD, 0x21, 0xF0, 0x8F, 0xFD, 0xF9, 0xC9],
                _ => [0x21, 0, 0, 0x39, 0x21, 0xF0, 0x8F, 0xF9, 0xC9]
            };

            byte[] code = new byte[0x10 + routine.Length];
            setup.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            JsonObject launch = new()
            {
                ["machine"] = apple ? "apple2" : coco ? "coco" : trs ? "trs80-model1" : "altair",
                ["program"] = program,
                ["loadAddress"] = apple || coco ? 0x0200 : 0x8000,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple)
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["sound"] = "off";
            }

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < (apple ? 3 : 2); step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            ShouldNotReturn(stop);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Restoring the stack after a temporary push keeps the caller for step out.
    /// </summary>
    /// <param name="machine">The CPU and machine.</param>
    [TestMethod]
    [DataRow("apple2")]
    [DataRow("apple2-partial")]
    [DataRow("apple2-wrap")]
    [DataRow("apple2-allocate")]
    [DataRow("coco")]
    [DataRow("coco-leas")]
    [DataRow("coco-leas-x")]
    [DataRow("coco-leas-y")]
    [DataRow("coco-leas-u")]
    [DataRow("coco-leas-repeated")]
    [DataRow("coco-leas-computed-x")]
    [DataRow("coco-leas-computed-y")]
    [DataRow("coco-leas-computed-u")]
    [DataRow("coco-leas-transfer")]
    [DataRow("coco-leas-exchange")]
    [DataRow("coco-leas-saved-x")]
    [DataRow("coco-leas-saved-y")]
    [DataRow("coco-leas-saved-u")]
    [DataRow("coco-leas-user-stack")]
    [DataRow("trs80-model1")]
    [DataRow("trs80-partial")]
    [DataRow("trs80-allocate")]
    [DataRow("trs80-ix-allocate")]
    [DataRow("trs80-iy-allocate")]
    [DataRow("altair")]
    [DataRow("altair-allocate")]
    [Timeout(30000)]
    public void SteppingOutKeepsTheCallerWhenTheStackIsRestored(string machine)
    {
        string program = Path.GetTempFileName();
        try
        {
            bool apple = machine.StartsWith("apple2", StringComparison.Ordinal);
            bool coco = machine.StartsWith("coco", StringComparison.Ordinal);
            bool partial = machine.EndsWith("-partial", StringComparison.Ordinal);
            int address = apple || coco ? 0x0200 : 0x8000;
            byte[] setup = apple
                ? [0xA2, machine == "apple2-wrap" ? (byte)0x01 : (byte)0xFF, 0x9A, 0x20, 0x10, 0x02, 0xEA]
                : coco
                    ? [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12]
                    : [0x31, 0x00, 0x90, 0xCD, 0x10, 0x80, 0x00];

            byte[] routine = machine switch
            {
                "apple2" or "apple2-wrap" => [0xBA, 0x48, 0x9A, 0x60],
                "apple2-partial" => [0x48, 0xBA, 0x48, 0x9A, 0x68, 0x60],
                "apple2-allocate" => [0xBA, 0xCA, 0x9A, 0xE8, 0x9A, 0x60],
                "coco" => [0x1F, 0x41, 0x34, 0x02, 0x1F, 0x14, 0x39],
                "coco-leas" => [0x32, 0x7C, 0x32, 0x64, 0x39],
                "coco-leas-x" => [0x1F, 0x41, 0x32, 0x1E, 0x32, 0x62, 0x39],
                "coco-leas-y" => [0x1F, 0x42, 0x32, 0x3E, 0x32, 0x62, 0x39],
                "coco-leas-u" => [0x1F, 0x43, 0x32, 0x5E, 0x32, 0x62, 0x39],
                "coco-leas-repeated" => [0x1F, 0x41, 0x32, 0x1E, 0x32, 0x1C, 0x32, 0x84, 0x39],
                "coco-leas-computed-x" => [0x30, 0x7E, 0x32, 0x84, 0x32, 0x62, 0x39],
                "coco-leas-computed-y" => [0x31, 0x7E, 0x32, 0xA4, 0x32, 0x62, 0x39],
                "coco-leas-computed-u" => [0x33, 0x7E, 0x32, 0xC4, 0x32, 0x62, 0x39],
                "coco-leas-transfer" => [0x30, 0x7E, 0x1F, 0x12, 0x32, 0xA4, 0x32, 0x62, 0x39],
                "coco-leas-exchange" => [0x30, 0x7E, 0x1E, 0x12, 0x32, 0xA4, 0x32, 0x62, 0x39],
                "coco-leas-saved-x" => [0x30, 0x7C, 0x34, 0x7F, 0x8E, 0x12, 0x34, 0x35, 0x7F, 0x32, 0x84, 0x32, 0x64, 0x39],
                "coco-leas-saved-y" => [0x31, 0x7C, 0x34, 0x7F, 0x10, 0x8E, 0x12, 0x34, 0x35, 0x7F, 0x32, 0xA4, 0x32, 0x64, 0x39],
                "coco-leas-saved-u" => [0x33, 0x7C, 0x34, 0x7F, 0xCE, 0x12, 0x34, 0x35, 0x7F, 0x32, 0xC4, 0x32, 0x64, 0x39],
                "coco-leas-user-stack" => [0x30, 0x7C, 0xCE, 0x05, 0x00, 0x36, 0x10, 0x8E, 0x12, 0x34, 0x37, 0x10, 0x32, 0x84, 0x32, 0x64, 0x39],
                "trs80-allocate" or "altair-allocate" => [0x21, 0xFE, 0xFF, 0x39, 0xF9, 0x23, 0x23, 0xF9, 0xC9],
                "trs80-ix-allocate" => [0xDD, 0x21, 0xFE, 0xFF, 0xDD, 0x39, 0xDD, 0xF9, 0xDD, 0x23, 0xDD, 0x23, 0xDD, 0xF9, 0xC9],
                "trs80-iy-allocate" => [0xFD, 0x21, 0xFE, 0xFF, 0xFD, 0x39, 0xFD, 0xF9, 0xFD, 0x23, 0xFD, 0x23, 0xFD, 0xF9, 0xC9],
                _ when partial => [0xF5, 0x21, 0x00, 0x00, 0x39, 0xC5, 0xF9, 0xF1, 0xC9],
                _ => [0x21, 0x00, 0x00, 0x39, 0xF5, 0xF9, 0xC9]
            };

            byte[] code = new byte[0x10 + routine.Length];
            setup.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            JsonObject launch = new()
            {
                ["machine"] = apple ? "apple2" : coco ? "coco" : machine.StartsWith("trs80", StringComparison.Ordinal) ? "trs80-model1" : "altair",
                ["program"] = program,
                ["loadAddress"] = address,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            };

            if (apple)
            {
                launch["model"] = "iiplus";
                launch["controllers"] = false;
                launch["sound"] = "off";
            }

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", launch);
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < (apple ? 3 : 2); step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");

            // A call made with S at the page's foot wraps it, and so does its return: a wrap overflows the stack, which
            // loses the caller, so step out stops there.
            if (machine == "apple2-wrap") { stop.String("description").Should().Contain("caller was lost"); }
            else { stop.String("description").Should().BeNull(); }
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be(apple ? "0x0206" : coco ? "0x0207" : "0x8006");

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Reloading the current stack pointer keeps the caller and lets step out return normally.
    /// </summary>
    /// <param name="machine">The CPU and machine.</param>
    /// <param name="fromRegister">Whether to load the Z80 or 8080 stack pointer from HL.</param>
    [TestMethod]
    [DataRow("coco", false)]
    [DataRow("trs80-model1", false)]
    [DataRow("trs80-model1", true)]
    [DataRow("altair", false)]
    [DataRow("altair", true)]
    [Timeout(30000)]
    public void SteppingOutKeepsTheCallerWhenTheStackPointerIsUnchanged(string machine, bool fromRegister)
    {
        string program = Path.GetTempFileName();
        try
        {
            bool coco = machine == "coco";
            int address = coco ? 0x0200 : 0x8000;
            byte[] setup = coco
                ? [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12]
                : [0x31, 0x00, 0x90, 0xCD, 0x10, 0x80, 0x00];

            byte[] routine = coco
                ? [0x10, 0xCE, 0x03, 0xFD, 0x39]
                : fromRegister ? [0x21, 0xFE, 0x8F, 0xF9, 0xC9] : [0x31, 0xFE, 0x8F, 0xC9];

            byte[] code = new byte[0x15];
            setup.CopyTo(code, 0);
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = machine,
                ["program"] = program,
                ["loadAddress"] = address,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");
            stop.String("description").Should().BeNull();
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be(coco ? "0x0207" : "0x8006");

            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Step out follows a rewritten return address, rather than stopping when the stack's saved word changes.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void SteppingOutFollowsARewrittenReturn()
    {
        string program = Path.GetTempFileName();
        try
        {
            byte[] code = new byte[0x16];
            byte[] start = [0x10, 0xCE, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x12, 0x12];
            start.CopyTo(code, 0); // LDS #$03FF; JSR $0210; NOPs
            byte[] routine = [0xC6, 0x08, 0xF7, 0x03, 0xFE, 0x39]; // LDB #$08; STB $03FE; RTS
            routine.CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "coco",
                ["program"] = program,
                ["loadAddress"] = 0x0200,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            for (int step = 0; step < 2; step++)
            {
                client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            client.Request("stepOut", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("step");
            stop.String("description").Should().BeNull();
            client.Request("evaluate", new() { ["expression"] = "PC" })
                .String("memoryReference").Should().Be("0x0208");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  Whatever value SPHL loads, after XCHG, LDHI or LDSI or a replacement, the load ends no call; the caller's frame
    ///  returns when RET pops it.
    /// </summary>
    /// <param name="operation">How DE receives the stack-derived value.</param>
    /// <param name="replace">Whether to replace DE before exchanging it into HL.</param>
    [TestMethod]
    [DataRow("exchange", false)]
    [DataRow("exchange", true)]
    [DataRow("ldhi", false)]
    [DataRow("ldhi", true)]
    [DataRow("ldsi", false)]
    [DataRow("ldsi", true)]
    public void Model100TracksExchangedStackRegister(string operation, bool replace)
    {
        Trs80Model100Machine machine = new(new(), new(new byte[0x8000]));
        using Trs80Model100DebugTarget target = new(machine);
        target.Load(0xE000, [0x31, 0x00, 0xF0, 0xCD, 0x10, 0xE0, 0x00]);
        List<byte> routine = [0x21, 0xFE, 0xFF, 0x39];
        routine.AddRange(operation switch
        {
            "exchange" => [0xEB],
            "ldhi" => [0x28, 0],
            _ => [0x38, 0, 0x1B, 0x1B]
        });

        if (replace) { routine.AddRange([0x11, 0xE0, 0xEF]); }
        routine.AddRange([0xEB, 0xF9]);
        int afterTransfer = 0xE010 + routine.Count;
        routine.AddRange([0x21, 0x02, 0, 0x39, 0xF9, 0xC9]);
        target.Load(0xE010, [.. routine]);
        target.ProgramCounter = 0xE000;
        Advance();
        Advance();
        for (int step = 0; step < 16 && target.ProgramCounter < afterTransfer; step++) { Advance(); }
        target.ProgramCounter.Should().Be((ushort)afterTransfer);

        // Whatever SPHL loads, it ends no call; one below the caller's frame leaves it active.
        target.CallStack.Depth().Should().Be(1);
        target.CallStack.IsSuspended(1).Should().BeFalse();
        if (!replace)
        {
            for (int step = 0; step < 4; step++) { Advance(); }
            target.ProgramCounter.Should().Be(0xE006);
            target.CallStack.Depth().Should().Be(0);
        }

        void Advance()
        {
            for (int cycle = 0; cycle < 64; cycle++)
            {
                target.StepCycle();
                if (target.IsInstructionBoundary) { return; }
            }

            throw new AssertFailedException("The instruction did not finish.");
        }
    }

    /// <summary>
    ///  The 8085 can restore temporary stack space even after its return address was rewritten.
    /// </summary>
    [TestMethod]
    public void Model100RestoresTheStackAfterRewritingTheReturn()
    {
        Trs80Model100Machine machine = new(new(), new(new byte[0x8000]));
        using Trs80Model100DebugTarget target = new(machine);
        target.Load(0xE000, [0x31, 0x00, 0xF0, 0xCD, 0x10, 0xE0, 0x00, 0x00]);
        target.Load(0xE010, [0x21, 0xFE, 0xEF, 0xF5, 0x3E, 0x07, 0x32, 0xFE, 0xEF, 0xF9, 0xC9]);
        target.ProgramCounter = 0xE000;
        for (int step = 0; step < 6; step++) { Advance(); }
        target.CallStack.Depth().Should().Be(1, "a call on the stack keeps its rewritten return address");
        Advance();
        Advance();
        target.ProgramCounter.Should().Be(0xE007);
        target.CallStack.Depth().Should().Be(0, "RET popped it, returning where it was rewritten to");

        void Advance()
        {
            for (int cycle = 0; cycle < 64; cycle++)
            {
                target.StepCycle();
                if (target.IsInstructionBoundary) { return; }
            }

            throw new AssertFailedException("The instruction did not finish.");
        }
    }

    /// <summary>
    ///  A push that overwrites its own opcode with DAD SP is judged as the push that ran, and the SPHL after it, a load,
    ///  keeps the caller.
    /// </summary>
    [TestMethod]
    public void Model100StackPushCanOverwriteItsOwnOpcode()
    {
        Trs80Model100Machine machine = new(new(), new(new byte[0x8000]));
        using Trs80Model100DebugTarget target = new(machine);
        target.Load(0xE000, [0x31, 0x22, 0xE0, 0xCD, 0x10, 0xE0, 0x00]);
        byte[] routine = new byte[0x10];
        byte[] setup = [0x21, 0x1C, 0xE0, 0x01, 0x39, 0xF9];
        setup.CopyTo(routine, 0);
        routine[0x0E] = 0xC5;
        routine[0x0F] = 0xF9;
        target.Load(0xE010, routine);
        target.ProgramCounter = 0xE000;

        for (int step = 0; step < 13; step++) { Advance(); }
        target.ProgramCounter.Should().Be(0xE01F);
        target.CallStack.Depth().Should().Be(1, "the push that wrote over its own opcode ran as a push");

        // SPHL loads SP below the caller, which ends nothing.
        Advance();
        target.CallStack.Depth().Should().Be(1);
        target.CallStack.IsSuspended(1).Should().BeFalse();

        void Advance()
        {
            for (int cycle = 0; cycle < 64; cycle++)
            {
                target.StepCycle();
                if (target.IsInstructionBoundary) { return; }
            }

            throw new AssertFailedException("The instruction did not finish.");
        }
    }

    // A caller whose stack a load moved away from, and which does not come back, is never met returning: step out
    // stops where its stack is reused, saying the caller was lost, or pauses at its budget.
    private static void ShouldNotReturn(JsonObject stop)
    {
        bool lost = stop.String("reason") == "step" && (stop.String("description") ?? "").Contains("caller was lost");
        bool paused = stop.String("reason") == "pause";
        (lost || paused).Should().BeTrue($"the caller did not return, but the step stopped for {stop.ToJsonString()}");
    }
}
