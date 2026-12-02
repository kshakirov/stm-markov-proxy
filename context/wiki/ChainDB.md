# ChainDB

[[Specializations]] → ChainDB

```text
TCP client → generated proxy → FIFO → ChainDB / Chez Scheme
```

Первый реальный интеграционный опыт использовал существующий FIFO ChainDB,
без переделки базы под Unix-сокет. Rake/ERB-сборка доставила сообщение в базу.
Позже ручной proxy-lab проверил несколько поступлений в одном сеансе и
перекрывающиеся TCP-соединения.

- `raw_tcp_pipe_proxy` — TcpInput → NamedPipeOutput, один чанк.
- `raw_tcp_proxy` — ранний одночанковый TCP → Unix опыт с тестовым listener.

Эти сценарии не равнозначны текущему двунаправленному Java-тракту.
FIFO создаётся заранее: writeFile при отсутствующем пути может создать обычный файл.

Язык запросов опыта: `!put::2::3#`, `!get::2#`. Несколько команд могут попасть
в одно чтение FIFO. Паузы помогали наблюдать передачу, но не решают framing.
Обратный ответ и полный транспортный контракт ChainDB этим опытом не подтверждены.

История: [Issue #10](https://github.com/kshakirov/stm-markov-proxy/issues/10).
