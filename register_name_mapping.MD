# x86-64 Registers: One Register, Different Names

Let's say you're writing assembly and come across these instructions:

```asm
mov rax, 100
mov eax, 50
mov ax, 25
mov al, 10
```

Wait a minute.

Are `rax`, `eax`, `ax`, and `al` four different registers?

Nope!

They're actually different views of the same underlying register.

This is one of those things you need to understand before getting comfortable with x86-64 assembly. Otherwise, you'll eventually change one register and wonder why another one suddenly contains a completely different value.

Let's take `rax` as an example.

## 1. One Register, Different Widths

The `rax` register is 64 bits wide.

But x86-64 allows us to access smaller portions of it using different names.

Here's the breakdown:

```text
RAX (64 bits)

63                                      0
┌───────────────────────────────────────┐
│                                       │
└───────────────────────────────────────┘

EAX (32 bits)

                  31                  0
                  ┌───────────────────┐
                  │                   │
                  └───────────────────┘

AX (16 bits)

                           15        0
                           ┌─────────┐
                           │         │
                           └─────────┘

AH (8 bits)                    AL (8 bits)

                        15    8   7   0
                        ┌───────┬───────┐
                        │  AH   │  AL   │
                        └───────┴───────┘
```

Let's put that into a table:

| Register | Width | What it accesses |
|---|---:|---|
| `rax` | 64 bits | Entire register |
| `eax` | 32 bits | Bits 0–31 |
| `ax` | 16 bits | Bits 0–15 |
| `ah` | 8 bits | Bits 8–15 |
| `al` | 8 bits | Bits 0–7 |

Notice that `ah` and `al` are slightly different.

`al` accesses the lowest 8 bits, while `ah` accesses the next 8 bits.

Together, they make up `ax`.

And `ax` is simply the lowest 16 bits of `rax`.

So we're not dealing with five independent registers here. We're accessing different portions of the same register.

## 2. What About the Other Registers?

Now, this isn't something unique to `rax`.

The same idea applies to the other general-purpose registers.

Let's look at the original eight register families first.

| 64-bit | 32-bit | 16-bit | Low 8-bit | High 8-bit |
|---|---|---|---|---|
| `rax` | `eax` | `ax` | `al` | `ah` |
| `rbx` | `ebx` | `bx` | `bl` | `bh` |
| `rcx` | `ecx` | `cx` | `cl` | `ch` |
| `rdx` | `edx` | `dx` | `dl` | `dh` |
| `rsi` | `esi` | `si` | `sil` | — |
| `rdi` | `edi` | `di` | `dil` | — |
| `rbp` | `ebp` | `bp` | `bpl` | — |
| `rsp` | `esp` | `sp` | `spl` | — |

See the pattern?

Every general-purpose register has a 64-bit, 32-bit, 16-bit, and 8-bit form.

But there's one little exception.

Only the first four legacy registers have separately addressable high-byte registers:

```text
AH, BH, CH, DH
```

The remaining registers have low-byte forms, but no `SIH`, `DIH`, `BPH`, or `SPH` registers.

Now, x86-64 introduced eight additional general-purpose registers.

Meet `r8` through `r15`.

## 3. The Extended Registers: R8–R15

When AMD introduced the x86-64 architecture, it expanded the number of general-purpose registers from eight to sixteen.

These additional registers follow a slightly different naming convention.

For example:

```text
R8
R8D
R8W
R8B
```

And the same pattern continues for the other extended registers.

Here's the complete mapping:

| 64-bit | 32-bit | 16-bit | 8-bit |
|---|---|---|---|
| `r8` | `r8d` | `r8w` | `r8b` |
| `r9` | `r9d` | `r9w` | `r9b` |
| `r10` | `r10d` | `r10w` | `r10b` |
| `r11` | `r11d` | `r11w` | `r11b` |
| `r12` | `r12d` | `r12w` | `r12b` |
| `r13` | `r13d` | `r13w` | `r13b` |
| `r14` | `r14d` | `r14w` | `r14b` |
| `r15` | `r15d` | `r15w` | `r15b` |

Notice that these registers don't have names like `r8h` or `r9h`.

There are no separately addressable high-byte forms for these extended registers.

So, altogether, we have sixteen general-purpose register families, each accessible at different widths.

Pretty nice!

## 4. The Rule You Really Need to Remember

Now, here's where things get interesting.

Although these names refer to overlapping portions of the same register, writing to one portion doesn't always affect the rest of the register.

There is a very important rule in x86-64:

**Writing to a 32-bit register automatically zeroes the upper 32 bits of its corresponding 64-bit register.**

But writing to an 8-bit or 16-bit register does not.

Let's see what that means.

### Writing to RAX

Suppose we start with:

```asm
mov rax, 0xDEADBEEF12345678
```

Our register contains:

```text
RAX = 0xDEADBEEF12345678
```

Now let's write to `eax`:

```asm
mov eax, 0x11111111
```

What happens?

You might think we're only changing the lowest 32 bits.

But x86-64 does something special.

It automatically clears the upper 32 bits.

So we get:

```text
RAX = 0x0000000011111111
```

The upper half is zero!

This is not an accident. It's an architectural rule in 64-bit mode.

### What About AX?

Now try:

```asm
mov rax, 0xDEADBEEF12345678
mov ax, 0xAAAA
```

This time, only the lowest 16 bits change.

The result is:

```text
RAX = 0xDEADBEEF1234AAAA
```

The upper 48 bits remain untouched.

### What About AL?

Same idea:

```asm
mov rax, 0xDEADBEEF12345678
mov al, 0xBB
```

Now only the lowest byte changes:

```text
RAX = 0xDEADBEEF123456BB
```

And if we write to `ah`:

```asm
mov rax, 0xDEADBEEF12345678
mov ah, 0xCC
```

We get:

```text
RAX = 0xDEADBEEF1234CC78
```

Only bits 8–15 changed.

Let's summarize:

| Destination | What happens to upper bits? |
|---|---|
| `rax` | Entire 64-bit value is overwritten |
| `eax` | Upper 32 bits are zeroed |
| `ax` | Upper 48 bits remain unchanged |
| `al` | Upper 56 bits remain unchanged |
| `ah` | All bits outside 8–15 remain unchanged |

This distinction is extremely important.

For example:

```asm
mov eax, 5
```

Doesn't mean "change the bottom half and leave the rest alone."

It means:

```text
RAX = 0x0000000000000005
```

That upper half is gone.

And this is why you'll frequently see:

```asm
xor eax, eax
```

Used to clear a register.

It clears all 64 bits of `rax`, because writing to `eax` zeroes the upper half automatically.

It's also typically a shorter encoding than `xor rax, rax`.

### Why Doesn't Writing to AX Behave the Same Way?

Good question.

This behavior is partly about backward compatibility.

Older x86 programs expected an instruction such as:

```asm
mov ax, 5
```

to modify only the 16-bit `ax` register.

Changing that behavior would break existing software.

When x86-64 introduced 64-bit registers, it established the zero-extension behavior for 32-bit destination writes without changing the old behavior of 8-bit and 16-bit writes.

So we ended up with this useful rule:

- 8-bit writes: preserve the rest.
- 16-bit writes: preserve the rest.
- 32-bit writes: zero the upper 32 bits.
- 64-bit writes: replace the entire register.

Remember that.

## 5. One Little Gotcha: AH, BH, CH, and DH

Before moving on, there's another interesting x86-64 detail.

Remember these registers?

```text
AH
BH
CH
DH
```

They're the high-byte portions of the first four legacy registers.

But there's a restriction.

They cannot be encoded in an instruction that uses a REX prefix.

What's a REX prefix?

It's an instruction prefix introduced in x86-64 to support features such as:

- 64-bit operand sizes.
- Access to the extended registers `r8`–`r15`.
- Access to the newer low-byte registers such as `sil`, `dil`, `bpl`, and `spl`.

The problem is that the encodings for the high-byte registers overlap with the encodings used for those newer low-byte registers when a REX prefix is present.

So, for example:

```asm
mov ah, 10
```

is valid without a REX prefix.

But an instruction that requires a REX prefix cannot simultaneously refer to `ah`.

This is why you may occasionally see strange assembler errors when mixing high-byte registers with 64-bit operands or extended registers.

For now, the practical rule is simple:

**Avoid AH, BH, CH, and DH in new 64-bit assembly unless you specifically need them.**

Use the regular low-byte registers instead.

## 6. Now Let's Look at DIV: Where Does It Put the Results?

All right, let's connect these register mappings to an actual CPU instruction.

Suppose you want to divide two numbers.

You might write:

```asm
mov rax, 100
mov rbx, 7
div rbx
```

Where does the result go?

You might expect something like:

```text
RAX = 14
RBX = 2
```

But nope!

The `div` instruction has a fixed register convention.

You don't get to choose where the quotient and remainder go.

For a 64-bit division:

| Value | Register |
|---|---|
| Dividend (high half) | `rdx` |
| Dividend (low half) | `rax` |
| Divisor | Explicit operand |
| Quotient | `rax` |
| Remainder | `rdx` |

That's right.

The dividend is actually the combined 128-bit value `RDX:RAX`.

The CPU divides that value by the specified divisor.

The quotient goes into `RAX`, and the remainder goes into `RDX`.

This is an example of an instruction using **implicit operands**.

We only write the divisor in our assembly instruction:

```asm
div rbx
```

But the processor already knows where the dividend and results belong.

And this behavior changes depending on the operand size.

### The Complete DIV Register Map

Here's the full mapping:

| Division size | Dividend | Divisor | Quotient | Remainder |
|---|---|---|---|---|
| 8-bit | `AX` | `r/m8` | `AL` | `AH` |
| 16-bit | `DX:AX` | `r/m16` | `AX` | `DX` |
| 32-bit | `EDX:EAX` | `r/m32` | `EAX` | `EDX` |
| 64-bit | `RDX:RAX` | `r/m64` | `RAX` | `RDX` |

The `r/m` notation means the divisor can be either a general-purpose register or a memory operand of the appropriate size.

Notice that the dividend is twice as wide as the divisor.

For example, when dividing by a 64-bit operand, the CPU uses a 128-bit dividend made from `RDX:RAX`.

The colon means concatenation:

```text
RDX:RAX

RDX = high 64 bits
RAX = low 64 bits
```

Together, they form a 128-bit number.

This is why the `div` instruction needs both registers.

### Let's Try a 64-Bit Division

Suppose we want to calculate:

```text
100 / 7
```

We can write:

```asm
mov rax, 100
xor edx, edx
mov rbx, 7

div rbx
```

Why are we clearing `edx`?

Because the 64-bit dividend is `RDX:RAX`.

We only want to divide the number `100`, so the upper half must be zero.

After division:

```text
RAX = 14
RDX = 2
```

The quotient is `14`.

The remainder is `2`.

Notice something else:

```asm
xor edx, edx
```

We used `edx`, not `rdx`.

That's fine because writing to a 32-bit register zeroes its corresponding upper 32 bits.

So this instruction clears the entire `rdx` register.

### What About 32-Bit Division?

Same idea, but now we're using:

```text
EDX:EAX
```

For example:

```asm
mov eax, 100
xor edx, edx
mov ebx, 7

div ebx
```

After division:

```text
EAX = 14
EDX = 2
```

For 16-bit division:

```asm
mov ax, 100
xor dx, dx
mov bx, 7

div bx
```

The results are:

```text
AX = 14
DX = 2
```

And for 8-bit division:

```asm
mov ax, 100
mov bl, 7

div bl
```

The results are:

```text
AL = 14
AH = 2
```

Notice how the register mapping changes with the operand size.

And this is exactly why understanding register aliases matters.

`AX`, `EAX`, and `RAX` aren't unrelated registers. They're different-width views of the same underlying register.

The `div` instruction takes advantage of these different widths.

### One More Thing About DIV

`div` performs unsigned division.

If you want signed division, there's another instruction:

```asm
idiv
```

The destination mapping is the same:

```text
64-bit:

RAX = quotient
RDX = remainder
```

But the dividend must be prepared as a signed double-width value.

For example, if you're dividing a signed value already stored in `RAX`, you normally use:

```asm
cqo
idiv rbx
```

`cqo` sign-extends `RAX` into `RDX:RAX`.

For the smaller operand sizes, the corresponding sign-extension instructions are:

| Instruction | Operation |
|---|---|
| `cbw` | Sign-extend `AL` into `AX` |
| `cwd` | Sign-extend `AX` into `DX:AX` |
| `cdq` | Sign-extend `EAX` into `EDX:EAX` |
| `cqo` | Sign-extend `RAX` into `RDX:RAX` |

Also, division by zero or a quotient that cannot fit in the destination causes a divide-error exception (`#DE`). The instruction doesn't simply set a carry or overflow flag to tell you the result failed.

The arithmetic flags after `div` and `idiv` are undefined, so don't rely on them.

## 7. Another Register Family: XMM, YMM, and ZMM

Since we're talking about different-width views of registers, there's another family worth recognizing.

Remember the XMM registers we encountered when discussing floating-point arguments?

Modern x86 processors also support wider vector registers.

For example:

```text
XMM0 = 128 bits
YMM0 = 256 bits
ZMM0 = 512 bits
```

These are overlapping views of the same vector register, where the relevant processor extensions are supported.

Conceptually:

```text
ZMM0 (512 bits)
┌──────────────────────────────────────────────────┐
│                                                  │
│            512-bit vector register               │
│                                                  │
└──────────────────────────────────────────────────┘

YMM0 (256 bits)
                              ┌────────────────────┐
                              │     Lower 256      │
                              └────────────────────┘

XMM0 (128 bits)
                                                ┌────────────┐
                                                │ Lower 128  │
                                                └────────────┘
```

So, `xmm0` accesses the lower 128 bits, `ymm0` accesses the lower 256 bits, and `zmm0` accesses the full 512 bits.

This is similar in spirit to the general-purpose register aliases we've been studying, although vector-register operations have their own architectural rules.

For example, certain AVX and AVX-512 instructions have specific upper-bit clearing or preservation behavior.

You don't need to worry about all those details yet. Just recognize that these names are different-width views within the same vector-register family.

## 8. The Complete General-Purpose Register Map

Let's put the most important mappings in one place.

<escape>```text
                  64-bit      32-bit      16-bit      8-bit

Accumulator      RAX         EAX         AX          AH / AL
Base             RBX         EBX         BX          BH / BL
Counter          RCX         ECX         CX          CH / CL
Data             RDX         EDX         DX          DH / DL

Source Index     RSI         ESI         SI          SIL
Destination      RDI         EDI         DI          DIL
Base Pointer     RBP         EBP         BP          BPL
Stack Pointer    RSP         ESP         SP          SPL

Extended 8       R8          R8D         R8W         R8B
Extended 9       R9          R9D         R9W         R9B
Extended 10      R10         R10D        R10W        R10B
Extended 11      R11         R11D        R11W        R11B
Extended 12      R12         R12D        R12W        R12B
Extended 13      R13         R13D        R13W        R13B
Extended 14      R14         R14D        R14W        R14B
Extended 15      R15         R15D        R15W        R15B
```</escape>

Remember that only the first four registers have separately accessible high-byte forms.

## One Last Thing

The important idea behind all of this is that register names don't always represent independent storage locations.

`RAX`, `EAX`, `AX`, `AH`, and `AL` are different ways of accessing portions of the same architectural register.

The same applies to the other general-purpose register families.

And instructions such as `div` take advantage of these register relationships. They have predefined input and output registers, and the operand size determines which portions are used.

So, when you see:

```asm
div rbx
```

Don't think that `div` only operates on `rbx`.

It also implicitly uses `RDX:RAX`, and places the quotient and remainder back into `RAX` and `RDX`.

That's the kind of thing you need to become comfortable with when reading assembly.

Cool. Now you know how register names, register widths, and implicit instruction operands fit together.
