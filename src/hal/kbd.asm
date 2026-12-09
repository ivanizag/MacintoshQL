* The Mac's keyboard, as the QL's
*
* The keyboard talks to the VIA's shift register, with the clock on CB1 and
* the data on CB2 (Inside Macintosh III-30). The Mac starts every exchange:
* it shifts a command out under the keyboard's clock, then, at the shift
* register interrupt that says it has gone, turns the register around and
* shifts the answer in. Model Number first, which resets the keyboard, then
* Inquiry, over and over: the keyboard answers it with a key transition, or
* with Null after a quarter of a second. A key of the keypad or an arrow
* comes as the prefix $79 and then, asked for with Instant, its transition.
* A transition is the key code in bits 6 to 1, bit 7 set for a release.
*
* Each transition is looked up in a table of QL keys and kept two ways: the
* QL's key matrix, a byte a row of the keys held, for KEYROW; and for a key
* going down, an entry in the key queue, a nibble of SHIFT, CTRL and ALT and
* the key number, which is what the IPC hands Minerva. The last key down
* being still held is what makes Minerva repeat it.
*
* The QL's key number is 8*(7-row)+bit, for the bit of KEYROW(row).

        xdef    hal_kbin,hal_kbsr,hal_kbtk

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

kb.inq   equ    $10             Inquiry
kb.inst  equ    $14             Instant
kb.model equ    $16             Model Number
kb.null  equ    $7b             nothing happened
kb.pref  equ    $79             a key of the keypad follows
kb.wait  equ    25              ticks to wait for an answer before starting over

acr.sout equ    %00011100       shift out under the external clock
acr.sin  equ    %00001100       shift in under the external clock
acr.smsk equ    %00011100

* the QL key table: the key number, with flags
qk.ctrl  equ    7               with CTRL added
qk.tog   equ    6               a locking key: each transition is a press
qk.none  equ    $ff

* Start the keyboard: Model Number
hal_kbin
        lea     hal_base,a0
        clr.b   hv_kbpre(a0)
        clr.b   hv_held(a0)
        clr.b   hv_kqn(a0)
        clr.l   hv_keyrw(a0)
        clr.l   hv_keyrw+4(a0)
        moveq   #kb.model,d0
        bra.s   send

* Every 50Hz tick: start over if the keyboard has stopped answering
* a0 -ip - hal_base
hal_kbtk
        subq.b  #1,hv_kbto(a0)
        bne.s   tkrts
        moveq   #kb.model,d0
        bra.s   send
tkrts
        rts

* Send the command in d0
* a0 -ip - hal_base
send
        move.b  d0,hv_kbcmd(a0)
        move.b  #kb.wait,hv_kbto(a0)
        move.b  #1,hv_kbst(a0)
        move.b  via_acr,d1
        or.b    #acr.sout,d1
        move.b  d1,via_acr
        move.b  d0,via_sr
        rts

* The shift register interrupt
* a0 -ip - hal_base
* d0-d1 destroyed
hal_kbsr
        cmp.b   #1,hv_kbst(a0)
        bne.s   answer
        move.b  #2,hv_kbst(a0)  the command has gone: listen
        move.b  via_acr,d1
        and.b   #255-acr.smsk,d1
        or.b    #acr.sin,d1
        move.b  d1,via_acr
        tst.b   via_sr          which starts the shifting in
        rts

answer
        move.b  via_sr,d0       the answer, which clears the interrupt
        tst.b   hv_kbst(a0)
        beq.s   tkrts           nobody asked
        clr.b   hv_kbst(a0)
        cmp.b   #kb.model,hv_kbcmd(a0)
        beq.s   inquire         the keyboard is there
        cmp.b   #kb.null,d0
        beq.s   inquire
        cmp.b   #kb.pref,d0
        bne.s   trans
        st      hv_kbpre(a0)
        moveq   #kb.inst,d0
        bra.l   send
trans
        addq.l  #1,hs_keys(a0)
        movem.l d2-d4/a1,-(sp)
        bsr.s   key
        movem.l (sp)+,d2-d4/a1
inquire
        moveq   #kb.inq,d0
        bra.l   send

* A key transition in d0
key
        moveq   #0,d1
        move.b  d0,d1
        and.b   #$7f,d1
        lsr.b   #1,d1           the key code
        tst.b   hv_kbpre(a0)
        beq.s   main
        add.b   #$40,d1         a key of the keypad
main
        clr.b   hv_kbpre(a0)
        lea     qlkeys(pc),a1
        move.b  0(a1,d1.w),d2   its QL key
        cmp.b   #qk.none,d2
        beq.s   keyrts
        moveq   #$3f,d3
        and.b   d2,d3           the QL key number
        btst    #qk.tog,d2
        bne.l   queue           a press, whichever way it went
        move.b  d3,d4           its place in the matrix
        lsr.b   #3,d4
        neg.b   d4
        addq.b  #7,d4           the row
        and.w   #7,d4
        lea     hv_keyrw(a0),a1
        add.w   d4,a1
        tst.b   d0
        bmi.s   release
        bset    d3,(a1)         bit d3&7
        cmp.b   #3,d3
        bcs.s   keyrts          SHIFT, CTRL or ALT: only the matrix
        move.b  d1,hv_last(a0)
        st      hv_held(a0)
        bra.l   queue
release
        bclr    d3,(a1)
        cmp.b   hv_last(a0),d1
        bne.s   keyrts
        clr.b   hv_held(a0)     the last key down is up
keyrts
        rts

* Queue key d3, with the modifiers held and the flags in d2
queue
        moveq   #7,d4
        and.b   hv_keyrw+7(a0),d4 SHIFT 1, CTRL 2, ALT 4 on row 7
        move.b  mods(pc,d4.w),d4 to SHIFT 4, CTRL 2, ALT 1
        btst    #qk.ctrl,d2
        beq.s   qnoctl
        or.b    #2,d4
qnoctl
        moveq   #0,d1
        move.b  hv_kqn(a0),d1
        cmp.b   #16,d1
        bcc.s   keyrts          full: the key is lost
        lea     hv_kq(a0),a1
        add.w   d1,a1
        move.b  d4,(a1)+
        move.b  d3,(a1)+
        addq.b  #2,hv_kqn(a0)
        rts

mods
        dc.b    0,4,2,6,1,5,3,7

* QL keys by Mac key code: the keys of the keypad and the arrows at $40 up
c        equ    1<<qk.ctrl
t        equ    1<<qk.tog
no       equ    qk.none

qlkeys
* $00   a   s   d   f   h   g   z   x
 dc.b   28,35,30,36,26,38,41,3
* $08   c   v   -   b   q   w   e   r
 dc.b   43,4,no,44,11,17,12,20
* $10   y   t   1   2   3   4   6   5
 dc.b   22,14,27,9,25,62,10,58
* $18   =   9   7   -   8   0   ]   o
 dc.b   37,16,63,21,8,13,40,23
* $20   u   [   i   p  ret  l   j   '
 dc.b   15,32,18,29,48,24,31,47
* $28   k   ;   \   ,   /   n   m   .
 dc.b   34,39,53,7,5,6,46,42
* $30  tab spc  `  del  -   -   -  cmd   backspace is CTRL left
 dc.b   19,54,45,c+49,no,no,no,1
* $38 shf cap opt   -   -   -   -   -   command is CTRL, option ALT
 dc.b   0,t+33,2,no,no,no,no,no
* $40   -  kp. right -   -   -  left clr   clear is ESC
 dc.b   no,42,52,no,no,no,49,51
* $48 down  -   -   - ent  up kp-   -
 dc.b   55,no,no,no,48,50,21,no
* $50   -   - kp0 kp1 kp2 kp3 kp4 kp5    keypad 1 to 5 are F1 to F5
 dc.b   no,no,13,57,59,60,56,61
* $58 kp6 kp7   - kp8 kp9   -   -   -
 dc.b   10,63,no,8,16,no,no,no
 dcb.b  32,no

        end
