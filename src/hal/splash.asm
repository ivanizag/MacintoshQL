* The splash screen: what MacintoshQL is, while it loads
*
* Drawn on the Mac's screen, white between black bars (clrscr), as soon as the
* hardware layer starts, and left there while it reads the microdrives and
* builds the conversion tables. It is drawn within the QL's 256 lines, so
* that the QL's screen covers all of it once Minerva runs. The characters
* are the QL's, from hal_font, each pixel a block of the line's scale.

        xdef    hal_splash
        xref    hal_font

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

ch.w     equ    6               pixels a character takes across, at scale 1
ch.rows  equ    9               rows of a character in hal_font

* The lines: the Mac line at the top, the scale, the text, a 0; centred
splash
        dc.w    ql_ytop+50,4
        dc.b    'Macintosh QL',0
        ds.w    0
        dc.w    ql_ytop+92,2
        include 'dev7_mql_inc_version'  the version, made by the Makefile
        ds.w    0
        dc.w    ql_ytop+120,2
        dc.b    'Run QL software on a Macintosh Plus,',0
        ds.w    0
        dc.w    ql_ytop+142,2
        dc.b    'based on the Minerva ROM',0
        ds.w    0
        dc.w    ql_ytop+200,2
        dc.b    'https://github.com/ivanizag/MacintoshQL',0
        ds.w    0
        dc.w    -1

* Draw the splash screen
* d0-d7/a0-a3 destroyed
hal_splash
        lea     splash(pc),a3
line
        move.w  (a3)+,d6        the line's top
        bmi.s   splrts
        move.w  (a3)+,d5        its scale
        move.l  a3,a0
        moveq   #-1,d0
len
        addq.w  #1,d0
        tst.b   (a0)+
        bne.s   len
        mulu    #ch.w,d0
        mulu    d5,d0
        move.w  #scr.llen*8,d7  the screen's width
        sub.w   d0,d7
        lsr.w   #1,d7           the left of the line, centred
char
        moveq   #0,d0
        move.b  (a3)+,d0
        beq.s   endln
        sub.w   #$20,d0
        mulu    #ch.rows,d0
        lea     hal_font+2,a2   past the first character and the count
        add.w   d0,a2           the character's rows
        moveq   #0,d4           the row
row
        move.b  (a2)+,d3
        add.b   d3,d3           bit 7 is not a pixel
        moveq   #0,d2           the pixel across
pixel
        add.b   d3,d3
        bcc.s   nopix
        move.w  d2,d0
        mulu    d5,d0
        add.w   d7,d0
        move.w  d4,d1
        mulu    d5,d1
        add.w   d6,d1
        bsr.s   block
nopix
        addq.w  #1,d2
        cmp.w   #5,d2
        bcs.s   pixel
        addq.w  #1,d4
        cmp.w   #ch.rows,d4
        bcs.s   row
        move.w  #ch.w,d0
        mulu    d5,d0
        add.w   d0,d7           the next character
        bra.s   char
endln
        move.l  a3,d0           on to the next word
        addq.l  #1,d0
        and.w   #-2,d0
        move.l  d0,a3
        bra.s   line
splrts
        rts

* A block of d5 by d5 black pixels, its top left at x d0, y d1
block
        movem.l d0-d4/d6-d7/a1,-(sp)
        move.w  d5,d3
        subq.w  #1,d3
blky
        lea     scr_main,a1
        move.w  d1,d4
        lsl.w   #6,d4           *scr.llen
        add.w   d4,a1
        move.w  d5,d4
        subq.w  #1,d4
        move.w  d0,d2
blkx
        move.w  d2,d7
        lsr.w   #3,d7           the byte
        move.w  d2,d6
        not.w   d6              its bit, 7 for the leftmost pixel
        bset    d6,0(a1,d7.w)
        addq.w  #1,d2
        dbra    d4,blkx
        addq.w  #1,d1
        dbra    d3,blky
        movem.l (sp)+,d0-d4/d6-d7/a1
        rts

        end
