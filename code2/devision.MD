# Division in x86-64: Understanding DIV and IDIV

All right, let's do some division.

Suppose we want to calculate:

```text
100 / 7
```

In C, that's pretty straightforward:

```c
int result = 100 / 7;
int remainder = 100 % 7;
```

We get:

```text
result    = 14
remainder = 2
```

But how do we do this in assembly?

Well, x86 has two instructions for division:

- `div` – Unsigned division.
- `idiv` – Signed division.

And here's something interesting about them.

Unlike instructions such as `add`, where we explicitly specify the destination and source registers, division has some very specific register requirements.

You don't get to choose where the quotient and remainder go.

The processor already has that figured out.

Let's see what I mean.

## 1. The Strange Thing About DIV

Imagine we write:

```asm
mov rax, 100
mov rbx, 7

div rbx
```

You might expect the processor to divide `rax` by `rbx` and put the answer somewhere.

But where?

The `div` instruction has a fixed convention:

```text
Quotient  → RAX
Remainder → RDX
```

That's right. The quotient and remainder are always placed in those registers for 64-bit division.

You cannot specify different output registers.

And there's another important detail.

The dividend isn't just `RAX`.

For 64-bit division, the processor treats `RDX:RAX` as one combined 128-bit value.

Let's visualize that:

```text
        RDX                     RAX
┌──────────────────┬──────────────────┐
│    High 64 bits  │    Low 64 bits   │
└──────────────────┴──────────────────┘
             |
             v
       128-bit dividend
```

The colon means concatenation.

`RDX` contains the high 64 bits, and `RAX` contains the low 64 bits.

The processor divides this combined value by the operand you provide.

Afterward:

```text
RAX = Quotient
RDX = Remainder
```

So, the actual operation is:

```text
RDX:RAX / RBX

Quotient  → RAX
Remainder → RDX
```

This is an example of an instruction with **implicit operands**.

We only write:

```asm
div rbx
```

But the processor implicitly uses `RDX` and `RAX` as the dividend and result registers.

That's the first thing you need to remember.

## 2. Why Do We Need to Prepare RDX Before DIV?

Now, let's return to our example:

```asm
mov rax, 100
mov rbx, 7
div rbx
```

There's a problem here.

We put `100` into `RAX`, but what about `RDX`?

Remember, the processor doesn't divide `RAX` alone.

It divides:

```text
RDX:RAX
```

What if `RDX` contains some leftover value from an earlier operation?

Then our dividend isn't simply `100` anymore!

For example, imagine:

```text
RDX = 1
RAX = 100
```

The combined dividend is:

\[
2^{64}+100
\]

That's definitely not the number we wanted to divide.

So, when we want to divide an ordinary unsigned number stored in `RAX`, we need to clear the upper half first.

Like this:

```asm
mov rax, 100
xor edx, edx
mov rbx, 7

div rbx
```

Why `xor edx, edx`?

Remember our register-width rules?

Writing to a 32-bit register automatically zeroes the upper 32 bits of its corresponding 64-bit register.

So:

```asm
xor edx, edx
```

clears the entire `RDX` register.

Now the processor sees:

```text
RDX = 0
RAX = 100
```

Which means our combined dividend is simply:

```text
100
```

We can finally divide!

The result:

```text
RAX = 14
RDX = 2
```

Nice.

One important distinction: clearing `RDX` is required when we're dividing a single-width unsigned number stored in `RAX`. If we intentionally want to divide a full 128-bit dividend, then `RDX` is part of the input and must contain the actual high half. We shouldn't blindly clear it.

## 3. DIV vs IDIV: Unsigned and Signed Division

Before going further, let's understand the difference between the two instructions.

Imagine we have:

```text
100 / 7
```

Both signed and unsigned division produce:

```text
Quotient  = 14
Remainder = 2
```

No surprises.

But what happens when negative numbers enter the picture?

For example:

```text
-100 / 7
```

Now we need signed division.

That's where `idiv` comes in.

`div` interprets the dividend and divisor as unsigned integers.

`idiv` interprets them as signed integers using two's complement representation.

So:

```asm
div rbx
```

performs unsigned division, whereas:

```asm
idiv rbx
```

performs signed division.

The register locations are the same, but the way the values are interpreted is different.

## 4. Preparing the Dividend for Unsigned Division

Let's establish a general rule.

When dividing an ordinary unsigned number that fits in the low half of the dividend, the upper half must be zero.

For example, for 64-bit division:

```asm
mov rax, 100
xor edx, edx
mov rcx, 7

div rcx
```

For 32-bit division:

```asm
mov eax, 100
xor edx, edx
mov ecx, 7

div ecx
```

See the difference?

For 32-bit division, the processor uses:

```text
EDX:EAX
```

For 64-bit division, it uses:

```text
RDX:RAX
```

And in both cases, we're clearing the upper half of the dividend.

Here's the complete mapping:

| Division size | Dividend | Clear upper half |
|---|---|---|
| 8-bit | `AX` | `xor ah, ah` |
| 16-bit | `DX:AX` | `xor dx, dx` |
| 32-bit | `EDX:EAX` | `xor edx, edx` |
| 64-bit | `RDX:RAX` | `xor edx, edx` or `xor rdx, rdx` |

Notice that for 8-bit division, the dividend is `AX`, not `DX:AX`.

This is one of the differences worth remembering.

Let's try all four sizes.

### 8-bit unsigned division

```asm
mov al, 100
xor ah, ah
mov bl, 7

div bl
```

The processor divides:

```text
AX / BL
```

Afterward:

```text
AL = 14
AH = 2
```

### 16-bit unsigned division

```asm
mov ax, 100
xor dx, dx
mov bx, 7

div bx
```

The processor divides:

```text
DX:AX / BX
```

Afterward:

```text
AX = 14
DX = 2
```

### 32-bit unsigned division

```asm
mov eax, 100
xor edx, edx
mov ecx, 7

div ecx
```

The processor divides:

```text
EDX:EAX / ECX
```

Afterward:

```text
EAX = 14
EDX = 2
```

### 64-bit unsigned division

```asm
mov rax, 100
xor edx, edx
mov rcx, 7

div rcx
```

The processor divides:

```text
RDX:RAX / RCX
```

Afterward:

```text
RAX = 14
RDX = 2
```

There you go. Same operation, different operand sizes.

## 5. Signed Division: Why Do We Need CDQ and CQO?

Now let's tackle the interesting part.

Suppose we want to calculate:

```text
-100 / 7
```

We cannot simply clear the upper half of the dividend anymore.

Why?

Because negative numbers are represented using two's complement.

For a signed number, the upper half needs to contain the correct sign extension.

Let's use a 32-bit example.

```asm
mov eax, -100
```

The bit pattern stored in `EAX` is:

```text
0xFFFFFF9C
```

Why?

Because that's the two's complement representation of `-100`.

Now, remember that `idiv ecx` doesn't divide `EAX` alone.

It divides:

```text
EDX:EAX
```

We need to extend our negative value into the upper half.

This is where `cdq` comes in.

```asm
mov eax, -100
cdq
```

`cdq` takes the signed value in `EAX` and sign-extends it into `EDX:EAX`.

Since our number is negative, the upper half becomes all ones:

```text
EAX = 0xFFFFFF9C
EDX = 0xFFFFFFFF
```

Now the combined 64-bit value correctly represents `-100`.

We can divide:

```asm
mov ecx, 7
idiv ecx
```

The result:

```text
EAX = -14
EDX = -2
```

Exactly what we wanted!

### What About 64-bit Signed Division?

Same idea, different registers.

For 64-bit signed division, the dividend is:

```text
RDX:RAX
```

We use an instruction called `cqo`.

For example:

```asm
mov rax, -100
cqo
mov rcx, 7

idiv rcx
```

`cqo` sign-extends `RAX` into `RDX:RAX`.

Since `RAX` contains a negative number:

```text
RDX = 0xFFFFFFFFFFFFFFFF
```

Now `idiv` can correctly interpret the complete dividend as a signed 128-bit number.

And the result is:

```text
RAX = -14
RDX = -2
```

### The Complete Sign-Extension Family

There are actually four instructions for this:

| Instruction | Input | Output |
|---|---|---|
| `cbw` | `AL` | Sign-extends into `AX` |
| `cwd` | `AX` | Sign-extends into `DX:AX` |
| `cdq` | `EAX` | Sign-extends into `EDX:EAX` |
| `cqo` | `RAX` | Sign-extends into `RDX:RAX` |

These instructions don't take any explicit operands.

They already know which registers to use.

For example:

```asm
mov eax, -100
cdq
```

That's it.

The processor looks at the sign bit of `EAX` and fills the upper half with copies of that bit.

If the number is positive, the upper half becomes zero.

If it's negative, the upper half becomes all ones.

This is exactly what we need before signed division when the original dividend is stored only in the lower half.

## 6. The Complete Register Map

Let's put everything together.

This is the map you should keep nearby when working with `div` and `idiv`.

| Operand size | Dividend | Divisor | Quotient | Remainder |
|---|---|---|---|---|
| 8-bit | `AX` | `r/m8` | `AL` | `AH` |
| 16-bit | `DX:AX` | `r/m16` | `AX` | `DX` |
| 32-bit | `EDX:EAX` | `r/m32` | `EAX` | `EDX` |
| 64-bit | `RDX:RAX` | `r/m64` | `RAX` | `RDX` |

`r/m` means the divisor can be either a register or a memory operand.

For example:

```asm
div rcx
```

Or:

```asm
div qword [divisor]
```

You cannot provide an immediate operand directly:

```asm
div 7             ; Invalid
```

Instead, put the divisor into a register or memory:

```asm
mov rcx, 7
div rcx
```

Also notice that the operand size determines the width of the division. Writing `div ecx` selects 32-bit division, while `div rcx` selects 64-bit division.

## 7. Let's Put Everything Into One Reference

### Unsigned division

```asm
; 8-bit unsigned: 100 / 7

mov al, 100
xor ah, ah
mov bl, 7
div bl

; AL = 14
; AH = 2


; 16-bit unsigned: 100 / 7

mov ax, 100
xor dx, dx
mov bx, 7
div bx

; AX = 14
; DX = 2


; 32-bit unsigned: 100 / 7

mov eax, 100
xor edx, edx
mov ecx, 7
div ecx

; EAX = 14
; EDX = 2


; 64-bit unsigned: 1000000000000 / 7

mov rax, 1000000000000
xor edx, edx
mov rcx, 7
div rcx

; RAX = 142857142857
; RDX = 1
```

### Signed division

```asm
; 8-bit signed: -100 / 7

mov al, -100
cbw
mov bl, 7
idiv bl

; AL = -14
; AH = -2


; 16-bit signed: -100 / 7

mov ax, -100
cwd
mov bx, 7
idiv bx

; AX = -14
; DX = -2


; 32-bit signed: -100 / 7

mov eax, -100
cdq
mov ecx, 7
idiv ecx

; EAX = -14
; EDX = -2


; 64-bit signed: -1000000000000 / 7

mov rax, -1000000000000
cqo
mov rcx, 7
idiv rcx

; RAX = -142857142857
; RDX = -1
```

## 8. How Does Signed Division Handle the Remainder?

There's one interesting detail about `idiv` that you should understand.

Let's calculate:

```text
-100 / 7
```

We get:

```text
Quotient  = -14
Remainder = -2
```

Why is the remainder negative?

Because signed integer division truncates the quotient toward zero, and the remainder has the same sign as the dividend when it is nonzero.

The relationship is:

\[
Dividend = (Quotient \times Divisor) + Remainder
\]

For our example:

\[
-100 = (-14 \times 7) + (-2)
\]

Which gives:

\[
-100 = -98 - 2
\]

Correct!

Now compare this with another example:

```text
-7 / 2
```

The result is:

```text
Quotient  = -3
Remainder = -1
```

Not `-4` with a positive remainder.

This is important because `idiv` truncates toward zero rather than rounding down toward negative infinity.

Also, the absolute value of the remainder is always smaller than the absolute value of the divisor.

For example:

```text
-7 / 2

Quotient  = -3
Remainder = -1
```

The remainder is smaller than `2` in absolute value.

This is the same general signed division behavior used by C's integer division and remainder operators.

## 9. What Can Go Wrong? Divide Errors!

Now, here's something you need to be careful about.

The processor can raise a divide-error exception, called `#DE`.

There are two main situations where this happens.

### Division by Zero

Pretty obvious one.

You cannot divide by zero.

For example:

```asm
mov eax, 100
xor edx, edx
mov ecx, 0

div ecx
```

This causes a divide-error exception.

On Linux, an ordinary userspace program will typically receive `SIGFPE` and terminate if it doesn't handle the signal.

And no, `SIGFPE` doesn't necessarily mean your program performed floating-point arithmetic. It can also represent integer arithmetic exceptions.

So check your divisor before dividing when zero is possible.

### Quotient Overflow

This one is a little more interesting.

Remember that the quotient must fit into its designated result register.

For example, in 64-bit division:

```text
RAX = quotient
RDX = remainder
```

The quotient must fit into 64 bits.

Suppose the complete unsigned dividend is:

```text
RDX:RAX
```

And we divide it by `1`.

If `RDX` is nonzero, the dividend is at least \(2^{64}\).

That means the quotient cannot fit into `RAX`.

The processor raises `#DE`.

The same general problem exists for 32-bit and smaller divisions: the quotient must fit in the corresponding quotient register.

For signed division, the quotient must fit within the signed range of the destination.

For example, the smallest signed 64-bit integer is:

```text
-9223372036854775808
```

What happens if we divide it by `-1`?

Mathematically, the result is:

```text
9223372036854775808
```

But the largest signed 64-bit integer is:

```text
9223372036854775807
```

The result doesn't fit.

Therefore:

```asm
mov rax, 0x8000000000000000
cqo
mov rcx, -1
idiv rcx
```

causes a divide-error exception.

Even the remainder operation can't save us here. `idiv` calculates both quotient and remainder, and the instruction faults because the quotient cannot be represented.

### One More Thing: Don't Trust the Flags

After `div` or `idiv`, the arithmetic flags are undefined.

So don't do this:

```asm
div rcx
jz  zero_result
```

Expecting `ZF` to tell you whether the quotient was zero.

It doesn't work that way.

Instead, inspect the actual quotient and remainder registers using appropriate instructions.

## 10. Why Are These Registers Hardwired?

At this point, you might be wondering:

"Why can't I just tell the CPU to put the quotient in `rbx` and the remainder in `rcx`?"

Well, that's simply how the x86 instruction was designed.

The original 8086 architecture already had division instructions that used fixed register combinations such as:

```text
DX:AX
```

The quotient and remainder had predefined destinations.

Those conventions continued through later generations of x86, including 32-bit and 64-bit processors.

The modern 64-bit instruction uses:

```text
RDX:RAX
```

The instruction encoding doesn't provide fields for independently selecting arbitrary dividend, quotient, and remainder registers.

So we're stuck with the architectural convention.

Not that it's necessarily a bad thing. Once you understand it, using division becomes fairly predictable.

## One Last Thing

Let's summarize everything.

When you use `div` or `idiv`, remember that the processor already has specific registers for the dividend and results.

For 64-bit division:

```text
RDX:RAX / divisor

Quotient  → RAX
Remainder → RDX
```

For 32-bit division:

```text
EDX:EAX / divisor

Quotient  → EAX
Remainder → EDX
```

And for signed division, don't forget to sign-extend the dividend using `cbw`, `cwd`, `cdq`, or `cqo` when you're dividing a single-width value.

For unsigned division, clear the upper half instead.

Also, keep an eye on division by zero and quotient overflow. Both can cause `#DE`, which Linux normally delivers as `SIGFPE` to a userspace process.

Here's the little memory aid I want you to remember:

**`div` = Divide the double-width dividend by the divisor. Put the quotient in the low half and the remainder in the high half.**

Your job is to prepare the dividend correctly, choose the divisor, and select signed or unsigned division.

The processor takes care of the rest.

Cool. Now let's go use division in an actual assembly program.
