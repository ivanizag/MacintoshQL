* The QL's IPC, the 8049 that has the keyboard, the sound and the serial
* input, emulated for Minerva
*
* Minerva talks to the IPC only through ip_rdwr, which sends and receives
* bits one at a time over a two wire link (see Minerva's inc/ipcmd). Our
* Minerva jumps from there to hal_ipcrw, which does the same with this
* emulation at the other end of the link: bit for bit, so that every caller
* of ip_rdwr, MT.IPCOM's included, gets what a real IPC would answer.
*
* The emulation takes a command nibble, then the parameter bits that command
* takes, then answers with the reply bits it has. A reply bit is read in the
* slot of a bit the QL sends, as on the real link.

        xdef    hal_ipcrw
        xref    hal_sgo,hal_soff,hal_poll

        include 'dev7_mql_inc_hal'

        section hal

* ip_rdwr, as Minerva documents it:
* d1 -i o- bits 31..8 to send, msb first; bits 3..1 the negated count of
*          nibbles (1..6). Out: the bits read, rolled up from bit 7, the last
*          one in bit 7 and the n flag; bits 6..0 of the "status" are zero
* d0 -  o- 12+2*<last bit sent>
* d6 -  o- $ffff0001
hal_ipcrw
        move    sr,-(sp)
        move.w  (sp),d0
        and.w   #$0700,d0
        beq.s   ipcon
        jsr     hal_poll        the caller has the interrupts masked
ipcon
        or.w    #$0700,sr       the keyboard interrupt fills the key queue
        movem.l d2-d4/a0,-(sp)
        lea     hal_base,a0
        move.b  d1,d2
        lsr.b   #1,d2
        neg.b   d2
        and.w   #7,d2           nibbles
        lsl.w   #2,d2           bits
        subq.w  #2,d2           the loop below sends all but the first
        add.l   d1,d1           the first bit out to x
        moveq   #0,d0
        addx.b  d0,d0
        move.b  d0,d4           the last bit sent
        bsr.s   ipc_bit
        move.b  d0,d3           what came back, in bit 7
rwloop
        add.l   d1,d1           the next bit out to x
        moveq   #0,d0           (moveq leaves x alone)
        addx.b  d0,d0
        move.b  d0,d4
        move.b  d3,d1           what came back from the last one
        bsr.s   ipc_bit
        move.b  d0,d3
        dbra    d2,rwloop
        add.l   d1,d1
        move.b  d3,d1           the last bit back
        moveq   #12,d0
        add.b   d4,d0
        add.b   d4,d0
        move.l  #$ffff0001,d6
        movem.l (sp)+,d2-d4/a0
        move    (sp)+,sr
        tst.b   d1
        rts

* One bit over the link
* d0 -i o- the bit the QL sends (0 or 1) / the bit the IPC sends ($80 or 0)
* a0 -ip - hal_base
ipc_bit
        movem.l d1-d2/a1,-(sp)
        move.b  hv_iph(a0),d1
        beq.l   ph_cmd
        subq.b  #1,d1
        beq.l   ph_par

* Sending the reply
        moveq   #0,d2
        move.b  hv_irpos(a0),d2
        addq.b  #1,hv_irpos(a0)
        move.w  d2,d1
        lsr.w   #3,d1           its byte
        not.b   d2
        and.w   #7,d2           its bit
        lea     hv_irep(a0),a1
        btst    d2,0(a1,d1.w)
        sne     d0
        and.b   #$80,d0
        move.b  hv_irpos(a0),d1
        cmp.b   hv_irlen(a0),d1
        bcs.l   ret
        clr.b   hv_iph(a0)      all sent: the next bit starts a command
        bra.l   ret

* Taking a command
ph_cmd
        move.b  hv_icmd(a0),d1
        add.b   d1,d1
        or.b    d0,d1
        move.b  d1,hv_icmd(a0)
        addq.b  #1,hv_ibits(a0)
        cmp.b   #4,hv_ibits(a0)
        bne.l   one
        and.b   #15,hv_icmd(a0)
        addq.l  #1,hs_ipcn(a0)
        clr.b   hv_ibits(a0)
        clr.l   hv_ipar(a0)
        clr.l   hv_ipar+4(a0)
        moveq   #0,d1
        move.b  hv_icmd(a0),d1
        lea     params(pc),a1
        move.b  0(a1,d1.w),d2
        move.b  d2,hv_ineed(a0)
        beq.l   exec
        move.b  #1,hv_iph(a0)
        bra.l   one

* Taking its parameters, shifted in from the right of hv_ipar
ph_par
        lsr.b   #1,d0           the bit to x
        lea     hv_ipar+8(a0),a1
        roxl.w  -(a1)
        roxl.w  -(a1)
        roxl.w  -(a1)
        roxl.w  -(a1)
        addq.b  #1,hv_ibits(a0)
        move.b  hv_ibits(a0),d1
        cmp.b   hv_ineed(a0),d1
        bne.l   one
exec
        clr.b   hv_ibits(a0)    the next bits are a command
        bsr.s   execute
        clr.b   hv_iph(a0)
        tst.b   hv_irlen(a0)
        beq.l   one
        move.b  #2,hv_iph(a0)   a reply to send
one
        move.b  #$80,d0         the link idles high
ret
        movem.l (sp)+,d1-d2/a1
        rts

* The parameter bits each command takes
params
        dc.b    0,0,0,0,0,0,0,0 reset, status, open/close serial, read serial
        dc.b    0,4,64,0        read keyboard, keyrow, sound, stop sound
        dc.b    4,4,0,8         mdv sensitivity, baud, random, test

* Carry out the command in hv_icmd with its parameters, making its reply
execute
        movem.l d1-d4/a1-a2,-(sp)
        clr.b   hv_irlen(a0)
        clr.b   hv_irpos(a0)
        lea     hv_irep(a0),a1
        clr.l   (a1)+
        clr.l   (a1)+
        clr.l   (a1)+
        clr.l   (a1)+
        move.b  hv_icmd(a0),d1
        cmp.b   #1,d1
        beq.l   x_stat
        cmp.b   #6,d1
        beq.l   x_rds
        cmp.b   #7,d1
        beq.l   x_rds
        cmp.b   #8,d1
        beq.l   x_rdkb
        cmp.b   #9,d1
        beq.l   x_kbdr
        cmp.b   #10,d1
        beq.l   x_inso
        cmp.b   #11,d1
        beq.l   x_kiso
        cmp.b   #14,d1
        beq.l   x_rand
        cmp.b   #15,d1
        beq.l   x_test
x_done
        movem.l (sp)+,d1-d4/a1-a2
        rts

* Status: bit 0 keys waiting or held, so that Minerva reads the keyboard and
* repeats a held key; bit 1 sound
x_stat
        moveq   #0,d1
        tst.b   hv_kqn(a0)
        bne.l   keys
        tst.b   hv_held(a0)
        beq.l   nokeys
keys
        moveq   #1,d1
nokeys
        tst.b   hv_sact(a0)
        beq.l   nosound
        or.b    #2,d1
nosound
        moveq   #8,d2
        bsr.l   rep_put
        bra.l   x_done

* Read serial: nothing has come in
x_rds
        moveq   #0,d1
        moveq   #8,d2
        bsr.l   rep_put
        bra.l   x_done

* Read keyboard: a nibble, held flag and count, then for each key a nibble of
* modifiers and a byte of key number. The keys sent leave the queue.
x_rdkb
        moveq   #0,d3
        move.b  hv_kqn(a0),d3
        lsr.b   #1,d3           keys in the queue
        cmp.b   #7,d3
        bls.l   kcount
        moveq   #7,d3
kcount
        move.w  d3,d4           keys to send
        move.b  d3,d1
        tst.b   hv_held(a0)
        beq.l   knothd
        or.b    #8,d1
knothd
        moveq   #4,d2
        bsr.l   rep_put
        lea     hv_kq(a0),a1
        bra.l   kin
klp
        moveq   #0,d1
        move.b  (a1)+,d1
        moveq   #4,d2
        bsr.l   rep_put
        move.b  (a1)+,d1
        moveq   #8,d2
        bsr.l   rep_put
kin
        dbra    d3,klp
        add.w   d4,d4           bytes sent
        moveq   #0,d3
        move.b  hv_kqn(a0),d3
        sub.b   d4,d3
        move.b  d3,hv_kqn(a0)
        lea     hv_kq(a0),a2    what is left goes to the front
        bra.l   ksin
kslp
        move.b  (a1)+,(a2)+
ksin
        dbra    d3,kslp
        bra.l   x_done

* Keyrow: the keys held on the row in the parameter
x_kbdr
        moveq   #7,d2
        and.b   hv_ipar+7(a0),d2
        moveq   #0,d1
        lea     hv_keyrw(a0),a1
        move.b  0(a1,d2.w),d1
        moveq   #8,d2
        bsr.l   rep_put
        bra.l   x_done

* Initiate sound
x_inso
        lea     hv_ipar(a0),a1
        jsr     hal_sgo
        bra.l   x_done

* Kill sound
x_kiso
        jsr     hal_soff
        bra.l   x_done

* Append d2 bits of d1 to the reply, msb first
rep_put
        movem.l d3-d4/a1,-(sp)
        subq.w  #1,d2
rplp
        moveq   #0,d3
        move.b  hv_irlen(a0),d3
        move.w  d3,d4
        lsr.w   #3,d4
        not.b   d3
        and.w   #7,d3
        btst    d2,d1
        beq.l   rp0
        lea     hv_irep(a0),a1
        bset    d3,0(a1,d4.w)
rp0
        addq.b  #1,hv_irlen(a0)
        dbra    d2,rplp
        movem.l (sp)+,d3-d4/a1
        rts

* Random: sixteen bits
x_rand
        move.w  hv_rand(a0),d1
        mulu    #25173,d1
        add.w   #13849,d1
        move.w  d1,hv_rand(a0)
        moveq   #16,d2
        bsr.l   rep_put
        bra.l   x_done

* Test: the byte sent comes back
x_test
        moveq   #0,d1
        move.b  hv_ipar+7(a0),d1
        moveq   #8,d2
        bsr.l   rep_put
        bra.l   x_done

        end
