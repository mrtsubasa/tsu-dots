// Plugin Mumble « Catalyst Voice » : pousse le salon courant et qui parle vers
// le démon voicebridge.py du rice ($XDG_RUNTIME_DIR/catalyst-voice.sock),
// une ligne JSON par changement. Aucune donnée ne sort de la machine.
//
// Les appels à l'API Mumble restent dans le thread principal (événements de
// salon) ; le rappel « parle / ne parle plus » ne fait que mettre à jour le
// cache et renvoyer l'instantané, sous verrou.

#include "MumblePlugin.h"

#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

#define MAX_USERS 128
#define NAME_LEN 96

struct Member {
	mumble_userid_t id;
	char name[NAME_LEN];
	bool talking;
};

static struct MumbleAPI_v_1_2_x api;
static mumble_plugin_id_t self_id;

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static struct Member members[MAX_USERS];
static size_t member_count;
static char channel_name[NAME_LEN];
static bool in_channel;
static mumble_userid_t local_id;
static bool local_muted, local_deaf;

static int sock_fd = -1;
static time_t last_try;

static void sock_close(void) {
	if (sock_fd >= 0)
		close(sock_fd);
	sock_fd = -1;
}

static bool sock_open(void) {
	if (sock_fd >= 0)
		return true;
	time_t now = time(NULL);
	if (now == last_try)
		return false; // une tentative par seconde au plus
	last_try = now;

	const char *dir = getenv("XDG_RUNTIME_DIR");
	if (!dir)
		return false;
	struct sockaddr_un addr = { .sun_family = AF_UNIX };
	if (snprintf(addr.sun_path, sizeof addr.sun_path, "%s/catalyst-voice.sock", dir) >= (int) sizeof addr.sun_path)
		return false;
	sock_fd = socket(AF_UNIX, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
	if (sock_fd < 0)
		return false;
	if (connect(sock_fd, (struct sockaddr *) &addr, sizeof addr) != 0) {
		sock_close();
		return false;
	}
	return true;
}

// copie JSON échappée de `src` dans `out` (taille `cap`), renvoie la longueur écrite
static size_t json_str(char *out, size_t cap, const char *src) {
	size_t n = 0;
	for (const unsigned char *p = (const unsigned char *) src; *p && n + 7 < cap; p++) {
		if (*p == '"' || *p == '\\') {
			out[n++] = '\\';
			out[n++] = (char) *p;
		} else if (*p < 0x20) {
			n += (size_t) snprintf(out + n, cap - n, "\\u%04x", *p);
		} else {
			out[n++] = (char) *p;
		}
	}
	out[n] = '\0';
	return n;
}

// envoie l'instantané courant ; à appeler sous verrou
static void push_locked(void) {
	if (!sock_open())
		return;
	static char buf[MAX_USERS * (NAME_LEN * 2 + 96) + 512];
	char esc[NAME_LEN * 6];
	size_t n = 0;

	n += (size_t) snprintf(buf + n, sizeof buf - n, "{\"source\":\"mumble\",\"label\":\"Mumble\",\"channel\":");
	if (in_channel) {
		json_str(esc, sizeof esc, channel_name[0] ? channel_name : "Salon");
		n += (size_t) snprintf(buf + n, sizeof buf - n, "\"%s\",\"members\":[", esc);
		for (size_t i = 0; i < member_count && n < sizeof buf - 512; i++) {
			const struct Member *m = &members[i];
			bool me = m->id == local_id;
			json_str(esc, sizeof esc, m->name);
			n += (size_t) snprintf(buf + n, sizeof buf - n,
								   "%s{\"id\":\"%u\",\"name\":\"%s\",\"speaking\":%s,\"muted\":%s,\"deaf\":%s,\"self\":%s}",
								   i ? "," : "", m->id, esc, m->talking ? "true" : "false",
								   me && local_muted ? "true" : "false", me && local_deaf ? "true" : "false",
								   me ? "true" : "false");
		}
		n += (size_t) snprintf(buf + n, sizeof buf - n, "]}\n");
	} else {
		n += (size_t) snprintf(buf + n, sizeof buf - n, "null}\n");
	}

	if (send(sock_fd, buf, n, MSG_DONTWAIT | MSG_NOSIGNAL) != (ssize_t) n)
		sock_close(); // démon absent ou saturé : on retentera au prochain événement
}

static bool was_talking(mumble_userid_t id) {
	for (size_t i = 0; i < member_count; i++)
		if (members[i].id == id)
			return members[i].talking;
	return false;
}

// relit le salon de l'utilisateur local (thread principal uniquement)
static void rebuild(mumble_connection_t conn) {
	bool synced = false;
	mumble_userid_t me;
	mumble_channelid_t chan;
	if (api.isConnectionSynchronized(self_id, conn, &synced) != MUMBLE_STATUS_OK || !synced
		|| api.getLocalUserID(self_id, conn, &me) != MUMBLE_STATUS_OK
		|| api.getChannelOfUser(self_id, conn, me, &chan) != MUMBLE_STATUS_OK) {
		pthread_mutex_lock(&lock);
		in_channel   = false;
		member_count = 0;
		push_locked();
		pthread_mutex_unlock(&lock);
		return;
	}

	struct Member next[MAX_USERS];
	size_t count = 0;
	char chan_name[NAME_LEN] = "";
	const char *s = NULL;
	if (api.getChannelName(self_id, conn, chan, &s) == MUMBLE_STATUS_OK && s) {
		snprintf(chan_name, sizeof chan_name, "%s", s);
		api.freeMemory(self_id, s);
	}

	mumble_userid_t *users = NULL;
	size_t user_count      = 0;
	if (api.getUsersInChannel(self_id, conn, chan, &users, &user_count) == MUMBLE_STATUS_OK && users) {
		for (size_t i = 0; i < user_count && count < MAX_USERS; i++) {
			struct Member *m = &next[count++];
			m->id            = users[i];
			m->name[0]       = '\0';
			if (api.getUserName(self_id, conn, users[i], &s) == MUMBLE_STATUS_OK && s) {
				snprintf(m->name, sizeof m->name, "%s", s);
				api.freeMemory(self_id, s);
			}
		}
		api.freeMemory(self_id, users);
	}

	bool muted = false, deaf = false;
	api.isLocalUserMuted(self_id, &muted);
	api.isLocalUserDeafened(self_id, &deaf);

	pthread_mutex_lock(&lock);
	for (size_t i = 0; i < count; i++)
		next[i].talking = was_talking(next[i].id);
	memcpy(members, next, count * sizeof *next);
	member_count = count;
	memcpy(channel_name, chan_name, sizeof chan_name);
	in_channel  = true;
	local_id    = me;
	local_muted = muted;
	local_deaf  = deaf;
	push_locked();
	pthread_mutex_unlock(&lock);
}

// ---------------------------------------------------------------- plugin --

mumble_error_t mumble_init(mumble_plugin_id_t id) {
	self_id = id;
	return MUMBLE_STATUS_OK;
}

void mumble_shutdown(void) {
	pthread_mutex_lock(&lock);
	in_channel   = false;
	member_count = 0;
	push_locked();
	sock_close();
	pthread_mutex_unlock(&lock);
}

struct MumbleStringWrapper mumble_getName(void) {
	static const char name[] = "Catalyst Voice";
	return (struct MumbleStringWrapper){ name, strlen(name), false };
}

mumble_version_t mumble_getAPIVersion(void) {
	return MUMBLE_PLUGIN_API_VERSION;
}

void mumble_registerAPIFunctions(void *api_struct) {
	api = *(struct MumbleAPI_v_1_2_x *) api_struct;
}

void mumble_releaseResource(const void *pointer) {
	(void) pointer;
}

mumble_version_t mumble_getVersion(void) {
	return (mumble_version_t){ 1, 0, 0 };
}

struct MumbleStringWrapper mumble_getAuthor(void) {
	static const char author[] = "Tsubasa Catalyst";
	return (struct MumbleStringWrapper){ author, strlen(author), false };
}

struct MumbleStringWrapper mumble_getDescription(void) {
	static const char desc[] = "Affiche le salon et qui parle dans la barre du rice Catalyst (local uniquement).";
	return (struct MumbleStringWrapper){ desc, strlen(desc), false };
}

void mumble_onServerSynchronized(mumble_connection_t conn) {
	rebuild(conn);
}

void mumble_onServerDisconnected(mumble_connection_t conn) {
	(void) conn;
	pthread_mutex_lock(&lock);
	in_channel   = false;
	member_count = 0;
	push_locked();
	pthread_mutex_unlock(&lock);
}

void mumble_onChannelEntered(mumble_connection_t conn, mumble_userid_t user, mumble_channelid_t prev,
							 mumble_channelid_t next) {
	(void) user, (void) prev, (void) next;
	rebuild(conn);
}

void mumble_onChannelExited(mumble_connection_t conn, mumble_userid_t user, mumble_channelid_t chan) {
	(void) user, (void) chan;
	rebuild(conn);
}

void mumble_onUserRemoved(mumble_connection_t conn, mumble_userid_t user) {
	(void) user;
	rebuild(conn);
}

void mumble_onChannelRenamed(mumble_connection_t conn, mumble_channelid_t chan) {
	(void) chan;
	rebuild(conn);
}

void mumble_onUserTalkingStateChanged(mumble_connection_t conn, mumble_userid_t user, mumble_talking_state_t state) {
	(void) conn;
	bool talking = state == MUMBLE_TS_TALKING || state == MUMBLE_TS_WHISPERING || state == MUMBLE_TS_SHOUTING;
	pthread_mutex_lock(&lock);
	for (size_t i = 0; i < member_count; i++) {
		if (members[i].id == user) {
			if (members[i].talking != talking) {
				members[i].talking = talking;
				push_locked();
			}
			break;
		}
	}
	pthread_mutex_unlock(&lock);
}
