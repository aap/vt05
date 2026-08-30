#define _XOPEN_SOURCE 600
#define _DEFAULT_SOURCE

#include <SDL.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <errno.h>
#include <pthread.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>

#include "terminal.h"

/* AI copilot feature: begin */

/*
 * Remote interface for the AI copilot. Three TCP ports, all bound to
 * INADDR_ANY, no authentication. Ports <= 0 disable the channel.
 *
 * TX port (default 3456): the shared keyboard. Bytes received from the
 * client are written to the pty one byte at a time, interleaving with
 * user keystrokes at character granularity. Every keystroke that enters
 * the pty -- user keys and the client's own keys -- is sent back to all
 * TX clients in arrival order, so the client sees the complete
 * keystroke stream and can attribute bytes it did not send to the user.
 *
 * RX port (default 3457): everything the terminal receives from the
 * PDP-11, forwarded one byte at a time after recvchar() has processed
 * it. This is a duplicate of the terminal's input stream, paced by the
 * simulated baud rate. The client never sends anything on RX.
 *
 * Screen port (default 3458): connect, receive one snapshot of the
 * current screen, then the server closes the connection. The snapshot
 * is TERMHEIGHT lines of TERMWIDTH characters (fixed width, trailing
 * spaces included), followed by one line "curx cury" with the cursor
 * position. Non-printable characters (vt52 graphics glyphs) are
 * rendered as '.'.
 *
 * All outbound sends are non-blocking: a client that cannot keep up is
 * disconnected. The terminal itself never blocks on client I/O.
 */

#define MAXTX 4
#define MAXRX 4
#define MAXSCR 8

static int (*snapfn)(char *buf, int size);

static pthread_mutex_t txlock = PTHREAD_MUTEX_INITIALIZER;
static int txfd[MAXTX] = {-1, -1, -1, -1};
static pthread_mutex_t rxlock = PTHREAD_MUTEX_INITIALIZER;
static int rxfd[MAXRX] = {-1, -1, -1, -1};
static pthread_mutex_t scrlock = PTHREAD_MUTEX_INITIALIZER;
static int scrn;

static void
broadcast(int fd[], int n, int c)
{
	int i;

	for(i = 0; i < n; i++){
		if(fd[i] >= 0){
			if(send(fd[i], &c, 1, MSG_DONTWAIT|MSG_NOSIGNAL) < 0){
				close(fd[i]);
				fd[i] = -1;
			}
		}
	}
}

/* called from keydown(): user keystroke, echo it to all TX clients */
void
remote_keyboard(int c)
{
	pthread_mutex_lock(&txlock);
	broadcast(txfd, MAXTX, c);
	pthread_mutex_unlock(&txlock);
}

/* called from readthread(): byte from the PDP-11, forward to all RX clients */
void
remote_output(int c)
{
	pthread_mutex_lock(&rxlock);
	broadcast(rxfd, MAXRX, c);
	pthread_mutex_unlock(&rxlock);
}

static void
txclient(int fd)
{
	char buf[256];
	int n, i;

	while((n = read(fd, buf, sizeof buf)) > 0){
		for(i = 0; i < n; i++){
			if(write(pty, &buf[i], 1) < 0)
				return;
			remote_keyboard(buf[i]);
		}
	}
}

static void *
txclientthread(void *p)
{
	int slot = (long)p;
	int fd;

	pthread_mutex_lock(&txlock);
	fd = txfd[slot];
	pthread_mutex_unlock(&txlock);

	txclient(fd);

	pthread_mutex_lock(&txlock);
	txfd[slot] = -1;
	close(fd);
	pthread_mutex_unlock(&txlock);
	return nil;
}

static void *
txaccept(void *p)
{
	int lsock = (long)p;
	int fd, slot;
	pthread_t thr;

	for(;;){
		fd = accept(lsock, nil, nil);
		if(fd < 0)
			continue;
		pthread_mutex_lock(&txlock);
		for(slot = 0; slot < MAXTX; slot++)
			if(txfd[slot] < 0)
				break;
		if(slot < MAXTX){
			txfd[slot] = fd;
			pthread_mutex_unlock(&txlock);
			pthread_create(&thr, nil, txclientthread, (void*)(long)slot);
			pthread_detach(thr);
		}else{
			pthread_mutex_unlock(&txlock);
			close(fd);
		}
	}
	return nil;
}

static void *
rxaccept(void *p)
{
	int lsock = (long)p;
	int fd, slot;

	for(;;){
		fd = accept(lsock, nil, nil);
		if(fd < 0)
			continue;
		pthread_mutex_lock(&rxlock);
		for(slot = 0; slot < MAXRX; slot++)
			if(rxfd[slot] < 0)
				break;
		if(slot < MAXRX){
			rxfd[slot] = fd;
			pthread_mutex_unlock(&rxlock);
		}else{
			pthread_mutex_unlock(&rxlock);
			close(fd);
		}
	}
	return nil;
}

static void *
scracept(void *p)
{
	int lsock = (long)p;
	char buf[2048];
	int fd, n;

	for(;;){
		fd = accept(lsock, nil, nil);
		if(fd < 0)
			continue;
		pthread_mutex_lock(&scrlock);
		if(scrn >= MAXSCR){
			pthread_mutex_unlock(&scrlock);
			close(fd);
			continue;
		}
		scrn++;
		pthread_mutex_unlock(&scrlock);
		n = snapfn(buf, sizeof buf);
		if(n > 0)
			send(fd, buf, n, MSG_DONTWAIT|MSG_NOSIGNAL);
		close(fd);
		pthread_mutex_lock(&scrlock);
		scrn--;
		pthread_mutex_unlock(&scrlock);
	}
	return nil;
}

static int
listener(int port)
{
	int s, one = 1;
	struct sockaddr_in addr;

	s = socket(AF_INET, SOCK_STREAM, 0);
	if(s < 0)
		return -1;
	setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
	memset(&addr, 0, sizeof addr);
	addr.sin_family = AF_INET;
	addr.sin_addr.s_addr = htonl(INADDR_ANY);
	addr.sin_port = htons(port);
	if(bind(s, (struct sockaddr*)&addr, sizeof addr) < 0){
		close(s);
		return -1;
	}
	listen(s, 4);
	return s;
}

static void
startlistener(int port, void *(*fn)(void*))
{
	int s;
	pthread_t thr;

	if(port <= 0)
		return;
	s = listener(port);
	if(s < 0){
		fprintf(stderr, "AI copilot: cannot bind port %d: %s\n",
			port, strerror(errno));
		return;
	}
	pthread_create(&thr, nil, fn, (void*)(long)s);
	pthread_detach(thr);
}

void
remote_init(int txp, int rxp, int scrp, int (*snap)(char*, int))
{
	snapfn = snap;
	startlistener(txp, txaccept);
	startlistener(rxp, rxaccept);
	if(snap != nil)
		startlistener(scrp, scracept);
}

/* AI copilot feature: end */
