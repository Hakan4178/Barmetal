# SVM Dump V3.1 — Hardened Makefile
# Derleme zamanında maximum hata yakalama

KDIR := /lib/modules/$(shell uname -r)/build
PWD  := $(shell pwd)

obj-m += ring_minus_one.o
ring_minus_one-objs := main.o vmexit.o svm_dump.o npt_walk.o svm_trace.o svm_engine.o tsc_stealth.o svm_chardev.o svm_ghost.o svm_asm.o svm_spoof.o svm_npt_hook.o svm_decode.o svm_npf.o


ccflags-y += -Werror
ccflags-y += -Wextra -Wno-unused-parameter
ccflags-y += -Wformat=2
ccflags-y += -Wcast-align
ccflags-y += -Wstack-usage=1024
ccflags-y += -Wframe-larger-than=768
ccflags-y += -Wvla
ccflags-y += -Wundef
ccflags-y += -Wstrict-prototypes
ccflags-y += -Wmissing-prototypes
ccflags-y += -Warray-bounds=2
ccflags-y += -fno-asynchronous-unwind-tables
ccflags-y += -Wshift-overflow=2
ccflags-y += -Wimplicit-fallthrough

# GCC 12+ only flags (harmlessly ignored on older)
ccflags-y += $(call cc-option,-Wnull-dereference)
ccflags-y += $(call cc-option,-Wlogical-op)
ccflags-y += $(call cc-option,-Wduplicated-cond)
ccflags-y += $(call cc-option,-Wjump-misses-init)


# Daha küçük array/buffer'ları (4 byte) bile guard aralığına alır:
ccflags-y += $(call cc-option,--param=ssp-buffer-size=4)

# ─── Stealth & Optimization Flags ───
# -O2: Optimize for performance
# -g0: Do not generate debug info
# -mno-red-zone: Interrupt kernel stack collision avoidance
ccflags-y += -O2 -g0 -mno-red-zone

# ─── Bypass Host Kernel Spectre Mitigations (Retpoline/Rethunk) ───
# We are Ring -1. Performance is everything. Raw ret instructions yield 10-15% pipeline boost.
# Also disable objtool 'naked return' warnings gracefully.
ccflags-y += -mindirect-branch=keep
OBJECT_FILES_NON_STANDARD := y

# ─── Hedefler ───
all:
	$(MAKE) -C $(KDIR) M=$(PWD) modules
	@echo "[*] Stripping debug symbols for maximum Stealth and L1 Cache fit..."
	@strip --strip-debug ring_minus_one.ko
	@echo "[*] Compiling User-Space Tools..."
	@gcc -shared -fPIC -nostdlib matrix_hook.c -o matrix_hook.so
	@gcc svm_run.c -o svm_run

clean:
	$(MAKE) -C $(KDIR) M=$(PWD) clean
	@rm -f matrix_hook.so svm_run

# Sparse static analysis (C=1 for changed files, C=2 for all files)
sparse:
	$(MAKE) -C $(KDIR) M=$(PWD) C=2 CF="-D__CHECK_ENDIAN__" modules

# Cppcheck memory and boundary error check
cppcheck:
	cppcheck --enable=all --suppress=missingIncludeSystem .

.PHONY: all clean sparse cppcheck
