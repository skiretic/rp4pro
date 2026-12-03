# Build natively on aarch64 (OrbStack "debian" VM): make
CC      ?= gcc
CFLAGS  ?= -O2 -Wall -Wextra -Wno-unused-parameter
OUT     ?= /Volumes/rp4build/demo/rp4demo

all: $(OUT)

$(OUT): rp4demo.c
	mkdir -p $(dir $(OUT))
	$(CC) $(CFLAGS) -static -o $@ $< -lm
	strip $@

shots: $(OUT)
	mkdir -p /Volumes/rp4build/demo/shots
	$(OUT) --headless 200 --screen menu --out /Volumes/rp4build/demo/shots/menu
	$(OUT) --headless 300 --screen pad --out /Volumes/rp4build/demo/shots/pad
	$(OUT) --headless 1800 --screen game --out /Volumes/rp4build/demo/shots/game
	$(OUT) --headless 1800 --rotate 3 --screen game --out /Volumes/rp4build/demo/shots/game_rot3

clean:
	rm -f $(OUT)

.PHONY: all shots clean
