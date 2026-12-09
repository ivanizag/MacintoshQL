* The hardware layer: its header, the move to where it runs, and the start
*
* The boot blocks load it to the stage and jump to its first word, with the
* interrupts masked. It copies itself to hal_base, where it is linked, and
* goes on there: takes the vectors, sets the VIA, clears the screen and waits
* for interrupts.

        xdef    hal_head
        xref    hal_vecs,hal_via

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

* The status block: see inc/hal for its layout
hal_head
        bra.l   entry           hs_entry
        dc.l    hs.magic        hs_magic
        dc.l    0               hs_size, filled in by mkdisk
        dc.l    hs.vers         hs_vers
        dcb.b   hs_end-hs_tick,0 the counters and the exception record

entry
        move.w  #$2700,sr
        lea     hal_head(pc),a0 where we are now, the stage
        lea     hal_base,a1     where we run
        move.l  hs_size(a0),d0
        addq.l  #3,d0
        lsr.l   #2,d0           longs to copy
        bra.s   copyin
copy
        move.l  (a0)+,(a1)+
copyin
        subq.l  #1,d0
        bcc.s   copy
        lea     start(pc),a0    on to the copy: where start is in it
        lea     hal_head(pc),a1
        sub.l   a1,a0
        add.l   #hal_base,a0
        jmp     (a0)

start
        lea     hal_stak,sp
        jsr     hal_vecs        all the exception vectors
        jsr     hal_via         the VIA: its interrupts and the 50Hz timer
        bsr.s   clrscr
        move.w  #$2000,sr       let the interrupts in
idle
        stop    #$2000
        bra.s   idle

* Clear the main screen to white and frame it, so a look shows we are here
clrscr
        lea     scr_main,a0
        move.w  #scr.llen*scr.ylen/4-1,d0
clrlp
        clr.l   (a0)+
        dbra    d0,clrlp
        lea     scr_main,a0
        lea     scr.llen*(scr.ylen-1)(a0),a1
        moveq   #scr.llen/4-1,d0
frame
        move.l  #-1,(a0)+       top line
        move.l  #-1,(a1)+       bottom line
        dbra    d0,frame
        lea     scr_main,a0
        move.w  #scr.ylen-1,d0
sides
        bset    #7,(a0)                 leftmost pixel
        bset    #0,scr.llen-1(a0)       rightmost pixel
        add.w   #scr.llen,a0
        dbra    d0,sides
        rts

        end
