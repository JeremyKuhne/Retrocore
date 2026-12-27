// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Media.Volumes;
using System.Diagnostics;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  MSX BASIC in the debugger: a launched program stops at its breakpoints, steps, errors, STOP and Ctrl-STOP, with its
///  GOSUBs, events, loops and variables.
/// </summary>
/// <remarks>
///  <para>
///   They run the SVI-728's ROM, its dump or the SDK's build of it.
///  </para>
/// </remarks>
[TestClass]
public sealed class MsxBasicDebuggingTests
{
    private const int BasicThread = 2;

    private string _program = "";

    /// <summary>
    ///  Names a file for the program.
    /// </summary>
    [TestInitialize]
    public void Create() => _program = Path.Join(AppContext.BaseDirectory, $"retrocore-{Guid.NewGuid():N}.msx.bas");

    /// <summary>
    ///  Deletes the file.
    /// </summary>
    [TestCleanup]
    public void Delete() => File.Delete(_program);

    /// <summary>
    ///  A program launches and runs to its first statement; a breakpoint, steps, a GOSUB's frame, FOR loops of each type,
    ///  the variables, an error that ON ERROR GOTO takes and STOP are BASIC's.
    /// </summary>
    [TestMethod]
    public void ProgramsDebugByTheLine()
    {
        using DapTestClient client = Launch(
            """
            5 DEFINT K:DEF FNA(X)=X:DEF FNK(X)=X+.5:DEF FNB(K)=K*2:P=FNA(1/3):Q=FNK(2):R=FNB(2.7)
            10 A=1:B%=2:DIM Q(3):N$="MSX"
            20 FOR I%=1 TO 3:FOR S!=1 TO 1:FOR D=1234567 TO 1234567.5 STEP .5:GOSUB 100:NEXT D,S!,I%
            30 ON ERROR GOTO 200
            40 X=1/0
            50 ON ERROR GOTO 0
            60 STOP
            100 A=A+I%
            110 RETURN
            200 RESUME NEXT

            """);

        JsonObject capabilities = client.Event("capabilities");
        JsonArray offered = capabilities["capabilities"]?["exceptionBreakpointFilters"] as JsonArray ?? [];
        offered.Select(filter => filter?["filter"]?.GetValue<string>()).Should().Contain(["basicErrors", "basicStop"]);
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Frames(client).Should().Equal("5: DEFINT K");
        for (int step = 0; step < 7; step++) { Step(client, "next"); }
        Frames(client).Should().Equal("10: A=1");
        Evaluate(client, "FNA(1/3)").Should().Be(Evaluate(client, "P")).And.Be(".33333333333333");
        Evaluate(client, "FNK(2)").Should().Be(Evaluate(client, "Q"));
        Evaluate(client, "FNB(2.7)").Should().Be(Evaluate(client, "R")).And.Be("4");
        FluentActions.Invoking(() => Evaluate(client, "TIME")).Should().Throw<Exception>().WithMessage("*TIME cannot be evaluated*");
        Step(client, "next");
        Frames(client).Should().Equal("10: B%=2");

        SetBreakpoint(client, 8);
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("100: A=A+I%", "20: GOSUB 100 (GOSUB)");
        Evaluate(client, "A*10+B%").Should().Be("12");
        Evaluate(client, "N$+\"!\"").Should().Be("\"MSX!\"");
        List<string> scopes = Scopes(client);
        scopes.Should().Contain(scope => scope.StartsWith("I%=1", StringComparison.Ordinal));
        scopes.Should().Contain("D=1234567").And.Contain("A=1").And.Contain("B%=2");
        scopes.Should().Contain(scope => scope.StartsWith("D=", StringComparison.Ordinal) && scope.Contains("TO 1234567.5 STEP .5"));

        SetBreakpoint(client);
        Step(client, "stepOut");
        Frames(client).Should().Equal("20: NEXT D,S!,I%");
        Step(client, "next");
        Frames(client).Should().Equal("20: GOSUB 100");
        Step(client, "next");
        Frames(client).Should().Equal("20: NEXT D,S!,I%");
        Evaluate(client, "A").Should().Be("3");

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        Continue(client);
        (Stop(client, "exception").String("description") ?? "").Should().StartWith("STOP");
        Frames(client)[0].Should().Be("60: STOP");
        Evaluate(client, "A").Should().Be("13");
    }

    /// <summary>
    ///  BASIC 1.0 in the CX5M's ROM has them at the same addresses, on PAL or NTSC, and with drives in its second slot.
    /// </summary>
    /// <param name="video">The video standard.</param>
    /// <param name="drives">Whether it has the disk interface.</param>
    [TestMethod]
    [DataRow("pal", false)]
    [DataRow("ntsc", false)]
    [DataRow("pal", true)]
    public void TheCx5msBasicDebugs(string video, bool drives)
    {
        using DapTestClient client = Launch(
            """
            10 A$="CX"+STR$(5)
            20 X=1/0

            """,
            options: new() { ["model"] = "cx5m", ["video"] = video, ["diskController"] = drives });

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Frames(client).Should().Equal("10: A$=\"CX\"+STR$(5)");
        Continue(client);
        Stop(client, "exception").String("description").Should().Contain("Division by zero");
        Evaluate(client, "A$").Should().Be("\"CX 5\"");
        client.Request("retro/devices", [])["hardware"]?[0]?["name"]?.GetValue<string>().Should()
            .Be(video == "pal" ? "CX5M" : "CX5MU");
    }

    /// <summary>
    ///  BASIC 2.1 in the NMS 8250's ROM has BASIC 1.0's routines and work area at the same addresses, so a program with its
    ///  new screens debugs too.
    /// </summary>
    [TestMethod]
    public void TheNms8250sBasicDebugs()
    {
        using DapTestClient client = Launch(
            """
            10 SCREEN 0:WIDTH 80:COLOR=(1,7,0,0)
            20 FOR I=1 TO 2:GOSUB 100:NEXT
            30 A$="MSX"+STR$(2):X=1/0
            40 END
            100 SCREEN 5:SET PAGE 1,1:LINE (0,0)-(255,211),I,BF
            110 RETURN

            """,
            options: new() { ["model"] = "nms8250" });

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        SetBreakpoint(client, 6);
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Frames(client).Should().Equal("10: SCREEN 0");
        Step(client, "next");
        Frames(client).Should().Equal("10: WIDTH 80");
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("110: RETURN", "20: GOSUB 100 (GOSUB)");
        Evaluate(client, "I").Should().Be("1");
        SetBreakpoint(client);
        Continue(client);
        Stop(client, "exception").String("description").Should().Contain("Division by zero");
        Evaluate(client, "A$").Should().Be("\"MSX 2\"");
        Frames(client).Should().Equal("30: X=1/0");
        client.Request("retro/devices", [])["hardware"]?[0]?["name"]?.GetValue<string>().Should().Be("NMS 8250");
    }

    /// <summary>
    ///  BASIC 3.0 in the FS-A1WX's ROM has them at the same addresses too, on its Japanese keyboard, with
    ///  <c>SET SCROLL</c> and the YJK screens.
    /// </summary>
    /// <param name="drive">Whether the machine has its disk interface, without which there is no Disk BASIC.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void TheFsA1wxsBasicDebugs(bool drive)
    {
        using DapTestClient client = Launch(
            """
            10 SCREEN 12:SET SCROLL 8,4,1,0:LINE (0,0)-(255,211),64,BF
            20 A$="MSX"+STR$(2)+"+":X=1/0

            """,
            options: new() { ["model"] = "fsa1wx", ["diskController"] = drive });

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Frames(client).Should().Equal("10: SCREEN 12");
        Step(client, "next");
        Frames(client).Should().Equal("10: SET SCROLL 8,4,1,0");
        Continue(client);
        Stop(client, "exception").String("description").Should().Contain("Division by zero");
        Evaluate(client, "A$").Should().Be("\"MSX 2+\"");
        JsonArray hardware = client.Request("retro/devices", [])["hardware"] as JsonArray ?? [];
        hardware[0].String("name").Should().Be("FS-A1WX");
        hardware.Single(row => row.String("id") == "disks").String("value").Should().Be(drive ? "A: empty" : "none");
    }

    /// <summary>
    ///  BASIC 4.0 in the FS-A1ST's ROM, on the R800 with the ROMs in RAM, has them there too, and a step over a statement
    ///  goes on through a change to the Z80 and back.
    /// </summary>
    /// <param name="drive">Whether the machine has its disk interface, without which there is no Disk BASIC.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void TheFsA1stsBasicDebugs(bool drive)
    {
        // The machine code is INC HL twice and LD A,(HL), which is USR's integer, and a JP to CHGCPU: 0 is the Z80's mode
        // and 2 the R800's with the ROMs in RAM.
        using DapTestClient client = Launch(
            """
            10 FOR I=0 TO 5:READ A:POKE &HC000+I,A:NEXT:DEFUSR=&HC000
            20 DATA 35,35,126,195,128,1
            30 B=USR(0)
            40 C=USR(2)
            50 A$="MSX"+STR$(4):X=1/0

            """,
            options: new() { ["model"] = "fsa1st", ["diskController"] = drive });

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        SetBreakpoint(client, 3);
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Processor().Should().Be(drive ? "R800 at 7.16 MHz, the ROMs in RAM" : "Z80A at 3.58 MHz", "the disk ROM chooses it");
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("30: B=USR(0)");
        Step(client, "next");
        Frames(client).Should().Equal("40: C=USR(2)");
        Processor().Should().Be("Z80A at 3.58 MHz");
        Step(client, "next");
        Processor().Should().Be("R800 at 7.16 MHz, the ROMs in RAM");
        Continue(client);
        Stop(client, "exception").String("description").Should().Contain("Division by zero");
        Evaluate(client, "A$").Should().Be("\"MSX 4\"");
        Row("disks").Should().Be(drive ? "A: empty" : "none");

        string? Processor() => Row("model");

        string? Row(string id) => (client.Request("retro/devices", [])["hardware"] as JsonArray ?? [])
            .Single(row => row.String("id") == id).String("value");
    }

    /// <summary>
    ///  An error with nothing to take it stops at its statement with its message.
    /// </summary>
    /// <param name="statement">A statement that fails.</param>
    /// <param name="message">The error's message.</param>
    [TestMethod]
    [DataRow("PRINT FNA(1)", "Undefined user function")]
    [DataRow("GOTO 999", "Undefined line number")]
    [DataRow("RESUME", "RESUME without error")]
    [DataRow("PRINT 1+", "Missing operand")]
    [DataRow("PRINT 1/0", "Division by zero")]
    [DataRow("PRINT \"A\"+1", "Type mismatch")]
    [DataRow("ERROR 200", "Unprintable error")]
    [DataRow("ERROR 59", "File not OPEN")]
    public void ErrorsStopAtTheirStatement(string statement, string message)
    {
        using DapTestClient client = Launch($"10 A=1\n20 {statement}\n30 A=5\n40 A=A+1\n50 END\n");
        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        client.Request("configurationDone", []);
        Stop(client, "entry");

        // To line 30, past the one that fails, and back.
        Go(client, 3);
        Step(client, "next");
        Frames(client).Should().Equal("40: A=A+1");
        Evaluate(client, "A").Should().Be("5");
        Go(client, 2);
        Continue(client);
        Stop(client, "exception").String("description").Should().Contain(message);
        Frames(client).Should().Equal($"20: {statement}");
    }

    /// <summary>
    ///  ON INTERVAL's subroutine is called from the statement the time ran out in, and Pause stops a running program, whose
    ///  variables can be changed.
    /// </summary>
    [TestMethod]
    public void AnEventsSubroutineHasItsCaller()
    {
        using DapTestClient client = Launch(
            """
            10 ON INTERVAL=10 GOSUB 100:INTERVAL ON
            20 GOTO 20
            100 T=T+1
            110 RETURN

            """);

        client.Request("configurationDone", []);
        Stop(client, "entry");
        SetBreakpoint(client, 3);
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("100: T=T+1", "20: GOTO 20 (GOSUB)");
        client.Request("setExpression", new()
        {
            ["expression"] = "T",
            ["value"] = "41",
            ["frameId"] = Frame(client)
        });

        Step(client, "next");
        Evaluate(client, "T").Should().Be("42");
        Step(client, "stepOut");
        Frames(client).Should().Equal("20: GOTO 20");
    }

    /// <summary>
    ///  A program written while another waits at INPUT leaves BASIC at its prompt, with the new one, which runs.
    /// </summary>
    [TestMethod]
    public void AProgramAtInputIsReplaced()
    {
        using DapTestClient client = Launch("10 PRINT \"WAITING\":INPUT A\n", stopOnEntry: false);
        client.Request("configurationDone", []);
        WaitFor(client, "WAITING");
        JsonObject written = client.Request("retro/basic/write", new() { ["text"] = "10 A=6*7\n20 PRINT \"=\";A\n" });
        written.Bool("success").Should().BeTrue();
        written.Bool("returnedToPrompt").Should().BeTrue();
        client.Request("retro/basic/program", []).String("text").Should().Be("10 A=6*7\n20 PRINT \"=\";A\n");
        foreach (char key in "RUN\r") { client.Request("retro/key", new() { ["code"] = (int)key }); }
        WaitFor(client, "= 42");
    }

    /// <summary>
    ///  With the disk interface the launch answers Disk BASIC's question for the date, and its errors have their messages.
    /// </summary>
    [TestMethod]
    public void ProgramsRunInDiskBasic()
    {
        using DapTestClient client = Launch(
            "10 A=1\n20 OPEN \"NONE.TXT\" FOR INPUT AS #1\n",
            options: new() { ["diskController"] = true });

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Frames(client).Should().Equal("10: A=1");
        Continue(client);
        Stop(client, "exception").String("description").Should().Contain("Disk offline");
        Frames(client).Should().Equal("20: OPEN \"NONE.TXT\" FOR INPUT AS #1");
    }

    /// <summary>
    ///  The routines of the Panasonics' Kanji driver and FM music keep the registers that the SDK's sources say they do,
    ///  while a program uses their statements.
    /// </summary>
    /// <param name="model">The computer.</param>
    [TestMethod]
    [DataRow("fsa1wx")]
    [DataRow("fsa1st")]
    public void ThePanasonicsRoutinesKeepWhatTheySay(string model)
    {
        using DapTestClient client = Launch(
            """
            10 CLEAR 1000:DEFINT A-Z
            20 CALL KANJI0:GOSUB 200:CALL KANJI1:GOSUB 200:CALL KANJI2:GOSUB 200:CALL KANJI3:GOSUB 200
            30 CALL KANJI:WIDTH 32:FOR I=1 TO 40:PRINT I;"KANJI":NEXT
            40 CALL KNJ(A$,"3441"):CALL AKCNV(B$,"AB1"):CALL KEXT(C$,A$+"X"+B$,1):CALL KMID(D$,A$+B$,2,2)
            50 CALL KLEN(L,A$+B$):CALL KINSTR(I,A$+B$,B$):CALL KTYPE(K,A$+"X",2):CALL KACNV(E$,B$)
            60 CALL JIS(F$,A$):CALL SJIS(G$,F$):PRINT A$;B$;C$;D$;E$;F$;G$;L;I;K
            70 LPRINT A$;"X";B$:LOCATE 30,5:PRINT "WRAPS";A$;A$;A$:PRINT CHR$(27);"KX";CHR$(27);"Y##";CHR$(127);CHR$(9);"T"
            75 CALL PALETTE(4,1,2,3):CALL PALETTE:COLOR 15,4,7
            80 SCREEN 5:OPEN "GRP:" AS #1:PSET(20,20):PRINT #1,A$;"X":CLOSE:SCREEN 0:CALL ANK
            90 CALL MUSIC(1,0,1,1,1,1,1,1):DIM V%(16):CALL VOICE(@3,@5):CALL VOICE COPY(@28,V%):CALL VOICE COPY(V%,@63)
            100 CALL PITCH(440):CALL TEMPER(3):CALL TRANSPOSE(10):CALL AUDREG(48,16)
            105 A$="T255V12L16CDE@V90@12G":B$="O5L16{$7B}CEG{$7D}4Q4B-&B"
            110 PLAY #2,A$,B$,"L32C>C<Y48,3S","@14CD","R8E","F","BSHMC!16","V15L16CE","S1M200C","N40"
            120 A=PLAY(0):CALL BGM(0):PLAY #2,"L32CDEFG@V127","","","","","","","T255L32C":CALL BGM(1)
            130 CALL STOPM:PLAY #2,"C":IF PLAY(0) THEN 130
            140 CALL MUSIC(0,0,2,1,1,1,1,1,1,1):PLAY #2,"@V100L16@63CDE","@1E","@30G":IF PLAY(0) THEN 150
            150 IF PLAY(0) THEN 150
            160 X=1/0
            200 PRINT "ABC":LOCATE 3,2:PRINT 1/3:CALL CLS:RETURN

            """,
            options: new() { ["model"] = model, ["checkContracts"] = "stop" });

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "contracts") });
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Continue(client);
        JsonObject stop = client.Event("stopped", TimeSpan.FromSeconds(120));
        string at = client.Request("stackTrace", new() { ["threadId"] = stop.Int("threadId") }).ToJsonString();
        stop.String("description").Should().Contain("Division by zero", stop.ToJsonString() + at);
    }

    /// <summary>
    ///  Disk BASIC's statements and MSX-DOS's functions under them run in the SDK's build of the ROMs without a routine
    ///  that breaks its <c>Keeps:</c> promise.
    /// </summary>
    [TestMethod]
    public void DiskBasicsRoutinesKeepWhatTheySay()
    {
        string disk = Path.ChangeExtension(_program, ".dsk");
        File.WriteAllBytes(disk, NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msx"), ".dsk"));
        try
        {
            using DapTestClient client = Launch(
                """
                10 MAXFILES=2:OPEN "A.TXT" FOR OUTPUT AS #1
                20 FOR I=1 TO 300:PRINT #1,I;I*2:NEXT:CLOSE
                30 OPEN "A.TXT" FOR APPEND AS #1:PRINT #1,"END":CLOSE
                40 OPEN "A.TXT" FOR INPUT AS #1:N=0
                50 IF NOT EOF(1) THEN LINE INPUT #1,L$:N=N+1:GOTO 50
                60 CLOSE:OPEN "B.DAT" AS #2 LEN=32:FIELD #2,8 AS A$,2 AS B$,22 AS C$
                70 FOR I=1 TO 40 STEP 3:LSET A$=MKD$(I/3):RSET B$=MKI$(I):LSET C$="ROW":PUT #2,I:NEXT
                80 GET #2,7:V=CVI(B$):W=CVD(A$):F=LOF(2):P=LOC(2):CLOSE
                90 BSAVE "C.BIN",&HC000,&HD000:BLOAD "C.BIN"
                100 COPY "A.TXT" TO "F.TXT"
                110 NAME "F.TXT" AS "G.TXT":KILL "B.DAT":FILES:S=DSKF(0):Z$=DSKI$(0,1)
                120 ON ERROR GOTO 140
                130 OPEN "NONE" FOR INPUT AS #1
                140 E=ERR
                150 END

                """,
                options: new()
                {
                    ["roms"] = "sdk",
                    ["disks"] = new JsonArray(disk),
                    ["checkContracts"] = "stop"
                });

            SetBreakpoint(client, 15);
            client.Request("configurationDone", []);
            Stop(client, "entry");
            Continue(client);
            JsonObject stop = client.Event("stopped", TimeSpan.FromMinutes(2));
            stop["reason"]?.GetValue<string>().Should().Be("breakpoint", stop.ToJsonString());
            Evaluate(client, "N").Should().Be("301");
            Evaluate(client, "V").Should().Be("7");
            Evaluate(client, "P").Should().Be("7");
            Evaluate(client, "F").Should().Be("1280");
            Evaluate(client, "W").Should().Be("2.3333333333333");
            Evaluate(client, "E").Should().Be("53", "File not found");
        }
        finally
        {
            File.Delete(disk);
        }
    }

    /// <summary>
    ///  The statements and functions that an MSX2 and later has run in the extension ROM without a routine that breaks its
    ///  <c>Keeps:</c> promise.
    /// </summary>
    /// <param name="model">The computer, which is MAME's set too.</param>
    [TestMethod]
    [DataRow("nms8250")]
    [DataRow("fsa1wx")]
    [DataRow("fsa1st")]
    public void TheExtensionRomsRoutinesKeepWhatTheySay(string model)
    {
        using DapTestClient client = Launch(
            """
            10 MAXFILES=2:DIM B%(600):E=0:ON ERROR GOTO 500
            20 FOR S=5 TO 8:SCREEN S,2:COLOR 15,4,7:CLS
            30 LINE(10,10)-(200,100),3:LINE(20,20)-(60,60),2,B:LINE(70,70)-(90,90),1,BF,XOR
            40 CIRCLE(100,100),40,3:PAINT(100,100),2,3:PSET(5,5),3:PRESET(6,6):A=POINT(5,5):DRAW "C1BM50,50U10R10"
            50 OPEN "GRP:" FOR OUTPUT AS #1:PRESET(0,150):PRINT #1,"TEXT";CHR$(13);"MORE":CLOSE
            60 COPY(0,0)-(50,50) TO (100,100),0,XOR:COPY(0,0)-(31,31) TO B%:COPY B%,1 TO (150,100)
            70 SET PAGE 1,0:CLS:SET PAGE 0,0:SPRITE$(0)=STRING$(32,255):PUT SPRITE 0,(50,50),8,0
            80 COLOR SPRITE(0)=5:COLOR SPRITE$(0)=STRING$(16,4):PUT KANJI(100,20),&H3021,3
            90 NEXT
            100 FOR S=0 TO 4:SCREEN S:CLS:PRINT "A";S:VPOKE 1000,5:V=VPEEK(1000):NEXT
            110 FOR S=2 TO 4 STEP 2:SCREEN S:LINE(0,0)-(99,99),5:PAINT(50,10),6,5:NEXT
            120 SCREEN 0:WIDTH 80:KEY OFF:KEY ON:COLOR 15,4:PRINT "WIDE":CLS:WIDTH 40
            130 COLOR=(3,7,0,0):COLOR=RESTORE:COLOR=NEW:SET ADJUST(1,-1):SET ADJUST(0,0)
            140 GET DATE D$:GET TIME T$:SET TIME "12:34:56":SET DATE D$:GET TIME T$,A
            150 FOR I=1 TO 4:SET BEEP I,2:BEEP:NEXT:SET BEEP 1,4:SET SCREEN:SET PROMPT "Ok":SET TITLE "HI",1:SET TITLE ""
            160 FOR I=0 TO 24:V=VDP(I):NEXT:VDP(10)=VDP(10):V=VDP(-1):FOR I=0 TO 44:V=BASE(I):NEXT:BASE(5)=BASE(5)
            170 FOR I=8 TO 19:V=PAD(I):NEXT:SET VIDEO 0
            180 CALL MEMINI(20000):OPEN "MEM:A" FOR OUTPUT AS #1:FOR I=1 TO 99:PRINT #1,I;"LINE":NEXT:CLOSE
            190 OPEN "MEM:A" FOR INPUT AS #1:N=0
            200 IF NOT EOF(1) THEN LINE INPUT #1,L$:N=N+1:GOTO 200
            210 CLOSE:OPEN "MEM:B" FOR OUTPUT AS #1:PRINT #1,"X":CLOSE:OPEN "MEM:B" FOR APPEND AS #1:PRINT #1,"Y":CLOSE
            220 CALL MNAME("B" AS "C"):CALL MKILL("C"):CALL MFILES
            230 END
            500 E=ERR:F=ERL
            510 END

            """,
            options: new() { ["model"] = model, ["checkContracts"] = "stop" });

        SetBreakpoint(client, 23, 25);
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Continue(client);
        JsonObject stop = client.Event("stopped", TimeSpan.FromMinutes(6));
        stop["reason"]?.GetValue<string>().Should().Be("breakpoint", stop.ToJsonString());
        $"{Evaluate(client, "E")} {Evaluate(client, "F")}".Should().Be("0 0", "no statement fails");
        Evaluate(client, "N").Should().Be("99");
    }

    /// <summary>
    ///  A look at the program while the CPU has other memory in its place, or in its work area's, keeps the program's
    ///  breakpoints, in its file and in the machine's program.
    /// </summary>
    /// <param name="page">The page switched: 2 has the program, and 3 the work area.</param>
    /// <param name="inFile">Whether the breakpoint is in the file.</param>
    [TestMethod]
    [DataRow(2, true)]
    [DataRow(2, false)]
    [DataRow(3, true)]
    [DataRow(3, false)]
    public void ASwitchedOutProgramKeepsItsBreakpoints(int page, bool inFile) =>
        CheckSwitchedOutBreakpoint(page, inFile, setWhilePagedOut: false);

    /// <summary>
    ///  A breakpoint set while the program or work area is switched out binds when both are visible again.
    /// </summary>
    /// <param name="page">The page switched: 2 has the program, and 3 the work area.</param>
    /// <param name="inFile">Whether the breakpoint is in the file.</param>
    [TestMethod]
    [DataRow(2, true)]
    [DataRow(2, false)]
    [DataRow(3, true)]
    [DataRow(3, false)]
    public void BreakpointsSetWhileSwitchedOutBindOnReturn(int page, bool inFile) =>
        CheckSwitchedOutBreakpoint(page, inFile, setWhilePagedOut: true);

    /// <summary>
    ///  BASIC's cartridge startup leaves page 2 mapped to ROM; a matching source breakpoint binds there.
    /// </summary>
    /// <param name="model">The MSX model.</param>
    /// <param name="slot">The cartridge launch option for the slot to test.</param>
    [TestMethod]
    [DataRow("svi728", "cartridge")]
    [DataRow("nms8250", "cartridge2")]
    public void CartridgeProgramsBindSourceBreakpoints(string model, string slot)
    {
        const string text = "10 GOTO 10\n";
        File.WriteAllText(_program, text);
        BasicProgram? program = BasicSource.Analyze(text, BasicDialect.Msx).Parse.Program;
        Assert.IsNotNull(program);
        byte[] image = new byte[0x4000];
        image[0] = (byte)'A';
        image[1] = (byte)'B';
        image[8] = 0x10;
        image[9] = 0x80;
        // RunCartridgeProgram in Roms/Basic/Start.asm skips the byte at the header's TEXT address.
        program.ToImage(0x8011).CopyTo(image, 0x11);

        string cartridge = Path.ChangeExtension(_program, ".rom");
        File.WriteAllBytes(cartridge, image);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject options = new()
            {
                ["machine"] = DebugMachines.Msx,
                ["model"] = model,
                [slot] = cartridge,
                ["diskController"] = false,
                ["speed"] = "max",
                ["stopOnEntry"] = false
            };

            client.Request("launch", options);
            SetBreakpoint(client, 1);
            client.Request("configurationDone", []);

            Stop(client, "breakpoint");
            Frames(client).Should().Equal("10: GOTO 10");
        }
        finally
        {
            File.Delete(cartridge);
        }
    }

    private void CheckSwitchedOutBreakpoint(int page, bool inFile, bool setWhilePagedOut)
    {
        // DI, LD A,4, OUT (page),A, NOP, then the page's own segment, 1 or 0, back, EI and RET, in the page that stays.
        int routine = page == 2 ? 0xC000 : 0xB000;
        using DapTestClient client = Launch(
            $"""
            10 FOR I=0 TO 11:READ A:POKE &H{routine:X}+I,A:NEXT:DEFUSR=&H{routine:X}
            20 DATA 243,62,4,211,{0xFC + page},0,62,{3 - page},211,{0xFC + page},251,201
            30 A=USR(0)
            40 {(setWhilePagedOut ? "GOTO 40" : "END")}

            """,
            options: new() { ["model"] = "nms8250", ["diskController"] = false });

        client.Request("configurationDone", []);
        Stop(client, "entry");
        JsonObject document = client.Request("retro/basic/document", new() { ["base"] = "retrocore-basic://test/" });
        string? path = inFile ? _program : document.String("uri");
        JsonObject request = new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 4 })
        };

        if (!setWhilePagedOut) { client.Request("setBreakpoints", request); }

        client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{routine + 5:X4}" })
        });

        Continue(client);
        Stop(client, "instruction breakpoint");
        if (setWhilePagedOut)
        {
            client.Request("setBreakpoints", request)["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().BeFalse();
        }

        client.Request("setInstructionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal(setWhilePagedOut ? "40: GOTO 40" : "40: END");
    }

    private DapTestClient Launch(string text, bool stopOnEntry = true, JsonObject? options = null)
    {
        File.WriteAllText(_program, text);
        options ??= [];
        options["machine"] = DebugMachines.Msx;
        options["basic"] = _program;
        options["speed"] = "max";
        options["stopOnEntry"] = stopOnEntry;
        DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", options);
        return client;
    }

    private void Go(DapTestClient client, int line)
    {
        JsonObject targets = client.Request("gotoTargets", new()
        {
            ["source"] = new JsonObject { ["path"] = _program },
            ["line"] = line
        });

        int? target = (targets["targets"] as JsonArray)?.OfType<JsonObject>().First().Int("id");
        client.Request("goto", new() { ["threadId"] = BasicThread, ["targetId"] = target });
        Stop(client, "goto");
    }

    private void SetBreakpoint(DapTestClient client, params int[] lines)
    {
        JsonArray breakpoints = [];
        foreach (int line in lines) { breakpoints.Add((JsonNode)new JsonObject { ["line"] = line }); }
        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = _program },
            ["breakpoints"] = breakpoints
        });
    }

    private static void WaitFor(DapTestClient client, string text)
    {
        Stopwatch elapsed = Stopwatch.StartNew();
        while (!client.Request("retro/text", []).ToJsonString().Contains(text, StringComparison.Ordinal))
        {
            elapsed.Elapsed.Should().BeLessThan(TimeSpan.FromSeconds(30), "the screen shows {0}", text);
            Thread.Sleep(20);
        }
    }

    private static string[] Frames(DapTestClient client) =>
    [
        .. (client.Request("stackTrace", new() { ["threadId"] = BasicThread })["stackFrames"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Select(frame => frame.String("name") ?? "")
    ];

    private static int? Frame(DapTestClient client) =>
        (client.Request("stackTrace", new() { ["threadId"] = BasicThread })["stackFrames"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .First()
            .Int("id");

    // Every scope's variables of the top frame, as name=value.
    private static List<string> Scopes(DapTestClient client)
    {
        List<string> found = [];
        JsonArray scopes = client.Request("scopes", new() { ["frameId"] = Frame(client) })["scopes"] as JsonArray ?? [];
        foreach (JsonObject scope in scopes.OfType<JsonObject>())
        {
            JsonObject arguments = new() { ["variablesReference"] = scope.Int("variablesReference") };
            JsonArray variables = client.Request("variables", arguments)["variables"] as JsonArray ?? [];
            found.AddRange(variables.OfType<JsonObject>().Select(variable => string.Create(
                CultureInfo.InvariantCulture,
                $"{variable.String("name")}={variable.String("value")}")));
        }

        return found;
    }

    private static string? Evaluate(DapTestClient client, string expression) => client.Request("evaluate", new()
    {
        ["expression"] = expression,
        ["frameId"] = Frame(client),
        ["context"] = "watch"
    }).String("result");

    private static void Continue(DapTestClient client) =>
        client.Request("continue", new() { ["threadId"] = BasicThread });

    private static void Step(DapTestClient client, string command)
    {
        client.Request(command, new() { ["threadId"] = BasicThread });
        Stop(client, "step");
    }

    private static JsonObject Stop(DapTestClient client, string reason)
    {
        JsonObject stop = client.Event("stopped");
        stop.String("reason").Should().Be(reason, stop.ToJsonString());
        return stop;
    }
}
