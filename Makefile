# Copyright (C) 2001 Vasili Gavrilov. GNU GPL v2 or later. Hardened 2026.
#
# ais-style build. Honors the standard variables (CC CFLAGS CPPFLAGS LDFLAGS
# LDLIBS); project-required flags are APPENDED, never override yours. Drop in a
# .c -- here or one directory down -- and it compiles, no editing this file.
#   make | make release | make debug | make pedantic | make ut | make ut-asan | make clean
SHELL = /bin/sh

BIN     = aisconfig
TESTBIN = aisconfig_ut

CC       ?= cc
CFLAGS   ?= -O2
CPPFLAGS ?=
LDFLAGS  ?=
LDLIBS   ?=

# project-required flags, applied alongside (not over) the user's
STD  = -std=c99
WARN = -W -Wall
PROJ = $(STD) $(WARN)

# every *.c at top level or one dir down; add a file, no edit needed
SOURCES.c := $(wildcard *.c) $(wildcard */*.c)
OBJS       = $(SOURCES.c:.c=.o)

debug    : CFLAGS = -g -O0
debug    : WARN  += -Wundef
pedantic : STD    = -std=c99 -pedantic
pedantic : WARN  += -Wshadow -Wundef -Wstrict-prototypes -Wmissing-prototypes -Wmissing-declarations
release  : CFLAGS = -O2

.SUFFIXES:
.SUFFIXES: .d .o .h .c
%.o: %.c
	$(CC) $(PROJ) $(CPPFLAGS) $(CFLAGS) -MMD -c $< -o $@

.PHONY: all release debug pedantic ut ut-asan clean modeclean

# all comes FIRST on purpose: make's default goal is the first non-special
# target in the file, and .PHONY / .SUFFIXES / pattern rules do not count. With
# modeclean written above this line, a bare `make` -- the command the README
# leads with -- quietly ran `rm -f` on the objects and the binary, built
# nothing, and exited 0. It looked exactly like an up-to-date no-op.
all: $(BIN)

# A mode target changes CFLAGS, and a target-specific variable does NOT invalidate
# an existing .o. So `make` then `make debug` reported "Nothing to be done" and
# left you the -O2 objects while you believed you had a debug build. Each mode
# drops the objects first; `all` does not, so the ordinary edit-build loop is
# still incremental.
modeclean:
	@rm -f $(OBJS) $(OBJS:.o=.d) $(BIN)

release debug pedantic: modeclean
	@$(MAKE) --no-print-directory $(BIN) STD='$(STD)' WARN='$(WARN)' CFLAGS='$(CFLAGS)'

$(BIN): $(OBJS)
	$(CC) $(PROJ) $(CFLAGS) $(LDFLAGS) -o $(BIN) $(OBJS) $(LDLIBS)

# ut: all sources with -DUNIT_TEST -- main.c's main() compiles out, tests.c's in.
$(TESTBIN): $(SOURCES.c)
	$(CC) $(PROJ) -g -DUNIT_TEST $(CPPFLAGS) $(SOURCES.c) -o $(TESTBIN) $(LDLIBS)
ut: $(TESTBIN)
	./$(TESTBIN)

# ut-asan: the same tests under AddressSanitizer + UBSan. A leak, overflow, or
# UB aborts with a file:line report instead of passing silently. Run before
# tagging a release (and in CI). A fresh build each time, not the plain objects.
ut-asan: $(SOURCES.c)
	$(CC) $(PROJ) -g -DUNIT_TEST -fsanitize=address,undefined -fno-omit-frame-pointer \
		$(CPPFLAGS) $(SOURCES.c) -o $(TESTBIN) $(LDLIBS)
	./$(TESTBIN)

clean:
	-rm -f $(BIN) $(TESTBIN) $(OBJS) $(OBJS:.o=.d)

-include $(OBJS:.o=.d)
