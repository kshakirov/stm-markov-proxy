# Specialized Application Proxy Automaton

[[Architecture]] → Specialized Application Proxy Automaton

**Specialized Application Proxy Automaton** — программа proxy, построенная
для конкретного приложения из выбранных примитивов и модели его требований.

```text
Proxy Primitives + Application Model + Operations / Policies / Rules
                             ↓
                   Specialization / Build
                             ↓
              Application-Specific Proxy Automaton
                             ↓
                       Narrow Runtime
```

Функциональную форму выбираем при построении. Адреса, секреты и лимиты
развёртывания могут оставаться runtime-конфигурацией согласно ADR-0010.
Сегодня адреса подставляются из JSON при генерации; отдельный runtime-конфиг
ещё не реализован.

Рабочая вертикаль: `scenarios/*.json` → Rake → ERB → Haskell Main + Cabal →
GHC → `bin/<name>`. Rake выбирает поддержанный шаблон, а не интерпретирует
произвольный композиционный язык. GHC проверяет сгенерированную программу.
Build Scenario пока не является полной прикладной моделью с политиками.

[Сборка](https://github.com/kshakirov/stm-markov-proxy/blob/dev/docs/build-scenarios.md).
Решение: [[ADR-0010]]. Манифест: [[manifest]].
Перспектива: [[Application-Specific Program Synthesis]].
