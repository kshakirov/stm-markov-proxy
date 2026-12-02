# Wirth Automata

[[Research]] → Wirth Automata

Исследуем побайтовые FSM, отделённые от сетевого чтения. Драйвер переносит
состояние между произвольными chunks. EOF транспорта, конец request line
и конец body — разные события.

Ранняя модель [[ADR-0009]] сохраняла координаты URI. Текущий Proxy.Wirth
распознаёт метод и накапливает URI отдельно. [[automaton_http_1]] — прежняя модель.

Открыты: поддерживаемая грамматика, проверяемые лимиты, malformed input,
переходы на границах chunks, стоимость накопления ByteString.
Наличие поля лимита не доказывает его проверку каждым переходом.
Zero allocation не предполагается заранее: нужны Core, strictness и измерения.

[Исходник](https://github.com/kshakirov/stm-markov-proxy/blob/dev/src/Proxy/Wirth.hs) · [[HTTP Pipeline]].
