* The QL's screen on the Mac's
*
* Every word of the QL's screen becomes a byte of the Mac's: in mode 4 a word
* is eight pixels, the green byte and the red byte, and in mode 8 it is four
* pixels of two Mac pixels each, green and flash in the first byte, red and
* blue in the second. A table of 64K, indexed by the word, gives the byte.
* The colours are grey levels made by a 2x2 dither, so there is a table for
* the even Mac lines and one for the odd ones. X is a lit pixel, white, which
* on the Mac is a bit that is clear:
*
*       level   even line   odd line
*       0       . .         . .         black
*       1       X .         . .         (mode 4: red; mode 8: blue, red)
*       2       X .         . X         (mode 4: green; mode 8: magenta, green)
*       3       X X         . X         (mode 8: cyan, yellow)
*       4       X X         X X         white
*
* In mode 8 the level of a pixel is 2G+R+B, and its two Mac pixels, left and
* right, come out of bit operations on the whole byte: on even lines left =
* G|R|B and right = G&(R|B), on odd lines left = G&R&B and right = G|(R&B).
* The flash bit is not shown. What these give is lit pixels: the tables hold
* their complement.
*
* The tables are indexed through a register pointing at their middle, so that
* the word, sign extended, reaches all of it: the byte for the word w is at
* w^$8000 from the start.
*
* At each vertical blanking a band of lines is compared with a shadow of the
* QL's screen, and those that changed are converted. A change of mode or of
* screen converts every line again. The QL's 256 lines go in the middle of
* the Mac's 342.

        xdef    hal_tabs,hal_scrin,hal_scr
        xref    hal_kcdraw

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

band     equ    32              lines looked at per vertical blanking
ql.llen  equ    128             bytes per QL screen line
mc..m256 equ    3               mode 8
mc..scrn equ    7               screen 1, at $28000

* Build the four tables
hal_tabs
        lea     cv_m4p0,a1
        move.b  #$aa,d5         green on even lines: level 2
        move.b  #$aa,d6         red on even lines: level 1
        bsr.s   mode4
        move.b  #$55,d5         green on odd lines
        moveq   #$00,d6         red on odd lines
        bsr.s   mode4
        lea     cv_m8p0,a1
        bsr.s   mode8even
        bra.s   mode8odd

* Mode 4: the byte is (R & (G|mr)) | (G & mg), for green mask mg in d5 and
* red mask mr in d6, into the table at a1
mode4
        move.b  #$80,d3         the green byte, from the middle of the table
        move.w  #255,d7
m4g
        move.b  d3,d4
        or.b    d6,d4           G|mr
        move.b  d3,d2
        and.b   d5,d2           G&mg
        moveq   #0,d1           the red byte, all 256 of it
m4r
        move.b  d1,d0
        and.b   d4,d0
        or.b    d2,d0
        not.b   d0              a Mac pixel that is set is black
        move.b  d0,(a1)+
        addq.b  #1,d1
        bne.s   m4r
        addq.b  #1,d3
        dbra    d7,m4g
        rts

* Mode 8, even lines: (g|r|b) | (g&(r|b))>>1
mode8even
        move.b  #$80,d3         the green and flash byte
        move.w  #255,d7
m8eg
        move.b  d3,d4
        and.b   #$aa,d4         g
        moveq   #0,d1           the red and blue byte
        move.w  #255,d6
m8er
        move.b  d1,d2
        and.b   #$aa,d2         r
        move.b  d1,d5
        add.b   d5,d5
        and.b   #$aa,d5         b
        or.b    d2,d5           r|b
        move.b  d5,d0
        or.b    d4,d0           g|r|b, left pixels
        and.b   d4,d5           g&(r|b)
        lsr.b   #1,d5           right pixels
        or.b    d5,d0
        not.b   d0
        move.b  d0,(a1)+
        addq.b  #1,d1
        dbra    d6,m8er
        addq.b  #1,d3
        dbra    d7,m8eg
        rts

* Mode 8, odd lines: (g&r&b) | (g|(r&b))>>1
mode8odd
        move.b  #$80,d3
        move.w  #255,d7
m8og
        move.b  d3,d4
        and.b   #$aa,d4         g
        moveq   #0,d1
        move.w  #255,d6
m8or
        move.b  d1,d2
        and.b   #$aa,d2         r
        move.b  d1,d5
        add.b   d5,d5
        and.b   #$aa,d5         b
        and.b   d2,d5           r&b
        move.b  d5,d0
        and.b   d4,d0           g&r&b, left pixels
        or.b    d4,d5           g|(r&b)
        lsr.b   #1,d5           right pixels
        or.b    d5,d0
        not.b   d0
        move.b  d0,(a1)+
        addq.b  #1,d1
        dbra    d6,m8or
        addq.b  #1,d3
        dbra    d7,m8og
        rts

* Start the refresh: everything is converted on the first passes
hal_scrin
        lea     hal_base,a0
        st      hv_mc(a0)       no mode yet, so the first look sees a change
        clr.w   hv_line(a0)
        rts

* A band of the screen, at a vertical blanking
* a0 -ip - hal_base
* d0-d7/a1-a6 destroyed
hal_scr
        tst.b   hv_kcap(a0)
        beq.s   noks
        tst.b   hv_kdraw(a0)    the keycaps diagram is over the screen
        beq.s   ksrts
        clr.b   hv_kdraw(a0)
        bra.l   hal_kcdraw
ksrts
        rts
noks
        move.b  mc_stat,d0
        cmp.b   hv_mc(a0),d0
        beq.s   same
        move.b  d0,hv_mc(a0)
        move.w  #256,hv_force(a0) mode or screen changed: all of it again
same
        move.l  #$20000,a5      the QL screen
        btst    #mc..scrn,d0
        beq.s   scr0
        move.l  #$28000,a5
scr0
        move.l  #cv_m4p0+$8000,a6 the tables, through their middle
        btst    #mc..m256,d0
        beq.s   mode4t
        move.l  #cv_m8p0+$8000,a6
mode4t
        moveq   #band-1,d7
bandlp
        move.w  hv_line(a0),d6
        move.w  d6,d0
        lsl.w   #7,d0           *ql.llen
        lea     0(a5,d0.w),a1   the QL line
        lea     ql_shad,a2
        add.w   d0,a2           its shadow
        tst.w   hv_force(a0)
        beq.s   compare
        subq.w  #1,hv_force(a0)
        bra.s   changed
compare
        move.l  a1,a3
        move.l  a2,a4
        moveq   #ql.llen/4-1,d1
cmplp
        cmpm.l  (a3)+,(a4)+
        dbne    d1,cmplp
        beq.s   next
changed
        move.l  a1,a3           copy the line to the shadow
        move.l  a2,a4
        moveq   #ql.llen/4-1,d1
cpylp
        move.l  (a3)+,(a4)+
        dbra    d1,cpylp
        move.w  d6,d0           and convert it
        add.w   #ql_ytop,d0
        move.l  a6,a4
        btst    #0,d0
        beq.s   even
        add.l   #$10000,a4      the odd lines' table
even
        lsl.w   #6,d0           *scr.llen
        lea     scr_main,a3
        add.w   d0,a3
        moveq   #ql.llen/16-1,d1
cvlp
        move.w  (a1)+,d0
        move.b  0(a4,d0.w),(a3)+
        move.w  (a1)+,d0
        move.b  0(a4,d0.w),(a3)+
        move.w  (a1)+,d0
        move.b  0(a4,d0.w),(a3)+
        move.w  (a1)+,d0
        move.b  0(a4,d0.w),(a3)+
        move.w  (a1)+,d0
        move.b  0(a4,d0.w),(a3)+
        move.w  (a1)+,d0
        move.b  0(a4,d0.w),(a3)+
        move.w  (a1)+,d0
        move.b  0(a4,d0.w),(a3)+
        move.w  (a1)+,d0
        move.b  0(a4,d0.w),(a3)+
        dbra    d1,cvlp
        addq.l  #1,hs_lines(a0)
next
        addq.b  #1,d6           the next line, round the 256
        move.w  d6,hv_line(a0)
        dbra    d7,bandlp
        rts

        end
