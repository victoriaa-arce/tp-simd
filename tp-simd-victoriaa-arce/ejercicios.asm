; Hace que los accesos a memoria por defecto se compilen como [rip + offset]
; en lugar de [offset_desde_el_0x0].
;
; Ver https://www.nasm.us/doc/nasmdoc7.html#section-7.2.1 para más información
DEFAULT REL

; El valor a poner en los campos `<ejercicio>_hecho` una vez estén completados
TRUE  EQU 1
; El valor a dejar en los campos `<ejercicio>_hecho` hasta que estén completados
FALSE EQU 0

; Offsets a utilizar durante la resolución del ejercicio.
PARTICLES_COUNT_OFFSET    EQU 56 ; ¡COMPLETAR!
PARTICLES_CAPACITY_OFFSET EQU 64 ; ¡COMPLETAR!
PARTICLES_POS_OFFSET      EQU 72 ; ¡COMPLETAR!
PARTICLES_COLOR_OFFSET    EQU 80 ; ¡COMPLETAR!
PARTICLES_SIZE_OFFSET     EQU 88 ; ¡COMPLETAR!
PARTICLES_VEL_OFFSET      EQU 96 ; ¡COMPLETAR!

section .rodata

; La descripción de lo hecho y lo por completar de la implementación en C del
; TP.
global ej_asm
ej_asm:
  .posiciones_hecho: db TRUE
  .tamanios_hecho:   db TRUE
  .colores_hecho:    db TRUE
  .orbitar_hecho:    db FALSE
  ALIGN 8
  .posiciones: dq ej_posiciones_asm
  .tamanios:   dq ej_tamanios_asm
  .colores:    dq ej_colores_asm
  .orbitar:    dq ej_orbitar_asm

; Máscaras y valores que puede ser útil cargar en registros vectoriales.
;
; ¡Agregá otras que veas necesarias!
ALIGN 16
ceros:      dd  0.0,    0.0,     0.0,    0.0
unos:       dd  1.0,    1.0,     1.0,    1.0

section .text

; Actualiza las posiciones de las partículas de acuerdo a la fuerza de
; gravedad y la velocidad de cada una.
;
; Una partícula con posición `p` y velocidad `v` que se encuentra sujeta a
; una fuerza de gravedad `g` observa lo siguiente:
; ```
; p := (p.x + v.x, p.y + v.y)
; v := (v.x + g.x, v.y + g.y)
; ```
;
; void ej_posiciones(emitter_t* emitter, vec2_t* gravedad);
ej_posiciones_asm:
	push RBP
	mov RBP, RSP
.debug
	mov rcx, [rdi + PARTICLES_COUNT_OFFSET]
	mov rdx, [rdi + PARTICLES_POS_OFFSET]
	mov r8,  [rdi + PARTICLES_VEL_OFFSET]
	movq xmm2, [rsi]            ; cargo gx y gy
    punpcklqdq xmm2, xmm2       ; duplica gx gy gx gy.
	xor r9, r9
	jmp .check

	.loop:
        ; Cuerpo del loop
		; cargo las posiciones de las particulas desde memoria en un reg xmm
		;lo mismo con la velocidad de las particulas
		; hago add con lo que hay en v
		; a v le agrego g 
		movups xmm0, [rdx+ r9*8];
		movups xmm1, [r8 + r9*8]
		addps  xmm0, xmm1
		movups [rdx + r9*8], xmm0

		addps xmm1, xmm2
    	movups [r8  + r9*8], xmm1
		add r9, 2 
	.check:
		cmp r9, rcx
		jb .loop
		pop RBP

		ret

; Actualiza los tamaños de las partículas de acuerdo a la configuración dada.
;
; Una partícula con tamaño `s` y una configuración `(a, b, c)` observa lo
; siguiente:
; ```
; si c <= s:
;   s := s * a - b
; sino:
;   s := s - b
; ```
;
; void ej_tamanios(emitter_t* emitter, float a, float b, float c);
ej_tamanios_asm:
	push RBP
	mov RBP, RSP

	mov r8, [rdi+PARTICLES_SIZE_OFFSET]
	mov r9, [rdi+PARTICLES_COUNT_OFFSET]
	xor r10, r10
	shufps xmm0, xmm0, 0 ;a
	shufps xmm1, xmm1, 0 ;b
	shufps xmm2, xmm2, 0 ;c 
	; en xmm0, xmm1 y xmm2 tengo a, b y c respectivamente
	jmp check_indice
loopp:
	movups xmm3, [r8+r10*4] ;tamaños de 4 particulas 
	;realizo por dos caminos
	;camino c <= tamaño 
	movaps xmm4, xmm3  
	mulps xmm4, xmm0
	subps xmm4, xmm1
	;camino alt
	movaps xmm5, xmm3
	subps  xmm5, xmm1

	;comparo si es realmente c <= tamaño
    movaps xmm6, xmm3
    cmpps  xmm6, xmm2, 5
	
	movaps xmm7, xmm6
	andps xmm7, xmm4
	andnps xmm6, xmm5
	orps xmm7, xmm6

	movups [r8 + r10*4], xmm7

	add r10, 4 ; cant de particulas por loop 
check_indice:
	cmp r10, r9
	jb loopp


	pop RBP
	ret

; Actualiza los colores de las partículas de acuerdo al delta de color
; proporcionado.
;
; Una partícula con color `(R, G, B, A)` ante un delta `(dR, dG, dB, dA)`
; observa el siguiente cambio:
; ```
; R = R - dR
; G = G - dG
; B = B - dB
; A = A - dA
; si R < 0:
;   R = 0
; si G < 0:
;   G = 0
; si B < 0:
;   B = 0
; si A < 0:
;   A = 0
; ```
;
; void ej_colores(emitter_t* emitter, SDL_Color a_restar);
ej_colores_asm:
	push RBP
	mov RBP, RSP

	mov RCX, [RDI + PARTICLES_COLOR_OFFSET]
	mov R9,  [RDI + PARTICLES_COUNT_OFFSET]
	mov   eax, esi
    movd  xmm7, eax
    pshufd xmm7, xmm7, 0

	xor rax, rax
	jmp checkear_indice
loop1:
	movdqu xmm0, [rcx+rax*4]
	psubusb xmm0, xmm7
	movdqa xmm1, [ceros]
	pmaxub xmm0, xmm1
	movdqu  [rcx+rax*4], xmm0
	add rax, 4 ;cant de particulas por loop.
checkear_indice:
	cmp rax, r9
	jb loop1

	pop RBP
	ret

; Calcula un campo de fuerza y lo aplica a cada una de las partículas,
; haciendo que tracen órbitas.
;
; La implementación ya está dada y se tiene en el enunciado una versión más
; "matemática" en caso de que sea de ayuda.
;
; El ejercicio es implementar una versión del código de ejemplo que utilice
; SIMD en lugar de operaciones escalares.
;
; void ej_orbitar(emitter_t* emitter, vec2_t* start, vec2_t* end, float r);
ej_orbitar_asm:
	ret
