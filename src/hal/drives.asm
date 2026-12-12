* The drives: what is in each of the eight, and the shelf of cartridges on the
* disk, drawn over the QL's screen, to change what is in the drives
*
* The keypad's 7 shows it and takes it away (kbd.asm), as its 0 does the
* keycaps diagram; the QL goes on running behind it. Two columns, the drives
* and the shelf, one of them chosen: the arrows up and down move in it, Tab
* or the arrows across go to the other. On the shelf 1 to 8 put the
* cartridge chosen into that drive and Return into the drive chosen; Del
* takes a cartridge out, the chosen drive's, or the drive's that has the
* cartridge chosen on the shelf. A place of the shelf with no cartridge
* gives a blank one, for FORMAT. A drive that is running is not changed.
* The keypad's 1 to 4, F1 to F4, restart the QL as that key does at its start
* screen, which then boots the cartridge in mdv1_; not while a drive runs.
* A cartridge the QL has written to says so on the shelf: changed, for
* tools/mqlhd.py to take back. A drive with a cartridge the disk has no
* place for, formatted with the shelf full, shows its name and unsaved.
* The cartridges themselves are read and written by hal_mdput (scsi.asm).

        xdef    hal_drdraw,hal_drkey
        xref    hal_font,hal_mdput,kc_str,kc_text,kc_fill,kc_rect,kc_hline
        xref    hal_reset,hal_mdmed

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

dy0      equ    ql_ytop         the top of the QL's part of the screen
dx.drv   equ    16              the drives' column
dx.shf   equ    196             the shelf's
dw.drv   equ    164             their widths
dw.shf   equ    300
dy.rows  equ    dy0+44          the first row
dh.row   equ    12
d.shown  equ    15              places of the shelf shown at once

mk.tab   equ    $30             Mac key codes: Tab,
mk.ret   equ    $24               Return,
mk.ent   equ    $4c               the keypad's Enter,
mk.del   equ    $33               Delete,
mk.left  equ    $46               the arrows,
mk.right equ    $42
mk.up    equ    $4d
mk.down  equ    $48

* Draw the drives and the shelf, at a vertical blanking: all of it if
* hv_kdraw says so, or as hv_dpart says, after a move, only the rows chosen
* before and after it (1) or those and the shelf's (2): a whole drawing
* takes the time of several frames, and keys would be lost meanwhile
* a0 -ip - hal_base
* d0-d7/a1-a6 destroyed
hal_drdraw
        lea     scr_main,a6
        lea     hal_font,a4     our own characters
        sub.l   a5,a5
        tst.b   hv_kdraw(a0)
        bne.s   drfull
        move.b  hv_dpart(a0),d0
        beq.s   drrts
        clr.b   hv_dpart(a0)
        subq.b  #1,d0
        beq.s   drrows
        moveq   #0,d7           2: the shelf scrolled, all its rows
drscr
        bsr.l   shfrow
        addq.w  #1,d7
        cmp.w   #d.shown,d7
        bcs.s   drscr
drrows
        moveq   #0,d6
        move.b  hv_dod(a0),d6
        bsr.l   drvrow
        move.b  hv_ddrv(a0),d6
        bsr.l   drvrow
        move.w  hv_dop(a0),d7
        sub.w   hv_dtop(a0),d7
        bsr.l   shfrow
        move.w  hv_dpl(a0),d7
        sub.w   hv_dtop(a0),d7
        bra.l   shfrow
drrts
        rts
drfull
        clr.b   hv_kdraw(a0)
        clr.b   hv_dpart(a0)
        lea     dy0*scr.llen(a6),a1 the QL's part of the screen, white
        move.w  #256*scr.llen/4-1,d0
drclr
        clr.l   (a1)+
        dbra    d0,drclr

        move.w  #dx.drv,d0      the title
        move.w  #dy0+6,d1
        lea     title(pc),a1
        bsr.l   kc_str
        move.w  #dx.drv,d0
        move.w  #dy0+17,d1
        move.w  #dx.shf+dw.shf-dx.drv,d2
        bsr.l   kc_hline
        tst.b   hv_dmsg(a0)     and what didn't go
        beq.s   nomsg
        bsr.l   message
nomsg

        move.w  #dx.drv,d0      the columns' heads
        move.w  #dy0+28,d1
        lea     h.drv(pc),a1
        bsr.l   kc_str
        move.w  #dx.shf,d0
        lea     h.shf(pc),a1
        bsr.l   kc_str
        lea     hv_dbuf(a0),a1
        moveq   #0,d2
        move.w  sh_head+sh.count,d2
        tst.b   hv_scid(a0)
        bpl.s   hcount
        moveq   #0,d2
hcount
        bsr.l   decimal
        move.l  a1,d2
        lea     hv_dbuf(a0),a1
        sub.l   a1,d2
        bsr.l   kc_text
        lea     h.plc(pc),a1
        bsr.l   kc_str

        moveq   #0,d6           the drives
drvlp
        bsr.s   drvrw1
        addq.w  #1,d6
        cmp.w   #md.drivs,d6
        bcs.s   drvlp
        moveq   #0,d7           the shelf, from the first place shown
shflp
        bsr.l   shfrw1
        addq.w  #1,d7
        cmp.w   #d.shown,d7
        bcs.s   shflp

        move.w  #dx.drv,d0      the keys
        move.w  #dy0+230,d1
        lea     hint1(pc),a1
        bsr.l   kc_str
        move.w  #dx.drv,d0
        move.w  #dy0+241,d1
        lea     hint2(pc),a1
        bra.l   kc_str

* The row of drive d6+1, wiped and drawn again; drvrw1 on white
drvrow
        move.w  d6,d1
        mulu    #dh.row,d1
        add.w   #dy.rows,d1
        moveq   #(dx.drv-2)/8,d0
        moveq   #(dx.drv+dw.drv-3)/8-(dx.drv-2)/8+1,d2
        bsr.l   wipe
drvrw1
        lea     hv_dbuf(a0),a1
        move.b  #'m',(a1)+
        move.b  #'d',(a1)+
        move.b  #'v',(a1)+
        moveq   #'1',d0
        add.b   d6,d0
        move.b  d0,(a1)+
        move.b  #'_',(a1)+
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        moveq   #0,d1
        lea     sh_head+sh.drvs,a2
        move.b  0(a2,d6.w),d1
        subq.w  #1,d1
        bpl.s   drvplc
        movem.l d3/a0/a4,-(sp)  none: unless its image has a cartridge
        lea     md_base,a4
        move.w  d6,d0
        bra.s   drvimi
drvimn
        add.l   #md.len,a4
drvimi
        dbra    d0,drvimn
        bsr.l   hal_mdmed
        bne.s   drvnone
        moveq   #sh.nlen-1,d0   formatted with the shelf full: not on it
drvncp
        move.b  (a0)+,(a1)+
        dbra    d0,drvncp
        lea     unsaved(pc),a0
        moveq   #uns.len-1,d0
drvucp
        move.b  (a0)+,(a1)+
        dbra    d0,drvucp
        movem.l (sp)+,d3/a0/a4
        bra.s   drvnmd
drvnone
        movem.l (sp)+,d3/a0/a4
drvplc
        bsr.l   name
drvnmd
        bsr.l   running
        bne.s   drvidle
        move.b  #' ',(a1)+
        move.b  #'*',(a1)+      it is running
drvidle
        move.w  #dx.drv,d0
        move.w  d6,d1
        mulu    #dh.row,d1
        add.w   #dy.rows,d1
        move.w  #dw.drv,d4
        moveq   #0,d5
        move.b  hv_ddrv(a0),d5
        cmp.w   d5,d6
        seq     d5
        moveq   #0,d3
        bra.l   row

* The row d7 of the shelf shown, wiped and drawn again: nothing if it is not
* one shown, or past the last place; shfrw1 on white
shfrow
        cmp.w   #d.shown,d7
        bcc.l   shfrts          (and negative)
        move.w  d7,d1
        mulu    #dh.row,d1
        add.w   #dy.rows,d1
        moveq   #(dx.shf-2)/8,d0
        moveq   #(dx.shf+dw.shf-3)/8-(dx.shf-2)/8+1,d2
        bsr.l   wipe
shfrw1
        move.w  hv_dtop(a0),d6
        add.w   d7,d6
        tst.b   hv_scid(a0)
        bmi.l   shfrts
        cmp.w   sh_head+sh.count,d6
        bcc.l   shfrts
        lea     hv_dbuf(a0),a1
        moveq   #0,d2
        move.w  d6,d2
        addq.w  #1,d2
        bsr.l   decimal3
        lea     hv_dbuf(a0),a2  leading zeroes as spaces
        moveq   #1,d0
shfz
        cmp.b   #'0',(a2)
        bne.s   shfzd
        move.b  #' ',(a2)+
        dbra    d0,shfz
shfzd
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        move.w  d6,d1
        bsr.l   name
        lea     sh_head+sh.drvs,a2 the drive it is in, if any
        moveq   #md.drivs-1,d0
shfin
        moveq   #0,d1
        move.b  0(a2,d0.w),d1
        subq.w  #1,d1
        cmp.w   d6,d1
        dbeq    d0,shfin
        bne.s   shfnin
        lea     in.drv(pc),a2
        moveq   #in.len-1,d1
shfcp
        move.b  (a2)+,(a1)+
        dbra    d1,shfcp
        add.b   #'1',d0
        move.b  d0,-2(a1)
        bra.s   shfchg
shfnin
        moveq   #in.len-1,d1    in no drive: as wide
shfsp
        move.b  #' ',(a1)+
        dbra    d1,shfsp
shfchg
        move.w  d6,d1           written to by the QL
        lsl.w   #4,d1           *sh.entry
        lea     sh_head+sh.names+sh.chgd,a2
        tst.b   0(a2,d1.w)
        beq.s   shfout
        lea     changed(pc),a2
        moveq   #chg.len-1,d1
shfccp
        move.b  (a2)+,(a1)+
        dbra    d1,shfccp
shfout
        move.w  #dx.shf,d0
        move.w  d7,d1
        mulu    #dh.row,d1
        add.w   #dy.rows,d1
        move.w  #dw.shf,d4
        cmp.w   hv_dpl(a0),d6
        seq     d5
        moveq   #1,d3
        bra.l   row
shfrts
        rts

* White over a row: the dh.row lines from y d1-2, bytes d0 on, d2 of them
wipe
        movem.l d0-d3/a1-a2,-(sp)
        subq.w  #2,d1
        mulu    #scr.llen,d1
        lea     0(a6,d1.l),a1
        add.w   d0,a1
        moveq   #dh.row-1,d3
wplin
        move.l  a1,a2
        move.w  d2,d0
        bra.s   wpin
wpb
        clr.b   (a2)+
wpin
        dbra    d0,wpb
        lea     scr.llen(a1),a1
        dbra    d3,wplin
        movem.l (sp)+,d0-d3/a1-a2
        rts

* A row of a column, from hv_dbuf to a1. The row chosen, d5, is a black bar
* with the characters white in the column chosen, and framed in the other.
* d0/d1 -i  - x, y
* d3 -i  - the column: 0 the drives, 1 the shelf
* d4 -i  - the width
row
        move.l  a1,d2
        lea     hv_dbuf(a0),a1
        sub.l   a1,d2           how many characters
        tst.b   d5
        beq.s   rowtxt
        movem.l d0-d3/d6-d7,-(sp)
        move.w  d3,d5
        subq.w  #2,d0
        subq.w  #2,d1
        move.w  d4,d2
        moveq   #dh.row,d3
        cmp.b   hv_dcol(a0),d5
        bne.s   rowfrm
        bsr.l   kc_fill
        bra.s   rowdn
rowfrm
        bsr.l   kc_rect
rowdn
        movem.l (sp)+,d0-d3/d6-d7
rowtxt
        bra.l   kc_text

* The name of the cartridge at place d1 to (a1)+: '-' for none, d1 negative,
* or a place with no cartridge; '(blank)' for one never formatted
name
        tst.w   d1
        bmi.s   nonone
        lsl.w   #4,d1           *sh.entry
        lea     sh_head+sh.names,a2
        add.w   d1,a2
        tst.b   sh.nlen(a2)
        beq.s   nonone
        moveq   #sh.nlen-1,d1
nmsp
        cmp.b   #' ',0(a2,d1.w) a name all spaces is a blank cartridge
        dbne    d1,nmsp
        beq.s   noblank
        moveq   #sh.nlen-1,d1
nmcp
        move.b  (a2)+,(a1)+
        dbra    d1,nmcp
        rts
noblank
        lea     blank(pc),a2
        moveq   #sh.nlen-1,d1
        bra.s   nmcp
nonone
        move.b  #'-',(a1)+
        moveq   #sh.nlen-2,d1
nmpad
        move.b  #' ',(a1)+
        dbra    d1,nmpad
        rts

* Whether drive d6+1 is running
* z -  o- set if it is
running
        move.l  a1,-(sp)
        move.l  hv_sv(a0),a1
        moveq   #0,d0
        move.b  sv_mdrun(a1),d0
        move.l  (sp)+,a1
        subq.b  #1,d0
        cmp.b   d6,d0
        rts

* The number d2, 0 to 255, to (a1)+: decimal as it is, decimal3 in three places
decimal
        cmp.w   #100,d2
        bcc.s   decimal3
        cmp.w   #10,d2
        bcc.s   dec2
        bra.s   dec1
decimal3
        divu    #100,d2
        add.b   #'0',d2
        move.b  d2,(a1)+
        clr.w   d2
        swap    d2
dec2
        divu    #10,d2
        add.b   #'0',d2
        move.b  d2,(a1)+
        clr.w   d2
        swap    d2
dec1
        add.b   #'0',d2
        move.b  d2,(a1)+
        rts

* What didn't go: drive hv_dmsd+1 is running
message
        lea     hv_dbuf(a0),a1
        lea     m.run(pc),a2
        moveq   #m.len-1,d1
msgcp
        move.b  (a2)+,(a1)+
        dbra    d1,msgcp
        move.b  hv_dmsd(a0),d0
        add.b   #'1',d0
        move.b  d0,hv_dbuf+3(a0)
        move.w  #dx.shf+dw.shf-m.len*6,d0
        move.w  #dy0+6,d1
        moveq   #m.len,d2
        lea     hv_dbuf(a0),a1
        bra.l   kc_text

* A key down while the drives are shown
* d1 -i  - its Mac key code, the keypad's and the arrows at $40 up
* a0 -ip - hal_base
* d0-d6/a1-a2 destroyed
hal_drkey
        move.b  hv_ddrv(a0),hv_dod(a0) where the choice was
        move.w  hv_dpl(a0),hv_dop(a0)
        move.w  hv_dtop(a0),-(sp)
        move.b  hv_dmsg(a0),-(sp)
        clr.b   hv_dmsg(a0)
        clr.b   hv_dmove(a0)
        bsr.s   drkey
        move.b  (sp)+,d0
        move.w  (sp)+,d1
        tst.b   hv_dmove(a0)    only the choice moved: those rows,
        beq.s   dkfull
        tst.b   d0              if no message goes and nothing scrolled
        bne.s   dkfull
        move.b  #1,hv_dpart(a0)
        cmp.w   hv_dtop(a0),d1
        beq.s   dkrts
        move.b  #2,hv_dpart(a0) and the shelf's, if it scrolled
dkrts
        rts
dkfull
        st      hv_kdraw(a0)    all of it, after the disk, which may have
        rts                     drawn it meanwhile
drkey
        cmp.b   #mk.tab,d1
        beq.s   kcol
        cmp.b   #mk.left,d1
        beq.s   kcol
        cmp.b   #mk.right,d1
        beq.s   kcol
        cmp.b   #mk.up,d1
        beq.s   kup
        cmp.b   #mk.down,d1
        beq.s   kdown
        cmp.b   #mk.del,d1
        beq.l   kdel
        cmp.b   #mk.ret,d1
        beq.l   kret
        cmp.b   #mk.ent,d1
        beq.l   kret
        lea     fkeys(pc),a1    F1 to F4 on the keypad
        moveq   #3,d6
kfk
        cmp.b   0(a1,d6.w),d1
        dbeq    d6,kfk
        beq.l   krest
        lea     digits(pc),a1   1 to 8 of the main keys
        moveq   #md.drivs-1,d6
kdig
        cmp.b   0(a1,d6.w),d1
        dbeq    d6,kdig
        beq.l   kput
        rts
kcol
        st      hv_dmove(a0)
        not.b   hv_dcol(a0)
        and.b   #1,hv_dcol(a0)
        rts
kup
        st      hv_dmove(a0)
        tst.b   hv_dcol(a0)
        bne.s   kupshf
        tst.b   hv_ddrv(a0)
        beq.s   krts
        subq.b  #1,hv_ddrv(a0)
        rts
kupshf
        tst.w   hv_dpl(a0)
        beq.s   krts
        subq.w  #1,hv_dpl(a0)
        bra.s   kshow
kdown
        st      hv_dmove(a0)
        tst.b   hv_dcol(a0)
        bne.s   kdnshf
        cmp.b   #md.drivs-1,hv_ddrv(a0)
        bcc.s   krts
        addq.b  #1,hv_ddrv(a0)
        rts
kdnshf
        move.w  hv_dpl(a0),d0
        addq.w  #1,d0
        cmp.w   sh_head+sh.count,d0
        bcc.s   krts
        move.w  d0,hv_dpl(a0)
* the place chosen in view
kshow
        move.w  hv_dpl(a0),d0
        cmp.w   hv_dtop(a0),d0
        bcc.s   kshlow
        move.w  d0,hv_dtop(a0)
        rts
kshlow
        sub.w   #d.shown-1,d0
        ble.s   krts
        cmp.w   hv_dtop(a0),d0
        ble.s   krts
        move.w  d0,hv_dtop(a0)
krts
        rts

* Del: the drive chosen empty, or the drive with the place chosen
kdel
        moveq   #0,d6
        move.b  hv_ddrv(a0),d6
        tst.b   hv_dcol(a0)
        beq.s   kdelit
        lea     sh_head+sh.drvs,a2
        moveq   #md.drivs-1,d6
kdelf
        moveq   #0,d0
        move.b  0(a2,d6.w),d0
        subq.w  #1,d0
        cmp.w   hv_dpl(a0),d0
        dbeq    d6,kdelf
        bne.s   krts            in no drive
kdelit
        bsr.l   running
        beq.l   kbusy
        moveq   #-1,d1
        bra.l   hal_mdput

* Return: on the shelf, the place chosen into the drive chosen; on the drives,
* over to the shelf
kret
        tst.b   hv_dcol(a0)
        beq.l   kcol
        moveq   #0,d6
        move.b  hv_ddrv(a0),d6
* the place chosen into drive d6+1, if neither it nor the drive the
* cartridge comes out of is running
kput
        tst.b   hv_scid(a0)
        bmi.s   krts            no shelf
        move.w  hv_dpl(a0),d1
        cmp.w   sh_head+sh.count,d1
        bcc.s   krts
        move.b  d6,hv_ddrv(a0)
        bsr.l   running
        beq.s   kbusy
        lea     sh_head+sh.drvs,a2
        move.w  d6,-(sp)
        moveq   #md.drivs-1,d6
kputf
        moveq   #0,d0
        move.b  0(a2,d6.w),d0
        subq.w  #1,d0
        cmp.w   d1,d0
        bne.s   kputn
        bsr.l   running
        beq.s   kputb
kputn
        dbra    d6,kputf
        move.w  (sp)+,d6
        bra.l   hal_mdput
kputb
        addq.l  #2,sp
        bra.s   kbusy

* F1 to F4, d6 0 to 3: the QL restarted as that key does at Minerva's start
* screen, with the flags it would leave (sb/start.asm) and bit 4 set, which
* skips the screen; Minerva then boots mdv1_. The overlay goes, and the key's
* release is of no harm to the new QL. The keyboard, stopped between a key
* and its next Inquiry, starts over by itself in kb.wait ticks (kbd.asm).
krest
        move.l  hv_sv(a0),a1
        moveq   #0,d0
        move.b  sv_mdrun(a1),d0
        beq.s   krgo
        subq.b  #1,d0           a drive is running: wait for it
        move.b  d0,d6
        bra.s   kbusy
krgo
        clr.b   hv_kcap(a0)
        clr.b   hv_ovdr(a0)
        clr.b   hv_held(a0)
        move.w  #256,hv_force(a0) the QL's screen all over again
        move.l  #ql_top,d1      the memory of ql.reset, and the flags
        move.b  fflags(pc,d6.w),d1
        bra.l   hal_reset
fflags
        dc.b    $11,$19,$91,$99 monitor, TV, and the two with two screens,
*                               quick, ROMs scanned, no selection
kbusy
        move.b  d6,hv_dmsd(a0)
        st      hv_dmsg(a0)
        rts

digits
        dc.b    $12,$13,$14,$15,$17,$16,$1a,$1c Mac key codes of 1 to 8
fkeys
        dc.b    $53,$54,$55,$56 the keypad's 1 to 4, at $40 up

title
        dc.b    23,'MacintoshQL microdrives'
h.drv
        dc.b    6,'Drives'
h.shf
        dc.b    9,'Shelf of '
h.plc
        dc.b    7,' places'
in.drv
        dc.b    '  in mdvN_'
in.len   equ    10
changed
        dc.b    '  changed'
chg.len  equ    9
unsaved
        dc.b    ' unsaved'
uns.len  equ    8
blank
        dc.b    '(blank)   '
m.run
        dc.b    'mdvN_ is running: wait till it stops'
m.len    equ    36
hint1
        dc.b    73,'Up, down: choose  Tab: drives or shelf  1-8, Return: '
        dc.b    'put it in that drive'
hint2
        dc.b    78,'Del: take it out  * running  F1-F4: boot mdv1_  '
        dc.b    'The keypad',$27,'s 7 takes this away'
        ds.w    0

        end
