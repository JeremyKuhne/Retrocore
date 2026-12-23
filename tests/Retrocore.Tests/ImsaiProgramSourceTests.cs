// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Imsai;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native sources for IMSAI's programs in memory, and the faults of theirs that the sources tell of.
/// </summary>
/// <remarks>
///  <para>
///   Digests pin the builds. They are compared with z80pack's copies when <c>RETROCORE_IMSAI_ROMS</c>'s folder has them.
///  </para>
/// </remarks>
[TestClass]
public sealed class ImsaiProgramSourceTests
{
    private static readonly Dictionary<ImsaiProgram, (string Hex, string Digest)> s_programs = new()
    {
        [ImsaiProgram.SelfContained] = ("scs1.hex", "5218CC943BAD02CCEFEB1F16BBE28FC0F3304D066C49754BAB3E5F243DD84BE3"),
        [ImsaiProgram.Basic4K] = ("basic4k.hex", "4F88B50F1934EA26B0D9FDAC0A1DD34F530F29E17F31B8FBD8294C5F572E5397"),
        [ImsaiProgram.Basic8K] = ("basic8k.hex", "BB77A2174361AA211A0F52AC1DFD43C6124B5E7B5EF7B3B2E1BE1A1435836DF1"),
        [ImsaiProgram.Basic9K] = ("basic9k.hex", "69F80539133B87B4D3A16B01D3C159E01D7AAB95BE93E0F42578D4C1BCC10955")
    };

    // The names that IMSAI's listing of SCS-1 defines, with their values.
    private const string SelfContainedSymbols = """
        ABUF=107E ACH1=275 ACHK=263 ACO1=75A ACO2=7DB ADDS=1074 ADE1=204 ADEC=201 ADR=57B AERR=108E AHE1=21E AHEX=21B
        AHS1=232 ALAB=C47 ALP1=B77 ALPS=B75 AOU1=6D2 AOU2=6CC AOUT=6C5 APNT=1072 AREA=10A0 ASBL=B94 ASC1=BC4 ASC2=BD4
        ASC3=BEC ASC4=BF6 ASC5=C18 ASC7=C38 ASCN=B97 ASCR=D ASM1=68C ASM2=6B9 ASM3=67A ASM4=66E ASPC=1092 ASSM=65E
        ASTO=8EE ASUB=C3E AVAL=C28 B1=CDE B2=CEE B3=CFF BBUF=108A BID1=2B4 BIN1=299 BINAD=7FD BIND=2A3 BINH=286
        BL1=D54 BL2=D5F BL3=D68 BLK1=25D BMES=D88 BOFP=1029 BREAK=CD2 BRKP=D2E BRT=100C BSPA=BF CHAR=C7 CHOT=240
        CL2=D29 CLBL=D19 CLER=E1 CLRB=D14 CO1=5A7 CO2=5AD COM0=5A2 COM1=5B5 COMM=12B COMS=13C COND=91B COP1=A62
        COPC=A50 CR=97 CRLF=10E CTAB=2BE DAT1=790 DAT2=7F1 DAT2A=7F4 DCNT=108F DEL=B2 DEL1=5FB DEL2=618 DEL3=636
        DEL4=640 DEL5=641 DELL=5E7 DELP=1072 DONE=1BF DOUT=251 DUM1=30E DUMP=308 DUMS=30B EASS=901 EEND=2F EMES=466
        EMES1=46B EMES2=470 ENT1=48F ENTR=476 ENTS=483 EO1=574 EOF=573 EOFP=102B EOR=67 EQU1=775 EQU2=7FA EQUL=503
        EQUS=780 ERAR=CA8 ERO1=CB9 ERRD=CC7 ERRL=CC2 ERRM=C9F ERRO=CAD ERRR=C81 ERRS=C8A ERRU=C95 ERRV=C9A ETRA=17A
        EXEC=121 FAST=3E6 FBUF=1076 FEET=3F8 FEF=107D FELEN=D FI1=55A FI2=56C FIL30=3B0 FIL35=3B2 FILE=33E FILE0=1024
        FILTB=1031 FIN1=552 FIND=54C FINE=3C9 FOCNT=107D FOOD=3E3 FOOL=404 FOOT=3C3 FOUL=3C5 FOUT=3B9 FREAD=107B
        FSE10=421 FSE15=444 FSE20=44E FSEA=418 HCON=1074 HOLD=1000 HOTB=24A HOUT=23A IBUF=10C7 IN8=F6 INCA=15F
        INIT2=56 INIT3=61 INITA=40 INK=E9 INSP=1072 INSR=4FA LCHK=735 LESS=518 LF=113 LICK=4C1 LINE=4B5 LIST=5D0
        LIST0=5D6 LLAB=5 LMOV=580 LODM=592 MAXFIL=6 MAXL=102D MESS=460 MLAB=705 MORE=52B MOV23=382 MPNT=8BF NBR=8
        NCHR=1095 NCOM=B NEXT=88 NMLEN=5 NOLA=1098 NOR1=5C3 NORM=5BD NOV1=64F NOVR=649 NUM1=C77 NUM2=C7B NUMS=C63
        NXT1=BA1 NXT2=BAB OBUF=10B2 OCN1=AF5 OCN2=AF8 OCNT=AE1 OERR=B06 OIND=109E OK=10A OP1=A81 OP2=A84 OP4=ADC
        OP5=ADF OPAD=ADB OPC=71E OPC2=A89 OPC3=AA5 OPCD=A65 OPRD=109A OPRI=109C ORG1=760 ORG2=80C OTAB=927 OUT8=103
        P1=D9C PABL=7AD PAG1=335 PAGE=322 PAS1=6DC PAS2=793 PASI=1094 PNTR=1096 PROC=D8F PSEU=B0E PSU1=744 PSU2=7C8
        READ=80 RES1=788 RES2=7E1 RES21=7ED RMOV=589 ROOM=378 RTAB=B60 SBL1=910 SBL2=914 SBLK=90D SCNT=108E SCRN=27A
        SEAR=153 SEN1=C5D SEND=C53 SEOF=4F2 SIGN=1099 SLA1=B44 SLA2=B5A SLA3=B5D SLAB=B20 SSTR=C0F STOM=59A SWAP=390
        SWAPS=38B SWCH=FF SYMT=111A TABA=1090 TEMP=109D TEST=363 TTI=2 TTO=2 TTS=3 TTYDA=2 TTYTR=1 TY31=855 TY32=858
        TY41=881 TY55=8A0 TY56=8AD TY6=8DE TYP1=82D TYP2=831 TYP3=844 TYP4=863 TYP5=898 TYP6=8CE TYS6=8E1 VAL1=189
        VAL2=1A4 VAL3=1B4 VAL4=1B6 VAL5=1C4 VALC=173 VCHK=300 WHA1=45D WHAT=45A ZBU1=16C ZBUF=166 ZERO=53B
        """;

    // The names that the source of 4K BASIC defines, with their values.
    private const string Basic4KSymbols = """
        ABS=A04 ABSLI=F6F ADDR1=1057 ADDR2=1059 ADDR3=105B ALPHA=EE4 BASIC=0 BEGPR=111D COLUM=1063 COMP2=E66 CONTI=49
        CONTO=E44 CONTX=1A3 COPYD=E60 COPYH=E57 CR1=D8B CRLF=DB9 DAERR=E81 DASTM=1068 DATAB=1118 DATAL=F87 DATAN=4FC
        DATAP=1116 DATOK=526 DELAY=DCA DIVSW=1039 EDIT1=A8 EDIT2=B9 EDIT3=D9 EDIT4=E5 EDIT5=F2 EDIT6=107 EDIT7=113
        EDITX=ED ENDLI=FD0 ERROR=F41 ERRXR=FE7 EV0=C52 EV1=C55 EV10=D0F EV11=D3A EV2=C65 EV3=C80 EV5=CB0 EV6=CCF
        EV7=CE8 EV9=CEF EVAL=C4F EXEC=123 EXPR=AEF EXPRS=1052 FACC=102A FADD=6D2 FADD1=762 FADD3=6F3 FADD4=6FE
        FADD6=723 FADD7=725 FADD9=732 FADDJ=D21 FADDT=9D8 FADX1=749 FADX2=76A FADXT=9D9 FDIV=8D0 FDIV1=986 FDIV3=8FE
        FDIV5=916 FDIV7=918 FDIVJ=D36 FDIX1=936 FDIX2=97E FEXP=9AC FEXP1=9B2 FIN=544 FIN12=5B6 FIN13=5B7 FIN14=5BC
        FIN15=5D8 FIN16=5EF FIN17=5F0 FIN18=5F4 FIN19=5F7 FIN2=55D FIN20=605 FIN3=55F FIN4=564 FIN5=577 FIN6=581
        FIN7=58C FIN8=58E FIN9=59E FINDL=52 FMUL=7E2 FMUL1=808 FMUL5=830 FMUL6=83F FMUL7=84A FMUL8=84D FMUL9=855
        FMULJ=D2F FMUX1=864 FMUX2=87D FMUX3=8B1 FMUX4=88A FMUX5=8C0 FNOR1=7A5 FNOR2=7AC FNORM=790 FOERR=E85 FOR=2BA
        FOREQ=347 FORLI=F8E FORLP=334 FORN1=39C FORNE=106E FORNO=340 FORPO=31E FORST=2F9 FORTA=324 FORXE=312 FOUT=607
        FOUT1=614 FOUT2=625 FOUT3=62E FOUT4=651 FOUT5=655 FOUT6=66E FOUT7=672 FOUT8=675 FOUT9=68D FOVUN=98F FOVUX=998
        FOX1=698 FOX2=6AC FOX3=699 FOX4=6A5 FOX5=6BA FOX6=6C4 FROUN=8BA FSHFT=9E4 FSHFX=9F4 FSUB=7CB FSUBJ=D28
        FSUBT=9B4 FSUX1=9B5 FSUX2=9C4 FSUX3=9CD FTEMP=102E FTEST=99E GENRN=83 GETCH=E32 GETCM=8D GOSUB=1F3 GOSUX=F9B
        GOTO=1FC GOTO1=202 GOTO2=21E GOTOL=FBD GTEMP=EC4 IF=3A4 IFEQ=3B9 IFGT=3C1 IFLIT=F7B IFLT=3CB IFNOT=3F1
        IFNTX=3FF IFREL=3B0 IMED=159 IMMD=1A2 IMMED=10D0 IN1=4BC IN2=4D7 INDX=105F INPUT=4B2 INPUX=FA9 INSOP=C1C
        INT=A1D INT2=A2B INT3=A39 INTLI=FB3 IOBUF=1002 JMPTB=F7B LDALP=B17 LDDTN=BAA LDDTP=BB7 LDF=B07 LDFN=B41
        LDFN1=B47 LDFNC=B97 LDNUM=B04 LDRND=B8E LDVR1=B2E LET=41A LETLI=FC4 LINE=106A LINEO=E19 LIST=1D3 LISTL=F5F
        LISTX=1D6 LNEXT=36E LOOKD=AFE LOOKO=BD2 LOUT=E1C MEMEN=5F NEG=AC7 NEWLI=F63 NEXT=42F NEXTL=F94 NEXTS=190
        NEXTZ=4AB NOJMP=1C1 NOSTP=2FC NOTBS=DF0 NOTCO=537 NOTCR=DD5 NOTDO=19C NOTDT=51C NOTSC=13C NULLI=1000 NUMER=EED
        NUMXR=EEE NXEQ=456 NXERR=E89 NXLP=442 NXNE=44D NXTNE=48F NXTPO=488 NXTZR=493 ONE=FEF OP1=BF9 OP1L1=C00
        OP1L2=C14 OP1L3=C18 OP2=C2C OP2A=C33 OP3=C41 ORIGS=1042 OUT1=DF7 OUT2=E06 OUT4=E15 OUTSW=1061 OVERR=E71
        PACK=E8D PARCT=1054 PK1=E96 PK3=EAA PR1=237 PR2=240 PR3=246 PR4=257 PR5=261 PR6=266 PR7=287 PR8=2AD PRINT=233
        PRINX=FB1 PRNXT=24C PROGE=111A PROMP=10CF PRSW=1056 RAM=1000 READ=4EB READL=F80 READY=8D REIN=D61 REL=1038
        REMLI=FD6 RETLI=FA3 RETUR=226 RIGHT=EF6 RND=AD1 RNDLI=F6B RNDNU=1064 RNDX=FFB RST1=8 RST2=10 RST3=18 RST4=20
        RST5=28 RST6=30 RST7=38 RST7A=46 RTERR=E7D RUN=186 RUNIT=16D RUNLI=F67 RUNSW=1062 SADR=EDC SCH1=F04 SCH2=F19
        SCH3=F1D SCH4=F22 SEARC=EFD SGN=A0D SGNLI=F77 SNERR=E79 SPCTR=1055 SQR=A47 SQRGO=AC2 SQRGX=AC5 SQRLI=F73
        SQRLP=A5E SQRX=104E SQUI2=EBB SQUIS=EBB STACK=106C STEPL=FDD STERR=E75 STMT=105D STOPL=FCA TABEN=1CD TABLO=1AC
        TBEND=2B4 TBLP=291 TBLP2=298 TBON=29D TBSPA=2A2 TERMI=D59 TERMO=DF4 TESTI=D9D TESTO=DA5 THENL=FE2 THREE=FF7
        TOLIT=FBF TOUT1=DAD TOUT2=DB7 TREAD=D73 TRUE=410 TST2S=104A TSTCH=E2D TSTSQ=1046 TTY=2 TVAR1=103A TVAR2=103E
        TWO=FF3 ULERR=E6D VAR=F2F ZEROM=E4F
        """;

    // The names that the source of 8K BASIC defines, with their values.
    private const string Basic8KSymbols = """
        ABS=BC7 ADDR1=2252 ADDR2=2254 ADDR3=2256 ALPHA=1B21 ARG=1C74 ARGNU=1C83 ASCII=D9A ATN=AD4 ATN1=AE3 ATNCO=1DD2
        BASIC=0 BEGPR=2296 BINFL=1C89 BZERO=2000 CERCE=110B CHA1=953 CHA2=968 CHA3=998 CHANG=92A CHRFN=D8F CKERR=1C23
        CMACT=226B COLUM=2276 COMP1=13 COMP2=1A79 COMP3=1A7D COMP4=1A7E COMP5=1A81 COMP6=1A8E CONC2=D3C CONC3=D44
        CONC4=D4C CONC5=D62 CONC6=D76 CONCA=D26 CONTI=2EE COPYD=1C4D COPYH=1C58 COS=AB3 CPY4D=1C4B CPY4H=1C56 CR1=1939
        CRLF=195A CVERR=1C1F DAERR=1C17 DATAB=2291 DATAL=1E9B DATAP=228F DEFLI=1F1E DEXP=2275 DIM=9B1 DIM1=9CF DIM2=A01
        DIM3=A0C DIM4=A17 DIMSW=2072 DV8=12BC ECHO=19B1 ED7A=13D ED7B=146 EDIT1=E8 EDIT2=FD EDIT3=103 EDIT5=114
        EDIT6=129 EDIT7=135 EDIT8=10F EDM1=139D EDM2A=13AC EDM3=13B0 EDM4=13C4 EDSW=2076 ELOOP=B9D EM=FE ENDIT=1CB
        ENDLI=2272 ENDXP=114B EOL=1A94 EOL1=1AA3 ERRMS=1E3C ERROR=1C31 EV1=11C0 EV10=12F9 EV11=1352 EV1A=11C8 EV2=11D0
        EV2A=11F0 EV3=1207 EV3A=1228 EV4=124C EV4A=1260 EV4B=126B EV5=1278 EV6=1296 EV7=12B2 EV9=12C7 EVAL=11BA
        EVCOM=1377 EVLD=1383 EVLD1=1394 EVNEG=1363 EVPS=A8B EVPS1=A95 EVPS2=A9C EXEC=164 EXEC1=174 EXP=B6A EXP1=B84
        EXPCO=1E1E EXPR=F80 EXPRS=2250 EZERO=2077 FACC=2258 FACDE=1F35 FAD1=18F1 FADD=1637 FADD3=1656 FADD4=1663
        FADD6=1686 FADD7=1688 FADD9=1694 FADDA=16BC FADDJ=131B FADDT=18F0 FADT3=18EE FALSE=20B FATAL=F7 FBIN=1C66
        FBIN1=1C71 FDE1=1F4A FDE2=1F57 FDEC=D1A FDIV=179B FDIV3=17BA FDIV5=17D0 FDIV6=17EA FDIV7=17F0 FDIV8=17FE
        FEXP=18DC FIN=142E FIN2=143E FIN3=1464 FIN4=146C FIN5=146E FIN6=147B FIN7=1480 FIN8=1488 FIN8A=14A0 FIN9=14A2
        FINB=14BE FIND=14E5 FIND0=14E8 FIND1=1F61 FIND2=1F7B FIND3=1F83 FMTEN=14D5 FMUL=1718 FMUL5=1742 FMUL6=174E
        FMUL7=1754 FMUL8=176A FMUL9=1770 FN=EB1 FN2=EF3 FN3=F11 FN4=F19 FNARG=226C FND3=CAA FNEG1=16CA FNEG2=16D1
        FNL=103E FNL3=1056 FNLIT=1F21 FNMOD=2288 FNORM=16DD FNRM1=16EF FNRM2=16F9 FNRM3=1705 FOR=3E5 FOR1=42A FOR2=42E
        FOR4=452 FOR5=45E FOR6=46E FOR7=47A FOR8=481 FOR9=4B2 FORA=4E0 FORNE=2000 FOUT=14F0 FOUT0=1501 FOUT2=150B
        FOUT3=151C FOUT4=1527 FOUT5=1537 FOUT6=153D FOUT7=1560 FOUT9=1570 FOUTA=157F FOUTB=1582 FOUTC=1587 FOUTD=158C
        FOUTH=1599 FOUTI=15B0 FOUTJ=15B4 FOUTK=15D3 FOUTL=15D6 FOUTM=15D9 FOUTN=15F1 FOUTO=15FC FOUTP=15FD FOUTQ=1609
        FOUTR=1611 FOUTS=161F FOUTT=1629 FOUTU=155D FOUTV=1516 FOV1=187D FOVUN=1871 FREE=1A0 FSB1=18E4 FSHFT=18FB
        FSUB=170C FSUBT=18E3 FTEMP=225C FTEST=18CE FUNC0=101B FUNC4=1036 FUNCT=1C98 GETCH=1A3F GETCM=C9 GETS1=181D
        GETS2=182E GETS3=182F GETS4=183F GETS5=1841 GETS8=184F GETS9=186C GETST=180D GOSBL=1EAF GOSU1=343 GOSUB=33A
        GOTO=2F6 GOTO2=306 GOTOL=1ED0 GTEMP=1B00 HALFP=1DD6 HDR1=1E8 HDRTL=1E6 IF1=507 IF2=50B IF3=50F IF4=518 IF5=520
        IF6=52A IF8=562 IF9=570 IFF=5A8 IFG=5B1 IFH=5BA IFI=5C2 IFJ=5D0 IFK=5D6 IFL=5DD IFM=5E7 IFN=5EC IFSTM=4E9
        IFTYP=2226 ILSW=2074 IMMED=207C INDX=2223 INIT1=81 INIT2=92 INIT3=9F INP=D0A INPL=7A5 INPL1=7C7 INPL2=7D3
        INPU1=733 INPU2=73E INPU3=742 INPU4=74D INPU5=760 INPU6=761 INPU7=775 INPU8=788 INPU9=78D INPUA=79C INPUB=796
        INPUT=721 INS=1181 INS1=1182 INST1=E5B INST2=E60 INST3=E67 INST5=E83 INST6=E87 INST8=E92 INST9=EA3 INSTA=EAC
        INSTR=E51 INT=BE2 INT2=BF0 INT3=BFF INT4=C09 INT5=C0F IOBUF=20CE IRAM=151 JMPTB=1E4C JUMP=1FD4 KEY=1DC KEYL=1E79
        LDALP=FAF LDDTN=1091 LDDTP=10A5 LDF=F9F LDFN=FF4 LDFN1=FFA LDFNC=107F LDNUM=F9C LDPI=1075 LDRND=1063 LDV=FDE
        LDV1=FC6 LDV2=FD3 LDV2A=13D7 LEFT=E05 LENFN=D89 LET=5F1 LET1=60C LET2=626 LET2A=631 LET3=63D LET4=64B LET5=657
        LET6=664 LET7=679 LET8=686 LET9=689 LINE=2289 LINEH=224D LINEL=224B LINEN=2077 LINEO=1A09 LIST=262 LIST1=292
        LIST2=295 LIST4=2B5 LIST5=2C5 LIST6=2CF LIST7=2D5 LIST8=2E5 LIT1=10BF LIT2=10E3 LIT3=10FF LITST=10B9 LLINE=1D84
        LN=B13 LN0=B2C LN1=B38 LN2=B3D LN2C=1DAE LN2E=1E0A LNC=1E22 LNCO=1E06 LOCAT=1F5E LOG=B61 LOOKD=F95 LOOKO=111D
        LOUT=1A14 MDSGN=177F MID0=E21 MID1=E2F MID2=E3C MID3=E40 MID4=E48 MIDFN=E17 MULTI=2274 NEG=C7A NEGON=1DAA
        NEW=188 NEW0=193 NEW1=198 NEXT=692 NEXT1=6A8 NEXT2=6B3 NEXT3=6BC NEXT5=6F7 NEXT6=6FB NEXT7=6EF NEXTL=1EA8
        NOTBS=19A6 NOTCH=19A6 NOTCO=1983 NOTCR=1975 NOTEO=1AAD NOTZ1=1A22 NOTZ2=1A32 NRNDX=1D6B NS=228E NULLI=1DEC
        NUM1=DB2 NUMEN=1B30 NUMER=1B2A NUMFN=DA7 NXERR=1C1B ON=8B5 ON3=8DB ON3A=8DC ON4=8EF ON5=8F9 ON6=8FD ON7=909
        ON8=912 ON9=91D ONE=1DEA OP1=1158 OP2=1197 OP3=11AC OP4=11B7 OPLP1=1163 OPLP2=1167 OT1=19BD OT2=19CC OT4=19DB
        OUTA=2220 OUTP=84A OUTSW=2073 OVERR=1C27 PACK=1AB5 PARCT=2268 PAUZ=1968 PCHOF=1D62 PEEK=1FAB PI=1DA2 PILIT=1D97
        PK1=1ABD PK3=1AD1 POKE=1FB6 POS=D20 POWER=1323 PRCNT=1A6D PRIN2=38B PRIN4=356 PRIN5=396 PRIN6=39F PRIN7=389
        PRIN8=3AA PRIN9=3AD PRINA=3B3 PRINB=3CA PRINC=3D3 PRINT=355 PRLIN=1BF1 PROGE=2293 PROMP=224F PRSW=228D
        QTRPI=1DA6 RAM=2000 RANDO=89F RDY=C3 RDYM=C0 READ=7E1 READ1=7F0 READ2=80B READ3=81B READ4=820 READ5=82C
        READ6=833 READ7=843 READ8=844 READY=1E26 REDIM=A1D REDM1=A33 REIN=1907 REL=2225 RESTO=316 RETUR=322 RIGHT=E0E
        RND=C84 RND1=C96 RND2=C9C RND4=CB9 RND5=CC5 RND6=CCD RND7=D01 RNDLI=1CB4 RNDP=1D65 RNDS=227D RNDSW=2287
        RNDX=2277 RNDY=2279 RNDZ=227B RSSGN=1791 RST1=8 RST2=10 RST3=18 RST4=20 RST4A=3B RST4B=44 RST5=28 RST6=30
        RTERR=1C13 RUN=20B RUN1=21B RUN2=225 RUN3=237 RUN4=238 RUN7=24F RUNCM=1F4 RUNSW=2075 SADR=1B19 SAVE=255
        SCH0=1B3C SCH1=1B3F SCH2=1B61 SCH3=1B65 SCH4=1B7D SCH5=1B81 SCH6=1B8F SCH7=1BA3 SCH8=1BB8 SCH9=1BC4 SEARC=1B34
        SEEK=1F86 SEEK1=1F86 SEEK2=1F99 SEEK3=1FA9 SGN=BD0 SGN1=BD6 SIN=A41 SIN1=A49 SIN3A=A78 SINCO=1DE6 SKP2Z=1AF9
        SKPP=10A1 SNERR=1C0F SPAC1=DE9 SPACE=DE1 SPCTR=2269 SQC1=1DB2 SQC2=1DB6 SQC3=1DBA SQR=C27 SQR1=C64 SQUI2=1AED
        SQUIS=1AE2 STACK=228B STEPL=1D8D STERR=1C0B STMT=2270 STOP=872 STOPM=1E2D STR11=DFE STRFN=DF1 STRIN=2120
        SUB1=1898 SUB2=18A3 SUB3=18AD SUB4=18BC SUBSC=1885 SVSGN=1789 TABLI=1D89 TABST=19DF TAN=ABC TAPE=1BE TAPES=2071
        TBLP=19EE TBLP2=19F5 TBON=19FA TBSPA=19FF TEMP1=222F TEMP2=2233 TEMP3=2237 TEMP4=223B TEMP5=223F TEMP6=2243
        TEMP7=2247 TEN=1D9E TERMI=1904 TERMM=19BD TERMO=19B5 TEST1=1950 TESTO=194F THENL=1D92 TOLIT=1ED2 TREAD=191D
        TRNDS=2285 TRNDX=227F TRNDY=2281 TRNDZ=2283 TRUE=581 TSTC1=1A5E TSTCC=1A3A TSTEL=1AA8 TTY=2 TVAR1=2227
        TVAR2=222B TWO=1D9A ULERR=1C03 UNERR=1C2C VAL=DBA VAL1=DC6 VAL2=DCF VAR=1BC9 VAR2=1BDE VAR3=1BE9 VERS=1D78
        WHATL=1D73 XEQ=1F9 XSQR=1348 Z1=1A28 Z2=1A38 ZEROM=1C5E ZMERR=1C07
        """;

    // Those that it defines for 9K BASIC alone, and a few that all move with it.
    private const string Basic9KSymbols = """
        BEGPR=2696 BELL=217A BLANK=2139 CASC=3 CASD=0 CASI=20A7 CASO=20CE CFLAG=4 CKSUM=20D6 CLOAD=2182 CSAVE=210A
        ERITE=2179 FIX=1FF2 FIX1=201B FIX2=202B FIX3=2067 FIX4=2073 FIX4A=2074 FIX5=2080 FNAME=2130 JMPTB=1E7C
        NCHAR=20BA NULL1=2182 NULLS=2186 NULS=2113 NXTR=21B6 NXTRC=215B PEEK=21E2 PROGE=2693 PROTC=A9 RAM=2400
        RBOUT=1DB0 RECI=20DF RECI1=20EC RECO=20AD RITE=216F SENSE=20DA SWCH=FF SYNC=2196 SYNCS=2123 WATCH=2096
        """;

    /// <summary>
    ///  Each source builds its program byte for byte.
    /// </summary>
    /// <param name="program">The program.</param>
    [TestMethod]
    [DataRow(ImsaiProgram.SelfContained)]
    [DataRow(ImsaiProgram.Basic4K)]
    [DataRow(ImsaiProgram.Basic8K)]
    [DataRow(ImsaiProgram.Basic9K)]
    public void SourceMatchesTheProgram(ImsaiProgram program) =>
        Convert.ToHexString(SHA256.HashData(ImsaiSdkModules.AssembleProgram(program).Sections[0].Bytes.Span))
            .Should().Be(s_programs[program].Digest);

    /// <summary>
    ///  With z80pack's copy, the build compares byte for byte, naming the record that differs; inconclusive without it.
    /// </summary>
    /// <param name="program">The program.</param>
    [TestMethod]
    [DataRow(ImsaiProgram.SelfContained)]
    [DataRow(ImsaiProgram.Basic4K)]
    [DataRow(ImsaiProgram.Basic8K)]
    [DataRow(ImsaiProgram.Basic9K)]
    public void SourceComparesWithTheCopy(ImsaiProgram program)
    {
        string name = s_programs[program].Hex;
        string? path = ImsaiTestFiles.Rom(name);
        if (path is null) { Assert.Inconclusive($"Set RETROCORE_IMSAI_ROMS to the folder with {name}."); }
        ReadOnlyMemory<byte> built = ImsaiSdkModules.AssembleProgram(program).Sections[0].Bytes;
        int end = 0;
        foreach (string line in File.ReadLines(path).Where(line => line.StartsWith(':')))
        {
            // The length, the address, the type and the data, with a checksum after them.
            byte[] record = Convert.FromHexString(line.Trim()[1..]);
            if (record[3] != 0) { continue; }
            int address = (record[1] << 8) | record[2];
            byte[] data = record[4..^1];
            built.Slice(address, data.Length).ToArray().Should().Equal(data, $"the record at ${address:X4}");
            end = Math.Max(end, address + data.Length);
        }

        end.Should().Be(built.Length);
    }

    /// <summary>
    ///  Each name in SCS-1's listing still reaches its value.
    /// </summary>
    [TestMethod]
    public void SelfContainedNamesKeepTheirValues() =>
        NamesKeepTheirValues(ImsaiProgram.SelfContained, SelfContainedSymbols, 286);

    /// <summary>
    ///  SCS-1's <c>BREK</c> without an address goes on past its table while it clears it, and clears the directory of
    ///  files, as the source says of <c>BreakPointCommands::ClearAll</c>.
    /// </summary>
    [TestMethod]
    public void ClearingBreakPointsLosesTheFiles()
    {
        ImsaiMachine machine = StartSelfContained(out StringBuilder output);
        Type(machine, "FILE /TEST/ 3000");
        Type(machine, "FILES");
        output.ToString().Should().Contain("TEST  3000  3000");
        Type(machine, "BREK");
        output.Clear();
        Type(machine, "FILES");
        output.ToString().Should().NotContain("TEST");
    }

    /// <summary>
    ///  Deleting SCS-1's last line gets the highest line number wrong when the line left has 7 characters after its
    ///  number and isn't alone: a line typed after it is then lost. With more characters it is right.
    /// </summary>
    /// <param name="text">The line left.</param>
    /// <param name="kept">Whether the next line goes into the file.</param>
    [TestMethod]
    [DataRow("0010  MOV A,B", true)]
    [DataRow("0010  RST 1", false)]
    public void DeletingTheLastLineMistakesTheHighest(string text, bool kept)
    {
        ImsaiMachine machine = StartSelfContained(out StringBuilder output);
        Type(machine, "FILE /TEST/ 3000");
        Type(machine, "0005  NOP");
        Type(machine, text);
        Type(machine, "0020  HLT");
        Type(machine, "DELT 20");
        Type(machine, "0015  NOP");
        output.Clear();
        Type(machine, "LIST");
        Lines(output).Should().Contain(text);
        Lines(output).Contains("0015  NOP").Should().Be(kept);
    }

    /// <summary>
    ///  SCS-1 assembles a file into memory, stops its program at a break point, and goes on from it.
    /// </summary>
    [TestMethod]
    public void AssemblesAndStopsAtABreakPoint()
    {
        ImsaiMachine machine = StartSelfContained(out StringBuilder output);
        Type(machine, "FILE /TEST/ 3000");
        Type(machine, "0010 BEGIN MVI A,COUNT+1");
        Type(machine, "0020  LXI H,5678H");
        Type(machine, "0030 STOP NOP");
        Type(machine, "0040  RET");
        Type(machine, "0050 COUNT EQU 41H");
        output.Clear();
        Type(machine, "ASSM 4000");
        Lines(output).Should().Contain("4000 3E42     0010 BEGIN MVI A,COUNT+1");
        Peek(machine, 0x4000, 7).Should().Equal(0x3E, 0x42, 0x21, 0x78, 0x56, 0x00, 0xC9);
        Type(machine, "BREK 4005");
        machine.Bus.Peek(0x4005).Should().Be(0xCF);
        output.Clear();
        Type(machine, "EXEC 4000");
        Lines(output).Should().Contain("4005 BREAK");
        machine.Bus.Peek(0x4005).Should().Be(0);
        machine.Bus.Peek(0x1001).Should().Be(0x42, "A is saved");
        Peek(machine, 0x1008, 4).Should().Equal([0x78, 0x56, 0x05, 0x40], "HL and the program counter are saved");
        output.Clear();
        Type(machine, "PROC");
        output.ToString().Should().NotContain("WHAT").And.NotContain("BREAK");
        Type(machine, "DUMP 4000");
        Lines(output).Should().Contain("3E");
    }

    /// <summary>
    ///  A wrong label moves the addresses that SCS-1's second pass lists three too low, and not its bytes. A line that is
    ///  a number alone assembles the line before it again.
    /// </summary>
    [TestMethod]
    public void ListedAddressesFollowAWrongLabel()
    {
        ImsaiMachine machine = StartSelfContained(out StringBuilder output);
        Type(machine, "FILE /TEST/ 3000");
        Type(machine, "0010 $X NOP");
        Type(machine, "0020  HLT");
        Type(machine, "0030");
        output.Clear();
        Type(machine, "ASSM 4000");
        string[] lines = Lines(output);
        lines.Should().Contain("L 4000 000000   0010 $X NOP");
        lines.Should().Contain("4000 76       0020  HLT");
        lines.Should().Contain("4001 76       0030");
        Peek(machine, 0x4000, 5).Should().Equal(0, 0, 0, 0x76, 0x76);
    }

    /// <summary>
    ///  Each name in the source of 4K BASIC still reaches its value.
    /// </summary>
    [TestMethod]
    public void Basic4KNamesKeepTheirValues() =>
        NamesKeepTheirValues(ImsaiProgram.Basic4K, Basic4KSymbols, 339);

    /// <summary>
    ///  Each name in the source of 8K BASIC still reaches its value, in 9K BASIC too.
    /// </summary>
    [TestMethod]
    public void Basic8KNamesKeepTheirValues()
    {
        NamesKeepTheirValues(ImsaiProgram.Basic8K, Basic8KSymbols, 616);
        NamesKeepTheirValues(ImsaiProgram.Basic9K, Basic9KSymbols, 41);
    }

    /// <summary>
    ///  4K BASIC's programs with the faults that its source tells of do what it says, not what BASIC's manual would have.
    /// </summary>
    /// <param name="program">The program, with bars between its lines.</param>
    /// <param name="expected">What it prints, with bars between the lines.</param>
    [TestMethod]
    [DataRow("10 PRINT 8/4*2|20 PRINT 9-4-3", "1|2", DisplayName = "* and / work from the right")]
    [DataRow("10 GOTO 20|110 STOP|120 PRINT 7", "7", DisplayName = "GOTO takes a later line's last two digits")]
    [DataRow("10 GOTO 30|120 PRINT 7", "UL ERR @ 0010", DisplayName = "GOTO finds no line")]
    [DataRow("10 GOSUB 40|20 PRINT 5|30 STOP|40 FOR I=1 TO 2|50 NEXT I|60 RETURN", "RT ERR @ 0060", DisplayName = "RETURN after a loop")]
    [DataRow("10 GOSUB 40|20 PRINT 5|30 STOP|40 PRINT 4|60 RETURN", "4|5", DisplayName = "RETURN without one")]
    [DataRow("10 FOR I=1 TO 2|20 FOR I1=1 TO 2|30 NEXT I1|40 NEXT I", "NX ERR @ 0040", DisplayName = "I1 takes I's loop")]
    [DataRow("10 FOR I=1 TO 2|20 FOR J=1 TO 2|30 NEXT J|40 NEXT I|50 PRINT I", "2", DisplayName = "J doesn't")]
    [DataRow("10 END|20 PRINT 6", "6", DisplayName = "END goes on")]
    [DataRow("10 IF 2==1 THEN 30|20 STOP|30 PRINT 8", "8", DisplayName = "== is >")]
    [DataRow("10 PRINT .0123456|20 PRINT .123456", ".012345|.123456", DisplayName = "The sixth digit is lost")]
    [DataRow("10 PRINT INT(-1.5)", "-1", DisplayName = "INT drops the fraction")]
    public void Basic4KKeepsItsFaults(string program, string expected)
    {
        ImsaiMachine machine = StartBasic(ImsaiProgram.Basic4K, out StringBuilder output);
        foreach (string line in program.Split('|')) { Type(machine, line); }
        output.Clear();
        Type(machine, "RUN");
        Lines(output).Skip(1).Should().Equal(expected.Split('|'));
    }

    /// <summary>
    ///  Each loop that ends in 4K BASIC leaves two bytes on the stack, which grows down over the first variables.
    /// </summary>
    /// <param name="times">The times that the inner loop is run.</param>
    /// <param name="kept">Whether the variables outlive it.</param>
    [TestMethod]
    [DataRow(20, true)]
    [DataRow(60, false)]
    public void Basic4KsLoopsFillTheStack(int times, bool kept)
    {
        ImsaiMachine machine = StartBasic(ImsaiProgram.Basic4K, out StringBuilder output);
        Type(machine, "10 A=123");
        Type(machine, $"20 FOR I=1 TO {times}");
        Type(machine, "30 FOR J=1 TO 2");
        Type(machine, "40 NEXT J");
        Type(machine, "50 NEXT I");
        Type(machine, "60 PRINT A");
        output.Clear();
        Type(machine, "RUN");
        machine.Run(20 * ImsaiTiming.ClockHertz);
        Lines(output).Contains("123").Should().Be(kept);
    }

    /// <summary>
    ///  4K BASIC mistakes the address of the 26th variable, which ends in $01, for a function's code when a + follows it.
    /// </summary>
    [TestMethod]
    public void Basic4KCannotAddToThe26thVariable()
    {
        ImsaiMachine machine = StartBasic(ImsaiProgram.Basic4K, out StringBuilder output);
        for (char name = 'A'; name <= 'Z'; name++) { Type(machine, $"{name}=2"); }
        output.Clear();
        Type(machine, "PRINT Y+1");
        Lines(output).Should().Contain("3");
        output.Clear();
        Type(machine, "PRINT Z+1");
        Lines(output).Should().NotContain("3");
    }

    /// <summary>
    ///  A line typed after a program that ends at a page's first byte hangs 4K BASIC.
    /// </summary>
    /// <param name="filler">What makes the program end there or a byte after it.</param>
    /// <param name="hangs">Whether BASIC hangs.</param>
    [TestMethod]
    [DataRow("123", true)]
    [DataRow("1234", false)]
    public void Basic4KHangsAtAPage(string filler, bool hangs)
    {
        ImsaiMachine machine = StartBasic(ImsaiProgram.Basic4K, out StringBuilder output);
        for (int line = 10; line <= 60; line += 10) { Type(machine, $"{line} REM{new string('X', 28)}"); }
        Type(machine, $"70 REM{filler}");
        Type(machine, "80 REM");
        output.Clear();
        Type(machine, "PRINT 5");
        Lines(output).Contains("5").Should().Be(!hangs);
    }

    /// <summary>
    ///  A comma goes on to 4K BASIC's next tab stop, though what counts the spaces is written before each.
    /// </summary>
    [TestMethod]
    public void Basic4KReachesItsTabStops()
    {
        ImsaiMachine machine = StartBasic(ImsaiProgram.Basic4K, out StringBuilder output);
        output.Clear();
        Type(machine, "PRINT 1,2");
        output.ToString().Should().Contain($" 1{new string(' ', 13)}2 ");
    }

    /// <summary>
    ///  8K BASIC's programs do what its source says of them, faults and all.
    /// </summary>
    /// <param name="program">The program, with bars between its lines.</param>
    /// <param name="expected">What it prints, with bars between the lines.</param>
    [TestMethod]
    [DataRow("10 PRINT 8/4*2|20 PRINT 2^3^2|30 PRINT -2^2|40 PRINT 2+3*4-1", "4|63.9995|-3.99999|13", DisplayName = "Operators bind from the left")]
    [DataRow("10 PRINT RIGHT$('ABCD',3)|20 PRINT CHR$(16640)", "CD|A", DisplayName = "RIGHT$ takes a place, and CHR$ a high byte")]
    [DataRow("10 PRINT INT(-1.5)|20 PRINT INT(-.25)", "-2|0", DisplayName = "INT gives 0 for a small negative number")]
    [DataRow("10 PRINT EXP(1)|20 PRINT EXP(50)<1", "2.71827|1.52364E-17 SN ERROR IN LINE 20", DisplayName = "A relation is no value")]
    [DataRow("10 PRINT EXP(42.9)|20 PRINT EXP(43)|30 PRINT EXP(50)", "4.27789E+18|OV ERROR IN LINE 20|2.36390E+18|1.52364E-17", DisplayName = "EXP is wrong from 2^62 on")]
    [DataRow("10 FOR I=2 TO 1|20 PRINT I|30 NEXT I|40 PRINT 7", "7", DisplayName = "A loop that isn't run")]
    [DataRow("10 FOR I1=2 TO 1|20 PRINT I1|30 NEXT I1|40 PRINT 7", "NX ERROR IN LINE 10", DisplayName = "NEXT I1 isn't found")]
    [DataRow("10 FOR I=2 TO 1:PRINT 5|20 PRINT I|30 NEXT I|40 PRINT 7", "5|7", DisplayName = "The FOR's line goes on")]
    [DataRow("10 GOSUB 40|20 PRINT 5|30 END|40 FOR I=1 TO 2|50 NEXT I|60 RETURN", "5", DisplayName = "RETURN after a loop")]
    [DataRow("10 IF 2==1 THEN 30|20 END|30 PRINT 8", "8", DisplayName = "== is >")]
    [DataRow("10 PRINT PEEK(-1)*0|20 PRINT 7", "OV ERROR IN LINE 10|0|7", DisplayName = "An overflow goes on")]
    [DataRow("10 ON 3 GOTO 20,30|20 PRINT 2|30 PRINT 3", "SN ERROR IN LINE 10", DisplayName = "ON past its list")]
    [DataRow("10 DIM A(2,1)|20 A(1,1)=5|30 PRINT A(1,1)+A(2,0)|40 A(1,2)=1", "5|SN ERROR IN LINE 40", DisplayName = "Rows and columns")]
    [DataRow("10 FOR I=1 TO 2|20 REM|30 NEXT I:PRINT 7", "SN ERROR IN LINE 10", DisplayName = "NEXT with a colon")]
    [DataRow("10 PRINT 16777215;16777217;16777220", "1.67772E+07  1  1.67772E+07", DisplayName = "24 bits")]
    [DataRow("10 PRINT INSTR(1,'ABC','C');INSTR(4,'ABC','C');INSTR(5,'ABC','C')", "3  0  0", DisplayName = "INSTR")]
    [DataRow("10 DEF FNA(X)=X*X+Y|20 Y=1|30 PRINT FNA(FNA(2))", "26", DisplayName = "A function of the program's")]
    [DataRow("10 PRINT 999999|20 PRINT 1000000|30 PRINT .01|40 PRINT .009", "999999|1.00000E+06|.01|9.00000E-03", DisplayName = "Exponents")]
    [DataRow("10 READ A,B$|20 PRINT B$;A|30 READ A|40 DATA 3,XY Z", "XYZ 3|DA ERROR IN LINE 30", DisplayName = "DATA")]
    public void Basic8KDoesWhatItsSourceSays(string program, string expected)
    {
        ImsaiMachine machine = StartBasic(ImsaiProgram.Basic8K, out StringBuilder output);
        foreach (string line in program.Split('|')) { Type(machine, line); }
        output.Clear();
        Type(machine, "RUN");
        for (int second = 0; second < 5 && !output.ToString().EndsWith(':'); second++)
        {
            machine.Run(ImsaiTiming.ClockHertz);
        }

        Lines(output).Should().Equal(["RUN", .. expected.Split('|'), "READY", ":"]);
    }

    /// <summary>
    ///  A line that 8K BASIC puts in at a page's first byte, with 256 bytes or more after it, goes in 256 bytes too far.
    /// </summary>
    /// <param name="filler">What makes the line's place a page's first byte, or the one after it.</param>
    /// <param name="kept">Whether the line is listed.</param>
    [TestMethod]
    [DataRow(0, false)]
    [DataRow(1, true)]
    public void Basic8KMisplacesALineAtAPage(int filler, bool kept)
    {
        ImsaiMachine machine = StartBasic(ImsaiProgram.Basic8K, out StringBuilder output);
        IReadOnlyDictionary<string, long> names = ImsaiSdkModules.AssembleProgram(ImsaiProgram.Basic8K).SymbolsWithHistoricalNames;
        int end = (int)names["BEGPR"];
        int page = (end + 0x120) & 0xFF00;

        // A line is 5 bytes and its text, the space before the text included.
        for (int number = 10; end < page; number += 10)
        {
            int left = page - end;
            int text = left <= 60 ? left - 5 : 40;
            Type(machine, $"{number} !{new string('X', text - 1 + (left <= 60 ? filler : 0))}");
            end += text + 5;
        }

        for (int number = 1000; number < 1010; number++) { Type(machine, $"{number} !{new string('Y', 40)}"); }
        Type(machine, "900 !HERE");
        output.Clear();
        Type(machine, "LIST 900");
        machine.Run(2 * ImsaiTiming.ClockHertz);
        Lines(output).Contains("900 !HERE").Should().Be(kept);
    }

    /// <summary>
    ///  9K BASIC's <c>EDIT</c> replaces a text in a line.
    /// </summary>
    [TestMethod]
    public void Basic9KEditsALine()
    {
        ImsaiMachine machine = StartBasic(ImsaiProgram.Basic9K, out StringBuilder output);
        Type(machine, "10 PRINT 5+6");
        Type(machine, "20 PRINT 7");
        Type(machine, "EDIT 10 /5+/3*");
        output.Clear();
        Type(machine, "LIST");
        Lines(output).Should().ContainInOrder("10 PRINT 3*6", "20 PRINT 7");
        output.Clear();
        Type(machine, "EDIT 10 /9/8");
        output.ToString().Should().Contain("DA ERROR");
    }

    private static byte[] Peek(ImsaiMachine machine, int address, int count) =>
        [.. Enumerable.Range(address, count).Select(at => machine.Bus.Peek((ushort)at))];

    private static void NamesKeepTheirValues(ImsaiProgram program, string symbols, int count)
    {
        IReadOnlyDictionary<string, long> names = ImsaiSdkModules.AssembleProgram(program).SymbolsWithHistoricalNames;
        string[] entries = symbols.Split((char[])[' ', '\r', '\n'], StringSplitOptions.RemoveEmptyEntries);
        entries.Length.Should().Be(count);
        foreach (string entry in entries)
        {
            string[] parts = entry.Split('=');
            names.Should().ContainKey(parts[0]);
            names[parts[0]].Should().Be(long.Parse(parts[1], NumberStyles.HexNumber, CultureInfo.InvariantCulture), parts[0]);
        }
    }

    private static ImsaiMachine StartSelfContained(out StringBuilder output) =>
        ImsaiSoftwareTests.Start(ImsaiSdkModules.AssembleProgram(ImsaiProgram.SelfContained).Sections[0].Bytes.Span, out output);

    private static ImsaiMachine StartBasic(ImsaiProgram program, out StringBuilder output)
    {
        ImsaiMachine machine = ImsaiSoftwareTests.Start(
            ImsaiSdkModules.AssembleProgram(program).Sections[0].Bytes.Span,
            out output);

        Type(machine, "NEW");
        return machine;
    }

    private static void Type(ImsaiMachine machine, string line) => ImsaiSoftwareTests.Type(machine, line);

    private static string[] Lines(StringBuilder output) => ImsaiSoftwareTests.Lines(output);
}
