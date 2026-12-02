# Application-Specific Program Synthesis

[[Research]] → Application-Specific Program Synthesis

Вопрос: можно ли из модели приложения и базиса примитивов строить программу,
в которой ненужные состояния и решения отсутствуют заранее?

```text
Application Model + Primitive Set → specialized program → executable
```

Сегодня проверена узкая вертикаль: JSON выбирает ERB-шаблон, Ruby/Rake
генерирует Haskell, Cabal/GHC строит бинарник. Это ещё не общий синтез
по произвольной прикладной модели.

Возможные следующие вопросы: явный композиционный терм, проверка модели,
переписывание термов, частичные вычисления, специализация по операциям/политикам.
Refal и суперкомпиляция — исследовательское направление; реализованного
Refal-specializer нет. Генерация по шаблону сама по себе не доказывает суперкомпиляцию.

Ruby — build-time метамашина, не runtime-зависимость прокси.
Прежние развёрнутые тексты:
[[From Application Model to Executable Proxy|second-approach]] и
[[Ruby as a Build-Time Metamachine|Ruby-as-a-Build‐Time-Metamachine]].

[[ADR-0010]] · [[Specializations]].
