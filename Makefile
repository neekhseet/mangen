CC       ?= cc
CFLAGS   ?= -std=c11 -O2 -Wall -Wextra -Wpedantic
CPPFLAGS += -D_DEFAULT_SOURCE -Iincludes -MMD -MP

VERSION  := $(shell git describe --tags --always --dirty 2>/dev/null || echo unknown)
CPPFLAGS += -DVERSION='"$(VERSION)"'

BIN   := mangen
BUILD := build

SRCS := main.c $(wildcard sources/*.c)
OBJS := $(patsubst %.c,$(BUILD)/%.o,$(notdir $(SRCS)))
DEPS := $(OBJS:.o=.d)

.PHONY: all test clean

all: $(BIN)

$(BIN): $(OBJS)
	$(CC) $(CFLAGS) -o $@ $^

vpath %.c sources

$(BUILD)/%.o: %.c | $(BUILD)
	$(CC) $(CPPFLAGS) $(CFLAGS) -c -o $@ $<

$(BUILD):
	mkdir -p $@

test: $(BIN)
	sh tests/e2e.sh ./$(BIN)

clean:
	rm -rf $(BUILD) $(BIN)

-include $(DEPS)