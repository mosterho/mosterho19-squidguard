FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    c-icap \
    libc-icap-mod-contentfiltering && \
    libc-icap-mod-virus-scan && \
    rm -rf /var/lib/apt/lists/* && \
    mkdir -p /var/run/c-icap /var/log/c-icap && \
    chown -R c-icap:c-icap /var/run/c-icap /var/log/c-icap

EXPOSE 1344

# Run in foreground (-N) with debug level 1 (-D -d 1) so Docker logs capture output
CMD ["/usr/bin/c-icap", "-N", "-D", "-d", "1", "-f", "/etc/c-icap/c-icap.conf"]
