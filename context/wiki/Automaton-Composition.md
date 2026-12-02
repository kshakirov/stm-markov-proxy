# Automaton Composition

[[Architecture]] → Automaton Composition

```haskell
step :: s -> IO (Either r s)
iter :: (s -> IO (Either r s)) -> s -> IO r
```

`Right nextState` продолжает итерацию, `Left result` завершает. EOF — нормальное
завершение, а не обязательно ошибка. Исключения IO — отдельный путь.

**Automaton Composition** соединяет шаги по согласованным типам и эффектам.
Текущая `compose` вызывает второй шаг только для `Right`:

```haskell
compose :: Monad m
        => (a -> m (Either r b))
        -> (b -> m (Either r c))
        -> a -> m (Either r c)
```

Обычная композиция Клейсли для IO сама вложенный Either не разбирает.

```text
Accept → запуск обработчика → следующий Accept
             └─ подготовить пару сокетов
                ├─ Iter(TCP Read → Unix Write)
                └─ Iter(Unix Read → TCP Write)
                → освободить ресурсы
```

Одна `iter` используется на разных уровнях. Отлуп клиенту возвращает `Right`
внешнему циклу: его `Left` остановил бы весь приём.
`bracket` управляет владением, `iter` повторением, `forkIO/withAsync` конкурентностью.

`Compose` и `Iter` — обозначения предполагаемого языка построения.
Сегодня структура записана вручную в Haskell/ERB. Общего разбора дерева
`Compose/Iter/Spawn` в Rake пока нет.

Теория: [[Algebra of Automaton Composition]]. Ресурсы: [[Transport Layer]].
