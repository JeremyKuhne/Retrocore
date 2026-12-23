// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Pascal;

namespace Retrocore.Tests;

/// <summary>
///  Reading the listings of the p-System's version IV.0: lines, headings and the words of variables. The programs are
///  the tests' own, as TI's Compiler (release 99/4 IV.0 C1a) lists them; the words are the ones its code uses.
/// </summary>
[TestClass]
public sealed class PSystemListingTests
{
    // Procedures, a segment procedure, a nested function, and parameters.
    private const string Sample = """
        Pascal Compiler IV.0 C1a-4                                                            Page   1


            1   0    0:d    1  (*$L WORK:HIL.LST.TEXT*)
            2   2    1:d    1  PROGRAM SAMPLE;
            3   2    1:d    1  CONST LIMIT = 3;
            4   2    1:d    1  TYPE NAME = STRING[8];
            5   2    1:d    1  VAR I, J: INTEGER;
            6   2    1:d    3      B: BOOLEAN;
            7   2    1:d    4      S: STRING[8];
            8   2    1:d    9      N: NAME;
            9   2    1:d   14
           10   2    1:d   14  SEGMENT PROCEDURE FAR(X: INTEGER);
           11   3    1:d    1  VAR Q: INTEGER;
           12   3    1:0    0  BEGIN
           13   3    1:1    0    Q := X * 2;
           14   3    1:1    4    WRITELN('FAR ', Q)
           15   3    1:0    0  END;
           16   3    1:0    0
           17   2    1:d    1  PROCEDURE SHOW(A, C: INTEGER; VAR R: INTEGER);
           18   2    2:d    1  VAR K, L: INTEGER;
           19   2    2:d    3
           20   2    2:d    3    FUNCTION TWICE(Z: INTEGER): INTEGER;
           21   2    3:0    0    BEGIN
           22   2    3:1    0      TWICE := Z + Z
           23   2    2:0    0    END;
           24   2    2:0    0
           25   2    2:0    0  BEGIN
           26   2    2:1    0    K := TWICE(A);
           27   2    2:1    5    L := K + C;
           28   2    2:1    9    R := L;
           29   2    2:1   12    WRITELN(S, L)
           30   2    1:0    0  END;
           31   2    1:0    0
           32   2    1:0    0  BEGIN
           33   2    1:1    0    S := 'HELLO';
           34   2    1:1    8    B := TRUE;
           35   2    1:1   11    FOR I := 1 TO LIMIT DO
           36   2    1:2   22      BEGIN
           37   2    1:3   22        SHOW(I, 10, J);
           38   2    1:3   28        IF B THEN FAR(J)
           39   2    1:2   32      END;
           40   2    1:1   40    REPEAT
           41   2    1:2   40      READLN(S);
           42   2    1:2   57      WRITELN('GOT ', S)
           43   2    1:1   88    UNTIL S = 'STOP'
           44   2     :0    0  END.

        End of Compilation.
        """;

    // FORWARD, headings of several lines, a procedure on one line, real numbers and structured parameters.
    private const string Headings = """
        Pascal Compiler IV.0 C1a-4                                                            Page   1


            1   0    0:d    1  (*$L WORK:ONE.LST.TEXT*)
            2   2    1:d    1  PROGRAM ONE;
            3   2    1:d    1  TYPE R = RECORD A, B: INTEGER END;
            4   2    1:d    1  VAR X, Y: REAL;
            5   2    1:d    9      C, D: CHAR;
            6   2    1:d   11      P: ^INTEGER;
            7   2    1:d   12      M: ARRAY[1..3] OF INTEGER;
            8   2    1:d   15      Z: INTEGER;
            9   2    1:d   16
           10   2    1:d   16  PROCEDURE LATER(A: INTEGER; B: REAL); FORWARD;
           11   2    1:d    1
           12   2    1:d    1  FUNCTION LONG(A: INTEGER;
           13   2    1:d                     B: CHAR;
           14   2    1:d                     VAR C: REAL): REAL;
           15   2    3:d    1  VAR T: REAL;
           16   2    3:d    5      U: INTEGER;
           17   2    3:0    0  BEGIN
           18   2    3:1    0    T := A;
           19   2    3:1    4    U := ORD(B);
           20   2    3:1    6    C := T;
           21   2    3:1   10    LONG := T + U
           22   2    1:0    0  END;
           23   2    1:0    0
           24   2    1:d    1  PROCEDURE LATER;
           25   2    1:d    1  (* A comment. *)
           26   2    2:d    1  VAR Q,
           27   2    2:d    1      W: INTEGER;
           28   2    2:0    0  BEGIN
           29   2    2:1    0    Q := A; W := Q;
           30   2    2:1    4    FOR Q := 1 TO W DO Z := Z + 1;
           31   2    2:1   22    X := B
           32   2    1:0    0  END;
           33   2    1:0    0
           34   2    1:0    0  PROCEDURE NONE; BEGIN Z := 1 END;
           35   2    1:0    0
           36   2    1:d    1  PROCEDURE STRS(S: STRING; T: R);
           37   2    5:0    0  BEGIN
           38   2    5:1   11    Z := LENGTH(S) + T.B
           39   2    1:0    0  END;
           40   2    1:0    0
           41   2    1:d    1  FUNCTION BOTH: INTEGER;
           42   2    6:d    1  VAR I: INTEGER;
           43   2    6:d    2    PROCEDURE INNER;
           44   2    7:0    0    BEGIN
           45   2    7:1    0      I := 2
           46   2    6:0    0    END;
           47   2    6:0    0  BEGIN
           48   2    6:1    0    INNER;
           49   2    6:1    2    BOTH := I
           50   2    1:0    0  END;
           51   2    1:0    0
           52   2    1:0    0  BEGIN
           53   2    1:1    0    Z := 0;
           54   2    1:1    3    LATER(3, 2.5);
           55   2    1:1    9    X := LONG(4, 'A', Y);
           56   2    1:1   23    NONE;
           57   2    1:1   25    Z := BOTH;


        Pascal Compiler IV.0 C1a-4                                                            Page   2


           58   2    1:1   30    M[2] := Z
           59   2     :0    0  END.

        End of Compilation.
        """;

    // A unit with a parameter in its INTERFACE, which the words after it are short by.
    private const string Unit = """
        Pascal Compiler IV.0 C1a-4                                                            Page   1


            1   0    0:d    1  (*$L WORK:TWO.LST.TEXT*)
            2   2    1:d    1  UNIT MINE;
            3   2    1:d    1  INTERFACE
            4   2    1:d    1    VAR SHARED: INTEGER;
            5   2    1:d    2    PROCEDURE PUB(X: INTEGER);
            6   2    1:d    1  IMPLEMENTATION
            7   2    1:d    1  VAR HIDDEN, H2: INTEGER;
            8   2    1:d    3  PROCEDURE PUB;
            9   2    2:0    0  BEGIN
           10   2    2:1    0    SHARED := X
           11   2    1:0    0  END;
           12   2    1:0    0  BEGIN
           13   2    1:1    0    HIDDEN := 5;
           14   2    1:1    3    ***;
           15   2    1:1    5    H2 := 6
           16   2     :0    0  END.

        End of Compilation.
        """;

    // Units inside a program, a record, and strings passed by value.
    private const string Inline = """
        Pascal Compiler IV.0 C1a-4                                                            Page   1


            1   0    0:d    1  (*$L WORK:THR.LST.TEXT*)
            2   2    1:d    1  PROGRAM THR;
            3   2    1:d    1
            4   2    1:d    1  UNIT INNER;
            5   2    1:d    1  INTERFACE
            6   2    1:d    1    VAR U1, U2: INTEGER;
            7   2    1:d    3    PROCEDURE BUMP(N: INTEGER);
            8   2    1:d    1  IMPLEMENTATION
            9   2    1:d    2    PROCEDURE BUMP;
           10   2    2:d    1    VAR K: INTEGER;
           11   2    2:0    0    BEGIN
           12   2    2:1    0      K := N;
           13   2    2:1    2      U2 := U1 + K
           14   2    1:0    0    END;
           15   2    1:0    0  BEGIN
           16   2    1:1    0    U1 := 3;
           17   2    1:1    3    ***;
           18   2    1:1    5    U1 := 0
           19   2    1:0    0  END;
           20   2    1:0    0
           21   2    1:d    1  USES INNER;
           22   2    1:d    0  TYPE PT = RECORD X, Y: INTEGER END;
           23   2    1:d    0  VAR A: INTEGER;
           24   2    1:d    1      REC: RECORD
           25   2    1:d    1        F, G: INTEGER;
           26   2    1:d    1        H: REAL
           27   2    1:d    1      END;
           28   2    1:d    7      Z: PT;
           29   2    1:d    9      LAST: INTEGER;
           30   2    1:d   10
           31   2    1:d   10  SEGMENT FUNCTION OVER(D: REAL): REAL;
           32   4    1:d    1  VAR T: REAL;
           33   4    1:d    5    PROCEDURE DEEP;
           34   4    2:0    0    BEGIN
           35   4    2:1    0      T := D
           36   4    1:0    0    END;
           37   4    1:0    0  BEGIN
           38   4    1:1    0    DEEP;
           39   4    1:1    2    OVER := T * 2.0
           40   4    1:0    0  END;
           41   4    1:0    0
           42   2    1:d    1  PROCEDURE TWOS(P: STRING; Q: STRING; W: INTEGER);
           43   2    2:d    1  VAR L: INTEGER;
           44   2    2:0    0  BEGIN
           45   2    2:1   11    L := LENGTH(P) + W;
           46   2    2:1   19    A := LENGTH(Q) + L
           47   2    1:0    0  END;
           48   2    1:0    0
           49   2    1:0    0  BEGIN
           50   2    1:1    0    LAST := 1;
           51   2    1:1    3    REC.F := 4;
           52   2    1:1    6    BUMP(5);
           53   2    1:1    9    TWOS('ONE', 'THREE', 7);
           54   2    1:1   22    REC.H := OVER(1.5);
           55   2    1:1   34    WRITELN(A, ' ', REC.H)
           56   2     :0    0  END.



        Pascal Compiler IV.0 C1a-4                                                            Page   2


        End of Compilation.
        """;

    // Two units, the second without code of its own, and a string's copy past a FOR's hidden limit.
    private const string Units = """
        Pascal Compiler IV.0 C1a-4                                                            Page   1


            1   0    0:d    1  (*$L WORK:FOU.LST.TEXT*)
            2   2    1:d    1  PROGRAM FOU;
            3   2    1:d    1
            4   2    1:d    1  UNIT A;
            5   2    1:d    1  INTERFACE
            6   2    1:d    1    VAR A1, A2: INTEGER;
            7   2    1:d    3  IMPLEMENTATION
            8   2    1:d    3    VAR A3: INTEGER;
            9   2    1:d    4        A4: INTEGER;
           10   2    1:0    0  BEGIN
           11   2    1:1    0    A3 := 1;
           12   2    1:1    3    A4 := 2;
           13   2    1:1    6    A1 := 3
           14   2    1:0    0  END;
           15   2    1:0    0
           16   2    1:0    0  UNIT B;
           17   2    1:0    0  INTERFACE
           18   2    1:0    0    USES A;
           19   2    1:0    0    VAR B1: INTEGER;
           20   2    1:0    0        B2: INTEGER;
           21   2    1:d    1    PROCEDURE Q;
           22   2    1:d    1  IMPLEMENTATION
           23   2    1:d    3    VAR B3: INTEGER;
           24   2    1:d    4        B4: INTEGER;
           25   2    1:d    5    SEGMENT PROCEDURE SP;
           26   4    1:0    0    BEGIN B3 := 1 END;
           27   2    1:d    1    PROCEDURE Q;
           28   2    2:d    1    VAR L1: STRING[5];
           29   2    2:0    0    BEGIN
           30   2    2:1    0      B4 := 2;
           31   2    2:1    3      B1 := 3;
           32   2    2:1    6      B2 := 4;
           33   2    2:1    9      SP
           34   2    1:0    0    END;
           35   2    1:0    0  END;
           36   2    1:0    0
           37   2    1:d    1  USES A, B;
           38   2    1:d    1  CONST C = 1;
           39   2    1:d    1  VAR V1: INTEGER;
           40   2    1:d    2      V2: INTEGER;
           41   2    1:d    3
           42   2    1:d    3  SEGMENT PROCEDURE S2(M: STRING);
           43   5    1:d    1  VAR Y: INTEGER;
           44   5    1:d    2      F: ARRAY[1..3] OF INTEGER;
           45   5    1:d    5    PROCEDURE IN1;
           46   5    2:0    0    BEGIN
           47   5    2:1    0      Y := 4
           48   5    1:0    0    END;
           49   5    1:0    0  BEGIN
           50   5    1:1    5    FOR Y := 1 TO LENGTH(M) DO V2 := Y;
           51   5    1:1   24    IN1
           52   5    1:0    0  END;
           53   5    1:0    0
           54   2    1:d    1  FUNCTION G(VAR T: STRING;
           55   2    1:d    2             N: INTEGER): INTEGER;
           56   2    2:0    0  BEGIN
           57   2    2:1    0    V1 := 5;


        Pascal Compiler IV.0 C1a-4                                                            Page   2


           58   2    2:1    3    G := LENGTH(T) + N
           59   2    1:0    0  END;
           60   2    1:0    0
           61   2    1:0    0  BEGIN
           62   2    1:1    0    V1 := 1;
           63   2    1:1    3    Q;
           64   2    1:1    5    S2('AB');
           65   2    1:1   12    V2 := V1
           66   2     :0    0  END.

        End of Compilation.
        """;

    // Lines with more than one part: headings with declarations or code, code that ends with its last statement or on
    // its first line, and an external procedure.
    private const string Lines = """
        Pascal Compiler IV.0 C1a-4                                                            Page   1


            1   0    0:d    1  (*$L WORK:FIV.LST.TEXT*)
            2   2    1:d    1  PROGRAM FIV;
            3   2    1:d    1
            4   2    1:d    1  UNIT A;
            5   2    1:d    1  INTERFACE
            6   2    1:d    1    VAR RECORDS,
            7   2    1:d    1        TOTAL: INTEGER;
            8   2    1:d    3        N: INTEGER;
            9   2    1:d    4    PROCEDURE X;
           10   2    1:d    1  IMPLEMENTATION
           11   2    1:d    4    PROCEDURE X;
           12   2    2:d    1    VAR I: INTEGER;
           13   2    1:0    0    BEGIN I := 1; TOTAL := I END;
           14   2    1:d    1    PROCEDURE Y; EXTERNAL;
           15   2    1:0    0  BEGIN
           16   2    1:1    0    N := 1 END;
           17   2    1:1    0
           18   2    1:d    1  USES A;
           19   2    1:d    1  VAR V: INTEGER;
           20   2    1:d    2
           21   2    1:d    2  SEGMENT PROCEDURE S(P: INTEGER);
           22   4    1:d    1  VAR Q: INTEGER;
           23   4    1:0    0  BEGIN
           24   4    1:1    0    Q := P;
           25   4    1:1    0    V := Q END;
           26   4    1:1    0
           27   2    1:d    1  PROCEDURE F(A1: INTEGER); FORWARD;
           28   2    3:0    0  PROCEDURE G; BEGIN
           29   2    3:1    0    V := 2
           30   2    1:0    0  END;
           31   2    4:d    1  PROCEDURE H(B: INTEGER); VAR J: INTEGER;
           32   2    4:d    2      K: INTEGER;
           33   2    4:0    0  BEGIN
           34   2    4:1    0    J := B; K := J
           35   2    1:0    0  END;
           36   2    1:d    1  PROCEDURE OUTER;
           37   2    6:0    0  PROCEDURE INNER; BEGIN
           38   2    6:1    0    V := 3
           39   2    5:0    0  END;
           40   2    5:0    0  BEGIN INNER
           41   2    1:0    0  END;
           42   2    1:d    1  PROCEDURE F;
           43   2    2:0    0  VAR L: INTEGER; BEGIN
           44   2    2:1    0    L := A1
           45   2    1:0    0  END;
           46   2    1:d    1  PROCEDURE LONG;
           47   2    7:0    0  BEGIN V := 1;
           48   2    7:1    3    V := 2;
           49   2    1:1    0    V := 3 END;
           50   2    1:d    1  FUNCTION R: INTEGER;
           51   2    1:0    0  BEGIN R := 1; END;
           52   2    1:0    0
           53   2    1:0    0  BEGIN
           54   2    1:1    0    V := 1; X; G; H(1); OUTER;
           55   2    1:1   12    F(2); LONG; V := R; S(1)
           56   2     :0    0  END.



        Pascal Compiler IV.0 C1a-4                                                            Page   2


        End of Compilation.
        """;

    // More on a line still, an INTERFACE that ends with an array, a process, and names with underscores.
    private const string Compact = """
        Pascal Compiler IV.0 C1a-4                                                            Page   1


            1   0    0:d    1  (*$L WORK:SIX.LST.TEXT*)
            2   2    1:d    1  PROGRAM MY_PROG; (* One. *)
            3   2    1:d    1
            4   2    1:d    1  UNIT U_N; INTERFACE
            5   2    1:d    1    VAR T: ARRAY[1..3] OF INTEGER;
            6   2    1:d    4    PROCEDURE X(P: INTEGER);
            7   2    1:d    1  IMPLEMENTATION
            8   2    1:d    3    VAR I: INTEGER;
            9   2    1:8    0    PROCEDURE X; BEGIN I := P END;
           10   2    3:0    0    PROCEDURE Z; BEGIN
           11   2    3:1    0      I := 2
           12   2    1:0    0    END; BEGIN
           13   2    1:1    0    I := 3
           14   2    1:0    0  END;
           15   2    1:0    0
           16   2    1:d    1  USES U_N; CONST C = 1; VAR V,
           17   2    1:d    1      FORWARDPTR: INTEGER;
           18   2    1:d    3      W: INTEGER;
           19   2    1:d    4
           20   2    1:d    4  SEGMENT PROCEDURE SE_G;
           21   4    1:d    1  VAR
           22   4    1:d    1    FORWARDLY: INTEGER;
           23   4    1:d    2    EXTRA: INTEGER;
           24   4    1:0    0  BEGIN
           25   4    1:1    0    EXTRA := 4;
           26   4    1:1    2    FORWARDLY := 5
           27   4    1:0    0  END;
           28   4    1:0    0
           29   2    1:d    1  PROCESS TASK(N: INTEGER);
           30   2    2:d    1  VAR K: INTEGER;
           31   2    2:0    0  BEGIN
           32   2    2:1    2    K := N;
           33   2    2:1    4    W := K
           34   2    1:0    0  END;
           35   2    1:0    0
           36   2    4:0    0  PROCEDURE OUTER; PROCEDURE INNER; BEGIN
           37   2    4:1    0    V := 3
           38   2    3:0    0  END; BEGIN INNER;
           39   2    3:1    2    W := 2
           40   2    1:d    1  END; PROCEDURE NEXT;
           41   2    5:d    1  VAR R: RECORD A: INTEGER;
           42   2    5:d    1      B: INTEGER END; S: INTEGER;
           43   2    5:0    0  BEGIN
           44   2    5:1    0    S := 1;
           45   2    5:1    2    R.B := 2
           46   2    1:0    0  END;
           47   2    1:0    0
           48   2    1:0    0  BEGIN
           49   2    1:1    0    V := 1;
           50   2    1:1    3    W := 2; X(1); OUTER; NEXT; SE_G
           51   2     :0    0  END.

        End of Compilation.
        """;

    /// <summary>
    ///  The Compiler's page heading, or its first line, tells its listings from Apple Pascal's.
    /// </summary>
    [TestMethod]
    public void ParseKnowsTheVersion()
    {
        Assert.IsTrue(PascalListing.Parse(Sample).IsPSystem);

        // {$P-} leaves the page's heading out.
        Assert.IsTrue(
            PascalListing.Parse("    1   0    0:d    1  (*$P-,L+*)\n    2   2    1:d    1  PROGRAM P;").IsPSystem);

        Assert.IsFalse(
            PascalListing.Parse("   1   1    1:D     1 (*$L+*)\n   2   1    1:D     1 PROGRAM P;").IsPSystem);
    }

    /// <summary>
    ///  A line with code has the place it starts at.
    /// </summary>
    /// <param name="line">The source line.</param>
    /// <param name="segment">Its segment.</param>
    /// <param name="procedure">Its procedure.</param>
    /// <param name="offset">Its offset from the procedure's entry.</param>
    [TestMethod]
    [DataRow(12, 3, 1, 0)]
    [DataRow(13, 3, 1, 0)]
    [DataRow(14, 3, 1, 4)]
    [DataRow(22, 2, 3, 0)]
    [DataRow(26, 2, 2, 0)]
    [DataRow(28, 2, 2, 9)]
    [DataRow(32, 2, 1, 0)]
    [DataRow(43, 2, 1, 88)]
    public void StatementFindsCode(int line, int segment, int procedure, int offset)
    {
        PascalListingLine? statement = PascalListing.Parse(Sample).Statement(line);
        Assert.AreEqual((segment, procedure, offset), (statement?.Segment, statement?.Procedure, statement?.Offset));
    }

    /// <summary>
    ///  Declarations, blank lines and a procedure's <c>END</c> have no code.
    /// </summary>
    /// <param name="line">The source line.</param>
    [TestMethod]
    [DataRow(5)]
    [DataRow(10)]
    [DataRow(15)]
    [DataRow(24)]
    [DataRow(30)]
    [DataRow(31)]
    [DataRow(44)]
    [DataRow(45)]
    public void StatementHasNoneWithoutCode(int line) => Assert.IsNull(PascalListing.Parse(Sample).Statement(line));

    /// <summary>
    ///  A p-code is in the last statement that starts at or before it.
    /// </summary>
    /// <param name="segment">Its segment.</param>
    /// <param name="procedure">Its procedure.</param>
    /// <param name="offset">Its offset from the procedure's entry.</param>
    /// <param name="line">The source line.</param>
    [TestMethod]
    [DataRow(2, 2, 5, 27)]
    [DataRow(2, 2, 13, 29)]
    [DataRow(2, 3, 0, 22)]
    [DataRow(2, 1, 0, 33)]
    [DataRow(2, 1, 90, 43)]
    [DataRow(3, 1, 3, 13)]
    public void LineAtFindsTheStatement(int segment, int procedure, int offset, int line) =>
        Assert.AreEqual(line, PascalListing.Parse(Sample).LineAt(segment, procedure, offset)?.Line);

    /// <summary>
    ///  A procedure's number is the first new one after its heading.
    /// </summary>
    [TestMethod]
    public void NamesAreTheHeadingsBeforeTheirNumbers()
    {
        PascalListing listing = PascalListing.Parse(Sample);
        Assert.AreEqual(2, listing.NumberOf("sample"));
        Assert.AreEqual(3, listing.NumberOf("FAR"));
        Assert.IsNull(listing.NumberOf("SHOW"));
        Assert.AreEqual("SAMPLE", listing.ProcedureName(2, 1));
        Assert.AreEqual("SHOW", listing.ProcedureName(2, 2));
        Assert.AreEqual("TWICE", listing.ProcedureName(2, 3));

        listing = PascalListing.Parse(Headings);
        string?[] names = [.. Enumerable.Range(1, 7).Select(number => listing.ProcedureName(2, number))];

        // The listing doesn't have the number of NONE, 4.
        Assert.AreSequenceEqual(["ONE", "LATER", "LONG", null, "STRS", "BOTH", "INNER"], names);
        Assert.IsNull(listing.Statement(34));
    }

    /// <summary>
    ///  Variables, parameters and results are at the words the compiled code uses.
    /// </summary>
    [TestMethod]
    public void VariablesHaveTheCodesWords()
    {
        PascalListing sample = PascalListing.Parse(Sample);
        AssertVariables(sample, 2, 1, "I 2/1, J 1/1, B 3/1, S 4/5, N 9/0");
        AssertVariables(sample, 3, 1, "X +1/1, Q 1/1");
        AssertVariables(sample, 2, 2, "R +1/1, C +2/1, A +3/1, K 2/1, L 1/1");
        AssertVariables(sample, 2, 3, "Z +1/1, TWICE +2/1");
        Assert.IsTrue(sample.Variables(2, 2)[0].Reference);

        PascalListing headings = PascalListing.Parse(Headings);
        AssertVariables(headings, 2, 1, "X 5/4, Y 1/4, C 10/1, D 9/1, P 11/1, M 12/0, Z 15/1");
        AssertVariables(headings, 2, 2, "B +1/4, A +5/1, Q 2/1, W 1/1");
        AssertVariables(headings, 2, 3, "C +1/1, B +2/1, A +3/1, LONG +4/4, T 1/4, U 5/1");
        Assert.AreEqual(4, headings.Variables(2, 3)[0].ValueWords);

        // R's size isn't known, but a string's copy before it is the last of the locals.
        AssertVariables(headings, 2, 5, "S +-40/41");
        AssertVariables(headings, 2, 6, "BOTH +1/1, I 1/1");
    }

    /// <summary>
    ///  Words after a heading in an <c>INTERFACE</c> are short by its parameters, and are put right.
    /// </summary>
    [TestMethod]
    public void VariablesAreRightPastAnInterface()
    {
        PascalListing listing = PascalListing.Parse(Unit);
        AssertVariables(listing, 2, 1, "SHARED 1/1, HIDDEN 3/1, H2 2/1");
        AssertVariables(listing, 2, 2, "X +1/1");
        Assert.AreEqual("PUB", listing.ProcedureName(2, 2));
        Assert.AreEqual("MINE", listing.SegmentName(2));
        Assert.AreEqual(5, listing.Statement(15)?.Offset);
    }

    /// <summary>
    ///  A unit inside a program has the program's numbers in the listing, and is told from it.
    /// </summary>
    [TestMethod]
    public void UnitsInAProgramHaveSegmentsOfTheirOwn()
    {
        PascalListing listing = PascalListing.Parse(Inline);
        int inner = listing.NumberOf("INNER") ?? 0;
        Assert.AreEqual(2, listing.NumberOf("THR"));
        Assert.AreNotEqual(2, inner);
        Assert.AreEqual("BUMP", listing.ProcedureName(inner, 2));
        Assert.AreEqual("TWOS", listing.ProcedureName(2, 2));
        Assert.AreEqual(inner, listing.Statement(13)?.Segment);
        Assert.AreEqual(inner, listing.Lines.Single(line => line.Line == 13).Segment);
        Assert.AreEqual(2, listing.Statement(45)?.Segment);
        AssertVariables(listing, inner, 1, "U1 2/1, U2 1/1");
        AssertVariables(listing, inner, 2, "N +1/1, K 1/1");
        AssertVariables(listing, 2, 1, "A 1/1, REC 2/0, Z 8/0, LAST 10/1");
        AssertVariables(listing, 2, 2, "P +-40/41, Q +-81/41, W +1/1, L 1/1");
        AssertVariables(listing, 4, 1, "D +1/4, OVER +5/4, T 1/4");
        Assert.AreEqual("DEEP", listing.ProcedureName(4, 2));
        Assert.AreSequenceEqual(listing.Variables(2, 1), listing.Globals(4));
        Assert.AreSequenceEqual(listing.Variables(inner, 1), listing.Globals(inner));
    }

    /// <summary>
    ///  A unit ends with its code, or without any with its <c>END</c>.
    /// </summary>
    [TestMethod]
    public void UnitsEndWithTheirCodeOrTheirEnd()
    {
        PascalListing listing = PascalListing.Parse(Units);
        int first = listing.NumberOf("A") ?? 0;
        int second = listing.NumberOf("B") ?? 0;
        int part = listing.NumberOf("SP") ?? 0;
        AssertVariables(listing, first, 1, "A1 2/1, A2 1/1, A3 3/1, A4 4/1");
        AssertVariables(listing, second, 1, "B1 1/1, B2 2/1, B3 3/1, B4 4/1");
        AssertVariables(listing, second, 2, "L1 1/3");
        AssertVariables(listing, 2, 1, "V1 1/1, V2 2/1");
        AssertVariables(listing, 5, 1, "M +-40/41, Y 1/1, F 2/0");
        AssertVariables(listing, 2, 2, "N +1/1, T +2/1, G +3/1");
        Assert.AreEqual(41, listing.Variables(2, 2)[1].ValueWords);
        Assert.AreSequenceEqual(listing.Variables(second, 1), listing.Globals(part));
        Assert.AreEqual(part, listing.Statement(26)?.Segment);
        Assert.AreEqual("S2", listing.SegmentName(5));
    }

    /// <summary>
    ///  A line shows the numbers at its end, which are not always those of what it starts with.
    /// </summary>
    [TestMethod]
    public void LinesWithMorePartsKeepTheirProcedures()
    {
        PascalListing listing = PascalListing.Parse(Lines);
        string?[] names = [.. Enumerable.Range(1, 8).Select(number => listing.ProcedureName(2, number))];
        Assert.AreSequenceEqual(["FIV", "F", "G", "H", "OUTER", "INNER", "LONG", null], names);

        // The unit's one-line block is X's; its own has its code after an external procedure.
        int unit = listing.NumberOf("A") ?? 0;
        AssertVariables(listing, unit, 1, "RECORDS 2/1, TOTAL 1/1, N 3/1");
        AssertVariables(listing, unit, 2, "I 1/1");
        AssertStatement(listing, 13, (unit, 2, 0));
        AssertStatement(listing, 15, (unit, 1, 0));

        // A block's last line doesn't say where its statement starts.
        Assert.IsNull(listing.Statement(16));
        Assert.IsNull(listing.Statement(25));
        Assert.IsNull(listing.Statement(49));
        AssertStatement(listing, 48, (2, 7, 3));
        AssertStatement(listing, 54, (2, 1, 0));

        // R's number, 8, isn't shown.
        Assert.IsNull(listing.Statement(51));
        AssertVariables(listing, 2, 1, "V 1/1");
        AssertVariables(listing, 4, 1, "P +1/1, Q 1/1");
        AssertVariables(listing, 2, 2, "A1 +1/1, L 1/1");
        AssertVariables(listing, 2, 3, "");
        AssertVariables(listing, 2, 4, "B +1/1, J 1/1, K 2/1");
        AssertStatement(listing, 28, (2, 3, 0));
        AssertStatement(listing, 40, (2, 5, 0));
        AssertStatement(listing, 43, (2, 2, 0));
    }

    /// <summary>
    ///  Headings, sections and code can start anywhere on a line.
    /// </summary>
    [TestMethod]
    public void PartsStartAnywhereOnALine()
    {
        PascalListing listing = PascalListing.Parse(Compact);
        int unit = listing.NumberOf("UN") ?? 0;
        Assert.AreEqual(2, listing.NumberOf("MYPROG"));
        Assert.AreEqual(4, listing.NumberOf("SEG"));
        string?[] names = [.. Enumerable.Range(1, 5).Select(number => listing.ProcedureName(2, number))];
        Assert.AreSequenceEqual(["MY_PROG", "TASK", "OUTER", "INNER", "NEXT"], names);

        // X's number, 2, isn't shown.
        names = [.. Enumerable.Range(1, 3).Select(number => listing.ProcedureName(unit, number))];
        Assert.AreSequenceEqual(["U_N", null, "Z"], names);
        AssertVariables(listing, unit, 1, "T 1/0, I 4/1");
        AssertVariables(listing, 2, 1, "V 2/1, FORWARDPTR 1/1, W 3/1");
        AssertVariables(listing, 4, 1, "FORWARDLY 1/1, EXTRA 2/1");
        AssertVariables(listing, 2, 2, "N +1/1, K 1/1");
        AssertVariables(listing, 2, 5, "R 1/0");
        AssertStatement(listing, 9, expected: null);
        AssertStatement(listing, 10, (unit, 3, 0));
        AssertStatement(listing, 12, (unit, 1, 0));
        AssertStatement(listing, 13, (unit, 1, 0));
        AssertStatement(listing, 32, (2, 2, 2));
        AssertStatement(listing, 36, (2, 4, 0));
        AssertStatement(listing, 38, (2, 3, 0));
        AssertStatement(listing, 39, (2, 3, 2));
        AssertStatement(listing, 40, expected: null);
        AssertStatement(listing, 45, (2, 5, 2));
        AssertStatement(listing, 50, (2, 1, 3));
    }

    /// <summary>
    ///  Words in comments and strings open and close nothing.
    /// </summary>
    [TestMethod]
    public void TextKeepsCommentsBlocksAndStringsApart()
    {
        PascalListing listing = PascalListing.Parse(
            """
                1   0    0:d    1  {$P-}
                2   2    1:d    1  PROGRAM P;
                3   2    1:d    1  VAR R: RECORD CASE BOOLEAN OF
                4   2    1:d    1           TRUE: (A: INTEGER) END;
                5   2    1:d    2      S: (* PROCEDURE NOT;
                6   2    1:d    2         END; *) STRING[3];
                7   2    1:0    0  BEGIN
                8   2    1:1    0    S := 'END';
                9   2    1:1    9    CASE S[1] OF
               10   2    1:2   14      'E': S := '{'
               11   2    1:1   30    END; { BEGIN
               12   2    1:1   30    END }
               13   2     :0    0  END.
            """);

        AssertVariables(listing, 2, 1, "R 1/0, S 2/2");
        Assert.AreEqual(9, listing.LineAt(2, 1, 12)?.Line);
        Assert.AreEqual(2, listing.Statement(11)?.Segment);
    }

    private static void AssertStatement(
        PascalListing listing,
        int line,
        (int Segment, int Procedure, int Offset)? expected)
    {
        PascalListingLine? statement = listing.Statement(line);
        Assert.AreEqual(expected, statement is null ? null : (statement.Segment, statement.Procedure, statement.Offset));
    }

    // Each variable as its name, its word, with + for one past or at the end of the locals, and its size.
    private static void AssertVariables(PascalListing listing, int segment, int procedure, string expected) =>
        Assert.AreEqual(
            expected,
            string.Join(
                ", ",
                listing.Variables(segment, procedure)
                    .Select(variable =>
                        $"{variable.Name} {(variable.IsArgument ? "+" : "")}{variable.Word}/{variable.Words}")));
}
