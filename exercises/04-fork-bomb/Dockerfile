# Fork-бомба для демонстрации DoS из контейнера.
# ⚠️ ТОЛЬКО ДЛЯ УЧЕБНЫХ ЦЕЛЕЙ. ⚠️ ВСЕГДА запускать с --pids-limit!

FROM debian:bookworm-slim

COPY forkbomb.sh /forkbomb.sh
RUN chmod +x /forkbomb.sh

ENTRYPOINT ["/forkbomb.sh"]
