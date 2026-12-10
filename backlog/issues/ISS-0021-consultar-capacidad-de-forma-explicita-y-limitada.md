---
id: ISS-0021
title: Consultar capacidad de forma explícita y limitada
kind: feature
status: done
priority: P1
area: bluetooth
parent: ISS-0007
depends_on: []
created: 2026-12-10
updated: 2026-12-10
due:
owner:
branch:
estimate: M
tags: []
---

## Context
Diagnóstico experimental opt-in; solo QUERY_DEVICE, sin operaciones de archivos. Requiere validación de UI y hardware.

## Scope

## Acceptance criteria
- [x] Suscribirse antes de enviar solo consulta y manejar errores timeout y desconexión
- [x] Mostrar resultados individuales o error sin datos sensibles ni transferencias
- [x] Pasar pruebas automatizadas y compilar
- [x] Comprobar manualmente en iPhone con ambos audífonos y registrar resultado

## Notes

## Log
- 2026-12-10 01:56 pi: started; plan in progress/ISS-0021.md
- 2026-12-10 01:56 pi: Plan: consulta opt-in con suscripción confirmada, estados independientes y timeout; prueba simulada y verificación manual posterior.
- 2026-12-10 01:58 pi: Implementada consulta individual con confirmación suscripción previa timeout y sin reintento hasta reconexión. Instalada en iPhone; falta prueba manual real.
- 2026-12-10 16:06 pi: Propietario comprobó consulta en ambos: interfaz mostró 655 KB libres, 8.4 MB totales y máximo de 50 sonidos por audífono. Sin captura cruda; interpretación pendiente de validación.
- 2026-12-10 16:07 pi: verify passed: swift test && xcodegen generate && xcodebuild -project SleepbudsApp.xcodeproj -scheme SleepbudsApp -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
- 2026-12-10 16:07 pi: done: Consulta experimental opt-in instalada y probada por propietario en iPhone con ambos audífonos; la interfaz mostró 65...

## Outcome
Consulta experimental opt-in instalada y probada por propietario en iPhone con ambos audífonos; la interfaz mostró 655 KB libres y 8.4 MB totales en cada uno. Interpretación aún sin validación independiente; pruebas automatizadas y build iOS ejecutados.
