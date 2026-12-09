* The exception vectors while the hardware layer runs alone
*
* Every vector from 2 to 63 points at a stub of its own, a bsr into the same
* handler, so the handler knows which one it was from the return address.
* An unexpected exception is recorded in the status block and the machine
* stops there, with the screen inverted. The interrupt autovectors of the
* VIA (level 1) go to hal_l1, and the levels with nothing on them count in
* hs_spur and return.

        xdef    hal_vecs
        xref    hal_l1

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

hal_vecs
        lea     8,a0            vector 2 onwards
        lea     stubs(pc),a1
        moveq   #64-2-1,d0
setv
        move.l  a1,(a0)+
        addq.l  #4,a1           a stub is a bsr.l, four bytes
        dbra    d0,setv
        lea     hal_l1,a0
        move.l  a0,exv_l1
        lea     spur(pc),a0
        moveq   #5-1,d0         levels 2 to 6
        lea     exv_l2,a1
setspur
        move.l  a0,(a1)+
        dbra    d0,setspur
        rts

* Interrupts on a level with nothing that should interrupt on it
spur
        addq.l  #1,hal_base+hs_spur
        rte

stubs
        bsr.l   unexp           vector 2
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp           vector 10
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp           vector 20
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp           vector 30
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp           vector 40
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp           vector 50
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp           vector 60
        bsr.l   unexp
        bsr.l   unexp
        bsr.l   unexp           vector 63

* An exception nobody expected: record it and stop
* The stack holds the return address of the stub, then the exception frame.
* Bus and address errors have four more words in front of the usual frame.
unexp
        move.w  #$2700,sr
        movem.l d0-d7/a0-a7,hal_base+hs_xreg  a7 has the stub's return on it
        move.l  (sp)+,d0        return address of the stub
        lea     stubs+4(pc),a0
        sub.l   a0,d0
        lsr.l   #2,d0
        addq.w  #2,d0           the vector number
        lea     hal_base,a0
        move.w  d0,hs_xvec(a0)
        cmp.w   #3,d0           bus and address errors have a longer frame
        bhi.s   short
        addq.l  #8,sp
short
        move.w  (sp),hs_xsr(a0)
        move.l  2(sp),hs_xpc(a0)
        lea     scr_main,a0     invert the screen, for whoever looks
        move.w  #scr.llen*scr.ylen/4-1,d0
inv
        not.l   (a0)+
        dbra    d0,inv
dead
        bra.s   dead

        end
