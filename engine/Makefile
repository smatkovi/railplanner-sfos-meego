# railplanner-engine: native build on the target (Sailfish mb2) or cross:
#   make CC=aarch64-linux-gnu-gcc
CC ?= gcc
CFLAGS ?= -O2
override CFLAGS += -std=gnu99
SRC = main.c soloader.c shims.c jni.c unzip.c
railplanner-engine: $(SRC) *.h
	$(CC) $(CFLAGS) -o $@ $(SRC) -Wl,--no-as-needed -lz -lm -ldl -lpthread -lrt $(LDFLAGS)
clean:
	rm -f railplanner-engine
