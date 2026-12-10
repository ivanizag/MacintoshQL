* The Mac's keyboard, as the QL's
*
* The keyboard talks to the VIA's shift register, with the clock on CB1 and
* the data on CB2 (Inside Macintosh III-30). The Mac starts every exchange:
* it shifts a command out under the keyboard's clock, then, at the shift
* register interrupt that says it has gone, turns the register around and
* shifts the answer in. As the Plus's ROM does it ($4025a4): the keyboard only
* starts its clock when the data line goes low, which shifting out under its
* clock does not do, so a byte of zeros is shifted out under the VIA's own
* clock first; and the last bit of a command is held for the keyboard to
* read, a quarter of a millisecond, before the register turns round (Guide
* to the Macintosh Family Hardware, 2nd ed., p. 182). Model Number first,
* which resets the keyboard, then Inquiry, over and over: the keyboard
* answers it with a key transition, or with Null after a quarter of a second. A key of the keypad or an arrow
* comes as the prefix $79 and then, asked for with Instant, its transition.
* A transition is the key code in bits 6 to 1, bit 7 set for a release. Here
* the keys of the keypad and the arrows get $40 added to their codes.
*
* Each transition is kept two ways. In the QL's key matrix, a byte a row of
* the keys held, for KEYROW: there each Mac key is the QL key in its place,
* whatever its keycap says (qlkeys). And, for a key going down, as an entry
* in the key queue that the IPC hands Minerva: the Mac key code, and a
* nibble of the Mac's modifiers held, Command 1, Option 2 and Shift 4. The
* last key down being still held is what makes Minerva repeat it.
*
* Minerva gives each key read to hal_kbenc, through a patch of ip_kbrd, to
* be made into a character. That uses the keyboard layout chosen on the disk
* (hs_kbd; src/hal/layouts.asm): Shift and Caps Lock as on the Mac, Option
* for the character the layout has on the key with Option, if any, and as
* ALT otherwise; Command is CTRL. The dead keys of the layout put their
* accent on the next letter. The keys that are not characters are QL keys
* for Minerva's own encoder: the arrows, TAB, ENTER, space, ESC on Clear, F1
* to F5 on the keypad's 1 to 5.
*
* The keypad's +, *, / and = come from the keyboard as the arrows with Shift
* around them: an arrow within a tick of Shift going down is one of those.
* The keypad's 0 shows the keycaps diagram, and takes it away (kcaps.asm).
* The keypad's 6 changes how the colours are made black and white (screen.asm).
*
* The QL's key number is 8*(7-row)+bit, for the bit of KEYROW(row).

        xdef    hal_kbin,hal_kbsr,hal_kbtk,hal_kbenc,hal_layout
        xref    lay_tab,hal_drkey

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

kb.inq   equ    $10             Inquiry
kb.inst  equ    $14             Instant
kb.model equ    $16             Model Number
kb.null  equ    $7b             nothing happened
kb.pref  equ    $79             a key of the keypad follows
kb.wait  equ    25              ticks to wait for an answer before starting over
kb.hold  equ    200             loops the last bit of a command is held, the ROM's

mk.cmd   equ    $37             the Mac's modifiers, $37 to $3a: Command,
mk.shf   equ    $38               Shift,
mk.caps  equ    $39               Caps Lock
mk.opt   equ    $3a               and Option
mk.space equ    $31             the space bar
mk.kc    equ    $52             the keypad's 0: the keycaps diagram
mk.cm    equ    $58             the keypad's 6: the next colour map
mk.dr    equ    $59             the keypad's 7: the drives (drives.asm)
mk.ops   equ    $7a             the keypad's + * / =, as given to them here

acr.sout equ    %00011100       shift out under the external clock
acr.sphi equ    %00011000       shift out under the VIA's clock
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
        clr.b   hv_kmod(a0)
        clr.b   hv_dead(a0)
        clr.b   hv_ops(a0)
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
        move.w  sr,-(sp)
        or.w    #$0700,sr
        move.b  via_acr,d1
        and.b   #255-acr.smsk,d1
        move.b  d1,via_acr      the shift register off
        clr.b   via_sr
        or.b    #acr.sphi,d1
        move.b  d1,via_acr
        clr.b   via_sr          zeros out: the data line low, to be clocked
        nop
        and.b   #255-acr.smsk,d1
        move.b  d1,via_acr
        or.b    #acr.sout,d1
        move.b  d1,via_acr      out under the keyboard's clock
        move.b  d0,via_sr       the command
        move.w  (sp)+,sr
        rts

* The shift register interrupt
* a0 -ip - hal_base
* d0-d1 destroyed
hal_kbsr
        cmp.b   #1,hv_kbst(a0)
        bne.s   answer
        move.b  #2,hv_kbst(a0)  the command has gone: listen
        move.b  #1<<via..sr,via_ifr
        move.w  #kb.hold,d1     once the keyboard has read the last bit
hold
        dbra    d1,hold
        move.b  via_acr,d1
        and.b   #255-acr.smsk,d1
        or.b    #acr.sin,d1
        move.b  d1,via_acr
        tst.b   via_sr          which starts the shifting in
        rts

answer
        move.b  via_sr,d0       the answer, which clears the interrupt
        tst.b   hv_kbst(a0)
        beq.l   tkrts           nobody asked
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
        bsr.l   kmods
        bsr.l   kpops
        cmp.b   #mk.kc,d1
        beq.l   kcaps
        cmp.b   #mk.cm,d1
        beq.l   cmap
        cmp.b   #mk.dr,d1
        beq.l   drives
        tst.b   d0
        bmi.s   look            releases always count
        tst.b   hv_kcap(a0)
        beq.s   look
        tst.b   hv_ovdr(a0)
        beq.s   kcshown
        cmp.b   #mk.cmd,d1      the drives are shown: keys are theirs
        bcs.s   drkey
        cmp.b   #mk.opt,d1
        bls.s   keyrts
drkey
        movem.l d5-d6/a2,-(sp)
        bsr.l   hal_drkey
        movem.l (sp)+,d5-d6/a2
        rts
kcshown
        cmp.b   #mk.cmd,d1      the diagram is shown: only the modifiers count
        bcs.s   keyrts
        cmp.b   #mk.opt,d1
        bhi.s   keyrts
look
        lea     qlkeys(pc),a1
        move.b  0(a1,d1.w),d2   its QL key
        cmp.b   #qk.none,d2
        beq.s   nomat           none: queued all the same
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
press
        move.b  d1,hv_last(a0)
        st      hv_held(a0)
        bra.l   queue
nomat
        tst.b   d0
        bpl.s   press
        bra.s   last
release
        bclr    d3,(a1)
last
        cmp.b   hv_last(a0),d1
        bne.s   keyrts
        clr.b   hv_held(a0)     the last key down is up
keyrts
        rts

* Keep the Mac's modifiers held, in hv_kmod, for key code d1
kmods
        moveq   #0,d2
        move.b  d1,d2
        sub.b   #mk.cmd,d2
        bcs.s   keyrts
        cmp.b   #mk.opt-mk.cmd,d2
        bhi.s   keyrts
        move.b  modbit(pc,d2.w),d2
        tst.b   d0
        bmi.s   modup
        bset    d2,hv_kmod(a0)
        cmp.b   #mk.shf,d1
        bne.s   moddrw
        move.b  hs_tick+3(a0),hv_shtk(a0) when Shift went down
        bra.s   moddrw
modup
        bclr    d2,hv_kmod(a0)
moddrw
        tst.b   hv_kcap(a0)
        beq.s   keyrts
        st      hv_kdraw(a0)    the diagram shows another layer
        rts

modbit
        dc.b    0,2,3,1         Command, Shift, Caps Lock, Option

* The arrow in d1 is one of the keypad's + * / = if it went down within a
* tick of Shift, and then until it goes up: d1 is made mk.ops to mk.ops+3
kpops
        moveq   #3,d2
        lea     arrows(pc),a1
oplp
        cmp.b   0(a1,d2.w),d1
        dbeq    d2,oplp
        bne.s   oprts
        tst.b   d0
        bmi.s   opup
        btst    #2,hv_kmod(a0)
        beq.s   oprts           no Shift
        move.b  hs_tick+3(a0),d3
        sub.b   hv_shtk(a0),d3
        cmp.b   #1,d3
        bhi.s   oprts           Shift has been down a while: an arrow
        bset    d2,hv_ops(a0)
        bra.s   opis
opup
        bclr    d2,hv_ops(a0)
        beq.s   oprts
opis
        moveq   #mk.ops,d1
        add.b   d2,d1
oprts
        rts

arrows
        dc.b    $46,$42,$4d,$48 left +, right *, up /, down =

* The keypad's 0 shows the keycaps diagram, or takes it away
kcaps
        tst.b   d0
        bmi.s   oprts
        tst.b   hv_ovdr(a0)
        beq.s   kcflip
        clr.b   hv_ovdr(a0)     the drives shown: the keycaps instead
        st      hv_kdraw(a0)
        rts
kcflip
        not.b   hv_kcap(a0)
        beq.s   kcoff
        st      hv_kdraw(a0)
        clr.b   hv_held(a0)     nothing repeats behind it
        rts
kcoff
        move.w  #256,hv_force(a0) the QL's screen all over it again
        rts

* The keypad's 7 shows the drives, or takes them away
drives
        tst.b   d0
        bmi.s   cmrts
        tst.b   hv_kcap(a0)
        beq.s   dron
        tst.b   hv_ovdr(a0)
        beq.s   drshow          the keycaps shown: the drives instead
        clr.b   hv_kcap(a0)
        clr.b   hv_ovdr(a0)
        move.w  #256,hv_force(a0) the QL's screen all over it again
        rts
dron
        st      hv_kcap(a0)
        clr.b   hv_held(a0)     nothing repeats behind it
drshow
        st      hv_ovdr(a0)
        st      hv_kdraw(a0)
        clr.b   hv_dmsg(a0)
        rts

* The keypad's 6: the next way to make the colours black and white
cmap
        tst.b   d0
        bmi.s   cmrts
        addq.b  #1,hv_cmap(a0)
        cmp.b   #cm.n,hv_cmap(a0)
        bcs.s   cmrts
        clr.b   hv_cmap(a0)
cmrts
        rts

* Queue key code d1, with the Mac's modifiers held
queue
        moveq   #7,d4
        and.b   hv_kmod(a0),d4
        moveq   #0,d2
        move.b  hv_kqn(a0),d2
        cmp.b   #16,d2
        bcc.l   oprts           full: the key is lost
        lea     hv_kq(a0),a1
        add.w   d2,a1
        move.b  d4,(a1)+
        move.b  d1,(a1)+
        addq.b  #2,hv_kqn(a0)
        rts

* The keyboard encoder, which Minerva's ip_kbrd calls: a key of the queue in
* d1 and d2 to a character, or to a QL key for the encoder in a3, with the
* returns of an encoder (Minerva's tb/english/kbenc.asm)
* d1 -i o- the Mac key code / special, or the character
* d2 -i  - Command 1, Option 2, Shift 4
* a3 -ip - Minerva's encoder
* a4 -ip - the system variables' extension
* d0/d2/d6/a0-a1 destroyed
hal_kbenc
        movem.l d3-d4/a2,-(sp)
        lea     hal_base,a0
        and.w   #$7f,d1
        and.w   #7,d2
        cmp.b   #$40,d1
        bcc.l   keypad
        bsr.l   hal_layout
        lea     lay.tabs(a1),a2
        btst    #0,d2
        bne.l   ctrl
        btst    #1,d2
        bne.s   option
        bsr.l   plain
        beq.l   toql            not a character
char
        cmp.b   #5,d0
        bhi.s   nodead
        move.b  d0,hv_dead(a0)  a dead key: wait for the letter
        bra.s   ignore
nodead
        moveq   #0,d3
        move.b  hv_dead(a0),d3
        beq.s   put
        clr.b   hv_dead(a0)
        cmp.b   #' ',d0
        bne.s   accent
        lea     lay.dead-1(a1),a2
        move.b  0(a2,d3.w),d0   space: the accent alone
        beq.s   ignore          which the QL hasn't got
        bra.s   put
accent
        lea     lay.trip(a1),a1
trlp
        move.b  (a1)+,d4
        beq.s   put             it doesn't go on this letter: the letter alone
        cmp.b   d4,d3
        bne.s   trnext
        cmp.b   (a1),d0
        bne.s   trnext
        move.b  1(a1),d0
        bra.s   put
trnext
        addq.l  #2,a1
        bra.s   trlp

put
        and.w   #$ff,d0
        move.w  d0,d1
ret2
        movem.l (sp)+,d3-d4/a2
        addq.l  #2,(sp)         a character
        rts
ignore
        movem.l (sp)+,d3-d4/a2
        addq.l  #4,(sp)         nothing
        rts

* Option: its character, if the key has one, else ALT and the character
option
        moveq   #lay.opt,d3
        btst    #2,d2
        beq.s   optlay
        addq.b  #lay.shf,d3
optlay
        bsr.l   layer
        bne.s   char
        bsr.l   plain
        beq.s   toql
        cmp.b   #5,d0
        bls.s   toql            a dead key: ALT and the QL key
        clr.b   hv_dead(a0)
alt
        and.w   #$ff,d0
        lsl.w   #8,d0
        st      d0              the character after the ALT prefix
        move.w  d0,d1
        bra.s   ret2

* Command: CTRL and the character, made as Minerva's encoder makes it
ctrl
        moveq   #0,d3
        btst    #2,d2
        beq.s   ctlay
        moveq   #lay.shf,d3
ctlay
        bsr.l   layer
        beq.s   toql
        cmp.b   #5,d0
        bls.s   toql
        clr.b   hv_dead(a0)
        sub.b   #$60,d0
        bpl.s   ctalt
        add.b   #$c0,d0
ctalt
        btst    #1,d2
        bne.s   alt             and ALT too
        bra.l   put

* The keypad: what isn't a character is a QL key
keypad
        lea     kpchars(pc),a1
kplp
        move.b  (a1)+,d0
        beq.s   toql
        cmp.b   d0,d1
        beq.s   kpis
        addq.l  #1,a1
        bra.s   kplp
kpis
        clr.b   hv_dead(a0)
        move.b  (a1),d0
        bra.l   put

* A QL key and SHIFT, CTRL and ALT for Minerva's encoder
toql
        cmp.b   #mk.space,d1
        bne.s   tonosp
        tst.b   hv_dead(a0)
        beq.s   tonosp
        moveq   #' ',d0         space after a dead key: its accent alone
        bra.l   nodead
tonosp
        cmp.b   #mk.caps,d1
        beq.s   tokey           an accent waits through Caps Lock
        clr.b   hv_dead(a0)
tokey
        lea     qlkeys(pc),a1
        move.b  0(a1,d1.w),d0
        cmp.b   #qk.none,d0
        beq.l   ignore
        move.b  sca(pc,d2.w),d3
        btst    #qk.ctrl,d0
        beq.s   tonoct
        or.b    #2,d3
tonoct
        and.w   #$3f,d0
        move.w  d0,d1
        moveq   #7,d2
        and.b   d3,d2
        movem.l (sp)+,d3-d4/a2
        jmp     (a3)

sca
        dc.b    0,2,1,3,4,6,5,7 Command, Option, Shift to SHIFT 4, CTRL 2, ALT 1

* The character of key d1 with Shift and Caps Lock as held
* d0 -  o- the character, 0 for none, 1 to 5 for a dead key; flags set
plain
        moveq   #0,d3
        btst    #2,d2
        beq.s   plcaps
        moveq   #lay.shf,d3
plcaps
        move.l  a1,-(sp)
        move.l  hal_base+hv_sv,a1
        tst.b   sv_caps(a1)
        move.l  (sp)+,a1
        beq.s   layer
        addq.b  #lay.caps,d3

* The character of key d1 in layer d3 of the layout's in a2
layer
        lsl.w   #6,d3           *lay.keys
        add.w   d1,d3
        move.b  0(a2,d3.w),d0
        rts

* The keyboard layout chosen
* a1 -  o- its table
hal_layout
        lea     lay_tab(pc),a1
        move.l  hal_base+hs_kbd,d0
        cmp.w   (a1),d0
        bcs.s   laythis
        moveq   #0,d0           there is no such layout: the first
laythis
        add.w   d0,d0
        add.w   2(a1,d0.w),a1
        rts

* The keypad's characters: key code, character
kpchars
        dc.b    $41,'.',$4e,'-',$5b,'8',$5c,'9'
        dc.b    mk.ops,'+',mk.ops+1,'*',mk.ops+2,'/',mk.ops+3,'='
        dc.b    0
        ds.w    0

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
* $50   -   - kp0 kp1 kp2 kp3 kp4 kp5    keypad 1 to 5 are F1 to F5, 0 the diagram
 dc.b   no,no,no,57,59,60,56,61
* $58 kp6 kp7   - kp8 kp9   -   -   -    keypad 6 the colours, 7 the drives
 dc.b   no,no,no,8,16,no,no,no
* $60 on: none, the keypad's + * / = among them, at mk.ops
 dcb.b  32,no

        end
