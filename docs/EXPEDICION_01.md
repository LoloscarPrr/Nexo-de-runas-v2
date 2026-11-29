# Nexo de Runas — Etapa 01 · Primer tramo de expedición canónica

## Objetivo
Convertir el combate canónico en una experiencia PvE que persista y tenga decisiones entre encuentros, conservando Godot 4.3 Android vertical y el combate de cinco carriles.

## Disponible en este corte
- Menú: botón **EXPEDICIÓN** independiente de **JUGAR** y **PILOTO BOSQUE**.
- Selección de uno de los cuatro Dominios; mazo inicial canónico de 20 cartas. Bosque puede utilizar un mazo guardado y válido del constructor.
- Primer mapa con dos rutas: Bosque Salvaje o Cripta de Hueso. Segundo mapa con Torre Arcana o Fundición Antigua.
- Cada ruta inicia el motor real `CanonicalBattleSession` con el Dominio rival seleccionado; no hay reglas duplicadas ni victorias simuladas para el usuario.
- Al ganar el primer encuentro: elegir entre **dos recompensas canónicas**. La carta elegida reemplaza otra carta del mazo, identificada antes de confirmar, manteniendo exactamente 20 cartas, límites de copias y Dominio.
- Tras la recompensa: segundo mapa, segundo combate y conclusión (victoria o derrota).
- Guardado versionado independiente `canonical_expedition_v1` mediante `SaveRepositoryPort` y `JsonSaveRepository`. Al cerrar la aplicación se recuperan mapa, mazo y recompensa pendiente. Una partida interrumpida **reinicia ese combate**: los turnos del combate no se guardan todavía.
- Idempotencia: resultados repetidos y segundas reclamaciones de recompensa son rechazados.
- El modo expedición oculta REVANCHA para no reutilizar encuentros a fin de obtener recompensas.
- Interfaz de navegación sencilla y rúnica dentro de Godot; no es un mockup aislado.

## Estado y límites explícitos
Este hito **no equivale aún a la campaña PvE completa de la Bible**. Quedan pendientes: nodos Fogata, Comerciante, Altar, Tesoro, Evento, jefe con reglas propias, guardado de turnos en progreso, colecciones/desbloqueos permanentes, UX final y playtests físicos. La segunda pelea es un duelo CPU normal, no un jefe inventado.

## Compatibilidad
- Los guardados del constructor de mazos permanecen en el slot `constructed_forest_deck_v1` y no se reescriben al elegir una recompensa de expedición.
- El nuevo progreso se guarda en otro slot; no modifica la campaña legado.
- No se cambian paquete Android, firma, presets ni lógica de motor.
- En una derrota se conserva el resultado hasta iniciar explícitamente otra expedición.
- No se otorgan recompensas por abandonar un combate a medio resolver.

## Evidencia que exige la PR
- `tests/expedition_session_test.gd`: cuatro dominios, selección de rutas, premio único, mazo válido, reinicio, persistencia, derrota y segunda victoria.
- `tests/expedition_navigation_test.gd`: navegación real de menú, entrega de Domain a Vs CPU, resultado, mazo, vuelta a JUGAR.
- `tests/expedition_render_test.gd`: capturas desde pantalla Godot del menú de Dominio, rutas, combate canónico y recompensa.
- GitHub Actions: toda la suite existente, renders y export Android firmada.
- Pendiente: probar sobre una APK anterior en el teléfono y verificar los guardados de usuario.

## Siguiente iteración
- Revisar capturas verticales y legibilidad en dispositivo real.
- Sustituir la composición de selección por un mapa físico con nodos conectados; no rehacer el flujo.
- Añadir un nodo de descanso/evento con decisiones reales y un encuentro jefe canónico sin inventar reglas incompatibles.
- Medir partidas, estabilidad y tasa de victorias sin modificar balance a ciegas.
