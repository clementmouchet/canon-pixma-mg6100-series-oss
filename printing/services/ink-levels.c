#include <cups/backend.h>
#include <cups/cups.h>
#include <cups/http.h>
#include <cups/sidechannel.h>
#include "../../localization/messages.h"

#include <arpa/inet.h>
#include <ctype.h>
#include <launch.h>
#include <netdb.h>
#include <poll.h>
#include <pwd.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/un.h>
#include <unistd.h>

enum {
    bjnp_header_size = 16,
    cartridge_count = 6,
    unknown_level = -2,
    queue_name_size = 256,
};

static const char socket_path[] = "/private/var/run/io.github.clementmouchet.mg6100series-oss.driver.ink.sock";
_Static_assert(sizeof socket_path <= sizeof ((struct sockaddr_un *)0)->sun_path,
               "Ink service socket path exceeds the Unix-domain address limit");

/* MG6100 series wire order. BK is the pigment tank, PBK is the photo tank. */
static const char *const cartridge_codes[cartridge_count] = { "M", "PBK", "GY", "BK", "C", "Y" };

static void diagnostic(const char *severity, const char *key)
{
    char message[512];
    mg_copy_message(message, sizeof message, key);
    fprintf(stderr, "%s: %s\n", severity, message);
}

static char timeout_warning[512];
static size_t timeout_length;

static void query_timeout(int signal_number)
{
    (void)signal_number;
    (void)write(STDERR_FILENO, timeout_warning, timeout_length);
    _exit(0);
}

static void prepare_timeout(void)
{
    // Finish all localization and formatting before the signal handler can run.
    char message[480];
    mg_copy_message(message, sizeof message, "InkTimeout");
    timeout_length = snprintf(timeout_warning, sizeof timeout_warning, "WARNING: %s\n", message);
    signal(SIGALRM, query_timeout);
}

static bool requested_levels(FILE *commands)
{
    char line[128];
    bool requested = false;

    while (fgets(line, sizeof line, commands)) {
        if (!strchr(line, '\n') && !feof(commands))
            return false;

        char *start = line;
        while (isspace((unsigned char)*start))
            ++start;
        size_t length = strlen(start);
        while (length && isspace((unsigned char)start[length - 1]))
            start[--length] = '\0';

        if (!*start || *start == '#')
            continue;
        if (strcasecmp(start, "ReportLevels") != 0)
            return false;
        requested = true;
    }
    return requested && !ferror(commands);
}

static int parse_percent(const char *value)
{
    size_t length = strlen(value);
    if (length < 1 || length > 3)
        return unknown_level;

    int percent = 0;
    for (; *value; ++value) {
        if (*value < '0' || *value > '9')
            return unknown_level;
        percent = percent * 10 + (*value - '0');
    }
    return percent <= 100 ? percent : unknown_level;
}

static bool parse_levels(char *xml, int levels[cartridge_count])
{
    if (strncmp(xml, "<?xml", 5) != 0 ||
        !strstr(xml, "<ivec:operation>GetStatusResponse</ivec:operation>") ||
        !strstr(xml, "<ivec:response>OK</ivec:response>"))
        return false;

    char *status = strstr(xml, "<cijn:ReadData>");
    if (!status)
        return false;
    status += sizeof "<cijn:ReadData>" - 1;
    char *end = strstr(status, "</cijn:ReadData>");
    if (!end)
        return false;
    *end = '\0';

    char *record;
    while ((record = strsep(&status, ";")) && strncmp(record, "CIR:", 4) != 0)
        ;
    if (!record)
        return false;

    char *entries = record + 4;
    char *entry;
    bool seen[cartridge_count] = { false };
    bool recognized = false;
    while ((entry = strsep(&entries, ","))) {
        char *value = strchr(entry, '=');
        if (!value)
            continue;
        *value++ = '\0';

        for (size_t index = 0; index < cartridge_count; ++index) {
            if (strcmp(entry, cartridge_codes[index]) == 0) {
                levels[index] = seen[index] ? unknown_level : parse_percent(value);
                seen[index] = true;
                recognized = true;
                break;
            }
        }
    }
    return recognized;
}

static bool read_usb_levels(int levels[cartridge_count])
{
    /* The MG6100 reports status on bulk IN without receiving a print command. */
    char reply[4096];
    size_t used = 0;
    while (used < sizeof reply - 1) {
        ssize_t received = cupsBackChannelRead(reply + used, sizeof reply - 1 - used, 2.0);
        if (received <= 0 || memchr(reply + used, '\0', (size_t)received))
            return false;
        used += (size_t)received;
        reply[used] = '\0';

        char *end;
        while ((end = strstr(reply, "</cmd>"))) {
            size_t frame_length = (size_t)(end - reply) + sizeof "</cmd>" - 1;
            char *xml = strstr(reply, "<?xml");
            char next = reply[frame_length];
            reply[frame_length] = '\0';
            if (xml && xml < end && parse_levels(xml, levels))
                return true;

            reply[frame_length] = next;
            used -= frame_length;
            memmove(reply, reply + frame_length, used + 1);
        }
    }
    return false;
}

static bool read_reply(int descriptor, int levels[cartridge_count])
{
    /* GetStatus, print service, sequence 1, no session and no job data. */
    static const unsigned char request[bjnp_header_size] = {
        'B', 'J', 'N', 'P', 0x01, 0x20, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0,
    };
    static const unsigned char reply_prefix[] = {
        'B', 'J', 'N', 'P', 0x81, 0x20, 0, 0, 0, 1, 0, 0,
    };
    if (send(descriptor, request, sizeof request, 0) != (ssize_t)sizeof request)
        return false;

    unsigned char reply[4096];
    ssize_t received = recv(descriptor, reply, sizeof reply, 0);
    if (received <= bjnp_header_size || received >= (ssize_t)sizeof reply ||
        memcmp(reply, reply_prefix, sizeof reply_prefix) != 0)
        return false;

    uint32_t payload_size = ((uint32_t)reply[12] << 24) | ((uint32_t)reply[13] << 16) |
                            ((uint32_t)reply[14] << 8) | reply[15];
    if (payload_size != (uint32_t)(received - bjnp_header_size) ||
        memchr(reply + bjnp_header_size, '\0', payload_size))
        return false;
    reply[received] = '\0';
    return parse_levels((char *)reply + bjnp_header_size, levels);
}

static bool is_local_address(const struct sockaddr *address)
{
    const struct sockaddr_in *ipv4 = (const struct sockaddr_in *)address;
    uint32_t value = ntohl(ipv4->sin_addr.s_addr);
    return (value >> 24) == 10 || (value >> 20) == 0xac1 ||
           (value >> 16) == 0xc0a8 || (value >> 16) == 0xa9fe;
}

static bool query_levels(const char *host, int levels[cartridge_count])
{
    const struct addrinfo hints = {
        .ai_family = AF_INET, .ai_socktype = SOCK_DGRAM, .ai_protocol = IPPROTO_UDP,
    };
    struct addrinfo *addresses;
    if (getaddrinfo(host, "8611", &hints, &addresses) != 0)
        return false;

    const struct timeval receive_timeout = { .tv_sec = 1, .tv_usec = 500000 };
    bool received = false;
    for (struct addrinfo *address = addresses; address && !received; address = address->ai_next) {
        if (!is_local_address(address->ai_addr))
            continue;
        int descriptor = socket(address->ai_family, address->ai_socktype, address->ai_protocol);
        if (descriptor < 0)
            continue;

        if (setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &receive_timeout, sizeof receive_timeout) == 0 &&
            connect(descriptor, address->ai_addr, address->ai_addrlen) == 0)
            received = read_reply(descriptor, levels);
        close(descriptor);
    }
    freeaddrinfo(addresses);
    return received;
}

static bool approved_levels(const char *queue, int levels[cartridge_count])
{
    cups_dest_t *destination = cupsGetNamedDest(CUPS_HTTP_DEFAULT, queue, NULL);
    if (!destination)
        return false;

    const char *model = cupsGetOption("printer-make-and-model", destination->num_options, destination->options);
    const char *device = cupsGetOption("device-uri", destination->num_options, destination->options);
    const char *resolved_uri = NULL;
    /* Earlier queues can retain the original Gutenprint make-and-model name. */
    bool native_model = model &&
        (strstr(model, "Canon PIXMA MG6100 Series OSS (Gutenprint ") == model ||
         strstr(model, "Canon PIXMA MG6150 - CUPS+Gutenprint v") == model);
    if (native_model && device &&
        (strncmp(device, "lpd://", 6) == 0 || strncmp(device, "dnssd://", 8) == 0) &&
        setenv("DEVICE_URI", device, 1) == 0)
        resolved_uri = cupsBackendDeviceURI(NULL);

    char scheme[32], credentials[256], host[1024], resource[1024];
    int port;
    bool valid = resolved_uri &&
        httpSeparateURI(HTTP_URI_CODING_ALL, resolved_uri, scheme, sizeof scheme,
                        credentials, sizeof credentials, host, sizeof host, &port,
                        resource, sizeof resource) == HTTP_URI_STATUS_OK &&
        strcmp(scheme, "lpd") == 0 && !*credentials && *host;
    cupsFreeDests(1, destination);
    return valid && query_levels(host, levels);
}

static bool trusted_peer(int descriptor, uid_t printer_user)
{
    uid_t uid;
    gid_t gid;
    return getpeereid(descriptor, &uid, &gid) == 0 && (uid == 0 || uid == printer_user);
}

static void serve_request(int client)
{
    char queue[queue_name_size];
    if (recv(client, queue, sizeof queue, MSG_WAITALL) != (ssize_t)sizeof queue ||
        !*queue || !memchr(queue, '\0', sizeof queue))
        return;

    int levels[cartridge_count] = { unknown_level, unknown_level, unknown_level,
                                    unknown_level, unknown_level, unknown_level };
    if (!approved_levels(queue, levels))
        return;

    int8_t reply[cartridge_count];
    for (size_t index = 0; index < cartridge_count; ++index)
        reply[index] = (int8_t)levels[index];
    (void)send(client, reply, sizeof reply, 0);
}

static int serve_levels(void)
{
    int *sockets;
    size_t count;
    int error = launch_activate_socket("InkLevels", &sockets, &count);
    if (error != 0) {
        char message[512];
        mg_copy_message(message, sizeof message, "SocketFailed");
        fprintf(stderr, "ERROR: %s: %s.\n", message, strerror(error));
        return 1;
    }
    if (count != 1) {
        free(sockets);
        diagnostic("ERROR", "SocketCount");
        return 1;
    }
    const int listener = sockets[0];
    free(sockets);

    cupsSetServer("/private/var/run/cupsd");
    signal(SIGPIPE, SIG_IGN);
    prepare_timeout();

    struct pollfd waiting = { .fd = listener, .events = POLLIN };
    while (poll(&waiting, 1, 15000) == 1 && (waiting.revents & POLLIN)) {
        int client = accept(listener, NULL, NULL);
        if (client < 0)
            break;
        if (trusted_peer(client, geteuid())) {
            alarm(8);
            serve_request(client);
            alarm(0);
        }
        close(client);
    }
    close(listener);
    return 0;
}

static bool request_levels(const char *queue, int levels[cartridge_count])
{
    if (!queue || !*queue || strlen(queue) >= queue_name_size)
        return false;

    const struct passwd *printer_user = getpwnam("_lp");
    if (!printer_user)
        return false;

    struct sockaddr_un address = { .sun_family = AF_UNIX };
    memcpy(address.sun_path, socket_path, sizeof socket_path);
    char request[queue_name_size] = { 0 };
    strlcpy(request, queue, sizeof request);
    int8_t reply[cartridge_count];
    int descriptor = socket(AF_UNIX, SOCK_STREAM, 0);
    if (descriptor < 0)
        return false;

    int no_sigpipe = 1;
    bool received = setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &no_sigpipe, sizeof no_sigpipe) == 0 &&
                    connect(descriptor, (const struct sockaddr *)&address, sizeof address) == 0 &&
                    trusted_peer(descriptor, printer_user->pw_uid) &&
                    send(descriptor, request, sizeof request, 0) == (ssize_t)sizeof request &&
                    recv(descriptor, reply, sizeof reply, MSG_WAITALL) == (ssize_t)sizeof reply;
    close(descriptor);
    if (!received)
        return false;

    for (size_t index = 0; index < cartridge_count; ++index) {
        if (reply[index] < unknown_level || reply[index] > 100)
            return false;
        levels[index] = reply[index];
    }
    return true;
}

int main(int argc, char **argv)
{
    if (argc == 2 && strcmp(argv[1], "--serve") == 0)
        return serve_levels();

    if (argc != 6 && argc != 7) {
        diagnostic("ERROR", "InkJobRequired");
        return 1;
    }

    FILE *commands = argc == 7 ? fopen(argv[6], "r") : stdin;
    if (!commands) {
        diagnostic("ERROR", "InkFileFailed");
        return 1;
    }
    bool requested = requested_levels(commands);
    if (commands != stdin)
        fclose(commands);
    if (!requested) {
        diagnostic("ERROR", "InkCommand");
        return 1;
    }

    const char *device_uri = getenv("DEVICE_URI");
    bool usb = device_uri && strncmp(device_uri, "usb://", 6) == 0;
    bool network = device_uri &&
        (strncmp(device_uri, "lpd://", 6) == 0 || strncmp(device_uri, "dnssd://", 8) == 0);
    if (!usb && !network) {
        diagnostic("WARNING", "InkTransport");
        return 0;
    }

    prepare_timeout();
    alarm(10);
    int levels[cartridge_count] = { unknown_level, unknown_level, unknown_level,
                                    unknown_level, unknown_level, unknown_level };
    bool received = usb ? read_usb_levels(levels) : request_levels(getenv("PRINTER"), levels);
    alarm(0);
    if (!received) {
        diagnostic("WARNING", "InkUnavailable");
        return 0;
    }

    // These identifiers map to localized cupsMarkerName labels in the printer profile.
    fputs("ATTR: marker-names=\"Magenta,PhotoBlack,Gray,PigmentBlack,Cyan,Yellow\"\n", stderr);
    fputs("ATTR: marker-colors=\"#FF00FF,#000000,#808080,#000000,#00FFFF,#FFFF00\"\n", stderr);
    fputs("ATTR: marker-types=\"ink,ink,ink,ink,ink,ink\"\n", stderr);
    fputs("ATTR: marker-low-levels=\"10,10,10,10,10,10\"\n", stderr);
    fputs("ATTR: marker-high-levels=\"100,100,100,100,100,100\"\n", stderr);
    fprintf(stderr, "ATTR: marker-levels=\"%d,%d,%d,%d,%d,%d\"\n",
            levels[0], levels[1], levels[2], levels[3], levels[4], levels[5]);
    return 0;
}
