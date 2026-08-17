# Образ-«диверсант» для демонстрации SUID-эскалации.
# ⚠️ ТОЛЬКО ДЛЯ УЧЕБНЫХ ЦЕЛЕЙ.

FROM debian:bookworm-slim

# Компилятор нужен только на этапе сборки бинарника
RUN apt-get update && apt-get install -y --no-install-recommends gcc libc6-dev \
    && rm -rf /var/lib/apt/lists/*

COPY rootshell.c /rootshell.c
COPY root.sh /root.sh

RUN gcc -O2 -o /rootshell /rootshell.c \
    && chmod +x /root.sh

# При запуске: разложить SUID-бинарник на общий том (/persist)
CMD ["/bin/sh", "/root.sh"]
