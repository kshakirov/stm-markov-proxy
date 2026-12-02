# stm-markov-proxy — Главная

**Build the proxy, don’t configure the proxy.**

Строим специализированные proxy-программы из небольших примитивов.
Универсальность находится в инструментах построения; runtime содержит
выбранный тракт конкретного приложения.

## Architecture / Архитектура

[[Обзор архитектуры|Architecture]]

- [[Specialized Application Proxy Automaton]]
- [[Automaton Composition]]
- [[Transport Layer]]
- [[HTTP Pipeline]]
- [[Specializations / Специализации|Specializations]]
  - [[Java MZLS]]
  - [[ChainDB]]

## Engineering Decisions / Инженерные решения

[[Engineering Decisions]] — реестр ADR со ссылками на исходники в `docs/adr/`.

## Research / Исследования

[[Обзор исследований|Research]]

- [[Algebra of Automaton Composition]]
- [[Wirth Automata]]
- [[Markov Algorithms]]
- [[Concurrent and Sequential Computations]]
- [[Application-Specific Program Synthesis]]

## Где мы сейчас

На 25 ноября 2026 года TCP ↔ Unix тракт проверен с Java MZLS.
В `proxy-lab` проверен STM-лимит: два клиента допущены, третий отклоняется,
после завершения клиента место доступно снова. В коде сохранён тестовый лимит 2.

ERB ещё нужно согласовать с текущим API закрытия и перенести в него ограничитель.
Ранее проверенная сборка не означает, что текущий шаблон уже соответствует лаборатории.
Адреса из сценариев сейчас подставляются при сборке; удобный контракт конфигурации
развёртывания для Ubuntu — следующий предмет обсуждения, не готовая функция.

[Сценарии и получение бинарника](https://github.com/kshakirov/stm-markov-proxy/blob/dev/docs/build-scenarios.md).
Текущая работа: [#10](https://github.com/kshakirov/stm-markov-proxy/issues/10),
[#11](https://github.com/kshakirov/stm-markov-proxy/issues/11).

## Справочник и прежние материалы

[[Project Glossary|Glossary]] · [[Manifest|manifest]] ·
[[From Application Model to Executable Proxy|second-approach]] ·
[[Ruby as a Build-Time Metamachine|Ruby-as-a-Build‐Time-Metamachine]]

[[Handler]] · [[Handler Lifecycle — First Approach|Handler-Lifecycle-First-Approach]] ·
[[Request Processing Automaton]] · [[Ранняя модель HTTP FSM|automaton_http_1]]

Прежние адреса сохранены. Историческая модель не означает актуальную реализацию.
