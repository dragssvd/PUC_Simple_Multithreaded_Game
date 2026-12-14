# Linux only: POSIX shared memory (shm_open/mmap), process-shared semaphores, pthreads, ncurses.
# -fcommon: the headers define shared globals, which GCC 10+ rejects by default.
SUBFLAGS = CFLAGS="-I. -fcommon"
.PHONY: all server player clean run-server run-player
all: server player
server:
	$(MAKE) -C _Server $(SUBFLAGS)
player:
	$(MAKE) -C _Player $(SUBFLAGS)
run-server: server
	cd _Server && ./main
run-player: player
	cd _Player && ./main
clean:
	rm -f _Server/*.o _Player/*.o _Server/main _Player/main
