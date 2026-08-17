# Упражнение 5 — Разведка образов (бонус / ДЗ)

> 🟢 Всё в этом упражнении безопасно — мы не атакуем, а анализируем образы.

## Цель

Понять, что атакующий делает **до** атаки: изучает ваши образы. И убедиться, что
«удалённый» секрет никуда не делся — он навсегда остаётся в истории слоёв.

---

## Задание 1. Собрать «дырявый» образ (2 мин)

```bash
cd exercises/05-image-recon
docker build -t leaky-app -f Dockerfile.leaky .
```

В `Dockerfile.leaky` секрет добавили в слое 1 и «удалили» в слое 3. Проверим,
исчез ли он на самом деле.

---

## Задание 2. Секрет виден в истории слоёв (5 мин)

```bash
# Каждый RUN — отдельный слой. Видно, где создавали и где «удаляли» секрет:
docker history --no-trunc leaky-app
```

Теперь достанем «удалённый» секрет из промежуточного слоя, не запуская контейнер:

```bash
mkdir -p /tmp/leak && docker save leaky-app -o /tmp/leak/img.tar
tar -xf /tmp/leak/img.tar -C /tmp/leak
# в распакованных слоях лежит credentials.txt, хотя в финальном образе его «нет»:
grep -rIl "SuperSecret123" /tmp/leak/blobs 2>/dev/null
grep -rI  "API_KEY"        /tmp/leak/blobs 2>/dev/null | head
rm -rf /tmp/leak
```

**Вопрос:** в финальном образе файла нет (`docker run --rm leaky-app ls /credentials.txt`
→ ошибка). Почему секрет всё равно достаётся?

---

## Задание 3. Инструменты аналитика

**Dive** — интерактивный обзор слоёв (какие файлы добавлены/изменены/удалены):

```bash
alias dive="docker run --rm -it -v /var/run/docker.sock:/var/run/docker.sock wagoodman/dive"
dive leaky-app
# Tab — панели, ↑/↓ — слои, Ctrl+U — только изменённые файлы
```

**Trivy** — умеет искать не только CVE, но и **секреты**. Важный нюанс: секрет-сканер
смотрит на **финальную файловую систему**, поэтому наш `credentials.txt` (удалён в
слое 3) он НЕ найдёт — здесь нужен `docker history` / dive:

```bash
trivy image --scanners secret leaky-app     # Secrets: - (в финальной ФС файла нет)
```

Зато секрет, **доживший** до финального образа, Trivy ловит и указывает слой:

```bash
# демонстрация: секрет остался в финальном образе
printf 'FROM alpine:3.19\nRUN mkdir -p /app && printf "GITHUB_TOKEN=ghp_16C7e42F292c6912E7710c838347Ae178B4a\\n" > /app/.env\n' | docker build -t survives -
trivy image --scanners secret survives
#  CRITICAL: GitHub (github-pat)  /app/.env:1  (added by 'RUN ... /app/.env')
docker rmi survives
```

---

## Задание 4. Как правильно (multi-stage + build secrets)

```bash
echo "DB_PASSWORD=SuperSecret123!" > creds.txt
DOCKER_BUILDKIT=1 docker build \
  --secret id=creds,src=creds.txt \
  -t clean-app -f Dockerfile.multistage .
rm -f creds.txt

# теперь секрета нет ни в одном слое:
docker history --no-trunc clean-app | grep -i secret || echo "в истории слоёв секрета нет"
trivy image --scanners secret clean-app
```

`--mount=type=secret` даёт файл только на время одной `RUN`-инструкции — он не
попадает ни в слой, ни в историю. Финальная стадия копирует лишь артефакт.

---

## Вывод

> Слои Docker **неизменяемы**: `RUN rm` создаёт новый слой поверх, но старый слой с
> секретом остаётся в образе навсегда. `docker save` + `tar` (или dive) достаёт его.

## Защита: чек-лист

- [ ] Секреты только через `--mount=type=secret` (BuildKit), **никогда** `ENV`/`ARG`/`COPY`.
- [ ] Multi-stage build: рабочий мусор и секреты остаются на build-стадии.
- [ ] `.dockerignore` — не тащить `.env`, `.git`, ключи в контекст сборки.
- [ ] `trivy image --scanners secret` в CI на каждый образ.
- [ ] Уже утёкший секрет — **ротировать**, а не «удалять слой»: он уже в реестре.
