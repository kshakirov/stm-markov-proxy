# HTTP Pipeline

[[Architecture]] → HTTP Pipeline

HTTP-обработка — выбираемая возможность. Нынешний Java MZLS proxy
пересылает байты без HTTP-разбора; HTTP в этом тракте понимает Java.

```text
Input Chunk → Wirth recognition → method / URI → Markov rewrite
                                     → reconstruction / forwarding
```

`Proxy.Wirth` и `Proxy.Types` реализуют побайтовое распознавание,
`Proxy.Markov` — чистое переписывание, `Proxy.Rewrite` — подготовку и преобразования.
Эта ветка существует отдельно от транспортного proxy-lab.

В актуальном коде метод распознаётся по байтам, URI накапливается отдельно
в ByteString. Ранний дизайн «полный буфер + Offset Table» не является точным
описанием текущей реализации. Полная грамматика, body framing, обработка
malformed input и лимиты требуют отдельной проверки.

`app/Main.hs` сохраняет ранний HTTP-эксперимент с STM-выбором backend:
после отправки подготовленного запроса читает один чанк ответа.
Это не готовый универсальный HTTP reverse proxy.

Сохранённые модели:

- [[Request Processing Automaton]] — ранний координатор с накоплением и офсетами.
- [[automaton_http_1]] — координатная модель FSM.
- [[Handler Lifecycle — First Approach|Handler-Lifecycle-First-Approach]].

Исследования: [[Wirth Automata]], [[Markov Algorithms]].
