* Boot blocks of MacintoshQL for the Macintosh Plus
*
* The ROM reads blocks 0 and 1 of the disk to (a6), checks for 'LK' and, if
* the high byte of bbVersion is $44, calls them with jsr 2(a6) before
* mounting any volume. We never return: the ROM's own disk driver reads what
* follows the boot blocks to the stage, and we jump to it with the
* interrupts masked. From there on the Mac ROM is not used.
*
* paylen is filled in by tools/mkdisk.py. The code is position independent:
* the ROM decides where the boot blocks go.

        include 'dev7_mql_inc_hal'

        section boot

bb      dc.w    $4c4b           bbID 'LK'
        bra.l   start           bbEntry, called by the ROM
        dc.w    $4418           bbVersion: $44, run this code
        dcb.b   $96-8,0         the rest of the Mac boot block header
paylen  dc.l    0               bytes to read, a multiple of 512

start
        lea     pb(pc),a0       our parameter block, all zeroes
        move.w  $210,22(a0)     ioVRefNum = BootDrive
        move.w  $b34,24(a0)     ioRefNum = the driver the ROM booted with
        move.l  #stage,32(a0)   ioBuffer
        move.l  paylen(pc),36(a0) ioReqCount
        move.w  #1,44(a0)       ioPosMode = fsFromStart
        move.l  #1024,46(a0)    ioPosOffset: right after the boot blocks
        dc.w    $a002           _Read
        tst.w   d0
        bne.s   fail
        move.w  #$2700,sr       from here on, the machine is ours
        jmp     stage           what was read starts with its entry
fail
        move.w  d0,d7           the error in d7 for the debugger
hang
        bra.s   hang

        ds.w    0
pb      dcb.b   50,0            ParamBlockRec (ioParam)

        end
