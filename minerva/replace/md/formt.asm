* MacintoshQL: format a microdrive medium, an image in RAM
*
* The hardware layer writes a whole new tape at once (src/hal/mdv.asm).
* d0 -  o- error code
* d1 -i o- number of the drive to format / number of sectors good
* d2 -  o- number of sectors found
* a1 -i  - pointer to the medium name
        xdef    md_formt

        section md_formt

hal     equ     $3c0000

md_formt
        jmp     hal+$118

        end
