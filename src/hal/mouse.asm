* The Mac's mouse, as the QL's QIMI mouse interface
*
* The pointer environment's ptr_gen drives QIMI by itself (ee/ptr/gen_asm in
* the SMSQ/E sources): it takes a QIMI to be there if the word at $1BF9C is
* not zero, reads the buttons there at each poll, and counts a step of the
* pointer at each external interrupt, from $1BFBC. On a QL with no QIMI
* $1BF9C reads as the clock, which ptr_gen has just set to zero; here it is
* plain RAM, with the buttons in it from the start, so there is always a
* QIMI. Programs that know nothing of it never look there.
*
* The Mac's mouse: each axis has two square waves a quarter of a period
* apart. X1 and Y1 interrupt, through the carrier detect inputs of the SCC's
* channels A and B, on level 2; X2 and Y2 are bits 4 and 5 of the VIA's port
* B, read at the interrupt for the direction: the carrier detect bit of RR0
* (X1 inverted) equal to X2 is left, as Y1 to Y2 is down (Inside Macintosh
* III-27). The button is bit 3 of port B, 0 while it is down. The steps wait
* in hv_msx and hv_msy.
*
* A QIMI interrupts at each step and has it acknowledged by a read of $1BFBE,
* which plain RAM doesn't notice. So the steps go to Minerva at each frame,
* one an external interrupt, up to ms.burst of them, each a call of Minerva's
* level 2 entry with the external bit up in hal_intr, as if the interrupt
* had come; its exint clears the bit (minerva/patches/02-int2.diff), which is
* the acknowledge. The rest wait for the next frame.
*
* The button is QIMI's left one, HIT; with Option held it is the right one,
* DO.
*
* On a Plus the SCC wants 2.2us between two accesses, which nothing holds the
* processor for (Guide to the Macintosh Family Hardware, 2nd ed., p. 364):
* two nops between them make it about 2.5us at 7.83MHz.

        xdef    hal_msin,hal_msdo

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

mi_butt  equ    $1bf9c          QIMI's buttons, 0 while pressed
mi_quad  equ    $1bfbc          and the step it interrupted for
mi.none  equ    %00110000       no button pressed
mi..left equ    5               HIT
mi..rght equ    4               DO
mi..intx equ    2               a step in x,
mi..dirx equ    4                 1 right
mi..inty equ    5               a step in y,
mi..diry equ    0                 1 up
pc..intre equ   4               the external interrupt, in hal_intr

ms.burst equ    32              steps a frame at most
ms.max   equ    255             steps that wait at most, either way

vb..x2   equ    4               port B: X2,
vb..y2   equ    5                 Y2,
vb..butn equ    3                 the button, 0 while it is down
rr0..dcd equ    3               RR0: the carrier detect
rr3..ax  equ    3               RR3: channel A's external status, X
rr3..bx  equ    0                 channel B's, Y
wr0.rext equ    $10             WR0: reset the external status
wr1.ext  equ    $01             WR1: external interrupts on
wr15.dcd equ    $08             WR15: of them, the carrier detect's
wr9.mie  equ    $0a             WR9: the master interrupt enable, no vector

* Set up: the buttons for ptr_gen to find, nothing waiting, the SCC's
* carrier detect interrupts on, and level 2 ours
* a0 destroyed
hal_msin
        move.b  #mi.none,mi_butt
        lea     hal_base,a0
        clr.l   hv_msx(a0)      and hv_msy
        movem.l d0/a1,-(sp)
        lea     scc_awr,a0
        bsr.s   chan
        lea     scc_bwr,a0
        bsr.s   chan
        lea     scc_awr,a0
        lea     sccmie(pc),a1
        bsr.s   sccput
        lea     hal_l2(pc),a0
        move.l  a0,exv_l2
        movem.l (sp)+,d0/a1
        rts
chan
        lea     scctab(pc),a1
* Write to the SCC's control register (a0) the bytes from (a1) to a 0, with
* the time it wants between them
sccput
        move.b  (a1)+,d0
        beq.s   sccrts
        move.b  d0,(a0)
        nop
        nop
        bra.s   sccput
sccrts
        rts

scctab  dc.b    15,wr15.dcd,wr0.rext,wr0.rext,1,wr1.ext,0
sccmie  dc.b    9,wr9.mie,0
        ds.w    0

* Level 2 autovector, the SCC: an edge of X1 or of Y1
hal_l2
        movem.l d0-d2/a0,-(sp)
        lea     hal_base,a0
        move.b  #3,scc_awr
        nop
        nop
        move.b  scc_ard,d0      RR3: whose edge
        nop
        nop
        btst    #rr3..ax,d0
        beq.s   l2y
        move.b  scc_ard,d1      RR0 of channel A, X1
        move.b  via_orb,d2      X2, which the edge holds till it is read
        nop
        move.b  #wr0.rext,scc_awr
        nop
        nop
        lsr.b   #rr0..dcd,d1
        lsr.b   #vb..x2,d2
        eor.b   d2,d1
        btst    #0,d1
        bne.s   l2right
        cmp.w   #-ms.max,hv_msx(a0)
        ble.s   l2y
        subq.w  #1,hv_msx(a0)   left
        bra.s   l2y
l2right
        cmp.w   #ms.max,hv_msx(a0)
        bge.s   l2y
        addq.w  #1,hv_msx(a0)
l2y
        btst    #rr3..bx,d0
        beq.s   l2done
        move.b  scc_brd,d1      RR0 of channel B, Y1
        move.b  via_orb,d2      Y2
        nop
        move.b  #wr0.rext,scc_bwr
        lsr.b   #rr0..dcd,d1
        lsr.b   #vb..y2,d2
        eor.b   d2,d1
        btst    #0,d1
        bne.s   l2up
        cmp.w   #ms.max,hv_msy(a0)
        bge.s   l2done
        addq.w  #1,hv_msy(a0)   down
        bra.s   l2done
l2up
        cmp.w   #-ms.max,hv_msy(a0)
        ble.s   l2done
        subq.w  #1,hv_msy(a0)
l2done
        movem.l (sp)+,d0-d2/a0
        rte

* At a frame, with Minerva running: the buttons, and the steps waiting, to
* Minerva as external interrupts. Called on Minerva's supervisor stack, in
* the level 1 interrupt, before the frame interrupt goes on to Minerva
* a0 -ip - hal_base
* d0 -ip - Minerva's level 2 entry
hal_msdo
        movem.l d0-d3/a1,-(sp)
        move.l  d0,a1
        moveq   #mi.none,d1     the buttons
        btst    #vb..butn,via_orb
        bne.s   msbset
        btst    #1,hv_kmod(a0)  Option held?
        bne.s   msright
        bclr    #mi..left,d1
        bra.s   msbset
msright
        bclr    #mi..rght,d1
msbset
        move.b  d1,mi_butt
        moveq   #ms.burst-1,d3
msstep
        moveq   #0,d1
        move.w  hv_msx(a0),d0
        beq.s   msy
        bpl.s   msxr
        addq.w  #1,hv_msx(a0)   a step left
        moveq   #1<<mi..intx,d1
        bra.s   msy
msxr
        subq.w  #1,hv_msx(a0)   a step right
        moveq   #1<<mi..intx!1<<mi..dirx,d1
msy
        move.w  hv_msy(a0),d0
        beq.s   msgo
        bpl.s   msyd
        addq.w  #1,hv_msy(a0)   a step up
        or.b    #1<<mi..inty!1<<mi..diry,d1
        bra.s   msgo
msyd
        subq.w  #1,hv_msy(a0)   a step down
        or.b    #1<<mi..inty,d1
msgo
        tst.b   d1
        beq.s   msdone          no more
        move.b  d1,mi_quad
        bset    #pc..intre,hal_intr
        pea     msback(pc)      a frame for Minerva's rte to come back by
        move.w  sr,-(sp)
        move.w  #$2200,sr       as a level 2 interrupt
        jmp     (a1)
msback
        lea     hal_base,a0
        dbra    d3,msstep
msdone
        movem.l (sp)+,d0-d3/a1
        rts

        end
