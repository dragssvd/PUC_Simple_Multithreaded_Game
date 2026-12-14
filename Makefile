# Linux only: POSIX shared memory (shm_open/mmap), process-shared semaphores, pthreads, ncurses.
.PHONY: all server player clean run-server run-player
all: server player
server:
	$(MAKE) -C _Server
player:
	$(MAKE) -C _Player
run-server: server
	cd _Server && ./main
run-player: player
	cd _Player && ./main
clean:
	rm -f _Server/*.o _Player/*.o _Server/main _Player/main
