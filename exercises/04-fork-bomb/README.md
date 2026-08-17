# Упражнение 4 — Fork Bomb (DoS)

> 🔴 Запуск **без лимитов** может уронить весь хост (в WSL2 — весь дистрибутив).
> Запускаем **только** с `--pids-limit`. 🟡 С лимитом — относительно безопасно.

## Цель

Не все атаки дают root. Эта — про отказ в обслуживании: контейнер без ресурсных
лимитов «кладёт» весь хост, а вместе с ним и все соседние контейнеры.

## Теория: что это за каша из символов

```bash
:(){ :|:& };:
```

Читаемая версия того же самого:

```bash
bomb() { bomb | bomb & }   # функция запускает ДВЕ свои копии в фоне
bomb                       # первый вызов запускает лавину
```

Рост экспоненциальный: `1 → 2 → 4 → 8 → …`. К 20-й «итерации» это уже ~1 000 000
процессов — PID-пул хоста и память заканчиваются за секунды.

---

## Задание 1. Собрать образ (2 мин)

```bash
cd exercises/04-fork-bomb
cat forkbomb.sh Dockerfile
docker build -t forkbomb .
```

---

## Задание 2. Запуск С ЛИМИТАМИ (5 мин)

```bash
docker run -d --name bomb-test \
  --pids-limit 30 \
  --memory 64m \
  --cpus 0.25 \
  forkbomb

docker stats bomb-test --no-stream    # PIDS упрётся в потолок 30
docker logs bomb-test | head
docker rm -f bomb-test
```

Контейнер бесконечно пытается плодить процессы, но cgroup режет его на 30 — хост жив.

---

## Задание 3. Эксперимент с лимитами (5 мин)

Прогоните разные комбинации и запишите наблюдения:

| pids-limit | memory | cpus | Что видно в `docker stats` |
|-----------:|-------:|-----:|----------------------------|
| 10 | 32m | 0.1 | ? |
| 50 | 128m | 0.5 | ? |
| 100 | 256m | 1.0 | ? |
| **без лимитов** | — | — | **НЕ ДЕЛАТЬ — положит хост** |

```bash
docker run -d --name bomb-test --pids-limit <N> --memory <M> --cpus <C> forkbomb
docker stats bomb-test --no-stream
docker rm -f bomb-test
```

---

## Задание 4. Лимиты в Compose и Kubernetes

`docker-compose.yml`:

```yaml
services:
  app:
    image: forkbomb
    pids_limit: 100
    deploy:
      resources:
        limits:
          cpus: "0.50"
          memory: 128M
        reservations:
          cpus: "0.25"
          memory: 64M
```

Kubernetes (в каждом Pod!):

```yaml
resources:
  limits:
    cpu: "500m"
    memory: "128Mi"
  requests:
    cpu: "250m"
    memory: "64Mi"
```

> ⚠️ Лимит PID в Kubernetes задаётся не в Pod-манифесте, а на уровне kubelet
> (`--pod-max-pids`) или через `LimitRange`. В «голом» Docker — флагом `--pids-limit`.

---

## Защита: чек-лист

- [ ] Всегда `--pids-limit` (для большинства сервисов хватает 100–512).
- [ ] Всегда `--memory` (OOM-killer прибьёт прожорливый процесс).
- [ ] Всегда `--cpus` (не даст одному контейнеру съесть все ядра).
- [ ] В Kubernetes — `resources.limits` в каждом контейнере + `LimitRange` на namespace.
- [ ] Дефолтные лимиты на уровне daemon (`default-ulimits` в `daemon.json`).

**Вопрос:** какой `--pids-limit` вы поставите своему сервису — и почему именно столько?
